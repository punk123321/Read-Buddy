import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/constants/prompts.dart';
import '../core/utils/audio_slicer.dart';
import '../core/utils/glossary.dart';
import '../core/utils/text_parser.dart';
import '../data/models/models.dart';
import '../data/services/gemini_api_service.dart';
import '../data/services/local_cache_service.dart';
import '../data/services/master_audio_engine.dart';
import '../data/services/offline_services.dart';

enum AudioStatus { needed, preparing, ready, device }

enum PlayKind { none, full, paragraph, sentence }

enum Phase { idle, listening, childTurn, done }

enum WaitMode {
  auto('✨ အလိုလို'),
  s3('3s'),
  s5('5s'),
  s7('7s'),
  manual('👆 ကိုယ်တိုင်');

  const WaitMode(this.label);
  final String label;
}

class Notice {
  const Notice(this.message, {this.retry});
  final String message;
  final VoidCallback? retry;
}

class AppController extends ChangeNotifier {
  AppController._(this.cache, this.api, this.engine, this.device);

  static Future<AppController> create() async {
    final cache = await LocalCacheService.open();
    final api = GeminiApiService();
    final c = AppController._(
      cache,
      api,
      MasterAudioEngine(cache, api),
      DeviceVoice(),
    );
    await c._load();
    return c;
  }

  final LocalCacheService cache;
  final GeminiApiService api;
  final MasterAudioEngine engine;
  final DeviceVoice device;

  final _notices = StreamController<Notice>.broadcast();
  Stream<Notice> get notices => _notices.stream;

  // Settings
  String voiceId = 'girl';
  double speed = 1;
  double fontSize = 22;
  bool darkMode = false;
  bool forceDeviceVoice = false;
  WaitMode waitMode = WaitMode.auto;
  bool buildUp = true;

  // Library
  List<Story> samples = [];
  List<Story> saved = [];
  Map<String, dynamic> _samplePhrasing = {};
  Map<String, dynamic> _words = {};
  late Story story;
  late Passage passage;

  // Playback
  int tab = 0;
  MasterAudio? _master;
  final Set<String> _preparing = {};
  PlayKind playing = PlayKind.none;
  bool paused = false;
  int? activeSentence;
  int? activeParagraph;
  final progress = ValueNotifier<double>(0);

  // Practice
  Phase phase = Phase.idle;
  bool autoAdvancing = false;
  int repeatIndex = 0;
  int coachIndex = 0;
  int turnId = 0;
  Duration? turnWait;
  final Set<int> donePhrases = {};
  Map<int, List<Phrase>> _phrases = {};
  List<CoachStep> steps = [];
  bool phrasingFromAi = false;
  Future<void>? _phrasingJob;
  bool get phrasingLoading => _phrasingJob != null;

  // Import
  String? busyMessage;

  int _session = 0;
  Completer<void>? _wake;

  VoicePreset get voice => voiceById(voiceId);
  bool get hasKey => api.apiKey.isNotEmpty;
  bool get aiOnline => hasKey && !forceDeviceVoice;

  /// Emergency fallback only if bundled KittenTTS fails on a device.
  bool get deviceMode => _localFailed && !aiOnline;
  bool _localFailed = false;
  Glossary _glossary = Glossary(const {});

  AudioStatus get audioStatus {
    if (deviceMode) return AudioStatus.device;
    final key = engine.keyFor(passage, voice);
    if (_master?.key == key) return AudioStatus.ready;
    if (_preparing.contains(key)) return AudioStatus.preparing;
    return AudioStatus.needed;
  }

  List<Phrase> phrasesOf(int sentence) => _phrases[sentence] ?? const [];

  // ---------------------------------------------------------------- loading

  Future<void> _load() async {
    final s = await cache.read('settings');
    if (s is Map) {
      voiceId = '${s['voice'] ?? voiceId}';
      speed = (s['speed'] as num?)?.toDouble() ?? speed;
      fontSize = (s['font'] as num?)?.toDouble() ?? fontSize;
      darkMode = s['dark'] == true;
      forceDeviceVoice = s['device'] == true;
      buildUp = s['buildUp'] != false;
      waitMode = WaitMode.values.firstWhere(
        (w) => w.name == s['wait'],
        orElse: () => WaitMode.auto,
      );
      // Older builds saved forced model ids; only keep a real choice.
      if (s['modelsV'] == 3) {
        api.textModel = Models.normalizeText(s['textModel'] as String?);
        api.ttsModel = Models.normalizeTts(s['ttsModel'] as String?);
      }
    }
    api.apiKey = await cache.readApiKey();
    engine.local = !aiOnline;
    _glossary =
        Glossary.parse(await rootBundle.loadString('assets/data/glossary.txt'));

    final raw = jsonDecode(
      await rootBundle.loadString('assets/data/sample_stories.json'),
    ) as List;
    samples = [
      for (final j in raw) Story.fromJson(j as Map<String, dynamic>)
    ];
    _samplePhrasing = {
      'sentences': [
        for (final j in raw)
          ...(((j as Map)['precomputed_phrases'] as List?) ?? [])
      ]
    };

    final list = await cache.read('stories');
    if (list is List) {
      saved = [
        for (final j in list)
          Story.fromJson(Map<String, dynamic>.from(j as Map))
      ];
    }
    final words = await cache.read('words');
    if (words is Map) _words = Map<String, dynamic>.from(words);

    final last = await cache.read('current');
    await openStory(
      last is Map
          ? Story.fromJson(Map<String, dynamic>.from(last))
          : samples.first,
    );
  }

  Future<void> _saveSettings() => cache.write('settings', {
        'voice': voiceId,
        'speed': speed,
        'font': fontSize,
        'dark': darkMode,
        'device': forceDeviceVoice,
        'buildUp': buildUp,
        'wait': waitMode.name,
        'modelsV': 3,
        'textModel': api.textModel,
        'ttsModel': api.ttsModel,
      });

  Future<void> openStory(Story next) async {
    final parsed = parsePassage(next.text);
    if (parsed.sentences.isEmpty) {
      _notices.add(const Notice('အင်္ဂလိပ်စာ မတွေ့ပါ'));
      return;
    }
    _newSession();
    story = next;
    passage = parsed;
    _master = null;
    repeatIndex = 0;
    coachIndex = 0;
    donePhrases.clear();
    phrasingFromAi = false;
    _phrasingJob = null;
    _phrases = {
      for (final s in passage.sentences) s.index: heuristicPhrases(s.text)
    };
    _mergePhrasing(_samplePhrasing);
    notifyListeners();

    await cache.write('current', next.toJson());

    // Immediately restore cached AI phrasing from disk (zero network, zero flicker)
    final pKey = LocalCacheService.hashKey(parsed.text, 'phrasing');
    final savedPhrasing = await cache.readPhrasing(pKey);
    if (savedPhrasing != null && identical(parsed, passage)) {
      _mergePhrasing(savedPhrasing);
      phrasingFromAi = true;
      notifyListeners();
    }

    await _refreshCached();
    if (tab == 1 && !phrasingFromAi && aiOnline) {
      unawaited(ensurePhrasing());
    }
  }

  Future<void> addText(String text, {String? customTitle}) async {
    final clean = text.trim();
    if (!RegExp('[A-Za-z]').hasMatch(clean)) {
      _notices.add(const Notice('အင်္ဂလိပ်စာ မတွေ့ပါ'));
      return;
    }
    final words = clean.split(RegExp(r'\s+'));
    final preferred = (customTitle ?? '').trim();
    final title = preferred.isNotEmpty
        ? preferred
        : '${words.take(4).join(' ')}${words.length > 4 ? '…' : ''}';
    final item = Story(
      id: LocalCacheService.hashKey(clean, 'story'),
      title: title,
      level: '',
      text: clean,
    );
    saved = [item, ...saved.where((s) => s.id != item.id)].take(30).toList();
    await cache.write('stories', [for (final s in saved) s.toJson()]);
    await openStory(item);
  }

  Future<void> removeStory(Story item) async {
    saved = saved.where((s) => s.id != item.id).toList();
    notifyListeners();
    await cache.write('stories', [for (final s in saved) s.toJson()]);
  }

  Future<bool> hasOfflineAudio(Story s) async =>
      await engine.cached(parsePassage(s.text), voice) != null;

  /// Extracts English reading text from a cropped photo and returns an
  /// [OcrResult] for quick parent verification before saving & speaking.
  Future<OcrResult?> extractImageForReview(
    String path,
    String? mimeType,
  ) async {
    if (busyMessage != null) return null;
    _newSession();
    busyMessage = aiOnline
        ? '✨ AI ဖြင့် စာရွက်ကို တိတိကျကျ ဖတ်နေပါတယ်...'
        : '📷 စာရွက်ဖတ်နေပါတယ်...';
    notifyListeners();
    try {
      OcrResult result;
      if (!aiOnline) {
        result = await recognizeOffline(path);
      } else {
        try {
          final lower = path.toLowerCase();
          final type = mimeType ??
              (lower.endsWith('.png')
                  ? 'image/png'
                  : lower.endsWith('.webp')
                      ? 'image/webp'
                      : 'image/jpeg');
          result =
              await api.extractPassage(await File(path).readAsBytes(), type);
        } on ApiException catch (e) {
          if (!e.isNetwork) rethrow;
          result = await recognizeOffline(path);
        }
      }
      if (!RegExp('[A-Za-z]').hasMatch(result.passage)) {
        _notices.add(const Notice('ဓာတ်ပုံထဲမှာ အင်္ဂလိပ်စာ မတွေ့ပါ'));
        return null;
      }
      return result;
    } on ApiException catch (e) {
      _notices.add(Notice(e.messageMm));
      return null;
    } catch (_) {
      _notices.add(const Notice('ဓာတ်ပုံ ဖတ်မရပါ။ ပိုကြည်အောင် ရိုက်စမ်းပါ'));
      return null;
    } finally {
      busyMessage = null;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- settings

  Future<void> setVoice(String id) async {
    if (id == voiceId) return;
    _newSession();
    voiceId = id;
    _master = null;
    notifyListeners();
    await _saveSettings();
    await _refreshCached();
  }

  void setSpeed(double value) {
    speed = (value.clamp(0.6, 1.8) * 20).round() / 20;
    notifyListeners();
    unawaited(engine.setSpeed(speed));
    unawaited(_saveSettings());
  }

  void setFontSize(double value) {
    fontSize = value.clamp(18, 30);
    notifyListeners();
    unawaited(_saveSettings());
  }

  void toggleDarkMode() {
    darkMode = !darkMode;
    notifyListeners();
    unawaited(_saveSettings());
  }

  void setWaitMode(WaitMode mode) {
    waitMode = mode;
    notifyListeners();
    unawaited(_saveSettings());
  }

  void setBuildUp(bool value) {
    stopAll();
    final sentence = steps.isEmpty ? 0 : steps[coachIndex].sentence;
    buildUp = value;
    donePhrases.clear();
    _rebuildSteps();
    coachIndex = _firstStepOf(sentence);
    notifyListeners();
    unawaited(_saveSettings());
  }

  Future<void> saveSettings({
    required String apiKey,
    required bool deviceVoice,
    required bool dark,
    required String textModel,
    required String ttsModel,
  }) async {
    _newSession();
    api.apiKey = apiKey.trim();
    api.textModel = Models.normalizeText(textModel);
    api.ttsModel = Models.normalizeTts(ttsModel);
    forceDeviceVoice = deviceVoice;
    engine.local = !aiOnline;
    _localFailed = false;
    darkMode = dark;
    _master = null;
    notifyListeners();
    await cache.writeApiKey(api.apiKey);
    await _saveSettings();
    await _refreshCached();
    if (tab == 1 && aiOnline && !phrasingFromAi) {
      unawaited(ensurePhrasing());
    }
  }

  Future<void> clearAudioCache() async {
    _newSession();
    _master = null;
    await cache.clearAudio();
    notifyListeners();
  }

  void setTab(int value) {
    if (value == tab) return;
    stopAll();
    tab = value;
    notifyListeners();
    if (value == 1 && !phrasingFromAi && aiOnline) {
      unawaited(ensurePhrasing());
    }
  }

  // ---------------------------------------------------------------- phrasing

  void _rebuildSteps() {
    steps = [
      for (final s in passage.sentences) ...[
        for (var i = 0; i < phrasesOf(s.index).length; i++)
          CoachStep(
            sentence: s.index,
            phraseIndex: i,
            phrases: phrasesOf(s.index),
          ),
        if (buildUp && phrasesOf(s.index).length > 1)
          CoachStep(
            sentence: s.index,
            phraseIndex: -1,
            phrases: phrasesOf(s.index),
          ),
      ]
    ];
    if (coachIndex >= steps.length) coachIndex = 0;
  }

  int _firstStepOf(int sentence) {
    final i = steps.indexWhere((s) => s.sentence == sentence);
    return i < 0 ? 0 : i;
  }

  void _mergePhrasing(dynamic json) {
    try {
      final rawSentences = (json as Map)['sentences'] as List;
      final byKey = <String, List<Phrase>>{};
      for (final s in rawSentences) {
        final phrases = [
          for (final p in (s as Map)['phrases'] as List)
            Phrase.fromJson(Map<String, dynamic>.from(p as Map))
        ];
        final key = alnumKey('${s['text']}');
        if (phrases.isNotEmpty &&
            alnumKey(phrases.map((p) => p.text).join()) == key) {
          byKey[key] = phrases;
        }
      }
      for (final s in passage.sentences) {
        final match = byKey[alnumKey(s.text)];
        if (match != null) _phrases[s.index] = match;
      }
    } catch (_) {
      // Keep existing heuristic phrasing.
    }
    _rebuildSteps();
  }

  Future<void> ensurePhrasing({bool force = false}) {
    if (phrasingFromAi && !force) return Future.value();
    final running = _phrasingJob;
    if (running != null && !force) return running;
    late final Future<void> job;
    job = _fetchPhrasing(passage, force: force).whenComplete(() {
      if (identical(_phrasingJob, job)) {
        _phrasingJob = null;
        notifyListeners();
      }
    });
    _phrasingJob = job;
    notifyListeners();
    return job;
  }

  Future<void> _fetchPhrasing(Passage target, {bool force = false}) async {
    try {
      final key = LocalCacheService.hashKey(target.text, 'phrasing');
      var json = force ? null : await cache.readPhrasing(key);
      if (json == null) {
        if (!aiOnline) return;
        final fresh = await api.analyzePhrasing(
          [for (final s in target.sentences) s.text],
        );
        await cache.writePhrasing(key, fresh);
        json = fresh;
      }
      if (!identical(target, passage) || (tab == 1 && phase != Phase.idle)) {
        return;
      }
      final sentence = steps.isEmpty ? 0 : steps[coachIndex].sentence;
      _mergePhrasing(json);
      phrasingFromAi = true;
      coachIndex = _firstStepOf(sentence);
      donePhrases.clear();
    } on ApiException catch (e) {
      _notices.add(Notice(
        'စကားစု ခွဲမရပါ။ ${e.messageMm}',
        retry: () => unawaited(ensurePhrasing(force: true)),
      ));
    } catch (_) {
      _notices.add(Notice(
        'စကားစု ခွဲမရပါ',
        retry: () => unawaited(ensurePhrasing(force: true)),
      ));
    }
  }

  // ---------------------------------------------------------------- playback

  int _newSession() {
    _session++;
    final wake = _wake;
    _wake = null;
    if (wake != null && !wake.isCompleted) wake.complete();
    unawaited(engine.stop());
    unawaited(device.stop());
    playing = PlayKind.none;
    paused = false;
    activeSentence = null;
    activeParagraph = null;
    progress.value = 0;
    phase = Phase.idle;
    autoAdvancing = false;
    turnWait = null;
    return _session;
  }

  void stopAll() {
    _newSession();
    notifyListeners();
  }

  Future<void> _refreshCached() async {
    if (deviceMode) return;
    final target = passage;
    final found = await engine.cached(target, voice);
    if (found != null && found.key == engine.keyFor(passage, voice)) {
      _master = found;
      unawaited(engine.warmFile(found.path));
      notifyListeners();
    }
  }

  Future<bool> prepareAudio({VoidCallback? retry}) async {
    if (deviceMode) return true;
    final key = engine.keyFor(passage, voice);
    if (_master?.key == key) return true;
    final target = passage;
    final preset = voice;
    if (aiOnline && !phrasingFromAi) unawaited(ensurePhrasing());
    _preparing.add(key);
    notifyListeners();
    try {
      final result = await engine.obtain(target, preset);
      if (result.key != engine.keyFor(passage, voice)) return false;
      _master = result;
      unawaited(engine.warmFile(result.path));
      return true;
    } on ApiException catch (e) {
      _notices.add(Notice(e.messageMm, retry: retry));
      return false;
    } catch (_) {
      if (!aiOnline) {
        _localFailed = true;
        _notices.add(
          const Notice('အသံ model မရလို့ ဖုန်းစနစ်အသံနဲ့ ဖတ်ပါမယ်'),
        );
        return true;
      }
      _notices.add(Notice('အသံ ပြင်ဆင်မရပါ', retry: retry));
      return false;
    } finally {
      _preparing.remove(key);
      notifyListeners();
    }
  }

  void _setActive(int index) {
    if (activeSentence == index) return;
    activeSentence = index;
    activeParagraph = passage.sentences[index].paragraph;
    notifyListeners();
  }

  Future<bool> _speakSentences(
    int session,
    int from,
    int to, {
    double? rate,
  }) async {
    if (deviceMode) {
      for (var i = from; i <= to; i++) {
        if (session != _session) return false;
        _setActive(i);
        progress.value = (i - from) / (to - from + 1);
        final ok = await device.speak(
          passage.sentences[i].text,
          speed: rate ?? speed,
        );
        if (!ok || session != _session) return false;
      }
      progress.value = 1;
      return true;
    }
    final master = _master;
    if (master == null) return false;
    final ranges = master.timeline.sentences;
    final range = TimeRange(ranges[from].startMs, ranges[to].endMs);
    final totalRangeMs = range.durationMs <= 0 ? 1 : range.durationMs;
    _setActive(from);
    final sub = engine.positionMs.listen((ms) {
      if (session != _session) return;
      progress.value = ((ms - range.startMs) / totalRangeMs).clamp(0.0, 1.0);
      for (var i = to; i >= from; i--) {
        if (ms >= ranges[i].startMs + 35) {
          _setActive(i);
          break;
        }
      }
    });
    final ok = await engine.play(
      master.path,
      range: range,
      speed: rate ?? speed,
    );
    unawaited(sub.cancel());
    return ok && session == _session;
  }

  Future<void> _playSpan(PlayKind kind, int from, int to) async {
    final session = _newSession();
    playing = kind;
    notifyListeners();
    final ready = await prepareAudio(
      retry: () => unawaited(_playSpan(kind, from, to)),
    );
    if (session != _session) return;
    final finished = ready && await _speakSentences(session, from, to);
    if (session != _session) return;
    playing = PlayKind.none;
    activeSentence = null;
    activeParagraph = null;
    progress.value = 0;
    if (finished && kind == PlayKind.full) HapticFeedback.mediumImpact();
    notifyListeners();
  }

  /// One-tap play: prepares master audio if needed, then plays immediately.
  Future<void> playAll() =>
      _playSpan(PlayKind.full, 0, passage.sentences.length - 1);

  Future<void> playParagraph(int index) {
    final p = passage.paragraphs[index];
    return _playSpan(
      PlayKind.paragraph,
      p.sentences.first.index,
      p.sentences.last.index,
    );
  }

  Future<void> playSentence(int index) =>
      _playSpan(PlayKind.sentence, index, index);

  void togglePause() {
    if (playing == PlayKind.none) {
      unawaited(playAll());
    } else if (deviceMode) {
      final last = passage.sentences.length - 1;
      if (paused) {
        unawaited(_playSpan(PlayKind.full, activeSentence ?? 0, last));
      } else {
        final at = activeSentence ?? 0;
        _newSession();
        playing = PlayKind.full;
        paused = true;
        activeSentence = at;
        activeParagraph = passage.sentences[at].paragraph;
        notifyListeners();
      }
    } else if (audioStatus == AudioStatus.ready) {
      paused = !paused;
      paused ? unawaited(engine.pause()) : engine.resume();
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- practice

  Future<void> _sleep(Duration d) async {
    final wake = Completer<void>();
    _wake = wake;
    final timer = Timer(d, () {
      if (!wake.isCompleted) wake.complete();
    });
    await wake.future;
    timer.cancel();
  }

  Future<bool> _turn(
    int session,
    Future<bool> Function() listen,
    Duration Function() autoWait,
  ) async {
    phase = Phase.listening;
    notifyListeners();
    final heard = await listen();
    if (session != _session) return false;
    if (!heard) {
      phase = Phase.idle;
      autoAdvancing = false;
      notifyListeners();
      return false;
    }
    await engine.playChime();
    if (session != _session) return false;
    phase = Phase.childTurn;
    turnId++;
    turnWait = switch (waitMode) {
      WaitMode.auto => autoWait(),
      WaitMode.s3 => const Duration(seconds: 3),
      WaitMode.s5 => const Duration(seconds: 5),
      WaitMode.s7 => const Duration(seconds: 7),
      WaitMode.manual => null,
    };
    autoAdvancing = turnWait != null;
    HapticFeedback.lightImpact();
    notifyListeners();
    if (turnWait == null) return false;
    await _sleep(turnWait!);
    return session == _session;
  }

  void _celebrate() {
    phase = Phase.done;
    autoAdvancing = false;
    HapticFeedback.mediumImpact();
    notifyListeners();
  }

  Future<void> startRepeat(int index) async {
    final session = _newSession();
    if (index >= passage.sentences.length) return _celebrate();
    var i = index < 0 ? 0 : index;
    repeatIndex = i;
    phase = Phase.listening;
    notifyListeners();
    final ready =
        await prepareAudio(retry: () => unawaited(startRepeat(index)));
    if (session != _session) return;
    if (!ready) return stopAll();

    while (i < passage.sentences.length) {
      repeatIndex = i;
      var spokenMs = passage.sentences[i].text.length * 75;
      final next = await _turn(
        session,
        () {
          spokenMs = _master?.timeline.sentences[i].durationMs ?? spokenMs;
          return _speakSentences(session, i, i);
        },
        () {
          final ms = (spokenMs / speed) * 1.35 + 1200;
          return Duration(milliseconds: ms.clamp(2200, 9500).round());
        },
      );
      if (!next) return;
      i++;
    }
    _celebrate();
  }

  Future<void> startCoach(int index, {double? rate}) async {
    final session = _newSession();
    if (steps.isEmpty) return;
    if (index >= steps.length) return _celebrate();
    var i = index < 0 ? 0 : index;
    coachIndex = i;
    final sentence = steps[i].sentence;
    final before = steps;
    final audio = prepareAudio(
      retry: () => unawaited(startCoach(index, rate: rate)),
    );
    if (aiOnline && !phrasingFromAi) await ensurePhrasing();
    if (session != _session) return;
    if (!identical(before, steps)) i = _firstStepOf(sentence);
    coachIndex = i;
    phase = Phase.listening;
    notifyListeners();
    final ready = await audio;
    if (session != _session) return;
    if (!ready) return stopAll();

    var stepRate = rate;
    while (i < steps.length) {
      coachIndex = i;
      final step = steps[i];
      final useRate = stepRate ?? speed;
      final spoken = step.isBuildUp
          ? passage.sentences[step.sentence].text
          : step.phrase.text;
      var spokenMs = spoken.length * 75;
      final next = await _turn(
        session,
        () async {
          final master = _master;
          if (deviceMode || master == null) {
            return device.speak(spoken, speed: useRate);
          }
          var range = master.timeline.sentences[step.sentence];
          if (!step.isBuildUp) {
            final pcm = await engine.pcmFor(master.path);
            range = alignPhrases(
              master.timeline,
              range,
              [for (final p in step.phrases) p.text],
              pcm: pcm,
            )[step.phraseIndex];
          }
          spokenMs = range.durationMs;
          return engine.play(master.path, range: range, speed: useRate);
        },
        () {
          final ms = (spokenMs / useRate) * 1.45 + 1000;
          return Duration(milliseconds: ms.clamp(2000, 7500).round());
        },
      );
      if (session == _session && phase == Phase.childTurn) donePhrases.add(i);
      if (!next) {
        if (session == _session) notifyListeners();
        return;
      }
      donePhrases.add(i);
      stepRate = null;
      i++;
    }
    _celebrate();
  }

  // ---------------------------------------------------------------- words

  /// Speaks a tapped word using the SAME voice engine as the story (Gemini AI
  /// child voice when API Key is set, or warm offline neural voice otherwise).
  /// Falls back to Android system TTS only if the primary voice fails.
  Future<void> speakWord(String word, {bool slow = false}) async {
    final session = _newSession();
    notifyListeners();
    final rate = slow ? 0.72 : 1.0;
    final preset = voice;
    if (!deviceMode) {
      try {
        final file = await engine.ensureWord(word, preset);
        if (session != _session) return;
        await engine.play(file.path, speed: rate);
        return;
      } catch (_) {
        if (session != _session) return;
      }
    }
    await device.speak(word, speed: rate);
  }

  static String _wordKey(String word, String sentence) =>
      LocalCacheService.hashKey(sentence, 'info|${word.toLowerCase()}');

  Future<WordInfo> lookupWord(String word, String sentence) async {
    final own = _words['own|${word.toLowerCase()}'];
    if (own is Map) return WordInfo.fromJson(Map<String, dynamic>.from(own));
    final key = _wordKey(word, sentence);
    final hit = _words[key];
    if (hit is Map) return WordInfo.fromJson(Map<String, dynamic>.from(hit));
    final local = _glossary.lookup(word);
    if (aiOnline) {
      try {
        final info = await api.lookupWord(word, sentence);
        _words[key] = info.toJson();
        await cache.write('words', _words);
        return info;
      } on ApiException {
        if (local == null) rethrow;
      }
    }
    if (local != null) return local;
    throw const ApiException(
      'ဒီစကားလုံး စာရင်းထဲ မရှိသေးပါ။ အောက်မှာ အဓိပ္ပာယ် ထည့်သိမ်းနိုင်ပါတယ်',
    );
  }

  Future<void> saveOwnMeaning(String word, String meaning) async {
    _words['own|${word.toLowerCase()}'] =
        WordInfo(word: word, meaningMm: meaning.trim()).toJson();
    await cache.write('words', _words);
  }

  @override
  void dispose() {
    _newSession();
    engine.dispose();
    api.dispose();
    progress.dispose();
    _notices.close();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
