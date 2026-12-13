import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../core/constants/prompts.dart';
import '../models/models.dart';

/// An error with a message that is safe to show to a parent.
class ApiException implements Exception {
  const ApiException(this.messageMm, {this.isNetwork = false});
  final String messageMm;
  final bool isNetwork;
  @override
  String toString() => messageMm;
}

class GeminiApiService {
  GeminiApiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  String apiKey = '';
  String textModel = Models.text;
  String ttsModel = Models.tts;

  Future<List<dynamic>> _generate(
      String model, Map<String, dynamic> body, Duration timeout) async {
    if (apiKey.isEmpty) {
      throw const ApiException('⚙️ ဆက်တင်မှာ API Key ထည့်ပေးပါ');
    }
    final uri = Uri.https('generativelanguage.googleapis.com',
        '/v1beta/models/$model:generateContent');
    final http.Response res;
    try {
      res = await _client
          .post(uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey,
              },
              body: jsonEncode(body))
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException('အချိန်ကြာလွန်းနေပါတယ်', isNetwork: true);
    } on SocketException {
      throw const ApiException('အင်တာနက် မရှိပါ', isNetwork: true);
    } on http.ClientException {
      throw const ApiException('အင်တာနက် ချိတ်ဆက်မရပါ', isNetwork: true);
    }
    if (res.statusCode != 200) {
      throw ApiException(switch (res.statusCode) {
        400 || 401 || 403 => 'API Key သို့မဟုတ် ဆက်တင် မှားနေပါတယ် (${res.statusCode})',
        404 => 'Model အမည် မတွေ့ပါ။ ဆက်တင်မှာ ပြင်ပေးပါ',
        429 => 'သုံးခွင့် ပြည့်သွားပါပြီ။ ခဏနေမှ ပြန်စမ်းပါ',
        _ => 'ဆာဗာ အဆင်မပြေပါ (${res.statusCode})',
      });
    }
    try {
      final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return ((json['candidates'] as List).first as Map)['content']['parts']
          as List<dynamic>;
    } catch (_) {
      throw const ApiException('အဖြေ မရရှိပါ။ ပြန်စမ်းပေးပါ');
    }
  }

  Future<String> _text(List<Map<String, dynamic>> parts,
      {bool json = false}) async {
    final out = await _generate(
      textModel,
      {
        'contents': [
          {'role': 'user', 'parts': parts}
        ],
        if (json)
          'generationConfig': {'responseMimeType': 'application/json'},
      },
      const Duration(seconds: 60),
    );
    final text = out
        .whereType<Map>()
        .where((p) => p['thought'] != true)
        .map((p) => p['text'] ?? '')
        .join()
        .trim();
    if (text.isEmpty) throw const ApiException('စာသား မရရှိပါ');
    return text;
  }

  Map<String, dynamic> _decodeObject(String text) {
    try {
      final from = text.indexOf('{');
      final to = text.lastIndexOf('}');
      return jsonDecode(text.substring(from, to + 1)) as Map<String, dynamic>;
    } catch (_) {
      throw const ApiException('အဖြေ ဖတ်မရပါ။ ပြန်စမ်းပေးပါ');
    }
  }

  Future<String> extractPassage(Uint8List image, String mimeType) => _text([
        {'text': ocrPrompt},
        {
          'inlineData': {'mimeType': mimeType, 'data': base64Encode(image)}
        },
      ]);

  Future<Map<String, dynamic>> analyzePhrasing(String passage) async =>
      _decodeObject(await _text([
        {'text': phrasingPrompt(passage)}
      ], json: true));

  Future<WordInfo> lookupWord(String word, String sentence) async {
    final json = _decodeObject(await _text([
      {'text': wordPrompt(word, sentence)}
    ], json: true));
    return WordInfo.fromJson({...json, 'word': word});
  }

  /// Returns WAV or raw PCM bytes.
  Future<Uint8List> synthesize(String text, VoicePreset voice) async {
    // Older TTS models take the style inside the text; newer ones separately.
    final legacy = ttsModel.contains('2.5') || ttsModel.contains('3.1');
    final parts = await _generate(
      ttsModel,
      {
        'contents': [
          {
            'role': 'user',
            'parts': [
              if (legacy)
                {'text': '${voice.style}\n\n$text'}
              else
                {
                  'text': text,
                  'speech_metadata': {'style': voice.style},
                }
            ]
          }
        ],
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': legacy
                ? {
                    'prebuiltVoiceConfig': {'voiceName': voice.geminiVoice}
                  }
                : {'voice': voice.geminiVoice},
          },
        },
      },
      const Duration(seconds: 120),
    );
    for (final p in parts.whereType<Map>()) {
      final data = p['inlineData']?['data'];
      if (data is String) return base64Decode(data);
    }
    throw const ApiException('အသံဖိုင် မရရှိပါ');
  }
}
