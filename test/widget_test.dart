import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readbuddy/core/constants/prompts.dart';
import 'package:readbuddy/core/theme/app_theme.dart';
import 'package:readbuddy/core/utils/glossary.dart';
import 'package:readbuddy/core/utils/text_parser.dart';
import 'package:readbuddy/data/models/models.dart';
import 'package:readbuddy/widgets/phrase_notation.dart';

void main() {
  test('splits paragraphs and sentences', () {
    final p = parsePassage(
      'Mr. Ko waved. "I can fly!" Maya said.\n\nWhy? Because.',
    );
    expect(p.paragraphs, hasLength(2));
    expect(p.sentences.first.text, 'Mr. Ko waved.');
    expect(p.sentences.length, 5);
  });

  test('offline phrasing keeps the exact wording', () {
    const s = 'She loved counting the bright stars as they began to twinkle.';
    final phrases = heuristicPhrases(s);
    expect(phrases.map((p) => p.text).join(' '), s);
    expect(phrases.last.pause, '//');
  });

  test('normalizes legacy 3.8 model ids to valid Gemini 2.5 models', () {
    expect(Models.normalizeText('gemini-3.8-flash'), 'gemini-2.5-flash');
    expect(
      Models.normalizeTts('gemini-3.8-flash-tts'),
      'gemini-2.5-flash-preview-tts',
    );
    expect(Models.normalizeText('gemini-2.5-flash'), 'gemini-2.5-flash');
  });

  test('word list finds inflected forms', () {
    final glossary = Glossary.parse(
      File('assets/data/glossary.txt').readAsStringSync(),
    );
    for (final word in ['sat', 'stars', 'Counting', 'looked', 'tiny']) {
      expect(glossary.lookup(word), isNotNull, reason: word);
    }
    expect(glossary.lookup('zzyzx'), isNull);
  });

  testWidgets('phrase notation fits a 360dp phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(false),
        home: const Scaffold(
          body: PhraseNotationWidget(
            phrase: Phrase(
              text: 'Maya sat by her extraordinarily wonderful window',
              stressed: ['Maya', 'window'],
              intonation: 'up',
            ),
            fontSize: 34,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
