import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/player_controls_bar.dart';
import '../lookup/word_tab.dart';
import '../ocr/image_crop_sheet.dart';
import '../ocr/ocr_review_sheet.dart';
import '../phrasing/phrasing_tab.dart';
import '../reader/read_tab.dart';
import '../repeat/repeat_tab.dart';
import '../settings/settings_sheet.dart';

/// Single-page Web-style ReadBuddy shell:
/// Header -> Input Card (Camera/Gallery/Samples/Text Editor) -> Voice & Speed Card
/// -> Inline 4-Tab Segmented Bar -> Active Practice / Reader Card.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _textCtrl = TextEditingController();
  String _lastSyncedPassage = '';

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
        ..showSnackBar(
          SnackBar(
            content: Text(n.message),
            action: retry == null
                ? null
                : SnackBarAction(label: '🔄 ပြန်စမ်းမည်', onPressed: retry),
          ),
        );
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
    _scroll.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final app = _app;
    if (app == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ImagePicker()
          .pickImage(source: source, maxWidth: 2200, imageQuality: 92);
      if (file == null || !mounted) return;
      await _cropAndReviewPhoto(file.path, file.mimeType);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('ဓာတ်ပုံ ယူမရပါ')));
    }
  }

  Future<void> _cropAndReviewPhoto(String rawPath, String? rawMime) async {
    final app = _app;
    if (app == null || !mounted) return;
    while (mounted) {
      final cropped = await showImageCropScreen(
        context,
        imagePath: rawPath,
        mimeType: rawMime,
        aiOnline: app.aiOnline,
      );
      if (cropped == null || !mounted) return;

      final result =
          await app.extractImageForReview(cropped.path, cropped.mimeType);
      if (result == null || !mounted) return;

      final review = await showOcrReviewSheet(
        context,
        imagePath: cropped.path,
        result: result,
      );
      if (review == null || !mounted) return;
      if (review.recrop) continue;
      if (review.confirmedText != null && review.confirmedText!.isNotEmpty) {
        await app.addText(
          review.confirmedText!,
          customTitle: result.title,
        );
      }
      return;
    }
  }

  Future<void> _pickTextFile() async {
    final app = _app;
    if (app == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'text',
            extensions: ['txt'],
            mimeTypes: ['text/plain'],
          ),
        ],
      );
      if (file == null) return;
      final text = await file.readAsString();
      await app.addText(text);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('စာဖိုင် ဖတ်မရပါ')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = context.rb;

    // Keep inline text editor synced whenever a sample or OCR story loads.
    if (_lastSyncedPassage != app.passage.text) {
      _lastSyncedPassage = app.passage.text;
      _textCtrl.text = app.passage.text;
    }

    final (statusLabel, statusBg, statusFg) = switch (app.audioStatus) {
      AudioStatus.ready => ('✅ အသံအဆင်သင့် (0ms)', c.greenSoft, c.green),
      AudioStatus.preparing => ('⏳ အသံပြင်နေ...', c.blueSoft, c.blue),
      AudioStatus.device => ('📱 ဖုန်းစနစ်အသံ', c.amberSoft, c.amber),
      AudioStatus.needed => (
          app.aiOnline ? '✨ Gemini AI' : '📱 Offline အသင့်',
          c.surfaceWarm,
          c.muted,
        ),
    };

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Web-style Header
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF8E42), Color(0xFFFF5E2B)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x4DFF7A2F),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              '📖',
                              style: TextStyle(fontSize: 22),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ReadBuddy',
                                  style: en(
                                    18,
                                    weight: FontWeight.w800,
                                    color: c.text,
                                    height: 1.2,
                                  ),
                                ),
                                Text(
                                  'ကလေးစာဖတ်ပြစက် • Unified Audio Coach',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: mm(11, color: c.muted, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                          PressScale(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              app.toggleDarkMode();
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: c.border, width: 1.5),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                app.darkMode ? '☀️' : '🌙',
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          PressScale(
                            onTap: () => showSettingsSheet(context),
                            child: Container(
                              height: 40,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: app.aiOnline ? c.green : c.border,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                app.aiOnline ? '⚙️ AI ✓' : '⚙️ API Key',
                                style: mm(
                                  12,
                                  weight: FontWeight.w700,
                                  color: app.aiOnline ? c.green : c.text,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 2. Web-style Input Card (Camera / Gallery / Samples / Inline Editor)
                      WarmCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '📷 စာရွက်ဓာတ်ပုံ / စာဖိုင် ထည့်ရန်',
                                    style: mm(
                                      12,
                                      weight: FontWeight.w700,
                                      color: c.muted,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusBg,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: mm(
                                      11,
                                      weight: FontWeight.w700,
                                      color: statusFg,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _UploadBox(
                                    label: '📷 ဓာတ်ပုံ ရွေး',
                                    bg: c.primarySoft,
                                    border: c.primary.withAlpha(140),
                                    fg: c.primary,
                                    onTap: () =>
                                        _pickImage(ImageSource.gallery),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _UploadBox(
                                    label: '📸 ကင်မရာဖြင့် ရိုက်',
                                    bg: c.blueSoft,
                                    border: c.blue.withAlpha(140),
                                    fg: c.blue,
                                    onTap: () =>
                                        _pickImage(ImageSource.camera),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Sample + Saved Stories + .txt Picker Chip Row
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _StoryChip(
                                    label: '📄 .txt ဖိုင်',
                                    active: false,
                                    onTap: _pickTextFile,
                                  ),
                                  for (final s in app.saved)
                                    _StoryChip(
                                      label: '📝 ${s.title}',
                                      active: s.text == app.story.text,
                                      onTap: () => app.openStory(s),
                                      onDelete: () => app.removeStory(s),
                                    ),
                                  for (final s in app.samples)
                                    _StoryChip(
                                      label: _sampleLabel(s),
                                      active: s.text == app.story.text,
                                      onTap: () => app.openStory(s),
                                    ),
                                ],
                              ),
                            ),

                            // Collapsible Text Editor (matches Web <details>)
                            Theme(
                              data: Theme.of(context).copyWith(
                                dividerColor: Colors.transparent,
                              ),
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding:
                                    const EdgeInsets.only(top: 6),
                                title: Text(
                                  '✏️ စာသားပြင်ရန် / ကိုယ်တိုင်ကူးထည့်ရန်',
                                  style: mm(
                                    13,
                                    weight: FontWeight.w700,
                                    color: c.muted,
                                  ),
                                ),
                                children: [
                                  TextField(
                                    controller: _textCtrl,
                                    minLines: 3,
                                    maxLines: 6,
                                    style: en(
                                      15,
                                      weight: FontWeight.w600,
                                      color: c.text,
                                      height: 1.55,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'အင်္ဂလိပ်စာပိုဒ် ထည့်ပါ...',
                                      hintStyle: mm(13, color: c.muted),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: SizedBox(
                                      width: 156,
                                      child: RbButton(
                                        label: '✅ စာသားအတည်ပြု',
                                        height: 44,
                                        fontSize: 13,
                                        onTap: () {
                                          FocusScope.of(context).unfocus();
                                          app.addText(_textCtrl.text);
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 3. Web-style Voice, Speed & Master Playback Card
                      const VoiceSpeedControlCard(),
                      const SizedBox(height: 12),

                      // 4. Inline 4-Tab Segmented Bar (matches Web .tabs)
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: app.darkMode
                              ? c.surfaceWarm
                              : const Color(0xFFF4EDE2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            for (final (i, label) in const [
                              (0, '📖 ဖတ်ပြ'),
                              (1, '✂️ စကားစု'),
                              (2, '🗣️ ဝါကျ'),
                              (3, '🔤 စကားလုံး'),
                            ])
                              Expanded(
                                child: PressScale(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    app.setTab(i);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    height: 42,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: app.tab == i
                                          ? c.surface
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: app.tab == i
                                          ? const [
                                              BoxShadow(
                                                color: Color(0x14000000),
                                                blurRadius: 6,
                                                offset: Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        style: mm(
                                          12,
                                          weight: FontWeight.w700,
                                          color: app.tab == i
                                              ? c.primary
                                              : c.muted,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 5. Active Tab Content Card (directly below tabs!)
                      KeyedSubtree(
                        key: ValueKey('${app.tab}-${app.story.id}'),
                        child: switch (app.tab) {
                          0 => ReadTab(scrollController: _scroll),
                          1 => const PhrasingTab(),
                          2 => const RepeatTab(),
                          _ => const WordTab(),
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Busy OCR Overlay
            if (app.busyMessage != null)
              Container(
                color: Colors.black26,
                alignment: Alignment.center,
                child: _Loading(app.busyMessage!),
              ),

            // Non-blocking Audio Preparing Banner
            if (app.audioStatus == AudioStatus.preparing)
              const IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _Loading(
                    '🎙️ ကလေးအသံ ပြင်ဆင်နေပါတယ်...',
                    compact: true,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _sampleLabel(Story s) {
    if (s.id == 'little_explorer') return '🌟 Star Explorer';
    if (s.id == 'ancient_city') return '🏛️ Ancient City';
    if (s.id == 'rainy_day_puppy') return '🐸 Rainy Puddle';
    return '📖 ${s.title}';
  }
}

class _UploadBox extends StatelessWidget {
  const _UploadBox({
    required this.label,
    required this.bg,
    required this.border,
    required this.fg,
    required this.onTap,
  });

  final String label;
  final Color bg;
  final Color border;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1.8),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: mm(13, weight: FontWeight.w700, color: fg),
            ),
          ),
        ),
      );
}

class _StoryChip extends StatelessWidget {
  const _StoryChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.onDelete,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PressScale(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: active ? c.primary : c.surfaceWarm,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? c.primary : c.border,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mm(
                    12,
                    weight: FontWeight.w700,
                    color: active ? Colors.white : c.text,
                    height: 1.35,
                  ),
                ),
              ),
              if (onDelete != null) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onDelete!();
                  },
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: active ? Colors.white : c.coral,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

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
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);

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
        child: child,
      ),
      child: Text('📚', style: TextStyle(fontSize: widget.compact ? 26 : 48)),
    );
    final label = Text(
      widget.message,
      textAlign: TextAlign.center,
      style: mm(14, weight: FontWeight.w700, color: context.rb.text),
    );
    return Center(
      heightFactor: widget.compact ? 1 : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: WarmCard(
          color: context.rb.surfaceWarm,
          child: widget.compact
              ? Row(
                  children: [
                    book,
                    const SizedBox(width: 12),
                    Expanded(child: label),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [book, const SizedBox(height: 10), label],
                ),
        ),
      ),
    );
  }
}
