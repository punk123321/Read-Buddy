import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../core/constants/prompts.dart';
import '../models/models.dart';

class ApiException implements Exception {
  const ApiException(this.messageMm, {this.isNetwork = false});
  final String messageMm;
  final bool isNetwork;
  @override
  String toString() => messageMm;
}

class SynthesizedAudio {
  const SynthesizedAudio(this.bytes, this.sampleRate);
  final Uint8List bytes;
  final int sampleRate;
}

class GeminiApiService {
  GeminiApiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  String apiKey = '';
  String textModel = Models.text;
  String ttsModel = Models.tts;

  Future<List<dynamic>> _generate(
    String model,
    Map<String, dynamic> body,
    Duration timeout,
  ) async {
    if (apiKey.isEmpty) {
      throw const ApiException('⚙️ ဆက်တင်မှာ Gemini API Key ထည့်ပေးပါ');
    }
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
    );
    final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(body),
          )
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
        400 || 401 || 403 =>
          'API Key သို့မဟုတ် ဆက်တင် မှားနေပါတယ် (${res.statusCode})',
        404 => 'ဒီ model ကို သုံးမရပါ။ ဆက်တင်မှာ တခြား model ရွေးပါ',
        429 => 'API သုံးခွင့် ခဏပြည့်သွားပါပြီ။ ခဏနေမှ ပြန်စမ်းပါ',
        _ => 'ဆာဗာ အဆင်မပြေပါ (${res.statusCode})',
      });
    }
    try {
      final json =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return ((json['candidates'] as List).first as Map)['content']['parts']
          as List<dynamic>;
    } catch (_) {
      throw const ApiException('အဖြေ မရရှိပါ။ ပြန်စမ်းပေးပါ');
    }
  }

  Future<String> _text(
    List<Map<String, dynamic>> parts, {
    bool json = false,
    double? temperature,
  }) async {
    final config = <String, dynamic>{
      if (json) 'responseMimeType': 'application/json',
      // Sampling settings are deprecated from Gemini 3 on.
      if (temperature != null && textModel.contains('2.5'))
        'temperature': temperature,
    };
    final out = await _generate(
      textModel,
      {
        'contents': [
          {'role': 'user', 'parts': parts}
        ],
        if (config.isNotEmpty) 'generationConfig': config,
      },
      const Duration(seconds: 75),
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

  /// High-precision verbatim textbook OCR (temperature 0.0, structured JSON).
  Future<OcrResult> extractPassage(Uint8List image, String mimeType) async {
    final raw = await _text(
      [
        {
          'inlineData': {'mimeType': mimeType, 'data': base64Encode(image)}
        },
        {'text': ocrPrompt},
      ],
      json: true,
      temperature: 0.0,
    );
    try {
      final obj = _decodeObject(raw);
      final passage = '${obj['passage'] ?? ''}'
          .replaceAll('\r\n', '\n')
          .replaceAll(RegExp(r'\n{3,}'), '\n\n')
          .trim();
      final title = '${obj['title'] ?? ''}'.trim();
      final uncertain = [
        for (final w in (obj['uncertain_words'] as List? ?? const []))
          '$w'.trim(),
      ].where((w) => w.isNotEmpty).toList();
      if (passage.isNotEmpty) {
        return OcrResult(
          passage: passage,
          title: title,
          uncertainWords: uncertain,
          usedAi: true,
        );
      }
    } catch (_) {
      // Fall back to cleaned raw text if model returned plain text.
    }
    final fallback = raw
        .replaceAll(RegExp(r'^```[a-z]*\n?', multiLine: true), '')
        .replaceAll(RegExp(r'```$'), '')
        .trim();
    if (fallback.isEmpty) throw const ApiException('ဓာတ်ပုံထဲမှ စာသားဖတ်မရပါ');
    return OcrResult(passage: fallback, usedAi: true);
  }

  Future<Map<String, dynamic>> analyzePhrasing(List<String> sentences) async =>
      _decodeObject(
        await _text(
          [
            {'text': phrasingPrompt(sentences)}
          ],
          json: true,
          temperature: 0.1,
        ),
      );

  Future<WordInfo> lookupWord(String word, String sentence) async {
    final json = _decodeObject(
      await _text(
        [
          {'text': wordPrompt(word, sentence)}
        ],
        json: true,
        temperature: 0.1,
      ),
    );
    return WordInfo.fromJson({...json, 'word': word});
  }

  /// Synthesizes speech using Gemini Native TTS (24kHz 16-bit PCM).
  Future<SynthesizedAudio> synthesize(String text, VoicePreset voice) async {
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
      final inline = p['inlineData'];
      if (inline is Map && inline['data'] is String) {
        final mime = '${inline['mimeType'] ?? ''}';
        final rateMatch = RegExp(r'rate=(\d+)').firstMatch(mime);
        final rate = rateMatch != null
            ? int.tryParse(rateMatch.group(1)!) ?? 24000
            : 24000;
        return SynthesizedAudio(base64Decode(inline['data'] as String), rate);
      }
    }
    throw const ApiException('အသံဖိုင် မရရှိပါ');
  }

  /// Models that the current key can call, split into text and speech.
  Future<({List<String> text, List<String> tts})> listModels(String key) async {
    final uri = Uri.https('generativelanguage.googleapis.com',
        '/v1beta/models', {'pageSize': '1000'});
    final http.Response res;
    try {
      res = await _client.get(uri, headers: {
        'x-goog-api-key': key
      }).timeout(const Duration(seconds: 30));
    } catch (_) {
      throw const ApiException('အင်တာနက် ချိတ်ဆက်မရပါ', isNetwork: true);
    }
    if (res.statusCode != 200) {
      throw ApiException('API Key စစ်မရပါ (${res.statusCode})');
    }
    final text = <String>[];
    final tts = <String>[];
    try {
      final json =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      for (final m in json['models'] as List) {
        final methods = (m as Map)['supportedGenerationMethods'] as List?;
        if (methods == null || !methods.contains('generateContent')) continue;
        final id = '${m['name']}'.replaceFirst('models/', '');
        if (!id.startsWith('gemini')) continue;
        if (id.contains('tts')) {
          tts.add(id);
        } else if (!RegExp('image|audio|live|embedding|robotics|computer')
            .hasMatch(id)) {
          text.add(id);
        }
      }
    } catch (_) {
      throw const ApiException('Model စာရင်း ဖတ်မရပါ');
    }
    return (text: text..sort(), tts: tts..sort());
  }

  void dispose() {
    _client.close();
  }
}
