import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/media_notification.dart';
import 'package:ibrahim/core/utils/quran_audio.dart';

void main() {
  group('عناوين السور في إشعار الوسائط', () {
    test('كل السور 1..114 لها اسم', () {
      expect(kSurahNamesArabic.length, 114);
      for (var i = 1; i <= 114; i++) {
        expect(kSurahNamesArabic[i], isNotEmpty, reason: 'سورة $i');
      }
    });

    test('العنوان بصيغة «سورة …» وخارج النطاق عنوان عام', () {
      expect(surahMediaTitle(1), 'سورة الفاتحة');
      expect(surahMediaTitle(114), 'سورة الناس');
      expect(surahMediaTitle(null), 'القرآن الكريم');
      expect(surahMediaTitle(0), 'القرآن الكريم');
      expect(surahMediaTitle(115), 'القرآن الكريم');
    });
  });

  group('التالي/السابق من الإشعار', () {
    test('تنقل عادي والالتفاف عند الطرفين', () {
      expect(nextSurahNumber(1), 2);
      expect(nextSurahNumber(114), 1);
      expect(nextSurahNumber(null), 1);
      expect(previousSurahNumber(2), 1);
      expect(previousSurahNumber(1), 114);
      expect(previousSurahNumber(null), 114);
    });
  });

  group('أزرار التحكم', () {
    test('أثناء التشغيل: سابق/إيقاف مؤقت/التالي/إيقاف كامل', () {
      final controls = buildMediaControls(playing: true);
      expect(controls.length, 4);
      expect(controls[0], MediaControl.skipToPrevious);
      expect(controls[1], MediaControl.pause);
      expect(controls[2], MediaControl.skipToNext);
      expect(controls[3], MediaControl.stop);
    });

    test('أثناء الإيقاف المؤقت يظهر زر التشغيل في نفس الموضع', () {
      final controls = buildMediaControls(playing: false);
      expect(controls[1], MediaControl.play);
    });

    test('إجراءات النظام تشمل السحب على شريط التقدم', () {
      expect(kMediaSystemActions, contains(MediaAction.seek));
      expect(kMediaSystemActions, contains(MediaAction.skipToNext));
      expect(kMediaSystemActions, contains(MediaAction.skipToPrevious));
      expect(kMediaSystemActions, contains(MediaAction.play));
      expect(kMediaSystemActions, contains(MediaAction.pause));
      expect(kMediaSystemActions, contains(MediaAction.stop));
    });
  });

  group('عنصر الوسائط', () {
    test('يحمل العنوان والقارئ والصورة والمدة', () {
      final item = buildQuranMediaItem(
        id: 'https://example.com/002.mp3',
        title: 'سورة البقرة',
        artist: 'مشاري العفاسي',
        artUri: Uri.parse('https://example.com/reciter.jpg'),
        duration: const Duration(hours: 2),
      );
      expect(item.title, 'سورة البقرة');
      expect(item.artist, 'مشاري العفاسي');
      expect(item.album, kQuranAlbum);
      expect(item.artUri.toString(), 'https://example.com/reciter.jpg');
      expect(item.duration, const Duration(hours: 2));
    });

    test('عناوين فارغة لا تصل الإشعار', () {
      final item = buildQuranMediaItem(id: 'x', title: ' ', artist: '');
      expect(item.title, 'القرآن الكريم');
      expect(item.artist, 'إبراهيم');
    });
  });

  group('صورة القارئ للإشعار', () {
    test('كود معروف بصورة يعيد رابطها، والمجهول null', () {
      expect(QuranAudio.reciterImageUrl('afs'), isNotNull);
      expect(QuranAudio.reciterImageUrl('no-such-code'), isNull);
    });
  });
}
