import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/asr/asr_session_helpers.dart';
import 'package:ibrahim/features/quran_recitation/alignment/recitation_alignment_engine.dart';
import 'package:ibrahim/features/quran_recitation/recitation_diff_service.dart';

/// حالات ذهبية اصطناعية لضبط التسميع: ضجيج تفريغ فقط يجب أن يعطي
/// صفر أخطاء، وأخطاء حقيقية يجب أن تُكتشف، والبث لا ينبّه مبكرًا.
RecitationAlignmentEngine _fatiha() => RecitationAlignmentEngine(
      [
        'الحمد',
        'لله',
        'رب',
        'العالمين',
        'الرحمن',
        'الرحيم',
        'مالك',
        'يوم',
        'الدين'
      ],
      ayahStarts: {0, 4, 6},
    );

List<AlignmentEvent> _feedAll(
  RecitationAlignmentEngine e,
  List<String> words,
) {
  final events = <AlignmentEvent>[];
  for (final w in words) {
    events.addAll(e.feedWord(w));
  }
  events.addAll(e.flush());
  return events;
}

void _expectNoMistakes(RecitationAlignmentEngine e, List<AlignmentEvent> ev) {
  expect(e.wrongCount, 0, reason: 'wrong');
  expect(e.missingCount, 0, reason: 'missing');
  expect(ev.where((x) => x.isMistake), isEmpty, reason: 'alert events');
}

void main() {
  group('ضجيج تفريغ فقط: صفر أخطاء', () {
    test('التشكيل والهمزات', () {
      final e = _fatiha();
      final ev = _feedAll(e, [
        'الْحَمْدُ',
        'لِلَّهِ',
        'رَبِّ',
        'الْعَالَمِينَ',
        'الرَّحْمَنِ',
        'الرَّحِيمِ',
      ]);
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 6);
    });

    test('ة/ه وى/ي', () {
      final e = RecitationAlignmentEngine(['رحمة', 'هدى', 'للمتقين']);
      final ev = _feedAll(e, ['رحمه', 'هدي', 'للمتقين']);
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 3);
    });

    test('مدمجة: الحمدلله كلمة واحدة لكلمتين', () {
      final e = _fatiha();
      final ev = _feedAll(e, ['الحمدلله', 'رب', 'العالمين']);
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 4);
      expect(e.cursor, 4);
    });

    test('مقسومة: ما لك لكلمة مالك', () {
      final e = RecitationAlignmentEngine(['مالك', 'يوم', 'الدين']);
      final ev = _feedAll(e, ['ما', 'لك', 'يوم', 'الدين']);
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 3);
    });

    test('خلط صوتي: السراط والمغظوب', () {
      final e = RecitationAlignmentEngine(
        ['اهدنا', 'الصراط', 'المستقيم', 'غير', 'المغضوب', 'عليهم'],
      );
      final ev = _feedAll(
        e,
        ['اهدنا', 'السراط', 'المستقيم', 'غير', 'المغظوب', 'عليهم'],
      );
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 6);
    });

    test('تردد وإعادة كلمة ثم إكمال', () {
      final e = _fatiha();
      final ev = _feedAll(
        e,
        ['الحمد', 'الحمد', 'لله', 'رب', 'رب', 'العالمين'],
      );
      _expectNoMistakes(e, ev);
      expect(e.repeatedCount, 2);
      expect(e.accuracy, 100);
    });

    test('كلمة جزئية ثم اكتمالها', () {
      final e = _fatiha();
      final ev = _feedAll(e, ['الحم', 'الحمد', 'لله', 'رب', 'العالمين']);
      _expectNoMistakes(e, ev);
      expect(e.extraCount, 0);
      expect(e.correctCount, 4);
    });

    test('تصحيح ذاتي: خطأ ثم الصواب فورًا', () {
      final e = _fatiha();
      final ev = _feedAll(
        e,
        ['الحمد', 'لله', 'ملك', 'رب', 'العالمين', 'الرحمن'],
      );
      _expectNoMistakes(e, ev);
      expect(e.states[2], AlignmentWordState.correct);
      // الكلمة الخاطئة صارت زائدة صامتة تخفض الدقة بلا تنبيه.
      expect(e.extraCount, 1);
    });

    test('بسملة واستعاذة افتتاحية متجاهَلة', () {
      final e = _fatiha();
      final ev = _feedAll(e, [
        'أعوذ',
        'بالله',
        'من',
        'الشيطان',
        'الرجيم',
        'بسم',
        'الله',
        'الرحمن',
        'الرحيم',
        'الحمد',
        'لله',
        'رب',
        'العالمين',
      ]);
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 4);
      expect(e.extraCount, 0);
    });

    test('صدق الله العظيم بعد الإكمال متجاهَلة', () {
      final e = RecitationAlignmentEngine(['قل', 'هو', 'الله', 'أحد']);
      final ev = _feedAll(
        e,
        ['قل', 'هو', 'الله', 'أحد', 'صدق', 'الله', 'العظيم'],
      );
      _expectNoMistakes(e, ev);
      expect(e.extraCount, 0);
      expect(e.accuracy, 100);
    });

    test('رسم عثماني: الصلوة والسموت وملك ويا أيها', () {
      final e1 = RecitationAlignmentEngine(['أقيموا', 'الصلاة', 'وآتوا']);
      _expectNoMistakes(e1, _feedAll(e1, ['اقيموا', 'الصلوة', 'واتوا']));

      final e2 = RecitationAlignmentEngine(['رب', 'السماوات', 'والأرض']);
      _expectNoMistakes(e2, _feedAll(e2, ['رب', 'السموت', 'والارض']));

      final e3 = _fatiha();
      _feedAll(e3, ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم']);
      final ev3 = _feedAll(e3, ['ملك', 'يوم', 'الدين']);
      _expectNoMistakes(e3, ev3);
      expect(e3.isComplete, isTrue);

      final e4 = RecitationAlignmentEngine(['يا', 'أيها', 'الناس']);
      _expectNoMistakes(e4, _feedAll(e4, ['يا', 'ايها', 'الناس']));
    });

    test('ألف خنجرية: الرحمٰن يطابق الرحمن والرحمان', () {
      for (final recited in ['الرحمن', 'الرحمان']) {
        final e = RecitationAlignmentEngine(['الرحمٰن', 'الرحيم']);
        _expectNoMistakes(e, _feedAll(e, [recited, 'الرحيم']));
      }
    });

    test('إعادة آية كاملة من أولها بلا عقوبة', () {
      final e = _fatiha();
      final ev = _feedAll(e, [
        'الحمد',
        'لله',
        'رب',
        'العالمين',
        'الحمد',
        'لله',
        'رب',
        'العالمين',
        'الرحمن',
        'الرحيم',
      ]);
      _expectNoMistakes(e, ev);
      expect(e.repeatedCount, 4);
      expect(e.correctCount, 6);
    });
  });

  group('أخطاء حقيقية تُكتشف', () {
    test('كلمة ناقصة (قفز)', () {
      final e = _fatiha();
      final ev = _feedAll(e, ['الحمد', 'لله', 'العالمين', 'الرحمن', 'الرحيم']);
      expect(e.states[2], AlignmentWordState.missing);
      expect(ev.where((x) => x.isMistake).length, 1);
    });

    test('كلمة خاطئة', () {
      final e = _fatiha();
      final ev = _feedAll(e, ['الحمد', 'لله', 'ملك', 'العالمين', 'الرحمن']);
      expect(e.states[2], AlignmentWordState.wrong);
      expect(ev.where((x) => x.isMistake).length, 1);
    });

    test('تبديل كلمتين', () {
      final e = _fatiha();
      _feedAll(e, ['الحمد', 'لله', 'العالمين', 'رب', 'الرحمن', 'الرحيم']);
      expect(e.wrongCount + e.missingCount, greaterThanOrEqualTo(1));
    });

    test('زائدة صامتة: لا تنبيه وتخفض الدقة', () {
      final e = _fatiha();
      final ev = _feedAll(e, ['الحمد', 'لله', 'جدا', 'رب', 'العالمين']);
      expect(e.extraCount, 1);
      expect(ev.where((x) => x.isMistake), isEmpty);
      expect(e.accuracy, lessThan(100));
    });

    test('قفز آية (موضع أمامي وحيد بعيد)', () {
      final e = RecitationAlignmentEngine(
        ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم', 'مالك'],
        ayahStarts: {0, 4, 6},
      );
      _feedAll(e, ['الحمد', 'مالك', 'يوم']);
      expect(e.missingCount, greaterThanOrEqualTo(4));
      expect(e.states[6], AlignmentWordState.correct);
    });
  });

  group('بث لحظي: لا تنبيه مبكر', () {
    test('الخطأ مؤقت حتى مرساتين ثم يُؤكَّد مرة واحدة', () {
      final e = _fatiha();
      e.feedWord('الحمد');
      e.feedWord('لله');
      final provisional = e.feedWord('ملك');
      expect(provisional.single.confirmed, isFalse);
      expect(provisional.single.isMistake, isFalse);
      expect(e.states[2], AlignmentWordState.provisionalWrong);

      final oneAnchor = e.feedWord('العالمين');
      expect(oneAnchor.where((x) => x.isMistake), isEmpty);
      expect(e.states[2], AlignmentWordState.provisionalWrong);

      final twoAnchors = e.feedWord('الرحمن');
      expect(twoAnchors.where((x) => x.isMistake).length, 1);
      expect(e.states[2], AlignmentWordState.wrong);
    });

    test('الصحيح يُؤكَّد فورًا بلا نظرة أمامية', () {
      final e = _fatiha();
      final ev = e.feedWord('الحمد');
      expect(ev.single.type, AlignmentEventType.correct);
      expect(ev.single.confirmed, isTrue);
      expect(e.correctCount, 1);
    });

    test('إيقاف مؤقت لا يولّد ناقصات', () {
      final e = _fatiha();
      e.feedPartialTranscript(['الحمد', 'لله', 'رب']);
      e.onPause();
      expect(e.missingCount, 0);
      expect(e.hasProvisionalMistakes, isFalse);
      e.feedPartialTranscript(
        ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم'],
        isFinal: true,
      );
      expect(e.correctCount, 6);
      expect(e.missingCount, 0);
    });

    test('resetTo لا يعيد تغذية كلمات التفريغ السابق', () {
      final e = _fatiha();
      e.feedPartialTranscript(['الحمد', 'لله', 'رب', 'العالمين']);
      expect(e.correctCount, 3);
      e.resetTo(0);
      // نفس التفريغ يصل مجددًا: لا شيء يُعاد معالجته.
      e.feedPartialTranscript(['الحمد', 'لله', 'رب', 'العالمين']);
      expect(e.correctCount, 0);
      expect(e.cursor, 0);
      // كلمات جديدة بعد الإعادة تُعالج من الموضع الجديد.
      e.feedPartialTranscript(
        ['الحمد', 'لله', 'رب', 'العالمين', 'الحمد', 'لله'],
        isFinal: true,
      );
      expect(e.correctCount, 2);
    });
  });

  group('تطبيع', () {
    test('حروف فارسية وZWNJ وهمزة مفردة', () {
      expect(RecitationDiffService.normalizeArabic('پاک'), 'باك');
      expect(
        RecitationDiffService.normalizeArabic('الحمد\u200Cلله'),
        'الحمدلله',
      );
      expect(RecitationDiffService.normalizeArabic('السماء'), 'السما');
      expect(RecitationDiffService.normalizeArabic('چای'), 'جاي');
    });

    test('lenientKey: نهاية ت/ه وال شمسية ومضاعف مع استثناء الله', () {
      expect(RecitationDiffService.lenientKey('رحمت'), 'رحمه');
      expect(RecitationDiffService.lenientKey('الشمس'), 'شمس');
      expect(RecitationDiffService.lenientKey('العالمينن'), 'العالمين');
      expect(RecitationDiffService.lenientKey('الله'), 'الله');
      expect(RecitationDiffService.lenientKey('لله'), 'لله');
    });

    test('wordsMatch: خلط صوتي وحارس حرف أول وميزانية طول', () {
      expect(RecitationDiffService.wordsMatch('الصراط', 'السراط'), isTrue);
      expect(RecitationDiffService.wordsMatch('المغضوب', 'المغظوب'), isTrue);
      expect(RecitationDiffService.wordsMatch('قل', 'كل'), isFalse);
      expect(RecitationDiffService.wordsMatch('العالمين', 'العالمينن'), isTrue);
      expect(RecitationDiffService.wordsMatch('رب', 'ورب'), isTrue);
      expect(RecitationDiffService.wordsMatch('الرحمن', 'رحمن'), isTrue);
      expect(RecitationDiffService.wordsMatch('الشمس', 'اشمس'), isTrue);
      expect(RecitationDiffService.wordsMatch('مع', 'اسمع'), isFalse);
      expect(
        RecitationDiffService.wordsMatch('الصراط', 'السراط', tolerant: false),
        isFalse,
      );
    });

    test('weightedCost: خلط أرخص من استبدال بعيد ومد أرخص', () {
      expect(
        RecitationDiffService.weightedCost('الصراط', 'السراط'),
        lessThan(RecitationDiffService.weightedCost('الصراط', 'الخراط')),
      );
      expect(RecitationDiffService.weightedCost('مالك', 'ملك'), 0.3);
    });
  });

  group('مساعدات جلسة ASR', () {
    test('خيوط وفاصل تكيفي', () {
      expect(AsrSessionHelpers.numThreadsFor(2), 2);
      expect(AsrSessionHelpers.numThreadsFor(8), 4);
      expect(AsrSessionHelpers.numThreadsFor(16), 4);
      expect(AsrSessionHelpers.adaptiveIntervalMs(0), 1000);
      expect(AsrSessionHelpers.adaptiveIntervalMs(500), 1000);
      expect(AsrSessionHelpers.adaptiveIntervalMs(2000), 2400);
      expect(AsrSessionHelpers.adaptiveIntervalMs(9000), 5000);
    });

    test('دمج تداخل النافذة بلا تكرار', () {
      expect(
        AsrSessionHelpers.mergeTranscripts(
          'الحمد لله رب العالمين',
          'رب العالمين الرحمن الرحيم',
        ),
        'الحمد لله رب العالمين الرحمن الرحيم',
      );
      expect(
        AsrSessionHelpers.mergeTranscripts('الحمد لله', 'الحمد لله رب'),
        'الحمد لله رب',
      );
      expect(AsrSessionHelpers.mergeTranscripts('', 'الحمد'), 'الحمد');
    });

    test('لا تثبيت لآخر كلمتين', () {
      expect(
        AsrSessionHelpers.lockablePrefix('الحمد لله رب العالمين'),
        'الحمد لله',
      );
      expect(AsrSessionHelpers.lockablePrefix('الحمد لله'), '');
    });

    test('RMS الصمت والكلام', () {
      expect(AsrSessionHelpers.rms(Float32List(1600)), 0);
      final loud = Float32List.fromList(List.filled(1600, 0.5));
      expect(AsrSessionHelpers.rms(loud), closeTo(0.5, 0.001));
    });
  });
}
