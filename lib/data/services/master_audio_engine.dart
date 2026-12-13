import 'dart:async';

import 'package:just_audio/just_audio.dart';

import '../../core/constants/prompts.dart';
import '../../core/utils/audio_slicer.dart';
import '../models/models.dart';
import 'gemini_api_service.dart';
import 'local_cache_service.dart';

class MasterAudio {
  const MasterAudio(this.key, this.path, this.timeline);
  final String key;
  final String path;
  final AudioTimeline timeline;
}

/// Fetch once, reuse everywhere: one WAV per passage and voice, sliced by
/// millisecond range for every kind of playback.
class MasterAudioEngine {
  MasterAudioEngine(this._cache, this._api);
  final LocalCacheService _cache;
  final GeminiApiService _api;

  static const _chunkLimit = 1800;

  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _chime = AudioPlayer();
  final Map<String, Future<MasterAudio>> _inFlight = {};

  int _token = 0;
  Completer<bool>? _active;
  int _offsetMs = 0;

  /// Position inside the master file.
  Stream<int> get positionMs =>
      _player.positionStream.map((p) => _offsetMs + p.inMilliseconds);

  String keyFor(Passage passage, VoicePreset voice) => LocalCacheService.hashKey(
      passage.text, '${voice.id}|${_api.ttsModel}');

  Future<MasterAudio?> cached(Passage passage, VoicePreset voice) async {
    final key = keyFor(passage, voice);
    final file = _cache.audioFile(key);
    final json = await _cache.readTimeline(key);
    if (json == null || !await file.exists()) return null;
    try {
      final map = json as Map<String, dynamic>;
      var timeline = AudioTimeline.fromJson(map);
      if (map['v'] != AudioTimeline.version) {
        // Re-slice the saved audio; no new request is needed.
        timeline = buildTimeline(decodeAudio(await file.readAsBytes()),
            [for (final s in passage.sentences) s.text]);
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
    return _inFlight[key] ??= _create(passage, voice, key)
        // A block body on purpose: returning the removed future here would
        // make it wait on itself.
        .whenComplete(() {
      _inFlight.remove(key);
    });
  }

  Future<MasterAudio> _create(
      Passage passage, VoicePreset voice, String key) async {
    final hit = await cached(passage, voice);
    if (hit != null) return hit;

    // Long passages are synthesized paragraph by paragraph and joined.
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
      parts.add(decodeAudio(await _api.synthesize(chunk, voice)));
    }
    final pcm = parts.length == 1 ? parts.single : concatPcm(parts);
    final timeline =
        buildTimeline(pcm, [for (final s in passage.sentences) s.text]);
    final file = _cache.audioFile(key);
    await _cache.writeBytes(file, encodeWav(pcm));
    await _cache.writeJson(_cache.timelineFile(key), timeline.toJson());
    return MasterAudio(key, file.path, timeline);
  }

  /// Plays [range] of [path], or the whole file. Completes with true when the
  /// audio finishes, false when it is stopped or replaced.
  Future<bool> play(String path, {TimeRange? range, double speed = 1}) async {
    // Claim the token before awaiting, so a later call always wins.
    final stopping = stop();
    final token = _token;
    final done = Completer<bool>();
    _active = done;
    await stopping;
    if (token != _token) return false;
    StreamSubscription<ProcessingState>? sub;
    try {
      final file = AudioSource.file(path);
      _offsetMs = range?.startMs ?? 0;
      await _player.setAudioSource(range == null
          ? file
          : ClippingAudioSource(
              child: file,
              start: Duration(milliseconds: range.startMs),
              end: Duration(milliseconds: range.endMs),
            ));
      await _player.setSpeed(speed);
      if (token != _token) return false;
      sub = _player.processingStateStream.listen((state) {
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
      await sub?.cancel();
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
    // pause() rather than stop() keeps the decoder warm for instant replays.
    await _player.pause();
    await _chime.pause();
  }

  Future<void> playChime() async {
    try {
      final file = _cache.chimeFile;
      if (!await file.exists()) {
        await _cache.writeBytes(file, buildChimeWav());
      }
      await _chime.setFilePath(file.path);
      await _chime.play();
      await _chime.pause();
    } catch (_) {
      // A missing chime must never stop a practice session.
    }
  }

  void dispose() {
    _player.dispose();
    _chime.dispose();
  }
}
