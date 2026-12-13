import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/common.dart';

void showSettingsSheet(BuildContext context) {
  final app = AppScope.of(context);
  showRbSheet<void>(context, (_) => _SettingsSheet(app: app));
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.app});
  final AppController app;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late final _key = TextEditingController(text: widget.app.api.apiKey);
  late final _textModel =
      TextEditingController(text: widget.app.api.textModel);
  late final _ttsModel = TextEditingController(text: widget.app.api.ttsModel);
  late bool _device = widget.app.forceDeviceVoice;
  late bool _dark = widget.app.darkMode;

  @override
  void dispose() {
    _key.dispose();
    _textModel.dispose();
    _ttsModel.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label,
          {bool secret = false}) =>
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextField(
          controller: controller,
          obscureText: secret,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: label,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('⚙️ ဆက်တင်',
            style: mm(18, weight: FontWeight.w700, color: c.text)),
        Text('API Key မလိုပါဘူး။ ထည့်ချင်မှ ထည့်ပါ (ဒီဖုန်းထဲမှာပဲ သိမ်းပါတယ်)။',
            style: mm(13, color: c.muted)),
        _field(_key, 'Gemini API Key', secret: true),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('📱 API မသုံးဘဲ ဖုန်းထဲမှာပဲ',
              style: mm(14, color: c.text)),
          value: _device,
          onChanged: (v) => setState(() => _device = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('🌙 ညအိပ်ရာဝင်မုဒ်', style: mm(14, color: c.text)),
          value: _dark,
          onChanged: (v) => setState(() => _dark = v),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('အဆင့်မြင့်', style: mm(14, color: c.muted)),
          children: [
            _field(_textModel, 'Text / OCR model'),
            _field(_ttsModel, 'TTS model'),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                await widget.app.clearAudioCache();
                messenger.showSnackBar(const SnackBar(
                    content: Text('သိမ်းထားသော အသံများ ဖျက်ပြီးပါပြီ')));
              },
              child: Text('🗑️ သိမ်းထားသော အသံများ ဖျက်မည်',
                  style: mm(14, color: c.coral)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        RbButton(
          label: '💾 သိမ်းမည်',
          onTap: () {
            widget.app.saveSettings(
              apiKey: _key.text,
              deviceVoice: _device,
              dark: _dark,
              textModel: _textModel.text,
              ttsModel: _ttsModel.text,
            );
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
