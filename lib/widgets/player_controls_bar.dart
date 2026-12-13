import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/prompts.dart';
import '../core/theme/app_theme.dart';
import '../state/app_controller.dart';
import '../features/settings/settings_sheet.dart';
import 'common.dart';

/// Web-style all-in-one Voice, Speed, Font Size, and Master Playback card.
/// Every control is visible and 1-tap accessible directly on the page.
class VoiceSpeedControlCard extends StatelessWidget {
  const VoiceSpeedControlCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final status = app.audioStatus;
    final active = app.playing != PlayKind.none;

    final String playLabel;
    VoidCallback? playAction;
    if (status == AudioStatus.preparing) {
      playLabel = '⏳ အသံပြင်နေ...';
    } else if (active && !app.paused) {
      playLabel = '⏸️ ခဏရပ်';
      playAction = app.togglePause;
    } else if (active) {
      playLabel = '▶️ ဆက်ဖတ်';
      playAction = app.togglePause;
    } else {
      playLabel = '▶️ တစ်ပုဒ်လုံးဖတ်';
      playAction = () => app.playAll();
    }

    final preloadLabel = switch (status) {
      AudioStatus.ready => '✅ အသံရပြီ',
      AudioStatus.preparing => '⏳ ယူနေ...',
      AudioStatus.device => '📱 ဖုန်းအသံ',
      AudioStatus.needed => '🎙️ အသံအရင်ယူ',
    };

    return WarmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Active Voice Engine Indicator (so user immediately knows if Web Gemini voice is active)
          PressScale(
            onTap: app.aiOnline ? null : () => showSettingsSheet(context),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: app.aiOnline ? c.greenSoft : c.amberSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (app.aiOnline ? c.green : c.amber).withAlpha(110),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      app.aiOnline
                          ? '✨ Gemini AI အသံ ဖွင့်ထားပါတယ် (Web အသံအတိုင်း)'
                          : '📱 Offline အသံသုံးနေသည် • Web အသံအတိုင်းလိုချင်ရင် ⚙️ API Key ထည့်ပါ',
                      style: mm(
                        11,
                        weight: FontWeight.w700,
                        color: app.aiOnline ? c.green : c.amber,
                        height: 1.4,
                      ),
                    ),
                  ),
                  if (!app.aiOnline)
                    Icon(Icons.chevron_right_rounded, size: 18, color: c.amber),
                ],
              ),
            ),
          ),

          // 4-Column Voice Grid (matches Web .voice-grid)
          Row(
            children: [
              for (var i = 0; i < voicePresets.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _VoiceTile(
                    preset: voicePresets[i],
                    selected: voicePresets[i].id == app.voiceId,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      app.setVoice(voicePresets[i].id);
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          // Speed Preset Pills + Live Badge (matches Web .speed-row)
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (icon, value) in const [
                        ('🐢', 0.75),
                        ('🐰', 1.0),
                        ('🦊', 1.25),
                        ('🚀', 1.5),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _SpeedPill(
                            label: '$icon ${_speedLabel(value)}',
                            selected: (app.speed - value).abs() < 0.01,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              app.setSpeed(value);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.blueSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${app.speed.toStringAsFixed(2)}x',
                  style: en(
                    13,
                    weight: FontWeight.w800,
                    color: c.blue,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Speed Slider + A- / A+ Buttons (matches Web .slider-wrap)
          Row(
            children: [
              Text('0.6x', style: en(11, color: c.muted, height: 1.2)),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 8),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 16),
                  ),
                  child: Slider(
                    value: app.speed,
                    min: 0.6,
                    max: 1.8,
                    divisions: 24,
                    activeColor: c.primary,
                    inactiveColor: c.border,
                    onChanged: app.setSpeed,
                  ),
                ),
              ),
              Text('1.8x', style: en(11, color: c.muted, height: 1.2)),
              const SizedBox(width: 6),
              _MiniIconBtn(
                label: 'A−',
                hint: 'စာလုံးသေးရန်',
                onTap: () => app.setFontSize(app.fontSize - 2),
              ),
              const SizedBox(width: 4),
              _MiniIconBtn(
                label: 'A+',
                hint: 'စာလုံးကြီးရန်',
                onTap: () => app.setFontSize(app.fontSize + 2),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Master Playback Row (matches Web .controls-row)
          Row(
            children: [
              SizedBox(
                width: 112,
                child: RbButton(
                  label: preloadLabel,
                  height: 48,
                  fontSize: 12,
                  color: status == AudioStatus.ready ? c.greenSoft : c.blue,
                  foreground:
                      status == AudioStatus.ready ? c.green : Colors.white,
                  onTap: status == AudioStatus.needed
                      ? () => app.prepareAudio()
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RbButton(
                  label: playLabel,
                  height: 48,
                  fontSize: 14,
                  onTap: playAction,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 48,
                child: RbButton(
                  label: '⏹️',
                  semanticLabel: 'ရပ်ရန်',
                  height: 48,
                  color: c.coralSoft,
                  foreground: c.coral,
                  onTap: app.stopAll,
                ),
              ),
            ],
          ),

          // Subtle Progress Bar when playing full story/paragraph
          if (active) ...[
            const SizedBox(height: 8),
            ValueListenableBuilder<double>(
              valueListenable: app.progress,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  color: c.primary,
                  backgroundColor: c.border,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _speedLabel(double v) =>
    '${v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '')}x';

class _VoiceTile extends StatelessWidget {
  const _VoiceTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });
  final VoicePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? c.primary : c.border,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(preset.emoji, style: const TextStyle(fontSize: 18)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                preset.labelMm,
                maxLines: 1,
                style: mm(
                  11,
                  weight: FontWeight.w700,
                  color: selected ? c.primary : c.text,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeedPill extends StatelessWidget {
  const _SpeedPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? c.blue : c.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? c.blue : c.border,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: en(
            12,
            weight: FontWeight.w700,
            color: selected ? Colors.white : c.text,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({
    required this.label,
    required this.hint,
    required this.onTap,
  });
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return Semantics(
      label: hint,
      child: PressScale(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 36,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.border, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: en(12, weight: FontWeight.w800, color: c.text, height: 1.2),
          ),
        ),
      ),
    );
  }
}
