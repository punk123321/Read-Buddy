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

/// Fetch Once, Reuse Everywhere audio engine with Web-Audio-grade precision.
/// Full-story playback streams the master WAV directly; paragraph, sentence,
/// and phrase slices are extracted sample-accurately from cached in-memory PCM
/// with smooth cosine fade-in/out and clean trailing silence (zero timer lag,
/// zero overshoot, zero audible clicks/pops).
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

  String? _pcmPath;
  Pcm? _pcmCache;
  bool _sliceFlip = false;
  bool _chimeLoaded = false;

  int _token = 0;
  Completer<bool>? _active;
  int _offsetMs = 0;

  /// Position in milliseconds mapped back into the master WAV timeline.
  Stream<int> get positionMs =>
      _player.positionStream.map((p) => _offsetMs + p.inMilliseconds);

  String get _source => local ? OfflineVoice.id : _api.ttsModel;

  String keyFor(Passage passage, VoicePreset voice) =>
      LocalCacheService.hashKey(passage.text, '${voice.id}|$_source');

  File wordFile(String word, VoicePreset voice) => _cache.audioFile(
        LocalCacheService.hashKey(
          word.toLowerCase(),
          'word|${voice.id}|$_source',
        ),
      );

  Future<File> ensureWord(String word, VoicePreset voice) async {
    final file = wordFile(word, voice);
    if (await file.exists()) return file;
    final Pcm pcm;
    if (local) {
      pcm = (await offlineVoice.synthesize([word], voice.localSpeaker)).single;
    } else {
      final synth = await _api.synthesize(word, voice);
      pcm = decodeAudio(synth.bytes, rawSampleRate: synth.sampleRate);
    }
    await _cache.writeBytes(file, encodeWav(pcm));
    return file;
  }

  /// Loads and caches decoded PCM for [path] in memory so slicing takes < 0.5 ms.
  Future<Pcm?> pcmFor(String path) async {
    if (_pcmPath == path && _pcmCache != null) return _pcmCache;
    try {
      final bytes = await File(path).readAsBytes();
      final pcm = decodeAudio(bytes);
      _pcmPath = path;
      _pcmCache = pcm;
      return pcm;
    } catch (_) {
      return null;
    }
  }

  Future<void> warmFile(String path) async {
    await pcmFor(path);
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
        final pcm = decodeAudio(await file.readAsBytes());
        _pcmPath = file.path;
        _pcmCache = pcm;
        timeline = buildTimeline(
          pcm,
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
    _pcmPath = file.path;
    _pcmCache = pcm;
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

  /// Plays [path] completely, or plays a sample-accurate fade-smoothed slice
  /// of [range]. Completes with true when playback finishes naturally.
  Future<bool> play(String path, {TimeRange? range, double speed = 1}) async {
    final stopping = stop();
    final token = _token;
    final done = Completer<bool>();
    _active = done;
    await stopping;
    if (token != _token) return false;

    StreamSubscription<ProcessingState>? stateSub;
    try {
      var playPath = path;
      if (range != null) {
        final pcm = await pcmFor(path);
        if (token != _token) return false;
        if (pcm != null) {
          final sliceBytes = slicePcmToWav(pcm, range.startMs, range.endMs);
          _sliceFlip = !_sliceFlip;
          final target = _cache.sliceFile(_sliceFlip);
          await target.writeAsBytes(sliceBytes, flush: true);
          playPath = target.path;
        }
        _offsetMs = range.startMs;
      } else {
        _offsetMs = 0;
      }
      if (token != _token) return false;

      await _player.setFilePath(playPath);
      await _player.setPitch(1.0);
      await _player.setSpeed(speed);
      if (token != _token) return false;

      stateSub = _player.processingStateStream.listen((state) {
        if (token != _token) return;
        if (state == ProcessingState.completed && !done.isCompleted) {
          done.complete(true);
        }
      });

      unawaited(_player.play().catchError((_) {
        if (!done.isCompleted) done.complete(false);
      }));
      return await done.future;
    } catch (_) {
      return false;
    } finally {
      await stateSub?.cancel();
    }
  }

  Future<void> pause() => _player.pause();

  void resume() => unawaited(_player.play().catchError((_) {}));

  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  Future<void> stop() async {
    _token++;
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
      final done = Completer<void>();
      final sub = _chime.processingStateStream.listen((s) {
        if (s == ProcessingState.completed && !done.isCompleted) {
          done.complete();
        }
      });
      unawaited(_chime.play().catchError((_) {
        if (!done.isCompleted) done.complete();
      }));
      await done.future.timeout(
        const Duration(milliseconds: 450),
        onTimeout: () {},
      );
      await sub.cancel();
      await _chime.pause();
    } catch (_) {
      _chimeLoaded = false;
    }
  }

  void dispose() {
    _player.dispose();
    _chime.dispose();
    offlineVoice.dispose();
  }
}
