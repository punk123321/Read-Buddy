import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';

Future<void> showWordLookup(
  BuildContext context,
  String word,
  String sentence,
) {
  final app = AppScope.of(context);
  return showRbSheet<void>(
    context,
    (_) => _WordSheet(app: app, word: word, sentence: sentence),
  );
}

class _WordSheet extends StatefulWidget {
  const _WordSheet({
    required this.app,
    required this.word,
    required this.sentence,
  });
  final AppController app;
  final String word;
  final String sentence;

  @override
  State<_WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<_WordSheet> {
  late Future<WordInfo> _info = _load();
  final _customCtrl = TextEditingController();
  bool _editingOwn = false;

  Future<WordInfo> _load() =>
      widget.app.lookupWord(widget.word, widget.sentence);

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveCustom() async {
    final value = _customCtrl.text.trim();
    if (value.isEmpty) return;
    await widget.app.saveOwnMeaning(widget.word, value);
    if (!mounted) return;
    setState(() {
      _editingOwn = false;
      _info = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rb;

    Widget box(String text, Color fill, TextStyle style) => Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(text, style: style),
        );

    Widget customEditor() => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customCtrl,
                  style: mm(15, color: c.text),
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'မြန်မာအဓိပ္ပာယ် ထည့်ရန်',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onSubmitted: (_) => _saveCustom(),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 84,
                child: RbButton(
                  label: '💾 သိမ်း',
                  height: 54,
                  fontSize: 13,
                  color: c.green,
                  onTap: _saveCustom,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.word,
                style: en(
                  30,
                  weight: FontWeight.w800,
                  color: c.text,
                  height: 1.5,
                ),
              ),
            ),
            IconButton(
              tooltip: 'ကိုယ်ပိုင်အဓိပ္ပာယ် ပြင်ရန်',
              onPressed: () => setState(() => _editingOwn = !_editingOwn),
              icon: Icon(Icons.edit_rounded, color: c.muted),
            ),
          ],
        ),
        FutureBuilder<WordInfo>(
          future: _info,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return box(
                '⏳ အဓိပ္ပာယ် ရှာနေပါတယ်...',
                c.surfaceWarm,
                mm(15, color: c.muted),
              );
            }
            final info = snapshot.data;
            if (info == null) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  box('${snapshot.error}', c.coralSoft, mm(14, color: c.coral)),
                  customEditor(),
                  TextButton(
                    onPressed: () => setState(() => _info = _load()),
                    child: Text('🔄 ပြန်စမ်းမည်', style: mm(14)),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (info.partOfSpeech.isNotEmpty)
                      Chip(label: Text(info.partOfSpeech, style: en(13))),
                    if (info.ipa.isNotEmpty)
                      Text(info.ipa, style: TextStyle(color: c.muted)),
                    if (info.phoneticMm.isNotEmpty)
                      Chip(
                        backgroundColor: c.primarySoft,
                        label: Text(
                          info.phoneticMm,
                          style: mm(
                            14,
                            weight: FontWeight.w700,
                            color: c.primary,
                          ),
                        ),
                      ),
                  ],
                ),
                box(
                  info.meaningMm,
                  c.surfaceWarm,
                  mm(17, weight: FontWeight.w600, color: c.text),
                ),
                if (info.tipMm.isNotEmpty)
                  box('💡 ${info.tipMm}', c.amberSoft, mm(14, color: c.text)),
                if (info.exampleEn.isNotEmpty)
                  box(
                    info.exampleEn,
                    c.blueSoft,
                    en(16, color: c.text, height: 1.6),
                  ),
                if (_editingOwn) customEditor(),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: RbButton(
                label: '🔊 ထပ်နားထောင်',
                onTap: () => widget.app.speakWord(widget.word),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: RbButton(
                label: '🐢 ဖြည်းဖြည်း',
                color: c.blue,
                onTap: () => widget.app.speakWord(widget.word, slow: true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
