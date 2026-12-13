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

    Widget control(
      String label,
      String hint,
      VoidCallback onTap, {
      Color? color,
      Color? ink,
    }) =>
        SizedBox(
          width: 52,
          child: RbButton(
            label: label,
            semanticLabel: hint,
            height: 50,
            fontSize: 13,
            color: color ?? c.surfaceWarm,
            foreground: ink ?? c.text,
            onTap: onTap,
          ),
        );

    return WarmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '🗣️ ဝါကျတစ်ကြောင်းဖတ် → ကလေးလိုက်ဖတ်',
                  style: mm(13, weight: FontWeight.w700, color: c.muted),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: c.surfaceWarm,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${index + 1} / ${sentences.length}',
                  style: en(
                    12,
                    weight: FontWeight.w700,
                    color: c.muted,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const WaitSelector(),
          const SizedBox(height: 8),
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
          const SizedBox(height: 10),
          if (app.phase == Phase.done)
            Celebration(
              message: 'တော်လိုက်တာ! ဝါကျအားလုံး လိုက်ဖတ်ပြီးသွားပြီ!',
              onRestart: () => app.startRepeat(0),
            )
          else
            FocusStage(
              listenLabel: '🔊 နားထောင်ပါ...',
              turnLabel: '🗣️ ကလေး လိုက်ဖတ်ပါ!',
              child: Text(
                sentences[index].text,
                textAlign: TextAlign.center,
                style: en(
                  app.fontSize + 4,
                  weight: FontWeight.w800,
                  color: c.text,
                  height: 1.7,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              control(
                '⏮️',
                'ရှေ့ဝါကျ',
                () => app.startRepeat(index > 0 ? index - 1 : 0),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: RbButton(
                  label: busy ? '⏸️ ရပ်' : '▶️ စလိုက်ဖတ်မယ်',
                  height: 50,
                  fontSize: 14,
                  onTap: busy ? app.stopAll : () => app.startRepeat(index),
                ),
              ),
              const SizedBox(width: 6),
              control('🔁', 'ပြန်ဖတ်', () => app.startRepeat(index)),
              const SizedBox(width: 6),
              control(
                '➡️',
                'နောက်တစ်ကြောင်း',
                () => app.startRepeat(index + 1),
                color: c.green,
                ink: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final s in sentences)
            Padding(
              padding: EdgeInsets.only(
                bottom: s == sentences.last ? 0 : 8,
              ),
              child: PressScale(
                onTap: () {
                  HapticFeedback.lightImpact();
                  app.startRepeat(s.index);
                },
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: s.index == index ? c.primarySoft : c.surfaceWarm,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: s.index == index ? c.primary : c.border,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${s.index + 1}',
                        style: en(13, weight: FontWeight.w800, color: c.primary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.text,
                          style: en(
                            16,
                            weight: FontWeight.w600,
                            color: c.text,
                            height: 1.55,
                          ),
                        ),
                      ),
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
