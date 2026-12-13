import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';

class ReadTab extends StatefulWidget {
  const ReadTab({super.key});

  @override
  State<ReadTab> createState() => _ReadTabState();
}

/// The whole story as one page of flowing text.
class _ReadTabState extends State<ReadTab> {
  final _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  final Map<int, TapGestureRecognizer> _taps = {};
  int? _shown;

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  TapGestureRecognizer _tap(int sentence) => _taps.putIfAbsent(
      sentence,
      () => TapGestureRecognizer()
        ..onTap = () {
          HapticFeedback.lightImpact();
          AppScope.of(context).playSentence(sentence);
        });

  /// Scrolls the spoken sentence towards the middle of the screen.
  void _follow(AppController app) {
    final active = app.activeSentence;
    if (active == _shown) return;
    _shown = active;
    if (active == null) return;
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
      if (!mounted || !_scroll.hasClients || object is! RenderParagraph) return;
      final boxes = object.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: end));
      if (boxes.isEmpty) return;
      final rect = boxes
          .map((b) => b.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      final target = RenderAbstractViewport.of(object)
          .getOffsetToReveal(object, 0.4, rect: rect)
          .offset;
      _scroll.animateTo(
          target.clamp(0.0, _scroll.position.maxScrollExtent),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final style = en(app.fontSize, weight: FontWeight.w600, color: c.text);
    _follow(app);

    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          Text('💬 ဝါကျကို နှိပ်ပါ • ဖိထားရင် အပိုဒ်လိုက်ဖတ်',
              textAlign: TextAlign.center, style: mm(13, color: c.muted)),
          const SizedBox(height: 8),
          WarmCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in app.passage.paragraphs)
                  Padding(
                    padding: EdgeInsets.only(
                        bottom: p == app.passage.paragraphs.last ? 0 : 16),
                    child: GestureDetector(
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        app.playParagraph(p.index);
                      },
                      child: RichText(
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
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Play / pause / stop dock for the whole story.
class PlayerDock extends StatelessWidget {
  const PlayerDock({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final status = app.audioStatus;
    final active = app.playing != PlayKind.none;

    final String label;
    VoidCallback? action;
    if (status == AudioStatus.preparing) {
      label = '⏳ အသံပြင်နေပါတယ်...';
    } else if (status == AudioStatus.needed) {
      label = '🎙️ အသံအရင်ပြင်မည်';
      action = () => app.prepareAudio();
    } else if (active && !app.paused) {
      label = '⏸️ ခဏရပ်';
      action = app.togglePause;
    } else if (active) {
      label = '▶️ ဆက်ဖတ်';
      action = app.togglePause;
    } else {
      label = '▶️ တစ်ပုဒ်လုံးဖတ်';
      action = () => app.playAll();
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<double>(
            valueListenable: app.progress,
            builder: (_, v, __) => ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  color: c.primary,
                  backgroundColor: c.border),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                  child: RbButton(label: label, height: 56, onTap: action)),
              const SizedBox(width: 10),
              SizedBox(
                width: 56,
                child: RbButton(
                  label: '⏹️',
                  semanticLabel: 'ရပ်ရန်',
                  height: 56,
                  color: c.coralSoft,
                  foreground: c.coral,
                  onTap: app.stopAll,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
