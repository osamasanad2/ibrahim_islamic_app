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
      final ev =
          _feedAll(e, ['الحمد', 'لله', 'ملك', 'العالمين', 'الرحمن', 'الرحيم']);
      expect(e.states[2], AlignmentWordState.wrong);
      expect(ev.where((x) => x.isMistake).length, 1);
    });

    test('تبديل كلمتين: قيلتا معًا فلا تنبيه غموض', () {
      final e = _fatiha();
      final ev =
          _feedAll(e, ['الحمد', 'لله', 'العالمين', 'رب', 'الرحمن', 'الرحيم']);
      _expectNoMistakes(e, ev);
      expect(e.states[2], AlignmentWordState.correct);
      expect(e.states[3], AlignmentWordState.correct);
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
        [
          'الحمد',
          'لله',
          'رب',
          'العالمين',
          'الرحمن',
          'الرحيم',
          'مالك',
          'يوم',
          'الدين',
          'إياك'
        ],
        ayahStarts: {0, 4, 6},
      );
      // الهبوط وثلاث كلمات تالية له تؤكد النقص.
      _feedAll(e, ['الحمد', 'مالك', 'يوم', 'الدين', 'إياك']);
      expect(e.missingCount, greaterThanOrEqualTo(4));
      expect(e.states[6], AlignmentWordState.correct);
    });
  });

  group('بث لحظي: لا تنبيه مبكر', () {
    test('الخطأ مؤقت حتى ثلاث كلمات تالية ثم يُؤكَّد مرة واحدة', () {
      final e = _fatiha();
      e.feedWord('الحمد');
      e.feedWord('لله');
      final provisional = e.feedWord('ملك');
      expect(provisional.single.confirmed, isFalse);
      expect(provisional.single.isMistake, isFalse);
      expect(e.states[2], AlignmentWordState.provisionalWrong);

      for (final w in ['العالمين', 'الرحمن']) {
        final anchors = e.feedWord(w);
        expect(anchors.where((x) => x.isMistake), isEmpty);
        expect(e.states[2], AlignmentWordState.provisionalWrong);
      }

      final third = e.feedWord('الرحيم');
      expect(third.where((x) => x.isMistake).length, 1);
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
      // ذيل غير مستقر كلمتان: تُثبَّت أول كلمتين فقط.
      expect(e.correctCount, 2);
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

  group('إنذارات كاذبة: قارئ صحيح لا يُعلَّم خاطئًا', () {
    test('إنهاء/إيقاف قبل ثلاث كلمات تالية لا يؤكد المؤقت', () {
      final e = _fatiha();
      final ev = <AlignmentEvent>[];
      for (final w in ['الحمد', 'لله', 'ملك', 'العالمين']) {
        ev.addAll(e.feedWord(w));
      }
      e.onPause();
      ev.addAll(e.flush());
      _expectNoMistakes(e, ev);
      expect(e.states[2], AlignmentWordState.pending);
    });

    test('تصحيح ذاتي بعد كلمتين تاليتين وقبل الثالثة', () {
      final e = _fatiha();
      final ev = _feedAll(
        e,
        ['الحمد', 'لله', 'ملك', 'العالمين', 'الرحمن', 'رب', 'الرحيم', 'مالك'],
      );
      _expectNoMistakes(e, ev);
      expect(e.states[2], AlignmentWordState.correct);
    });

    test('تصحيح ذاتي مفرَّغ بخلط صوتي', () {
      final e = RecitationAlignmentEngine(
        ['اهدنا', 'الصراط', 'المستقيم', 'غير', 'المغضوب', 'عليهم'],
      );
      final ev = _feedAll(
        e,
        ['اهدنا', 'الطريق', 'المستقيم', 'السراط', 'غير', 'المغظوب', 'عليهم'],
      );
      _expectNoMistakes(e, ev);
      expect(e.states[1], AlignmentWordState.correct);
    });

    test('تصحيح متأخر بعد التأكيد يصحّح العلامة في الملخص', () {
      final e = _fatiha();
      final ev = _feedAll(
        e,
        [
          'الحمد',
          'لله',
          'ملك',
          'العالمين',
          'الرحمن',
          'الرحيم',
          'رب',
          'مالك',
          'يوم',
          'الدين'
        ],
      );
      // التنبيه وقع مرة قبل عودته، لكن العلامة النهائية صحيحة.
      expect(ev.where((x) => x.isMistake).length, 1);
      expect(e.wrongCount, 0);
      expect(e.states[2], AlignmentWordState.correct);
      expect(e.isComplete, isTrue);
    });

    test('كلمة هبوط مهلوسة مبكرًا ثم التسلسل الصحيح', () {
      final e = _fatiha();
      final ev = _feedAll(
        e,
        ['الحمد', 'لله', 'العالمين', 'رب', 'العالمين', 'الرحمن', 'الرحيم'],
      );
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 6);
    });

    test('زائدتان مهلوستان ثم المتوقعة', () {
      final e = _fatiha();
      final ev = _feedAll(
        e,
        ['الحمد', 'لله', 'جدا', 'جدا', 'رب', 'العالمين', 'الرحمن', 'الرحيم'],
      );
      _expectNoMistakes(e, ev);
      expect(e.extraCount, 2);
      expect(e.correctCount, 6);
    });

    test('كلمة مدمجة تالية مرساة واحدة لا اثنتان', () {
      final e = RecitationAlignmentEngine(
        ['رب', 'الحمد', 'لله', 'العالمين', 'الرحمن', 'الرحيم'],
      );
      e.feedWord('ملك');
      e.feedWord('الحمدلله');
      final twoAnchors = e.feedWord('العالمين');
      expect(twoAnchors.where((x) => x.isMistake), isEmpty);
      expect(e.states[0], AlignmentWordState.provisionalWrong);
      final third = e.feedWord('الرحمن');
      expect(third.where((x) => x.isMistake).length, 1);
    });

    test('خلط صوتي موسّع وكلمات قصيرة', () {
      // الذين/الزين، هذا/هزا، قل/قول، هو/هوا، في/فيه.
      final e1 = RecitationAlignmentEngine(['الذين', 'يؤمنون', 'بالغيب']);
      _expectNoMistakes(e1, _feedAll(e1, ['الزين', 'يؤمنون', 'بالغيب']));

      final e2 = RecitationAlignmentEngine(['هذا', 'كتاب', 'لا', 'ريب', 'فيه']);
      _expectNoMistakes(e2, _feedAll(e2, ['هزا', 'كتاب', 'لا', 'ريب', 'في']));

      final e3 = RecitationAlignmentEngine(['قل', 'هو', 'الله', 'أحد']);
      _expectNoMistakes(e3, _feedAll(e3, ['قول', 'هوا', 'الله', 'احد']));

      // ش/س وخ/ح ون/م ختامية.
      final e4 = RecitationAlignmentEngine(['الشمس', 'والقمر', 'بحسبان']);
      _expectNoMistakes(e4, _feedAll(e4, ['السمس', 'والقمر', 'بحسبان']));

      final e5 = RecitationAlignmentEngine(['الخالق', 'البارئ', 'المصور']);
      _expectNoMistakes(e5, _feedAll(e5, ['الحالق', 'الباري', 'المصور']));

      final e6 = RecitationAlignmentEngine(['اهدنا', 'الصراط', 'المستقيم']);
      _expectNoMistakes(e6, _feedAll(e6, ['اهدنا', 'السراط', 'المستقين']));
    });

    test('حارس القصيرة: قل لا تطابق كل والرحمن لا تطابق الرحيم', () {
      final e1 = RecitationAlignmentEngine(['قل', 'هو', 'الله', 'أحد']);
      e1.feedWord('كل');
      expect(e1.states[0], AlignmentWordState.provisionalWrong);

      final e2 = RecitationAlignmentEngine(['الرحمن', 'الرحيم', 'مالك']);
      e2.feedWord('الرحيم');
      expect(e2.states[0], isNot(AlignmentWordState.correct));
    });

    test('رسم عثماني وإملائي وإدغام مدمج', () {
      final e1 = RecitationAlignmentEngine(['هؤلاء', 'أولئك', 'على', 'هدى']);
      _expectNoMistakes(e1, _feedAll(e1, ['هاولاء', 'اولايك', 'على', 'هدى']));

      final e2 = RecitationAlignmentEngine(['يا', 'أيها', 'الناس']);
      _expectNoMistakes(e2, _feedAll(e2, ['ياأيها', 'الناس']));

      // من ربهم تُنطق وتُفرَّغ مربهم، وأن لا تُفرَّغ ألا.
      final e3 = RecitationAlignmentEngine(['من', 'ربهم', 'وهم', 'مهتدون']);
      _expectNoMistakes(e3, _feedAll(e3, ['مربهم', 'وهم', 'مهتدون']));

      final e4 = RecitationAlignmentEngine(['أن', 'لا', 'إله', 'إلا', 'الله']);
      _expectNoMistakes(e4, _feedAll(e4, ['ألا', 'إله', 'إلا', 'الله']));

      // استعاذة مفرَّغة بخلط صوتي لا تصير خطأ أول كلمة.
      final e5 = _fatiha();
      _expectNoMistakes(
        e5,
        _feedAll(
            e5, ['اعوز', 'بالله', 'من', 'اشيطان', 'الرجيم', 'الحمد', 'لله']),
      );
    });

    test('إعادة بخلط صوتي وإعادة آية سابقة', () {
      final e1 = RecitationAlignmentEngine(
        ['اهدنا', 'الصراط', 'المستقيم', 'غير', 'المغضوب'],
      );
      final ev1 = _feedAll(
        e1,
        ['اهدنا', 'الصراط', 'المستقيم', 'السراط', 'المستقيم', 'غير', 'المغضوب'],
      );
      _expectNoMistakes(e1, ev1);

      final e2 = _fatiha();
      final ev2 = _feedAll(
        e2,
        [
          'الحمد',
          'لله',
          'رب',
          'العالمين',
          'الرحمن',
          'الرحيم',
          'الحمد',
          'لله',
          'رب',
          'العالمين',
          'مالك',
          'يوم',
          'الدين'
        ],
      );
      _expectNoMistakes(e2, ev2);
      expect(e2.isComplete, isTrue);
    });

    test('غموض كلمة مكررة أمامًا: الأقرب فلا ناقصة كاذبة', () {
      final e = RecitationAlignmentEngine(
        ['رب', 'الله', 'الرحمن', 'الله', 'الرحيم', 'مالك'],
      );
      final ev = _feedAll(e, ['الله', 'الرحمن', 'الله', 'الرحيم', 'مالك']);
      // رب وحدها ناقصة فعلًا؛ الله قيلت فلا تُعلَّم ناقصة.
      expect(e.missingCount, 1);
      expect(e.states[0], AlignmentWordState.missing);
      expect(e.states[1], AlignmentWordState.correct);
      expect(ev.where((x) => x.isMistake).length, 1);
    });

    test('قفز بكلمة هبوط مفرَّغة بخلط صوتي لا يتسلسل', () {
      final e = _fatiha();
      final ev =
          _feedAll(e, ['الحمد', 'لله', 'العالمن', 'الرحمن', 'الرحيم', 'مالك']);
      // رب ناقصة واحدة مؤكدة، والعالمين صحيحة رغم سقوط الياء.
      expect(e.missingCount, 1);
      expect(e.states[3], AlignmentWordState.correct);
      expect(e.wrongCount, 0);
      expect(ev.where((x) => x.isMistake).length, 1);
    });

    test('تنقيح النموذج لكلمة مثبّتة يسترجع حالتها', () {
      final e = _fatiha();
      final ev = <AlignmentEvent>[];
      ev.addAll(e.feedPartialTranscript(
          ['الحمد', 'لله', 'ملك', 'العالمين', 'الرحمن']));
      expect(e.states[2], AlignmentWordState.provisionalWrong);
      // النموذج نقّح ملك إلى رب: لا خطأ من صيغة محذوفة.
      ev.addAll(
        e.feedPartialTranscript(
            ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم']),
      );
      ev.addAll(
        e.feedPartialTranscript(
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
          isFinal: true,
        ),
      );
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 9);
      expect(e.isComplete, isTrue);
    });

    test('إيقاف ثم استئناف بتصحيح ذاتي', () {
      final e = _fatiha();
      final ev = <AlignmentEvent>[];
      for (final w in ['الحمد', 'لله', 'ملك']) {
        ev.addAll(e.feedWord(w));
      }
      e.onPause();
      for (final w in ['رب', 'العالمين', 'الرحمن', 'الرحيم']) {
        ev.addAll(e.feedWord(w));
      }
      ev.addAll(e.flush());
      _expectNoMistakes(e, ev);
      expect(e.correctCount, 6);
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
