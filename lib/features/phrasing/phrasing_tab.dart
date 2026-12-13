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
    final manualNext =
        app.phase == Phase.childTurn && app.waitMode == WaitMode.manual;
    final size = app.fontSize + 4;
    final tip = step.isBuildUp
        ? 'ဝါကျတစ်ကြောင်းလုံးကို ချောချောမွေ့မွေ့ ပေါင်းဖတ်ကြည့်ပါ'
        : step.phrase.tipMm.isNotEmpty
            ? step.phrase.tipMm
            : 'အစက် (●) ပါတဲ့စကားလုံးကို အသံဖိဖတ်ပါ';

    Widget control(
      String label,
      String hint,
      VoidCallback onTap, {
      Color? color,
      Color? ink,
      double width = 46,
    }) =>
        SizedBox(
          width: width,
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

    final sentences = app.passage.sentences;

    return WarmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title + AI Badge + Counter (matches Web tabPhrase header)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Text(
                '✂️ စကားစုတစ်ခုချင်း အဖြတ်အတောက်ကျင့်',
                style: mm(13, weight: FontWeight.w700, color: c.muted),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: app.phrasingLoading
                          ? c.blueSoft
                          : app.phrasingFromAi
                              ? c.greenSoft
                              : c.surfaceWarm,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      app.phrasingLoading
                          ? '⏳ AI ခွဲနေ...'
                          : app.phrasingFromAi
                              ? '✨ AI စကားစု'
                              : '📱 Offline ခွဲ',
                      style: mm(
                        11,
                        weight: FontWeight.w700,
                        color: app.phrasingLoading
                            ? c.blue
                            : app.phrasingFromAi
                                ? c.green
                                : c.muted,
                        height: 1.4,
                      ),
                    ),
                  ),
                  if (app.aiOnline &&
                      !app.phrasingFromAi &&
                      !app.phrasingLoading) ...[
                    const SizedBox(width: 6),
                    PressScale(
                      onTap: () {
                        app.stopAll();
                        app.ensurePhrasing(force: true);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: c.primary),
                        ),
                        child: Text(
                          '✨ AI ခွဲ',
                          style: mm(
                            11,
                            weight: FontWeight.w700,
                            color: c.primary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceWarm,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${index + 1} / ${app.steps.length}',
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
            ],
          ),
          const SizedBox(height: 10),

          const WaitSelector(),
          const SizedBox(height: 10),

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
                    Text(
                      sentences[step.sentence].text,
                      textAlign: TextAlign.center,
                      style: en(
                        size,
                        weight: FontWeight.w800,
                        color: c.text,
                        height: 1.7,
                      ),
                    )
                  else
                    PhraseNotationWidget(phrase: step.phrase, fontSize: size),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '💡 $tip',
                      textAlign: TextAlign.center,
                      style: mm(13, color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),

          // Controls row
          Row(
            children: [
              control(
                '⏮️',
                'ရှေ့အဆင့်',
                () => app.startCoach(index > 0 ? index - 1 : 0),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: RbButton(
                  label: busy ? '⏸️ ရပ်' : '▶️ စကျင့်မယ်',
                  height: 50,
                  fontSize: 14,
                  onTap: busy ? app.stopAll : () => app.startCoach(index),
                ),
              ),
              const SizedBox(width: 6),
              control('🔁', 'ပြန်ဖတ်', () => app.startCoach(index)),
              const SizedBox(width: 6),
              control(
                '🐢 0.72x',
                'ဖြည်းဖြည်း 0.72x',
                () => app.startCoach(index, rate: 0.72),
                width: 60,
              ),
              const SizedBox(width: 6),
              control(
                manualNext ? '➡️' : '⏭️',
                'နောက်အဆင့်',
                () => app.startCoach(index + 1),
                color: c.green,
                ink: Colors.white,
                width: manualNext ? 52 : 46,
              ),
            ],
          ),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: app.buildUp,
            onChanged: app.setBuildUp,
            title: Text(
              '🔗 ဝါကျပေါင်းဖတ်ကျင့်မည် (Build-Up)',
              style: mm(13, weight: FontWeight.w700, color: c.purple),
            ),
          ),

          Text(
            '👇 ကြိုက်တဲ့စကားစုကို နှိပ်ပြီး ချက်ချင်းကျင့်နိုင်ပါတယ်',
            style: mm(12, weight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < app.steps.length; i++)
                _StepChip(index: i, current: i == index),
            ],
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
    final label = step.isBuildUp
        ? '🔗 ဝါကျပေါင်း'
        : '${step.phrase.text} ${step.phrase.pause}';
    final check = app.donePhrases.contains(index);

    return PressScale(
      onTap: () {
        HapticFeedback.lightImpact();
        app.startCoach(index);
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 42, minWidth: 42),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: current ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: current ? c.primary : c.border,
            width: 1.5,
          ),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: label),
              if (check) TextSpan(text: '  ✓', style: TextStyle(color: c.green)),
            ],
          ),
          style: en(
            15,
            color: step.isBuildUp
                ? c.purple
                : current
                    ? c.primary
                    : c.text,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}
