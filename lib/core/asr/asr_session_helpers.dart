import 'dart:math' as math;
import 'dart:typed_data';

import '../../features/quran_recitation/recitation_diff_service.dart';

/// دوال نقية لضبط جلسة التفريغ، منفصلة عن sherpa-onnx حتى تُختبر
/// دون مكتبات أصلية. لا يصل النص المتوقع إلى أي منها.
class AsrSessionHelpers {
  /// خيوط الاستدلال: نصف الأنوية بين 2 و4، حتى لا تخنق الواجهة
  /// ولا تحرق البطارية على أجهزة كثيرة الأنوية.
  static int numThreadsFor(int processors) =>
      math.max(2, math.min(4, processors ~/ 2));

  /// فاصل الفك التكيفي: ثانية أساسًا، وإن كان الفك بطيئًا على
  /// الجهاز فالفاصل = زمن الفك × 1.2 بسقف 5 ثوانٍ، فلا يتراكم
  /// عمل متأخر أبدًا (الأحدث يفوز دائمًا لأن الفك متزامن).
  static int adaptiveIntervalMs(int lastDecodeMs) {
    if (lastDecodeMs <= 0) return 1000;
    final scaled = (lastDecodeMs * 1.2).round();
    return math.max(1000, math.min(5000, scaled));
  }

  /// جذر متوسط مربعات مقطع PCM16 محوّل إلى Float32 في [-1, 1].
  static double rms(Float32List samples, [int start = 0, int? end]) {
    final stop = end ?? samples.length;
    if (stop <= start) return 0;
    var sum = 0.0;
    for (var i = start; i < stop; i++) {
      sum += samples[i] * samples[i];
    }
    return math.sqrt(sum / (stop - start));
  }

  /// عتبة اعتبار المقطع كلامًا لا صمتًا/ضجيج غرفة خفيفًا.
  static const double speechRmsThreshold = 0.012;

  /// دمج نص مثبّت مع نص نافذة جديدة متداخلة صوتيًا: تُحذف أطول
  /// بداية من الجديد تطابق نهاية المثبّت (حتى 6 كلمات، بمطابقة
  /// مطبّعة) حتى لا تتكرر كلمات منطقة التداخل.
  static String mergeTranscripts(String locked, String windowText) {
    final lockedWords = _words(locked);
    final windowWords = _words(windowText);
    if (lockedWords.isEmpty) return windowWords.join(' ');
    if (windowWords.isEmpty) return lockedWords.join(' ');
    final maxOverlap = math.min(
      6,
      math.min(lockedWords.length, windowWords.length),
    );
    var overlap = 0;
    for (var k = maxOverlap; k >= 1; k--) {
      var matches = true;
      for (var i = 0; i < k; i++) {
        final a = lockedWords[lockedWords.length - k + i];
        final b = windowWords[i];
        if (RecitationDiffService.normalizeArabic(a) !=
            RecitationDiffService.normalizeArabic(b)) {
          matches = false;
          break;
        }
      }
      if (matches) {
        overlap = k;
        break;
      }
    }
    return [...lockedWords, ...windowWords.skip(overlap)].join(' ');
  }

  /// النص القابل للتثبيت عند امتلاء النافذة: الكل عدا آخر كلمتين،
  /// لأنهما قد تُنقَّحا مع صوت التداخل في النافذة التالية.
  static String lockablePrefix(String fullText) {
    final words = _words(fullText);
    if (words.length <= 2) return '';
    return words.sublist(0, words.length - 2).join(' ');
  }

  static List<String> _words(String text) =>
      text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
}
