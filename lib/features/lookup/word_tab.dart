import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/text_parser.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';
import 'word_lookup_sheet.dart';

class WordTab extends StatefulWidget {
  const WordTab({super.key});

  @override
  State<WordTab> createState() => _WordTabState();
}

class _WordTabState extends State<WordTab> {
  String? _selected;

  Future<void> _open(String id, String word, String sentence) async {
    HapticFeedback.lightImpact();
    final app = AppScope.of(context);
    setState(() => _selected = id);
    app.speakWord(word);
    await showWordLookup(context, word, sentence);
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;

    return WarmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '🔤 မသိတဲ့စကားလုံးကို နှိပ်ပြီး အသံထွက်နဲ့ မြန်မာအဓိပ္ပာယ် ကြည့်ပါ',
            style: mm(13, weight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 10),
          for (final p in app.passage.paragraphs)
            Padding(
              padding: EdgeInsets.only(
                bottom: p == app.passage.paragraphs.last ? 0 : 10,
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.surfaceWarm,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border, width: 1.5),
                ),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 6,
                  children: [
                    for (final s in p.sentences)
                      for (final (i, token) in s.text.split(' ').indexed)
                        _word('${s.index}:$i', token, s.text),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _word(String id, String token, String sentence) {
    final app = AppScope.of(context);
    final c = context.rb;
    final clean = cleanWord(token);
    final selected = _selected == id;
    return PressScale(
      key: ValueKey(id),
      onTap: clean.isEmpty ? null : () => _open(id, clean, sentence),
      child: Container(
        constraints: const BoxConstraints(minHeight: 42, minWidth: 32),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: selected ? c.purpleSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: CustomPaint(
            foregroundPainter:
                _Dotted(selected ? c.purple : c.muted.withAlpha(120)),
            child: Text(
              token,
              style: en(
                app.fontSize,
                weight: FontWeight.w600,
                color: selected ? c.purple : c.text,
                height: 1.55,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dotted extends CustomPainter {
  _Dotted(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 1.0; x < size.width; x += 5) {
      canvas.drawCircle(Offset(x, size.height - 1), 1, paint);
    }
  }

  @override
  bool shouldRepaint(_Dotted old) => old.color != color;
}
