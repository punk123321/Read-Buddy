import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/focus_stage.dart';
import '../../widgets/phrase_notation.dart';

class PhrasingTab extends StatelessWidget {
  const PhrasingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    if (app.steps.isEmpty) return const SizedBox.shrink();
    final index = app.coachIndex.clamp(0, app.steps.length - 1);
    final step = app.steps[index];
    final busy = app.phase == Phase.listening || app.autoAdvancing;
    final size = app.fontSize + 4;
    final tip = step.isBuildUp
        ? 'ဝါကျတစ်ကြောင်းလုံးကို ချောချောမွေ့မွေ့ ပေါင်းဖတ်ကြည့်ပါ'
        : step.phrase.tipMm.isNotEmpty
            ? step.phrase.tipMm
            : 'အစက် (●) ပါတဲ့စကားလုံးကို အသံဖိဖတ်ပါ';

    Widget control(String label, String hint, VoidCallback onTap,
            {Color? color, Color? ink}) =>
        SizedBox(
          width: hint.contains('0.72') ? 62 : 48,
          child: RbButton(
            label: label,
            semanticLabel: hint,
            height: 56,
            color: color ?? c.surfaceWarm,
            foreground: ink ?? c.text,
            onTap: onTap,
          ),
        );

    final sentences = app.passage.sentences;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WaitSelector(),
          const SizedBox(height: 12),
          Text('အဆင့် ${index + 1} / ${app.steps.length}',
              textAlign: TextAlign.center, style: mm(13, color: c.muted)),
          Text(
              app.phrasingLoading
                  ? '⏳ AI က စကားစု ခွဲနေပါတယ်...'
                  : app.phrasingFromAi
                      ? '✨ AI ခွဲထားသော စကားစု'
                      : '📱 ဖုန်းထဲမှာ ခွဲထားသော စကားစု',
              textAlign: TextAlign.center,
              style: mm(12, color: c.muted)),
          const SizedBox(height: 6),
          if (app.phase == Phase.done)
            Celebration(
              message: 'တော်လိုက်တာ! စကားစုအားလုံး ကျင့်ပြီးသွားပြီ!',
              onRestart: () {
                app.donePhrases.clear();
                app.startCoach(0);
              },
            )
          else
            FocusStage(
              buildUp: step.isBuildUp,
              listenLabel: step.isBuildUp
                  ? '🔗 ဝါကျပေါင်း နားထောင်ပါ'
                  : '🔊 စကားစု နားထောင်ပါ',
              turnLabel: step.isBuildUp
                  ? '🗣️ ဝါကျလုံး ပေါင်းဖတ်ပါ!'
                  : '🗣️ ကလေး စကားစုလိုက်ဖတ်ပါ!',
              child: Column(
                children: [
                  if (step.isBuildUp)
                    Text(sentences[step.sentence].text,
                        textAlign: TextAlign.center,
                        style: en(size,
                            weight: FontWeight.w800,
                            color: c.text,
                            height: 1.7))
                  else
                    PhraseNotationWidget(phrase: step.phrase, fontSize: size),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(14)),
                    child: Text('💡 $tip',
                        textAlign: TextAlign.center,
                        style: mm(14, color: c.muted)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              control('⏮️', 'ရှေ့အဆင့်',
                  () => app.startCoach(index > 0 ? index - 1 : 0)),
              const SizedBox(width: 6),
              Expanded(
                child: RbButton(
                  label: busy ? '⏸️ ရပ်' : '▶️ စကျင့်',
                  height: 56,
                  onTap: busy ? app.stopAll : () => app.startCoach(index),
                ),
              ),
              const SizedBox(width: 6),
              control('🔁', 'ပြန်ဖတ်', () => app.startCoach(index)),
              const SizedBox(width: 6),
              control('🐢 0.72x', 'ဖြည်းဖြည်း 0.72x',
                  () => app.startCoach(index, rate: 0.72)),
              const SizedBox(width: 6),
              control('⏭️', 'နောက်အဆင့်', () => app.startCoach(index + 1),
                  color: c.green, ink: Colors.white),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: app.buildUp,
            onChanged: app.setBuildUp,
            title: Text('🔗 ဝါကျပေါင်းဖတ် (Build-Up)',
                style: mm(14, weight: FontWeight.w700, color: c.purple)),
          ),
          for (final s in sentences)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: WarmCard(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < app.steps.length; i++)
                      if (app.steps[i].sentence == s.index)
                        _StepChip(index: i, current: i == index),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({required this.index, required this.current});
  final int index;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final step = app.steps[index];
    final label = step.isBuildUp ? '🔗 ဝါကျပေါင်း' : step.phrase.text;
    final check = app.donePhrases.contains(index);

    return PressScale(
      onTap: () {
        HapticFeedback.lightImpact();
        app.startCoach(index);
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: current ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: current ? c.primary : c.border, width: 1.5),
        ),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: label),
            if (check)
              TextSpan(text: '  ✓', style: TextStyle(color: c.green)),
          ]),
          style: en(16,
              color: step.isBuildUp ? c.purple : c.text, height: 1.6),
        ),
      ),
    );
  }
}
