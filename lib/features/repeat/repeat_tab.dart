import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/focus_stage.dart';

class RepeatTab extends StatelessWidget {
  const RepeatTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final sentences = app.passage.sentences;
    final index = app.repeatIndex.clamp(0, sentences.length - 1);
    final busy = app.phase == Phase.listening || app.autoAdvancing;

    Widget control(String label, String hint, VoidCallback onTap,
            {Color? color, Color? ink}) =>
        SizedBox(
          width: 56,
          child: RbButton(
            label: label,
            semanticLabel: hint,
            height: 56,
            color: color ?? c.surfaceWarm,
            foreground: ink ?? c.text,
            onTap: onTap,
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WaitSelector(),
          const SizedBox(height: 12),
          Text('ဝါကျ ${index + 1} / ${sentences.length}',
              textAlign: TextAlign.center, style: mm(13, color: c.muted)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: app.phase == Phase.done
                  ? 1
                  : (index + 1) / sentences.length,
              minHeight: 6,
              color: c.green,
              backgroundColor: c.border,
            ),
          ),
          const SizedBox(height: 12),
          if (app.phase == Phase.done)
            Celebration(
              message: 'တော်လိုက်တာ! ဝါကျအားလုံး လိုက်ဖတ်ပြီးသွားပြီ!',
              onRestart: () => app.startRepeat(0),
            )
          else
            FocusStage(
              listenLabel: '🔊 နားထောင်ပါ...',
              turnLabel: '🗣️ ကလေး လိုက်ဖတ်ပါ!',
              child: Text(sentences[index].text,
                  textAlign: TextAlign.center,
                  style: en(app.fontSize + 4,
                      weight: FontWeight.w800, color: c.text, height: 1.7)),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              control('⏮️', 'ရှေ့ဝါကျ',
                  () => app.startRepeat(index > 0 ? index - 1 : 0)),
              const SizedBox(width: 8),
              Expanded(
                child: RbButton(
                  label: busy ? '⏸️ ရပ်' : '▶️ လိုက်ဖတ်',
                  height: 56,
                  onTap: busy ? app.stopAll : () => app.startRepeat(index),
                ),
              ),
              const SizedBox(width: 8),
              control('🔁', 'ပြန်ဖတ်', () => app.startRepeat(index)),
              const SizedBox(width: 8),
              control('⏭️', 'နောက်တစ်ကြောင်း', () => app.startRepeat(index + 1),
                  color: c.green, ink: Colors.white),
            ],
          ),
          const SizedBox(height: 16),
          for (final s in sentences)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PressScale(
                onTap: () {
                  HapticFeedback.lightImpact();
                  app.startRepeat(s.index);
                },
                child: WarmCard(
                  padding: const EdgeInsets.all(12),
                  color: s.index == index ? c.primarySoft : c.surface,
                  borderColor: s.index == index ? c.primary : c.border,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('#${s.index + 1}',
                          style: en(14,
                              weight: FontWeight.w800, color: c.primary)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(s.text,
                              style: en(16,
                                  weight: FontWeight.w600,
                                  color: c.text,
                                  height: 1.6))),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
