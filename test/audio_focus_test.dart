import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/audio_focus.dart';

void main() {
  setUp(() => AudioFocus().resetForTest());

  test('claiming focus pauses the previously playing owner', () async {
    var surahPlaying = true;
    var ayahPlaying = false;
    await AudioFocus().claim('quran-surah', () => surahPlaying = false);
    ayahPlaying = true;
    await AudioFocus().claim('mushaf-ayah', () => ayahPlaying = false);
    expect(surahPlaying, isFalse);
    expect(ayahPlaying, isTrue);
    expect(AudioFocus().activeOwner, 'mushaf-ayah');
  });

  test('re-claiming by same owner does not stop itself', () async {
    var stops = 0;
    await AudioFocus().claim('azkar-tts', () => stops++);
    await AudioFocus().claim('azkar-tts', () => stops++);
    expect(stops, 0);
  });

  test('a failing stopper does not block new playback', () async {
    await AudioFocus().claim('broken', () => throw StateError('x'));
    await AudioFocus().claim('sleep-audio', () {});
    expect(AudioFocus().activeOwner, 'sleep-audio');
  });

  test('release only clears the holding owner', () async {
    await AudioFocus().claim('quran-loop', () {});
    AudioFocus().release('adhan-preview');
    expect(AudioFocus().activeOwner, 'quran-loop');
    AudioFocus().release('quran-loop');
    expect(AudioFocus().activeOwner, isNull);
  });
}
