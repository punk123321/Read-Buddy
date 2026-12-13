import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';

import '../../core/constants/prompts.dart';
import '../../core/utils/audio_slicer.dart';
import '../models/models.dart';
import 'gemini_api_service.dart';
import 'local_cache_service.dart';
import 'offline_voice.dart';

class MasterAudio {
  const MasterAudio(this.key, this.path, this.timeline);
  final String key;
  final String path;
  final AudioTimeline timeline;
}

/// Fetch Once, Reuse Everywhere audio engine.
/// Keeps the master WAV loaded in ExoPlayer and seeks instantaneously (0-10ms)
/// to any paragraph, sentence, or phrase range without rebuilding the media source.
class MasterAudioEngine {
  MasterAudioEngine(this._cache, this._api);
  final LocalCacheService _cache;
  final GeminiApiService _api;

  static const _chunkLimit = 1800;

  final OfflineVoice offlineVoice = OfflineVoice();

  /// True to synthesize with the bundled on-device neural voice.
  bool local = true;

  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _chime = AudioPlayer();
  final Map<String, Future<MasterAudio>> _inFlight = {};

  String? _loadedPath;
  bool _chimeLoaded = false;

  int _token = 0;
  Completer<bool>? _active;
  Timer? _boundaryTimer;

  /// Current playback position in milliseconds inside the loaded master file.
  Stream<int> get positionMs =>
      _player.positionStream.map((p) => p.inMilliseconds);

  int get currentPositionMs => _player.position.inMilliseconds;

  String get _source => local ? OfflineVoice.id : _api.ttsModel;

  String keyFor(Passage passage, VoicePreset voice) =>
      LocalCacheService.hashKey(passage.text, '${voice.id}|$_source');

  File wordFile(String word, VoicePreset voice) => _cache.audioFile(
        LocalCacheService.hashKey(
          word.toLowerCase(),
          'word|${voice.id}|$_source',
        ),
      );

  Future<void> createWord(String word, VoicePreset voice) async {
    final file = wordFile(word, voice);
    final Pcm pcm;
    if (local) {
      pcm = (await offlineVoice.synthesize([word], voice.localSpeaker)).single;
    } else {
      final synth = await _api.synthesize(word, voice);
      pcm = decodeAudio(synth.bytes, rawSampleRate: synth.sampleRate);
    }
    await _cache.writeBytes(file, encodeWav(pcm));
  }

  /// Warms the player with [path] in advance so the first play tap is instant.
  Future<void> warmFile(String path) async {
    if (_loadedPath == path) return;
    try {
      await _player.setFilePath(path);
      _loadedPath = path;
    } catch (_) {
      _loadedPath = null;
    }
  }

  Future<MasterAudio?> cached(Passage passage, VoicePreset voice) async {
    final key = keyFor(passage, voice);
    final file = _cache.audioFile(key);
    final json = await _cache.readTimeline(key);
    if (json == null || !await file.exists()) return null;
    try {
      final map = json as Map<String, dynamic>;
      var timeline = AudioTimeline.fromJson(map);
      if (map['v'] != AudioTimeline.version) {
        timeline = buildTimeline(
          decodeAudio(await file.readAsBytes()),
          [for (final s in passage.sentences) s.text],
        );
        await _cache.writeJson(_cache.timelineFile(key), timeline.toJson());
      }
      if (timeline.sentences.length != passage.sentences.length) return null;
      return MasterAudio(key, file.path, timeline);
    } catch (_) {
      return null;
    }
  }

  Future<MasterAudio> obtain(Passage passage, VoicePreset voice) {
    final key = keyFor(passage, voice);
    final onDevice = local;
    return _inFlight[key] ??= _create(passage, voice, key, onDevice)
        .whenComplete(() {
      _inFlight.remove(key);
    });
  }

  Future<MasterAudio> _createLocal(
    Passage passage,
    VoicePreset voice,
    String key,
  ) async {
    final parts = await offlineVoice.synthesize(
      [for (final s in passage.sentences) s.text],
      voice.localSpeaker,
    );
    final joined = joinSentences(
      parts,
      [for (final s in passage.sentences) s.paragraph],
    );
    return _store(key, joined.$1, joined.$2);
  }

  Future<MasterAudio> _store(
    String key,
    Pcm pcm,
    AudioTimeline timeline,
  ) async {
    final file = _cache.audioFile(key);
    await _cache.writeBytes(file, encodeWav(pcm));
    await _cache.writeJson(_cache.timelineFile(key), timeline.toJson());
    return MasterAudio(key, file.path, timeline);
  }

  Future<MasterAudio> _create(
    Passage passage,
    VoicePreset voice,
    String key,
    bool onDevice,
  ) async {
    final hit = await cached(passage, voice);
    if (hit != null) return hit;
    if (onDevice) return _createLocal(passage, voice, key);

    final chunks = <String>[];
    for (final p in passage.paragraphs) {
      final text = p.sentences.map((s) => s.text).join(' ');
      if (chunks.isNotEmpty &&
          chunks.last.length + text.length + 2 <= _chunkLimit) {
        chunks.last = '${chunks.last}\n\n$text';
      } else {
        chunks.add(text);
      }
    }
    final parts = <Pcm>[];
    for (final chunk in chunks) {
      final synth = await _api.synthesize(chunk, voice);
      parts.add(decodeAudio(synth.bytes, rawSampleRate: synth.sampleRate));
    }
    final pcm = parts.length == 1 ? parts.single : concatPcm(parts);
    final timeline =
        buildTimeline(pcm, [for (final s in passage.sentences) s.text]);
    return _store(key, pcm, timeline);
  }

  /// Plays [range] of [path], or the whole file, using instant in-file seek.
  /// Completes with true when playback finishes naturally, false if stopped.
  Future<bool> play(String path, {TimeRange? range, double speed = 1}) async {
    final stopping = stop();
    final token = _token;
    final done = Completer<bool>();
    _active = done;
    await stopping;
    if (token != _token) return false;

    StreamSubscription<ProcessingState>? stateSub;
    try {
      if (_loadedPath != path) {
        await _player.setFilePath(path);
        _loadedPath = path;
      }
      if (token != _token) return false;

      final startMs = range?.startMs ?? 0;
      final endMs = range?.endMs;

      await _player.setSpeed(speed);
      await _player.seek(Duration(milliseconds: startMs));
      if (token != _token) return false;

      void finish(bool completed) {
        _boundaryTimer?.cancel();
        _boundaryTimer = null;
        if (!done.isCompleted) done.complete(completed);
      }

      stateSub = _player.processingStateStream.listen((state) {
        if (token != _token) return;
        if (state == ProcessingState.completed) {
          finish(true);
        }
      });

      if (endMs != null) {
        _boundaryTimer = Timer.periodic(const Duration(milliseconds: 25), (_) {
          if (token != _token) {
            _boundaryTimer?.cancel();
            _boundaryTimer = null;
            return;
          }
          // Ignore boundary checks while user has paused playback.
          if (!_player.playing) return;
          if (_player.position.inMilliseconds >= endMs) {
            unawaited(_player.pause());
            finish(true);
          }
        });
      }

      unawaited(_player.play().catchError((_) => finish(false)));
      return await done.future;
    } catch (_) {
      _loadedPath = null;
      return false;
    } finally {
      _boundaryTimer?.cancel();
      _boundaryTimer = null;
      await stateSub?.cancel();
    }
  }

  Future<void> pause() => _player.pause();

  void resume() => unawaited(_player.play().catchError((_) {}));

  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  Future<void> stop() async {
    _token++;
    _boundaryTimer?.cancel();
    _boundaryTimer = null;
    final active = _active;
    _active = null;
    if (active != null && !active.isCompleted) active.complete(false);
    await _player.pause();
    await _chime.pause();
  }

  Future<void> playChime() async {
    try {
      if (!_chimeLoaded) {
        final file = _cache.chimeFile;
        if (!await file.exists()) {
          await _cache.writeBytes(file, buildChimeWav());
        }
        await _chime.setFilePath(file.path);
        _chimeLoaded = true;
      }
      await _chime.seek(Duration.zero);
      unawaited(_chime.play());
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await _chime.pause();
    } catch (_) {
      _chimeLoaded = false;
    }
  }

  void dispose() {
    _boundaryTimer?.cancel();
    _player.dispose();
    _chime.dispose();
    offlineVoice.dispose();
  }
}
