import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/features/quran_loop/quran_loop_screen.dart';

void main() {
  group('repeatNextStep', () {
    test('repeats same ayah until required count', () {
      expect(
        repeatNextStep(
          currentRepeat: 1,
          repeatPerAyah: 2,
          currentIndex: 0,
          rangeLength: 1,
          hasNextAyahInSurah: true,
        ),
        RepeatStep.repeatSame,
      );
    });

    test('after required repeats continues to next ayah in range', () {
      expect(
        repeatNextStep(
          currentRepeat: 2,
          repeatPerAyah: 2,
          currentIndex: 0,
          rangeLength: 3,
          hasNextAyahInSurah: true,
        ),
        RepeatStep.nextInRange,
      );
    });

    test('single-ayah range expands sequentially to next surah ayah', () {
      expect(
        repeatNextStep(
          currentRepeat: 2,
          repeatPerAyah: 2,
          currentIndex: 0,
          rangeLength: 1,
          hasNextAyahInSurah: true,
        ),
        RepeatStep.expandToNextAyah,
      );
    });

    test('finishes at last ayah of surah', () {
      expect(
        repeatNextStep(
          currentRepeat: 2,
          repeatPerAyah: 2,
          currentIndex: 0,
          rangeLength: 1,
          hasNextAyahInSurah: false,
        ),
        RepeatStep.finished,
      );
    });
  });
}
