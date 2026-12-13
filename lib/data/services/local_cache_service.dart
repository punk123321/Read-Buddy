import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Disk cache for WAV master files, timelines, phrasing JSON, and word lookups.
class LocalCacheService {
  LocalCacheService._(this._root);
  final Directory _root;

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<LocalCacheService> open() async {
    final base = await getApplicationSupportDirectory();
    final root = Directory('${base.path}/readbuddy');
    await Directory('${root.path}/audio').create(recursive: true);
    await Directory('${root.path}/phrasing').create(recursive: true);
    return LocalCacheService._(root);
  }

  static String hashKey(String text, String salt) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return sha256.convert(utf8.encode('$salt\n$normalized')).toString();
  }

  File audioFile(String key) => File('${_root.path}/audio/$key.wav');
  File timelineFile(String key) => File('${_root.path}/audio/$key.json');
  File get chimeFile => File('${_root.path}/chime.wav');
  File sliceFile(bool alt) =>
      File('${_root.path}/slice_${alt ? 'b' : 'a'}.wav');

  Future<void> writeBytes(File file, Uint8List bytes) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }

  Future<dynamic> _readJson(File file) async {
    try {
      if (!await file.exists()) return null;
      return jsonDecode(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  Future<void> writeJson(File file, Object value) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(file.path);
  }

  Future<dynamic> readTimeline(String key) => _readJson(timelineFile(key));

  Future<dynamic> readPhrasing(String key) =>
      _readJson(File('${_root.path}/phrasing/$key.json'));

  Future<void> writePhrasing(String key, Object value) =>
      writeJson(File('${_root.path}/phrasing/$key.json'), value);

  Future<dynamic> read(String name) =>
      _readJson(File('${_root.path}/$name.json'));

  Future<void> write(String name, Object value) =>
      writeJson(File('${_root.path}/$name.json'), value);

  Future<String> readApiKey() async {
    try {
      return await _secure.read(key: 'gemini_api_key') ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> writeApiKey(String value) =>
      _secure.write(key: 'gemini_api_key', value: value);

  Future<void> clearAudio() async {
    final dir = Directory('${_root.path}/audio');
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
  }
}
