import 'package:flutter/material.dart';

import '../../core/constants/prompts.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/gemini_api_service.dart';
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
  bool _hideKey = true;
  List<String> _textChoices = Models.textChoices;
  List<String> _ttsChoices = Models.ttsChoices;
  String _listStatus = '';
  bool _listing = false;

  Future<void> _loadModels() async {
    final key = _key.text.trim();
    if (key.isEmpty) {
      setState(() => _listStatus = 'API Key အရင်ထည့်ပါ');
      return;
    }
    setState(() {
      _listing = true;
      _listStatus = '⏳ စာရင်းယူနေပါတယ်...';
    });
    try {
      final found = await widget.app.api.listModels(key);
      if (!mounted) return;
      setState(() {
        if (found.text.isNotEmpty) _textChoices = found.text;
        if (found.tts.isNotEmpty) _ttsChoices = found.tts;
        _listStatus = '✅ သင့် Key နဲ့ ရတဲ့ model များ';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _listStatus = e.messageMm);
    } finally {
      if (mounted) setState(() => _listing = false);
    }
  }

  Widget _choices(TextEditingController controller, List<String> ids) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (_, value, __) => Wrap(
          spacing: 6,
          children: [
            for (final id in ids)
              ChoiceChip(
                label: Text(id, style: en(12, height: 1.3)),
                selected: value.text.trim() == id,
                onSelected: (_) => controller.text = id,
              ),
          ],
        ),
      );

  @override
  void dispose() {
    _key.dispose();
    _textModel.dispose();
    _ttsModel.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextField(
          controller: controller,
          obscureText: secret && _hideKey,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            suffixIcon: secret
                ? IconButton(
                    onPressed: () => setState(() => _hideKey = !_hideKey),
                    icon: Icon(
                      _hideKey
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                    ),
                  )
                : null,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '⚙️ ဆက်တင်',
          style: mm(18, weight: FontWeight.w700, color: c.text),
        ),
        Text(
          'API Key မထည့်ဘဲ ဖုန်းထဲမှာ Offline သုံးနိုင်ပါတယ်။ Gemini API Key ထည့်ရင် ကလေးအသံနဲ့ AI စကားစုခွဲစနစ် ပိုသဘာဝကျပါမယ်။',
          style: mm(13, color: c.muted),
        ),
        _field(_key, 'Gemini API Key (AIza...)', secret: true),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            '📱 API မသုံးဘဲ Offline Neural အသံသာသုံးမည်',
            style: mm(14, color: c.text),
          ),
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
          title: Text('🤖 AI Model ရွေးရန် / Cache', style: mm(14, color: c.muted)),
          children: [
            TextButton(
              onPressed: _listing ? null : _loadModels,
              child: Text('🔎 Key နဲ့ ရတဲ့ model စာရင်းယူမည်',
                  style: mm(13, weight: FontWeight.w700, color: c.blue)),
            ),
            if (_listStatus.isNotEmpty)
              Text(_listStatus, style: mm(12, color: c.muted)),
            _field(_textModel, 'စာ / OCR model (ကိုယ်တိုင်ရိုက်လည်းရ)'),
            _choices(_textModel, _textChoices),
            _field(_ttsModel, 'အသံ (TTS) model (ကိုယ်တိုင်ရိုက်လည်းရ)'),
            _choices(_ttsModel, _ttsChoices),
            TextButton(
              onPressed: () {
                _textModel.text = Models.text;
                _ttsModel.text = Models.tts;
              },
              child: Text(
                '🔄 Default Model ပြန်ထားမည် (Gemini 3.8)',
                style: mm(13, weight: FontWeight.w700, color: c.blue),
              ),
            ),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                await widget.app.clearAudioCache();
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('သိမ်းထားသော အသံများ ဖျက်ပြီးပါပြီ'),
                  ),
                );
              },
              child: Text(
                '🗑️ သိမ်းထားသော အသံများ ဖျက်မည်',
                style: mm(14, color: c.coral),
              ),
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
