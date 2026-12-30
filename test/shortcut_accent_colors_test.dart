import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/constants/explore_services.dart';

void main() {
  group('home shortcut accent colors', () {
    test('default shortcuts each keep a distinct accent color', () {
      final colors = kDefaultHomeServiceIds
          .map((id) => findExploreServiceById(id)!.color)
          .toSet();
      expect(colors.length, kDefaultHomeServiceIds.length);
    });

    test('known shortcuts keep their original palette', () {
      expect(findExploreServiceById('qibla')!.color, const Color(0xFF06B6D4));
      expect(
        findExploreServiceById('mushaf-tajweed')!.color,
        const Color(0xFFD97706),
      );
      expect(
        findExploreServiceById('quran-recitation')!.color,
        const Color(0xFF10B981),
      );
      expect(
        findExploreServiceById('smart-khatmah')!.color,
        const Color(0xFF3B82F6),
      );
      expect(
        findExploreServiceById('islamic-quiz')!.color,
        const Color(0xFFF59E0B),
      );
      expect(findExploreServiceById('tasbeeh')!.color, const Color(0xFF8B5CF6));
      expect(
        findExploreServiceById('sleep-audio')!.color,
        const Color(0xFF6366F1),
      );
      expect(findExploreServiceById('mood-quran')!.color, const Color(0xFFEC4899));
    });
  });
}
