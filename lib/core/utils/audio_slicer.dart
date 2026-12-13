import 'dart:math' as math;
import 'dart:typed_data';

import '../../data/models/models.dart';

/// 16-bit mono PCM.
class Pcm {
  const Pcm(this.samples, this.sampleRate);
  final Int16List samples;
  final int sampleRate;
  int get durationMs => samples.length * 1000 ~/ sampleRate;
}

/// Accepts a RIFF/WAVE file or headerless little-endian 16-bit PCM.
Pcm decodeAudio(Uint8List bytes, {int rawSampleRate = 24000}) {
  var rate = rawSampleRate;
  var channels = 1;
  var offset = 0;
  var length = bytes.length;
  final view = ByteData.sublistView(bytes);
  String tag(int at) => String.fromCharCodes(bytes, at, at + 4);

  if (bytes.length > 44 && tag(0) == 'RIFF' && tag(8) == 'WAVE') {
    var at = 12;
    while (at + 8 <= bytes.length) {
      final size = view.getUint32(at + 4, Endian.little);
      if (tag(at) == 'fmt ') {
        channels = view.getUint16(at + 10, Endian.little);
        rate = view.getUint32(at + 12, Endian.little);
        if (view.getUint16(at + 22, Endian.little) != 16) {
          throw const FormatException('Only 16-bit PCM is supported');
        }
      } else if (tag(at) == 'data') {
        offset = at + 8;
        length = math.min(size, bytes.length - offset);
        break;
      }
      at += 8 + size + (size & 1);
    }
  }

  final frames = length ~/ (2 * channels);
  final out = Int16List(frames);
  for (var i = 0; i < frames; i++) {
    out[i] = view.getInt16(offset + i * 2 * channels, Endian.little);
  }
  return Pcm(out, rate);
}

Uint8List encodeWav(Pcm pcm) {
  final dataLength = pcm.samples.length * 2;
  final bytes = Uint8List(44 + dataLength);
  final view = ByteData.sublistView(bytes);
  void tag(int at, String s) => bytes.setAll(at, s.codeUnits);
  tag(0, 'RIFF');
  view.setUint32(4, 36 + dataLength, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little);
  view.setUint16(22, 1, Endian.little);
  view.setUint32(24, pcm.sampleRate, Endian.little);
  view.setUint32(28, pcm.sampleRate * 2, Endian.little);
  view.setUint16(32, 2, Endian.little);
  view.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  view.setUint32(40, dataLength, Endian.little);
  for (var i = 0; i < pcm.samples.length; i++) {
    view.setInt16(44 + i * 2, pcm.samples[i], Endian.little);
  }
  return bytes;
}

/// Extracts a sample-accurate slice from [pcm] with smooth cosine fade-in/out
/// and clean trailing silence so ExoPlayer never clips ending consonants or pops.
Uint8List slicePcmToWav(
  Pcm pcm,
  int startMs,
  int endMs, {
  int fadeInMs = 10,
  int fadeOutMs = 18,
  int tailSilenceMs = 80,
}) {
  final total = pcm.samples.length;
  final s0 = (startMs * pcm.sampleRate ~/ 1000).clamp(0, total);
  final s1 = (endMs * pcm.sampleRate ~/ 1000).clamp(s0, total);
  final bodyLen = math.max(1, s1 - s0);
  final tailLen = tailSilenceMs * pcm.sampleRate ~/ 1000;
  final out = Int16List(bodyLen + tailLen);

  final fadeIn = math.min(fadeInMs * pcm.sampleRate ~/ 1000, bodyLen ~/ 3);
  final fadeOut = math.min(fadeOutMs * pcm.sampleRate ~/ 1000, bodyLen ~/ 3);

  for (var i = 0; i < bodyLen && (s0 + i) < total; i++) {
    var sample = pcm.samples[s0 + i].toDouble();
    if (fadeIn > 0 && i < fadeIn) {
      final gain = 0.5 * (1.0 - math.cos(math.pi * i / fadeIn));
      sample *= gain;
    } else if (fadeOut > 0 && i >= bodyLen - fadeOut) {
      final rem = bodyLen - 1 - i;
      final gain = 0.5 * (1.0 - math.cos(math.pi * rem / fadeOut));
      sample *= gain;
    }
    out[i] = sample.round().clamp(-32768, 32767);
  }
  return encodeWav(Pcm(out, pcm.sampleRate));
}

Pcm concatPcm(List<Pcm> parts, {int gapMs = 300}) {
  final rate = parts.first.sampleRate;
  final gap = rate * gapMs ~/ 1000;
  var total = gap * (parts.length - 1);
  for (final p in parts) {
    total += p.samples.length;
  }
  final out = Int16List(total);
  var at = 0;
  for (final p in parts) {
    out.setAll(at, p.samples);
    at += p.samples.length + gap;
  }
  return Pcm(out, rate);
}

/// Joins one recording per sentence with natural gaps and exact boundaries.
(Pcm, AudioTimeline) joinSentences(List<Pcm> parts, List<int> paragraphs) {
  final rate = parts.first.sampleRate;
  final starts = <int>[];
  var total = 0;
  for (var i = 0; i < parts.length; i++) {
    if (i > 0) {
      total +=
          rate * (paragraphs[i] == paragraphs[i - 1] ? 320 : 620) ~/ 1000;
    }
    starts.add(total);
    total += parts[i].samples.length;
  }
  final samples = Int16List(total);
  for (var i = 0; i < parts.length; i++) {
    samples.setAll(starts[i], parts[i].samples);
  }
  final pcm = Pcm(samples, rate);
  int ms(int sample) => sample * 1000 ~/ rate;
  final ranges = [
    for (var i = 0; i < parts.length; i++)
      TimeRange(
        math.max(0, ms(starts[i]) - 25),
        math.min(pcm.durationMs, ms(starts[i] + parts[i].samples.length) + 45),
      )
  ];
  return (
    pcm,
    AudioTimeline(pcm.durationMs, ranges, scanSilence(pcm).valleys)
  );
}

/// Gentle two-tone C6 -> E6 "your turn" chime.
Uint8List buildChimeWav() {
  const rate = 24000;
  final samples = Int16List(rate * 340 ~/ 1000);
  const notes = [1046.5, 1318.5];
  for (var n = 0; n < notes.length; n++) {
    final from = rate * n * 100 ~/ 1000;
    final count = rate * 220 ~/ 1000;
    for (var i = 0; i < count && from + i < samples.length; i++) {
      final t = i / rate;
      final attack = math.min(1.0, t / 0.015);
      final decay = math.exp(-t * 16);
      final v = math.sin(2 * math.pi * notes[n] * t) * attack * decay * 7000;
      samples[from + i] = (samples[from + i] + v.round()).clamp(-32768, 32767);
    }
  }
  return encodeWav(Pcm(samples, rate));
}

class SilenceScan {
  const SilenceScan(this.valleys, this.voiceStartMs, this.voiceEndMs);
  final List<Valley> valleys;
  final int voiceStartMs;
  final int voiceEndMs;
}

/// RMS over 20 ms frames against an adaptive noise floor (captures micro-pauses
/// down to 40 ms for accurate inter-word phrase cuts).
SilenceScan scanSilence(Pcm pcm, {int minGapMs = 40}) {
  const frameMs = 20;
  final size = pcm.sampleRate * frameMs ~/ 1000;
  final count = pcm.samples.length ~/ size;
  if (count == 0) return SilenceScan(const [], 0, pcm.durationMs);

  final rms = Float64List(count);
  for (var f = 0; f < count; f++) {
    var sum = 0.0;
    for (var i = f * size; i < (f + 1) * size; i++) {
      final v = pcm.samples[i].toDouble();
      sum += v * v;
    }
    rms[f] = math.sqrt(sum / size);
  }
  final sorted = Float64List.fromList(rms)..sort();
  final floor = sorted[count ~/ 10];
  final peak = sorted[((count - 1) * 0.98).round()];
  final threshold = math.max(peak * 0.05, math.min(floor * 2.5, peak * 0.15));

  var first = 0;
  while (first < count - 1 && rms[first] < threshold) {
    first++;
  }
  var last = count - 1;
  while (last > first && rms[last] < threshold) {
    last--;
  }

  final valleys = <Valley>[];
  var start = -1;
  for (var f = first; f <= last; f++) {
    if (rms[f] < threshold) {
      if (start < 0) start = f;
    } else if (start >= 0) {
      final ms = (f - start) * frameMs;
      if (ms >= minGapMs) {
        valleys.add(Valley((start + f) * frameMs ~/ 2, ms));
      }
      start = -1;
    }
  }
  return SilenceScan(valleys, first * frameMs, (last + 1) * frameMs);
}

int textWeight(String text) =>
    math.max(4, text.replaceAll(RegExp(r'\s+'), ' ').trim().length + 3);

class _Cut {
  const _Cut(this.ms, this.speechMs, this.reward);
  final int ms;
  final double speechMs;
  final double reward;
}

/// Global DP alignment: picks all cuts jointly so spoken-time proportions
/// match text length while snapping to natural silence valleys.
List<TimeRange> alignRanges({
  required List<int> weights,
  required int startMs,
  required int endMs,
  required List<Valley> valleys,
  int minGapMs = 160,
}) {
  if (weights.isEmpty) return const [];
  final pauses = [
    for (final v in valleys)
      if (v.midMs > startMs && v.midMs < endMs) v
  ];

  double speechAt(int ms) {
    var quiet = 0.0;
    for (final v in pauses) {
      final from = v.midMs - v.lengthMs / 2;
      if (from >= ms) break;
      quiet += math.min(v.lengthMs.toDouble(), ms - from);
    }
    return ms - startMs - quiet;
  }

  final candidates = <_Cut>[
    for (final v in pauses)
      if (v.lengthMs >= minGapMs)
        _Cut(v.midMs, speechAt(v.midMs), 0.6 * math.min(v.lengthMs, 900)),
  ];
  final step = math.max(100, (endMs - startMs) ~/ 500);
  for (var ms = startMs + step; ms < endMs; ms += step) {
    candidates.add(_Cut(ms, speechAt(ms), -1500));
  }
  candidates.sort((a, b) => a.ms.compareTo(b.ms));

  final first = _Cut(startMs, 0, 0);
  final last = _Cut(endMs, speechAt(endMs), 0);
  final total = weights.fold<int>(0, (a, b) => a + b);
  double cost(_Cut a, _Cut b, int piece) {
    final expected = last.speechMs * weights[piece] / total;
    final error = b.speechMs - a.speechMs - expected;
    return error * error / (expected + 400);
  }

  final n = candidates.length;
  final pieces = weights.length;
  final from = List.generate(pieces, (_) => List<int>.filled(n, -1));
  var previous = List<double>.filled(n, double.infinity);
  for (var j = 0; j < n; j++) {
    if (pieces > 1) {
      previous[j] = cost(first, candidates[j], 0) - candidates[j].reward;
    }
  }
  for (var k = 1; k < pieces - 1; k++) {
    final current = List<double>.filled(n, double.infinity);
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < j; i++) {
        if (candidates[j].ms - candidates[i].ms < 150) continue;
        final value = previous[i] +
            cost(candidates[i], candidates[j], k) -
            candidates[j].reward;
        if (value < current[j]) {
          current[j] = value;
          from[k][j] = i;
        }
      }
    }
    previous = current;
  }

  var best = -1;
  var bestValue = double.infinity;
  if (pieces > 1) {
    for (var i = 0; i < n; i++) {
      final value = previous[i] + cost(candidates[i], last, pieces - 1);
      if (value < bestValue) {
        bestValue = value;
        best = i;
      }
    }
  }

  final cuts = List<int>.filled(pieces + 1, endMs);
  cuts[0] = startMs;
  if (best >= 0) {
    for (var k = pieces - 1; k >= 1; k--) {
      cuts[k] = candidates[best].ms;
      if (k > 1) best = from[k - 1][best];
    }
  } else {
    var acc = 0;
    for (var i = 0; i < pieces - 1; i++) {
      acc += weights[i];
      cuts[i + 1] = startMs + (endMs - startMs) * acc ~/ total;
    }
  }
  return [
    for (var i = 0; i < pieces; i++)
      TimeRange(
        math.max(startMs, cuts[i] - 30),
        math.min(endMs, cuts[i + 1] + 55),
      )
  ];
}

/// Finds the lowest-energy 10 ms frame near [targetMs] within [windowMs] so
/// phrase cuts snap cleanly between words instead of chopping a vowel.
int _snapToLowEnergy(
  Pcm pcm,
  int targetMs,
  int minMs,
  int maxMs, {
  int windowMs = 200,
}) {
  final lo = math.max(minMs, targetMs - windowMs);
  final hi = math.min(maxMs, targetMs + windowMs);
  if (hi - lo < 20) return targetMs;

  const frameMs = 10;
  final frameSamples = math.max(1, pcm.sampleRate * frameMs ~/ 1000);
  var bestMs = targetMs;
  var bestEnergy = double.infinity;

  for (var ms = lo; ms <= hi; ms += frameMs) {
    final s0 = (ms * pcm.sampleRate ~/ 1000).clamp(0, pcm.samples.length - 1);
    final s1 = math.min(pcm.samples.length, s0 + frameSamples);
    if (s1 <= s0) continue;
    var sum = 0.0;
    for (var i = s0; i < s1; i++) {
      final v = pcm.samples[i].toDouble();
      sum += v * v;
    }
    final energy = sum / (s1 - s0);
    final distPenalty = 1.0 + ((ms - targetMs).abs() / (windowMs * 4.0));
    final score = energy * distPenalty;
    if (score < bestEnergy) {
      bestEnergy = score;
      bestMs = ms;
    }
  }
  return bestMs;
}

AudioTimeline buildTimeline(Pcm pcm, List<String> sentences) {
  final scan = scanSilence(pcm);
  final ranges = alignRanges(
    weights: [for (final s in sentences) textWeight(s)],
    startMs: math.max(0, scan.voiceStartMs - 60),
    endMs: math.min(pcm.durationMs, scan.voiceEndMs + 120),
    valleys: scan.valleys,
  );
  return AudioTimeline(pcm.durationMs, ranges, scan.valleys);
}

List<TimeRange> alignPhrases(
  AudioTimeline timeline,
  TimeRange sentence,
  List<String> phrases, {
  Pcm? pcm,
}) {
  final base = alignRanges(
    weights: [for (final p in phrases) textWeight(p)],
    startMs: sentence.startMs,
    endMs: sentence.endMs,
    valleys: timeline.valleys,
    minGapMs: 40,
  );
  if (pcm == null || base.length <= 1) return base;

  final cuts = <int>[sentence.startMs];
  for (var i = 0; i < base.length - 1; i++) {
    final rough = ((base[i].endMs - 55) + (base[i + 1].startMs + 30)) ~/ 2;
    final snapped = _snapToLowEnergy(
      pcm,
      rough,
      cuts.last + 140,
      sentence.endMs - 140,
    );
    cuts.add(snapped);
  }
  cuts.add(sentence.endMs);

  return [
    for (var i = 0; i < base.length; i++)
      TimeRange(
        math.max(sentence.startMs, cuts[i] - 30),
        math.min(sentence.endMs, cuts[i + 1] + 60),
      )
  ];
}
