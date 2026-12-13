import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../widgets/common.dart';

class OcrReviewOutcome {
  const OcrReviewOutcome({this.confirmedText, this.recrop = false});
  final String? confirmedText;
  final bool recrop;
}

/// Shows the cropped photo alongside the extracted English text so a parent
/// can verify spelling in 2 seconds before generating audio.
Future<OcrReviewOutcome?> showOcrReviewSheet(
  BuildContext context, {
  required String imagePath,
  required OcrResult result,
}) =>
    showRbSheet<OcrReviewOutcome>(
      context,
      (_) => _OcrReviewBody(imagePath: imagePath, result: result),
    );

class _OcrReviewBody extends StatefulWidget {
  const _OcrReviewBody({required this.imagePath, required this.result});
  final String imagePath;
  final OcrResult result;

  @override
  State<_OcrReviewBody> createState() => _OcrReviewBodyState();
}

class _OcrReviewBodyState extends State<_OcrReviewBody> {
  late final _ctrl = TextEditingController(text: widget.result.passage);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _openZoomPreview() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 5.0,
              child: Center(child: Image.file(File(widget.imagePath))),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    final wordsCount = _ctrl.text.trim().isEmpty
        ? 0
        : _ctrl.text.trim().split(RegExp(r'\s+')).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '✅ စာသား တစ်ချက်စစ်ဆေးပါ',
                style: mm(17, weight: FontWeight.w700, color: c.text),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: widget.result.usedAi ? c.greenSoft : c.amberSoft,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                widget.result.usedAi ? '✨ Gemini Vision' : '📱 Offline OCR',
                style: mm(
                  11,
                  weight: FontWeight.w700,
                  color: widget.result.usedAi ? c.green : c.amber,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Tappable thumbnail of the exact cropped photo (tap to pinch-zoom!)
        PressScale(
          onTap: _openZoomPreview,
          child: Container(
            height: 118,
            decoration: BoxDecoration(
              color: c.surfaceWarm,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(File(widget.imagePath), fit: BoxFit.contain),
                Positioned(
                  right: 8,
                  bottom: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '🔍 နှိပ်ပြီး ချဲ့ကြည့်',
                      style: mm(11, color: Colors.white, height: 1.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (widget.result.uncertainWords.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.amberSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.amber.withAlpha(110)),
            ),
            child: Text(
              '⚠️ သေချာပြန်စစ်ရန် စကားလုံးများ: ${widget.result.uncertainWords.join(', ')}',
              style: mm(12, weight: FontWeight.w700, color: c.amber),
            ),
          ),
        ] else if (!widget.result.usedAi) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.blueSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '💡 Offline OCR နဲ့ ဖတ်ထားလို့ စာလုံးပေါင်း တစ်ချက်စစ်ပေးပါ (⚙️ API Key ထည့်ရင် လက်ရေးနဲ့ Highlighter ပါတဲ့စာရွက်တွေပါ အတိအကျ ဖတ်ပေးပါတယ်)',
              style: mm(12, color: c.blue, height: 1.5),
            ),
          ),
        ],

        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '✏️ မှားနေတာရှိရင် ဒီမှာတန်းပြင်နိုင်ပါတယ်',
              style: mm(12, color: c.muted),
            ),
            Text(
              '$wordsCount words',
              style: en(12, color: c.muted, height: 1.3),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _ctrl,
          minLines: 5,
          maxLines: 10,
          onChanged: (_) => setState(() {}),
          style: en(16, weight: FontWeight.w600, color: c.text, height: 1.6),
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: RbButton(
                label: '✂️ ပြန်ဖြတ်မယ်',
                height: 50,
                fontSize: 13,
                color: c.surfaceWarm,
                foreground: c.text,
                onTap: () => Navigator.pop(
                  context,
                  const OcrReviewOutcome(recrop: true),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: RbButton(
                label: '✅ မှန်ပြီ — စဖတ်မယ်',
                height: 50,
                fontSize: 14,
                color: c.green,
                onTap: _ctrl.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(
                          context,
                          OcrReviewOutcome(confirmedText: _ctrl.text.trim()),
                        ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
