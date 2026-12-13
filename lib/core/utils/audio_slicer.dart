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

/// Accepts a RIFF/WAVE file or headerless little-endian PCM.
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

/// RMS over 20 ms frames against an adaptive noise floor.
SilenceScan scanSilence(Pcm pcm, {int minGapMs = 100}) {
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

/// Splits [startMs]..[endMs] in proportion to [weights], snapping each cut to
/// the nearest pause within [windowMs].
List<TimeRange> alignRanges({
  required List<int> weights,
  required int startMs,
  required int endMs,
  required List<Valley> valleys,
  int minGapMs = 160,
  int windowMs = 450,
}) {
  if (weights.isEmpty) return const [];
  final total = weights.fold<int>(0, (a, b) => a + b);
  final cuts = <int>[startMs];
  var acc = 0;
  for (var i = 0; i < weights.length - 1; i++) {
    acc += weights[i];
    final expected = startMs + (endMs - startMs) * acc ~/ total;
    var best = expected;
    var bestDistance = windowMs + 1;
    for (final v in valleys) {
      final distance = (v.midMs - expected).abs();
      if (v.lengthMs >= minGapMs &&
          distance < bestDistance &&
          v.midMs > cuts.last + 150 &&
          v.midMs < endMs) {
        best = v.midMs;
        bestDistance = distance;
      }
    }
    cuts.add(best.clamp(cuts.last, endMs));
  }
  cuts.add(endMs);
  return [
    for (var i = 0; i < weights.length; i++)
      TimeRange(
        math.max(startMs, cuts[i] - 30),
        math.min(endMs, cuts[i + 1] + 40),
      )
  ];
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
        AudioTimeline timeline, TimeRange sentence, List<String> phrases) =>
    alignRanges(
      weights: [for (final p in phrases) textWeight(p)],
      startMs: sentence.startMs,
      endMs: sentence.endMs,
      valleys: timeline.valleys,
      minGapMs: 100,
    );
