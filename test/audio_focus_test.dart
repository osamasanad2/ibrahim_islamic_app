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

  test('exclusive lock stops others and refuses playback claims', () async {
    var surahPlaying = true;
    await AudioFocus().claim('quran-surah', () => surahPlaying = false);
    final locked = await AudioFocus().claimExclusive('recitation', () async {});
    expect(locked, isTrue);
    expect(surahPlaying, isFalse);
    expect(AudioFocus().exclusiveOwner, 'recitation');

    // Notification-handler style claim during recitation is refused.
    var played = false;
    final granted =
        await AudioFocus().claim('quran-surah', () => surahPlaying = false);
    if (granted) played = true;
    expect(granted, isFalse);
    expect(played, isFalse);
    expect(AudioFocus().activeOwner, 'recitation');

    // A second exclusive claim by another owner is refused too.
    expect(await AudioFocus().claimExclusive('other', () {}), isFalse);

    // Releasing ordinary focus does not drop the exclusive lock.
    AudioFocus().release('recitation');
    expect(AudioFocus().isExclusiveHeld, isTrue);

    AudioFocus().releaseExclusive('recitation');
    expect(AudioFocus().isExclusiveHeld, isFalse);
    expect(
      await AudioFocus().claim('quran-surah', () => surahPlaying = false),
      isTrue,
    );
  });

  test('release only clears the holding owner', () async {
    await AudioFocus().claim('quran-loop', () {});
    AudioFocus().release('adhan-preview');
    expect(AudioFocus().activeOwner, 'quran-loop');
    AudioFocus().release('quran-loop');
    expect(AudioFocus().activeOwner, isNull);
  });
}
