import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../../core/utils/audio_slicer.dart';

/// Neural speech that runs on the phone: no key, no connection.
class OfflineVoice {
  static const id = 'kitten-nano-v0_2';
  Future<String>? _model;
  Future<void> _queue = Future.value();

  /// Unpacks the bundled model the first time it is needed.
  Future<String> _prepare() async {
    final base = await getApplicationSupportDirectory();
    final dir = '${base.path}/voice/$id';
    if (await File('$dir/.ready').exists()) return dir;
    final data = await rootBundle.load('assets/tts/model.zip');
    await _unpack(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), dir);
    return dir;
  }

  /// One recording per text. Requests run one at a time to limit memory.
  Future<List<Pcm>> synthesize(List<String> texts, int speaker) {
    final result = _queue.then((_) async {
      final String dir;
      try {
        dir = await (_model ??= _prepare());
      } catch (_) {
        _model = null;
        rethrow;
      }
      return _inBackground(dir, texts, speaker);
    });
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

// Top-level so that the isolate closures capture only plain values.
Future<void> _unpack(Uint8List zip, String dir) => Isolate.run(() {
      for (final file in ZipDecoder().decodeBytes(zip)) {
        if (!file.isFile || file.name.contains('..')) continue;
        File('$dir/${file.name}')
          ..createSync(recursive: true)
          ..writeAsBytesSync(file.content as List<int>);
      }
      File('$dir/.ready').createSync(recursive: true);
    });

Future<List<Pcm>> _inBackground(String dir, List<String> texts, int speaker) =>
    Isolate.run(() => _speak(dir, texts, speaker));

List<Pcm> _speak(String dir, List<String> texts, int speaker) {
  sherpa.initBindings();
  final tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
    model: sherpa.OfflineTtsModelConfig(
      kitten: sherpa.OfflineTtsKittenModelConfig(
        model: '$dir/model.fp16.onnx',
        voices: '$dir/voices.bin',
        tokens: '$dir/tokens.txt',
        dataDir: '$dir/espeak-ng-data',
      ),
      numThreads: 4,
      debug: false,
    ),
  ));
  try {
    return [
      for (final text in texts) _toPcm(tts.generate(text: text, sid: speaker))
    ];
  } finally {
    tts.free();
  }
}

Pcm _toPcm(sherpa.GeneratedAudio audio) {
  if (audio.samples.isEmpty) throw StateError('No speech produced');
  final out = Int16List(audio.samples.length);
  for (var i = 0; i < out.length; i++) {
    out[i] = (audio.samples[i] * 32767).clamp(-32768, 32767).round();
  }
  return Pcm(out, audio.sampleRate);
}
