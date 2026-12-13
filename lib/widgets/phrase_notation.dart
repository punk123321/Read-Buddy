import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/text_parser.dart';
import '../data/models/models.dart';

/// Stress dots above words, `/` `//` pause pills, and `↗` `↘` intonation arrows.
class PhraseNotationWidget extends StatelessWidget {
  const PhraseNotationWidget({
    super.key,
    required this.phrase,
    required this.fontSize,
  });

  final Phrase phrase;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    final stressed = {
      for (final w in phrase.stressed) cleanWord(w).toLowerCase()
    };
    final full = phrase.pause == '//';

    Widget column(Widget child, {bool dot = false}) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dot ? c.primary : Colors.transparent,
              ),
            ),
            const SizedBox(height: 2),
            child,
          ],
        );

    Widget word(String w) {
      final strong = stressed.contains(cleanWord(w).toLowerCase());
      return column(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: strong ? c.stressPill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            w,
            style: en(
              fontSize,
              weight: strong ? FontWeight.w800 : FontWeight.w700,
              color: c.text,
              height: 1.5,
            ),
          ),
        ),
        dot: strong,
      );
    }

    return Semantics(
      label: phrase.text,
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 2,
        runSpacing: 8,
        children: [
          for (final w in phrase.text.split(RegExp(r'\s+'))) word(w),
          column(
            Container(
              margin: const EdgeInsets.only(left: 4, bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: full ? c.coralSoft : c.amberSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                phrase.pause,
                style: en(
                  18,
                  weight: FontWeight.w800,
                  color: full ? c.coral : c.amber,
                ),
              ),
            ),
          ),
          if (phrase.intonation != 'flat')
            column(
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  phrase.intonation == 'up' ? '↗' : '↘',
                  style: en(
                    fontSize,
                    weight: FontWeight.w800,
                    color: phrase.intonation == 'up' ? c.blue : c.green,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
