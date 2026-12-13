import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';

void showInputSheet(BuildContext context) {
  final app = AppScope.of(context);
  showRbSheet<void>(context, (_) => _InputSheet(app: app));
}

class _InputSheet extends StatefulWidget {
  const _InputSheet({required this.app});
  final AppController app;

  @override
  State<_InputSheet> createState() => _InputSheetState();
}

class _InputSheetState extends State<_InputSheet> {
  late final _text = TextEditingController(text: widget.app.passage.text);
  late final Map<String, Future<bool>> _offline = {
    for (final s in [...widget.app.saved, ...widget.app.samples])
      s.id: widget.app.hasOfflineAudio(s),
  };

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Compresses on the way in: at most 1600 px wide, JPEG 82%.
  Future<void> _pickImage(ImageSource source) async {
    final app = widget.app;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ImagePicker()
          .pickImage(source: source, maxWidth: 1600, imageQuality: 82);
      if (file == null) return;
      if (mounted) navigator.pop();
      await app.importImage(file.path, file.mimeType);
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('ဓာတ်ပုံ ယူမရပါ')));
    }
  }

  Future<void> _pickText() async {
    final app = widget.app;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(
            label: 'text', extensions: ['txt'], mimeTypes: ['text/plain']),
      ]);
      if (file == null) return;
      final text = await file.readAsString();
      if (mounted) navigator.pop();
      await app.addText(text);
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('စာဖိုင် ဖတ်မရပါ')));
    }
  }

  Widget _hero(String icon, String label, Color fill, Color ink,
          VoidCallback onTap) =>
      PressScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ink.withAlpha(110), width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(icon, style: const TextStyle(fontSize: 32)),
              Text(label,
                  textAlign: TextAlign.center,
                  style: mm(13, weight: FontWeight.w700, color: ink)),
            ],
          ),
        ),
      );

  Widget _story(Story s, {required bool removable}) {
    final c = context.rb;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: PressScale(
        onTap: () {
          widget.app.openStory(s);
          Navigator.pop(context);
        },
        child: SizedBox(
          width: 170,
          child: WarmCard(
            padding: const EdgeInsets.all(12),
            color: s.text == widget.app.story.text ? c.primarySoft : c.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: en(15, color: c.text, height: 1.4)),
                const Spacer(),
                Text(
                    s.level.isNotEmpty
                        ? s.level
                        : removable
                            ? 'ကိုယ်ပိုင်စာ'
                            : '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mm(12, color: c.muted)),
                FutureBuilder<bool>(
                  future: _offline[s.id],
                  builder: (_, snap) => Text(
                      snap.data == true ? '✅ Offline' : ' ',
                      style: en(12, color: c.green, height: 1.4)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shelf(String title, List<Story> stories, {required bool removable}) {
    final c = context.rb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(title, style: mm(15, weight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 6),
        SizedBox(
          // Grows with the system font size.
          height: MediaQuery.textScalerOf(context).scale(150),
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in stories) _story(s, removable: removable)
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    final app = widget.app;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('📷 စာရွက်အသစ် ထည့်ရန်',
            style: mm(18, weight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _hero('📸', 'ကင်မရာနဲ့ ရိုက်', c.primarySoft, c.primary,
                  () => _pickImage(ImageSource.camera)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _hero('🖼️', 'ဓာတ်ပုံ ရွေး', c.blueSoft, c.blue,
                  () => _pickImage(ImageSource.gallery)),
            ),
          ],
        ),
        TextButton(
          onPressed: _pickText,
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: Text('📄 စာဖိုင် (.txt) ရွေး', style: mm(14)),
        ),
        if (app.saved.isNotEmpty)
          _shelf('သိမ်းထားသောစာများ', app.saved, removable: true),
        _shelf('နမူနာပုံပြင်များ', app.samples, removable: false),
        const SizedBox(height: 16),
        TextField(
          controller: _text,
          minLines: 3,
          maxLines: 6,
          style: en(16, weight: FontWeight.w600, color: c.text, height: 1.6),
          decoration: InputDecoration(
            hintText: 'အင်္ဂလိပ်စာ ကူးထည့်ပါ...',
            hintStyle: mm(14, color: c.muted),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 10),
        RbButton(
          label: '✅ စာသားအတည်ပြု',
          onTap: () {
            app.addText(_text.text);
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
