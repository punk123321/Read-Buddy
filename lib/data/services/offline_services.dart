import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/models.dart';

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

final _chromePattern = RegExp(
  r'^(?:unit\s+\d+.*|page\s+\d+|reading|listening|speaking|writing|\d+\s+read\s+and\s+listen\.?|read\s+and\s+listen\.?|\d+\s+unit\s+\d+.*)$',
  caseSensitive: false,
);

/// Filters out textbook chrome and garbled lines (e.g., Burmese pencil notes
/// misread by the Latin ML Kit recognizer as random symbols/letters).
bool isCleanEnglishLine(String line) {
  final trimmed = line.trim();
  if (trimmed.length < 3) return false;
  if (_chromePattern.hasMatch(trimmed)) return false;

  final nonSpace = trimmed.replaceAll(RegExp(r'\s+'), '');
  if (nonSpace.isEmpty) return false;

  final letters = RegExp(r'[A-Za-z]').allMatches(nonSpace).length;
  final validChars = RegExp(r'''[A-Za-z0-9.,!?;:'"\-()&% ]''').allMatches(trimmed).length;
  if (letters < 2) return false;
  if (validChars / trimmed.length < 0.82) return false;
  if (letters / nonSpace.length < 0.55) return false;

  // Drop lines made only of 1-2 char fragments typical of misread handwriting.
  final words = trimmed.split(RegExp(r'\s+'));
  final realWords = words.where((w) => RegExp(r'^[A-Za-z]{2,}').hasMatch(w)).length;
  if (words.length >= 3 && realWords / words.length < 0.5) return false;
  return true;
}

/// Joins cleaned text blocks into flowing paragraphs, reconnecting sentences
/// split across layout columns or around illustrations.
String cleanOfflineBlocks(List<String> rawBlocks) {
  final cleaned = <String>[];
  for (final raw in rawBlocks) {
    final fixedHyphens = raw.replaceAll(RegExp(r'-\s*\n\s*(?=[a-z])'), '');
    final lines = fixedHyphens
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s+\|\s+'), ' I ').trim())
        .where(isCleanEnglishLine)
        .toList();
    if (lines.isEmpty) continue;
    final joined = lines.join(' ').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (joined.split(RegExp(r'\s+')).length > 2) {
      cleaned.add(joined);
    }
  }

  final out = StringBuffer();
  for (final block in cleaned) {
    if (out.isNotEmpty) {
      final ended = RegExp('[.!?]["\'”’)]?\$').hasMatch(out.toString());
      out.write(ended ? '\n\n' : ' ');
    }
    out.write(block);
  }
  return out.toString().trim();
}

/// On-device ML Kit OCR with top-to-bottom reading-order sorting and cleanup.
Future<OcrResult> recognizeOffline(String imagePath) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result =
        await recognizer.processImage(InputImage.fromFilePath(imagePath));
    final sortedBlocks = [...result.blocks]..sort((a, b) {
        final dy = a.boundingBox.top - b.boundingBox.top;
        if (dy.abs() > 28) return dy.compareTo(0);
        return a.boundingBox.left.compareTo(b.boundingBox.left);
      });
    final passage = cleanOfflineBlocks([
      for (final b in sortedBlocks)
        b.lines.map((l) => l.text).join('\n'),
    ]);
    return OcrResult(passage: passage, usedAi: false);
  } finally {
    await recognizer.close();
  }
}
