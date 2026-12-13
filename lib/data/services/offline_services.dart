import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Android built-in TTS fallback (instant first word sound & emergency fallback).
class DeviceVoice {
  final FlutterTts _tts = FlutterTts();
  Completer<void>? _cancel;
  bool _ready = false;
  int _token = 0;

  Future<void> _init() async {
    if (_ready) return;
    await _tts.setLanguage('en-US');
    await _tts.awaitSpeakCompletion(true);
    _ready = true;
  }

  /// Returns true when the utterance finished without being stopped.
  Future<bool> speak(String text, {double speed = 1}) async {
    final stopping = stop();
    final token = _token;
    await stopping;
    if (token != _token) return false;
    try {
      await _init();
      await _tts.setSpeechRate((speed * 0.5).clamp(0.1, 1.0));
      if (token != _token) return false;
      final cancel = Completer<void>();
      _cancel = cancel;
      await Future.any<dynamic>([_tts.speak(text), cancel.future]);
      return token == _token;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    _token++;
    final cancel = _cancel;
    _cancel = null;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

String _joinBrokenBlocks(Iterable<String> blocks) {
  final out = StringBuffer();
  for (final block in blocks) {
    if (out.isNotEmpty) {
      final ended = RegExp('[.!?]["\'”’)]?\$').hasMatch(out.toString());
      out.write(ended ? '\n\n' : ' ');
    }
    out.write(block);
  }
  return out.toString();
}

/// On-device ML Kit OCR.
Future<String> recognizeOffline(String imagePath) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result =
        await recognizer.processImage(InputImage.fromFilePath(imagePath));
    return _joinBrokenBlocks(
      result.blocks
          .map((b) => b.text
              .replaceAll(RegExp(r'-\n(?=[a-z])'), '')
              .replaceAll('\n', ' ')
              .trim())
          .where((t) => t.split(RegExp(r'\s+')).length > 2),
    );
  } finally {
    await recognizer.close();
  }
}
