import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';

const _digits = '၀၁၂၃၄၅၆၇၈၉';

String mmNumber(int n) =>
    '$n'.split('').map((d) => _digits[int.parse(d)]).join();

class ReadTab extends StatefulWidget {
  const ReadTab({super.key, this.scrollController});
  final ScrollController? scrollController;

  @override
  State<ReadTab> createState() => _ReadTabState();
}

class _ReadTabState extends State<ReadTab> {
  final Map<int, GlobalKey> _keys = {};
  final Map<int, TapGestureRecognizer> _taps = {};
  int? _shown;

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _tap(int sentence) => _taps.putIfAbsent(
        sentence,
        () => TapGestureRecognizer()
          ..onTap = () {
            HapticFeedback.lightImpact();
            AppScope.of(context).playSentence(sentence);
          },
      );

  void _follow(AppController app) {
    final active = app.activeSentence;
    if (active == _shown) return;
    _shown = active;
    if (active == null) return;
    final scroll = widget.scrollController;
    if (scroll == null) return;
    final paragraph =
        app.passage.paragraphs[app.passage.sentences[active].paragraph];
    var start = 0;
    for (final s in paragraph.sentences) {
      if (s.index == active) break;
      start += s.text.length + 1;
    }
    final end = start + app.passage.sentences[active].text.length;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final object =
          _keys[paragraph.index]?.currentContext?.findRenderObject();
      if (!mounted || !scroll.hasClients || object is! RenderParagraph) return;
      final boxes = object.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      if (boxes.isEmpty) return;
      final rect = boxes
          .map((b) => b.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      final target = RenderAbstractViewport.of(object)
          .getOffsetToReveal(object, 0.45, rect: rect)
          .offset;
      scroll.animateTo(
        target.clamp(0.0, scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final style = en(app.fontSize, weight: FontWeight.w600, color: c.text);
    _follow(app);

    return WarmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '💬 ဝါကျတစ်ကြောင်းချင်း နှိပ်ပြီး ပြန်နားထောင်နိုင်ပါတယ်',
            style: mm(13, weight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 10),
          for (final p in app.passage.paragraphs)
            Padding(
              padding: EdgeInsets.only(
                bottom: p == app.passage.paragraphs.last ? 0 : 10,
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: app.activeParagraph == p.index
                      ? c.primarySoft.withAlpha(110)
                      : c.surfaceWarm,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        app.activeParagraph == p.index ? c.primary : c.border,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'အပိုဒ် (${mmNumber(p.index + 1)})',
                          style: mm(
                            12,
                            weight: FontWeight.w700,
                            color: c.muted,
                          ),
                        ),
                        const Spacer(),
                        PressScale(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            app.playParagraph(p.index);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: c.primary.withAlpha(120),
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              '🔊 ဒီအပိုဒ်ဖတ်',
                              style: mm(
                                12,
                                weight: FontWeight.w700,
                                color: c.primary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    RichText(
                      key: _keys.putIfAbsent(p.index, GlobalKey.new),
                      textScaler: MediaQuery.textScalerOf(context),
                      text: TextSpan(
                        style: style,
                        children: [
                          for (final s in p.sentences) ...[
                            TextSpan(
                              text: s.text,
                              recognizer: _tap(s.index),
                              style: app.activeSentence == s.index
                                  ? TextStyle(backgroundColor: c.highlight)
                                  : null,
                            ),
                            if (s != p.sentences.last)
                              const TextSpan(text: ' '),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
