import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/prompts.dart';
import '../core/theme/app_theme.dart';
import '../state/app_controller.dart';
import 'common.dart';

/// Voice, speed, readiness and text size in one scrolling strip.
class QuickStrip extends StatelessWidget {
  const QuickStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;

    Widget chip(String label, VoidCallback? onTap,
            {Color? fill, Color? ink, String? hint}) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            label: hint,
            child: PressScale(
              onTap: onTap,
              child: Container(
                height: 48,
                constraints: const BoxConstraints(minWidth: 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: fill ?? c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border, width: 1.5),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(label,
                      style: mm(13,
                          weight: FontWeight.w700, color: ink ?? c.text)),
                ),
              ),
            ),
          ),
        );

    final (statusLabel, statusFill, statusInk) = switch (app.audioStatus) {
      AudioStatus.ready => ('● အဆင်သင့်', c.greenSoft, c.green),
      AudioStatus.preparing => ('⏳ ပြင်နေသည်', c.blueSoft, c.blue),
      AudioStatus.needed => ('🎙️ အသံပြင်ရန်', c.surface, c.muted),
      AudioStatus.device => ('📱 ဖုန်းစနစ်အသံ', c.amberSoft, c.amber),
    };

    return SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
        children: [
          chip('${app.voice.emoji} ${app.voice.labelMm} ▾',
              () => _voiceSheet(context)),
          chip('⚡ ${_speedLabel(app.speed)} ▾', () => _speedSheet(context)),
          chip(
            statusLabel,
            app.audioStatus == AudioStatus.needed
                ? () => app.prepareAudio()
                : null,
            fill: statusFill,
            ink: statusInk,
          ),
          chip('A−', () => app.setFontSize(app.fontSize - 2),
              hint: 'စာလုံးသေးရန်'),
          chip('A+', () => app.setFontSize(app.fontSize + 2),
              hint: 'စာလုံးကြီးရန်'),
        ],
      ),
    );
  }
}

String _speedLabel(double v) =>
    '${v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '')}x';

void _voiceSheet(BuildContext context) {
  final app = AppScope.of(context);
  showRbSheet<void>(context, (ctx) {
    final c = ctx.rb;
    Widget tile(VoicePreset v) => Expanded(
          child: PressScale(
            onTap: () {
              HapticFeedback.selectionClick();
              app.setVoice(v.id);
              Navigator.pop(ctx);
            },
            child: Container(
              margin: const EdgeInsets.all(5),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              decoration: BoxDecoration(
                color: v.id == app.voiceId ? c.primarySoft : c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: v.id == app.voiceId ? c.primary : c.border,
                    width: 2),
              ),
              child: Column(
                children: [
                  Text(v.emoji, style: const TextStyle(fontSize: 36)),
                  Text(v.labelMm,
                      textAlign: TextAlign.center,
                      style: mm(14, weight: FontWeight.w700, color: c.text)),
                  Text(v.labelEn, style: en(12, color: c.muted)),
                ],
              ),
            ),
          ),
        );
    return Column(
      children: [
        Text('အသံရွေးပါ',
            style: mm(18, weight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 8),
        Row(children: [tile(voicePresets[0]), tile(voicePresets[1])]),
        Row(children: [tile(voicePresets[2]), tile(voicePresets[3])]),
      ],
    );
  });
}

void _speedSheet(BuildContext context) {
  final app = AppScope.of(context);
  showRbSheet<void>(context, (ctx) {
    final c = ctx.rb;
    return ListenableBuilder(
      listenable: app,
      builder: (_, __) => Column(
        children: [
          Text('အမြန်နှုန်း  ${app.speed.toStringAsFixed(2)}x',
              style: mm(18, weight: FontWeight.w700, color: c.text)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final (icon, value) in const [
                ('🐢', 0.75),
                ('🐰', 1.0),
                ('🦊', 1.25),
                ('🚀', 1.5),
              ])
                SizedBox(
                  width: 112,
                  child: RbButton(
                    label: '$icon ${_speedLabel(value)}',
                    color: app.speed == value ? c.blue : c.surfaceWarm,
                    foreground: app.speed == value ? Colors.white : c.text,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      app.setSpeed(value);
                    },
                  ),
                ),
            ],
          ),
          Slider(
            value: app.speed,
            min: 0.6,
            max: 1.8,
            divisions: 24,
            label: '${app.speed.toStringAsFixed(2)}x',
            onChanged: app.setSpeed,
          ),
        ],
      ),
    );
  });
}
