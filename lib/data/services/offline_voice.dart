import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../../core/utils/audio_slicer.dart';

/// On-device neural TTS (KittenTTS nano) running in a persistent background
/// isolate so the ONNX model is loaded ONCE instead of reloading on every tap.
class OfflineVoice {
  static const id = 'kitten-nano-v0_2';

  Future<String>? _modelDir;
  Future<void> _queue = Future.value();

  Isolate? _isolate;
  SendPort? _workerPort;
  Timer? _idleTimer;

  Future<String> _prepareDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = '${base.path}/voice/$id';
    if (await File('$dir/.ready').exists()) return dir;
    final data = await rootBundle.load('assets/tts/model.zip');
    await _unpack(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      dir,
    );
    return dir;
  }

  Future<SendPort> _ensureWorker() async {
    final existing = _workerPort;
    if (existing != null && _isolate != null) return existing;

    final handshake = ReceivePort();
    _isolate = await Isolate.spawn(_workerMain, handshake.sendPort);
    final port = await handshake.first as SendPort;
    handshake.close();
    _workerPort = port;
    return port;
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(minutes: 3), () {
      _workerPort?.send(const <Object>['unload']);
    });
  }

  /// Synthesizes one PCM clip per text sequentially inside the warm worker.
  Future<List<Pcm>> synthesize(List<String> texts, int speaker) {
    final result = _queue.then((_) async {
      final String dir;
      try {
        dir = await (_modelDir ??= _prepareDir());
      } catch (_) {
        _modelDir = null;
        rethrow;
      }
      final port = await _ensureWorker();
      final reply = ReceivePort();
      try {
        port.send(<Object>['synth', reply.sendPort, dir, texts, speaker]);
        final response = await reply.first as List<Object?>;
        _resetIdleTimer();
        final ok = response[0] as bool;
        if (!ok) {
          throw StateError('${response[1]}');
        }
        final rawParts = response[1] as List<Object?>;
        return [
          for (final item in rawParts)
            Pcm(
              (item as List<Object?>)[0] as Int16List,
              item[1] as int,
            ),
        ];
      } finally {
        reply.close();
      }
    });
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  void dispose() {
    _idleTimer?.cancel();
    _idleTimer = null;
    _workerPort?.send(const <Object>['shutdown']);
    _workerPort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
  }
}

Future<void> _unpack(Uint8List zip, String dir) => Isolate.run(() {
      for (final file in ZipDecoder().decodeBytes(zip)) {
        if (!file.isFile || file.name.contains('..')) continue;
        File('$dir/${file.name}')
          ..createSync(recursive: true)
          ..writeAsBytesSync(file.content as List<int>);
      }
      File('$dir/.ready').createSync(recursive: true);
    });

/// Top-level persistent isolate keeping KittenTTS loaded between requests.
void _workerMain(SendPort mainPort) {
  final inbox = ReceivePort();
  mainPort.send(inbox.sendPort);

  sherpa.OfflineTts? tts;
  String? loadedDir;
  var bindingsReady = false;

  void unload() {
    tts?.free();
    tts = null;
    loadedDir = null;
  }

  inbox.listen((message) {
    if (message is! List || message.isEmpty) return;
    final cmd = message[0] as String;
    if (cmd == 'unload') {
      unload();
      return;
    }
    if (cmd == 'shutdown') {
      unload();
      inbox.close();
      return;
    }
    if (cmd == 'synth') {
      final reply = message[1] as SendPort;
      final dir = message[2] as String;
      final texts = (message[3] as List).cast<String>();
      final speaker = message[4] as int;
      try {
        if (!bindingsReady) {
          sherpa.initBindings();
          bindingsReady = true;
        }
        if (tts == null || loadedDir != dir) {
          unload();
          tts = sherpa.OfflineTts(
            sherpa.OfflineTtsConfig(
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
            ),
          );
          loadedDir = dir;
        }
        final parts = <List<Object>>[];
        for (final text in texts) {
          final audio = tts!.generate(text: text, sid: speaker);
          if (audio.samples.isEmpty) {
            throw StateError('No speech produced');
          }
          final out = Int16List(audio.samples.length);
          for (var i = 0; i < out.length; i++) {
            out[i] = (audio.samples[i] * 32767).clamp(-32768, 32767).round();
          }
          parts.add(<Object>[out, audio.sampleRate]);
        }
        reply.send(<Object?>[true, parts]);
      } catch (e) {
        reply.send(<Object?>[false, '$e']);
      }
    }
  });
}
