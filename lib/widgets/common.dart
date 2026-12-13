import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Shrinks gently while pressed for tactile kid-friendly feedback.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: widget.onTap != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: AnimatedScale(
            scale: _down ? 0.96 : 1,
            duration: const Duration(milliseconds: 90),
            child: widget.child,
          ),
        ),
      );
}

/// One-line rounded button that scales Burmese labels safely without wrapping.
class RbButton extends StatelessWidget {
  const RbButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
    this.foreground,
    this.height = 52,
    this.fontSize = 15,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Color? foreground;
  final double height;
  final double fontSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? context.rb.primary;
    return Semantics(
      label: semanticLabel,
      child: PressScale(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.45 : 1,
          child: Container(
            height: height,
            constraints: const BoxConstraints(minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: mm(
                  fontSize,
                  weight: FontWeight.w700,
                  color: foreground ?? Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WarmCard extends StatelessWidget {
  const WarmCard({
    super.key,
    required this.child,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Color? color;
  final Color? borderColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOut,
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? context.rb.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: borderColor ?? context.rb.border,
            width: 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F1F2937),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: child,
      );
}

Future<T?> showRbSheet<T>(BuildContext context, WidgetBuilder builder) {
  final c = context.rb;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}
