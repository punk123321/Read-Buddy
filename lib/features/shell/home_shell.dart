import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/player_controls_bar.dart';
import '../input/input_sheet.dart';
import '../lookup/word_tab.dart';
import '../phrasing/phrasing_tab.dart';
import '../reader/read_tab.dart';
import '../repeat/repeat_tab.dart';
import '../settings/settings_sheet.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  StreamSubscription<Notice>? _notices;
  AppController? _app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.of(context);
    _notices ??= _app!.notices.listen((n) {
      if (!mounted) return;
      final retry = n.retry;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(n.message),
          action: retry == null
              ? null
              : SnackBarAction(label: '🔄 ပြန်စမ်းမည်', onPressed: retry),
        ));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _app?.stopAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notices?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;

    Widget icon(String emoji) =>
        Text(emoji, style: const TextStyle(fontSize: 22));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        toolbarHeight: 64,
        title: PressScale(
          onTap: () => showInputSheet(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('📖 ReadBuddy',
                  style: en(18,
                      weight: FontWeight.w800, color: c.text, height: 1.3)),
              Text('${app.story.title} ▾',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: en(13, color: c.muted, height: 1.4)),
            ],
          ),
        ),
        actions: [
          RbButton(
            label: '📷 ထည့်',
            height: 48,
            fontSize: 13,
            onTap: () => showInputSheet(context),
          ),
          IconButton(
            tooltip: 'ဆက်တင်',
            onPressed: () => showSettingsSheet(context),
            icon: Icon(Icons.settings_rounded, color: c.muted),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QuickStrip(),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  KeyedSubtree(
                    key: ValueKey('${app.tab}-${app.story.id}'),
                    child: switch (app.tab) {
                      0 => const ReadTab(),
                      1 => const PhrasingTab(),
                      2 => const RepeatTab(),
                      _ => const WordTab(),
                    },
                  ),
                  if (app.busyMessage != null) _Loading(app.busyMessage!),
                  if (app.audioStatus == AudioStatus.preparing)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: _Loading('🎙️ ကလေးအသံ ပြင်ဆင်နေပါတယ်...',
                          compact: true),
                    ),
                ],
              ),
            ),
            if (app.tab == 0) const PlayerDock(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: app.tab,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          app.setTab(i);
        },
        destinations: [
          NavigationDestination(icon: icon('📖'), label: 'ဖတ်ပြ'),
          NavigationDestination(icon: icon('✂️'), label: 'စကားစု'),
          NavigationDestination(icon: icon('🗣️'), label: 'ဝါကျ'),
          NavigationDestination(icon: icon('🔤'), label: 'စကားလုံး'),
        ],
      ),
    );
  }
}

/// Warm card with a bouncing book.
class _Loading extends StatefulWidget {
  const _Loading(this.message, {this.compact = false});
  final String message;
  final bool compact;

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final book = AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
          offset: Offset(0, -8 * Curves.easeOut.transform(_c.value)),
          child: child),
      child: Text('📚', style: TextStyle(fontSize: widget.compact ? 28 : 52)),
    );
    final label = Text(widget.message,
        textAlign: TextAlign.center,
        style: mm(15, weight: FontWeight.w700, color: context.rb.text));
    return Center(
      heightFactor: widget.compact ? 1 : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: WarmCard(
          color: context.rb.surfaceWarm,
          child: widget.compact
              ? Row(children: [
                  book,
                  const SizedBox(width: 12),
                  Expanded(child: label),
                ])
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [book, const SizedBox(height: 12), label],
                ),
        ),
      ),
    );
  }
}
