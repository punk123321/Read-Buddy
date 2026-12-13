import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../state/app_controller.dart';
import 'common.dart';

/// Shared hero card for Phrasing Coach and Sentence Repeat-After-Me.
class FocusStage extends StatelessWidget {
  const FocusStage({
    super.key,
    required this.child,
    required this.listenLabel,
    required this.turnLabel,
    this.buildUp = false,
  });

  final Widget child;
  final String listenLabel;
  final String turnLabel;
  final bool buildUp;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    final (accent, soft, label) = switch (app.phase) {
      Phase.childTurn => (c.green, c.greenSoft, turnLabel),
      Phase.done => (c.primary, c.primarySoft, '🌟 ပြီးပါပြီ'),
      Phase.listening when buildUp => (c.purple, c.purpleSoft, listenLabel),
      Phase.listening => (c.blue, c.blueSoft, listenLabel),
      Phase.idle when buildUp => (c.purple, c.purpleSoft, '🔗 ဝါကျပေါင်းဖတ်'),
      Phase.idle => (c.blue, c.blueSoft, '👇 စရန် နှိပ်ပါ'),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOut,
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent, width: 2.5),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: mm(14, weight: FontWeight.w700, color: Colors.white),
            ),
          ),
          const SizedBox(height: 14),
          child,
          const SizedBox(height: 14),
          SizedBox(
            height: 52,
            child: Center(
              child: switch (app.phase) {
                Phase.listening => _Waveform(color: accent),
                Phase.childTurn => _PulsingMic(color: accent),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
          const SizedBox(height: 10),
          if (app.phase == Phase.childTurn && app.turnWait != null)
            TweenAnimationBuilder<double>(
              key: ValueKey(app.turnId),
              tween: Tween(begin: 0, end: 1),
              duration: app.turnWait!,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 8,
                  color: accent,
                  backgroundColor: accent.withAlpha(40),
                ),
              ),
            )
          else if (app.phase == Phase.childTurn && app.turnWait == null)
            Text(
              'ဖတ်ပြီးရင် ➡️ ခလုတ်ကို နှိပ်ပါ',
              textAlign: TextAlign.center,
              style: mm(12, weight: FontWeight.w700, color: c.green),
            )
          else
            const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _Looping extends StatefulWidget {
  const _Looping({required this.builder, required this.period});
  final Widget Function(double t) builder;
  final Duration period;

  @override
  State<_Looping> createState() => _LoopingState();
}

class _LoopingState extends State<_Looping>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => widget.builder(_c.value),
      );
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => _Looping(
        period: const Duration(milliseconds: 900),
        builder: (t) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 7; i++)
              Container(
                width: 6,
                height: 10 + 24 * math.sin((t + i / 7) * math.pi).abs(),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      );
}

class _PulsingMic extends StatelessWidget {
  const _PulsingMic({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => _Looping(
        period: const Duration(milliseconds: 1100),
        builder: (t) {
          final pulse = math.sin(t * math.pi);
          return Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withAlpha(90),
                  spreadRadius: 2 + 8 * pulse,
                ),
              ],
            ),
            child: const Icon(Icons.mic_rounded, color: Colors.white),
          );
        },
      );
}

class WaitSelector extends StatelessWidget {
  const WaitSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final mode in WaitMode.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: RbButton(
                label: mode.label,
                height: 48,
                fontSize: 13,
                color: app.waitMode == mode ? c.primary : c.surface,
                foreground: app.waitMode == mode ? Colors.white : c.text,
                onTap: () => app.setWaitMode(mode),
              ),
            ),
        ],
      ),
    );
  }
}

class Celebration extends StatelessWidget {
  const Celebration({
    super.key,
    required this.message,
    required this.onRestart,
  });
  final String message;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    final colors = [c.primary, c.blue, c.green, c.purple];
    return WarmCard(
      color: c.primarySoft,
      borderColor: c.primary,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1800),
                builder: (_, t, __) =>
                    CustomPaint(painter: _Confetti(t, colors)),
              ),
            ),
          ),
          Column(
            children: [
              const Text('🌟', style: TextStyle(fontSize: 48)),
              Text(
                message,
                textAlign: TextAlign.center,
                style: mm(18, weight: FontWeight.w700, color: c.text),
              ),
              const SizedBox(height: 12),
              RbButton(label: '🔁 ပြန်ကျင့်မည်', onTap: onRestart),
            ],
          ),
        ],
      ),
    );
  }
}

class _Confetti extends CustomPainter {
  _Confetti(this.t, this.colors);
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final random = math.Random(7);
    for (var i = 0; i < 48; i++) {
      final x = random.nextDouble() * size.width;
      final y = (random.nextDouble() * 0.6 - 0.4 + t * 1.2) * size.height;
      final paint = Paint()
        ..color =
            colors[i % colors.length].withAlpha((255 * (1 - t)).round());
      canvas.drawCircle(Offset(x, y), 3 + random.nextDouble() * 3, paint);
    }
  }

  @override
  bool shouldRepaint(_Confetti old) => old.t != t;
}
