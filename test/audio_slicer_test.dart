import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:readbuddy/core/utils/audio_slicer.dart';

/// Tone bursts separated by silence; [spec] alternates sound and gap, in ms.
Pcm synth(List<int> spec) {
  const rate = 24000;
  final out = <int>[];
  for (var i = 0; i < spec.length; i++) {
    for (var n = 0; n < rate * spec[i] ~/ 1000; n++) {
      out.add(i.isEven
          ? (math.sin(2 * math.pi * 220 * n / rate) * 8000).round()
          : 0);
    }
  }
  return Pcm(Int16List.fromList(out), rate);
}

void main() {
  test('cuts sentences at the pause between them', () {
    final timeline = buildTimeline(
        synth([1000, 400, 1000]), ['One two three.', 'Four five six.']);
    expect(timeline.sentences, hasLength(2));
    expect(timeline.sentences[0].endMs, closeTo(1200, 80));
    expect(timeline.sentences[1].startMs, closeTo(1200, 80));
    expect(timeline.sentences[1].endMs, closeTo(2400, 150));
  });

  test('ranges stay ordered when there are no pauses', () {
    final timeline = buildTimeline(synth([3000]), ['A.', 'B.', 'C.']);
    for (var i = 1; i < 3; i++) {
      expect(timeline.sentences[i].startMs,
          greaterThan(timeline.sentences[i - 1].startMs));
    }
  });

  test('follows a long pause even when text length suggests otherwise', () {
    // A slowly read first sentence, then a quick second one.
    final timeline = buildTimeline(
        synth([2400, 500, 900]), ['Aaaa bbbb cccc.', 'Dddd eeee ffff.']);
    expect(timeline.sentences[0].endMs, closeTo(2690, 80));
  });

  test('prefers the sentence pause over a comma pause', () {
    final timeline = buildTimeline(synth([700, 180, 700, 550, 1400]),
        ['Well, here we are.', 'Now we can go home.']);
    expect(timeline.sentences[0].endMs, closeTo(1895, 100));
  });

  test('later sentences do not drift', () {
    final timeline = buildTimeline(
        synth([2000, 450, 600, 450, 600, 450, 600]),
        ['One two three.', 'One two three.', 'One two three.', 'One two.']);
    expect(timeline.sentences[1].startMs, closeTo(2195, 100));
    expect(timeline.sentences[2].startMs, closeTo(3245, 100));
    expect(timeline.sentences[3].startMs, closeTo(4295, 100));
  });

  test('WAV survives a round trip', () {
    final pcm = synth([200]);
    final back = decodeAudio(encodeWav(pcm));
    expect(back.sampleRate, 24000);
    expect(back.samples, pcm.samples);
  });

  test('paragraph chunks are joined with a gap', () {
    final joined = concatPcm([synth([100]), synth([100])]);
    expect(joined.durationMs, 500);
  });
}
