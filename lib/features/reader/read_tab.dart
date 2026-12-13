import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';

const _digits = '၀၁၂၃၄၅၆၇၈၉';

String mmNumber(int n) => '$n'.split('').map((d) => _digits[int.parse(d)]).join();

class ReadTab extends StatefulWidget {
  const ReadTab({super.key});

  @override
  State<ReadTab> createState() => _ReadTabState();
}

class _ReadTabState extends State<ReadTab> {
  final Map<int, GlobalKey> _keys = {};
  int? _shown;

  void _follow(int? active) {
    if (active == _shown) return;
    _shown = active;
    if (active == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[active]?.currentContext;
      if (!mounted || target == null || !target.mounted) return;
      Scrollable.ensureVisible(target,
          alignment: 0.4,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    _follow(app.activeSentence);

    Widget sentence(Sentence s) {
      final active = app.activeSentence == s.index;
      return Semantics(
        key: _keys.putIfAbsent(s.index, GlobalKey.new),
        child: PressScale(
          onTap: () {
            HapticFeedback.lightImpact();
            app.playSentence(s.index);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: active ? c.highlight : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(s.text,
                style:
                    en(app.fontSize, weight: FontWeight.w600, color: c.text)),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          Text('💬 ဝါကျကို နှိပ်ပြီး နားထောင်ပါ',
              textAlign: TextAlign.center, style: mm(13, color: c.muted)),
          const SizedBox(height: 8),
          for (final p in app.passage.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: WarmCard(
                color:
                    app.activeParagraph == p.index ? c.surfaceWarm : c.surface,
                borderColor:
                    app.activeParagraph == p.index ? c.primary : c.border,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text('အပိုဒ် ${mmNumber(p.index + 1)}',
                            style: mm(13,
                                weight: FontWeight.w700, color: c.muted)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                              width: 160,
                              child: RbButton(
                                label: '🔊 ဒီအပိုဒ်ဖတ်',
                                height: 48,
                                fontSize: 13,
                                color: c.primarySoft,
                                foreground: c.primary,
                                onTap: () => app.playParagraph(p.index),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    for (final s in p.sentences) sentence(s),
                  ],
                ),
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
