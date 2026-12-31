import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/features/quran_recitation/alignment/recitation_alignment_engine.dart';

RecitationAlignmentEngine _engine({bool tolerant = true}) =>
    RecitationAlignmentEngine(
      ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم'],
      tolerant: tolerant,
    );

void _feedAll(RecitationAlignmentEngine e, List<String> words) {
  for (final w in words) {
    e.feedWord(w);
  }
  e.flush();
}

void main() {
  group('RecitationAlignmentEngine', () {
    test('تسميع صحيح كامل', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم']);
      expect(e.correctCount, 6);
      expect(e.accuracy, 100);
      expect(e.isComplete, isTrue);
    });

    test('كلمة خاطئة بدل المتوقعة تؤكَّد بثلاث كلمات تالية', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله', 'ملك', 'العالمين', 'الرحمن', 'الرحيم']);
      expect(e.states[2], AlignmentWordState.wrong);
      expect(e.wrongRecited[2], 'ملك');
      expect(e.correctCount, 5);
    });

    test('قفز كلمة يجعلها ناقصة بعد ثلاث كلمات تالية', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله', 'العالمين', 'الرحمن', 'الرحيم']);
      expect(e.states[2], AlignmentWordState.missing);
      expect(e.states[3], AlignmentWordState.correct);
      expect(e.missingCount, 1);
    });

    test('كلمة زائدة لا تستهلك المتوقعة وتخفض الدقة', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله', 'جدا', 'رب', 'العالمين']);
      expect(e.extraCount, 1);
      expect(e.states[2], AlignmentWordState.correct);
      expect(e.accuracy, lessThan(100));
    });

    test('إعادة كلمة صحيحة مكررة لا زائدة ولا تخفض الدقة', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله', 'لله', 'رب', 'العالمين']);
      expect(e.repeatedCount, 1);
      expect(e.extraCount, 0);
      expect(e.accuracy, 100);
    });

    test('إعادة آية كاملة ثم إكمال', () {
      final e = _engine();
      _feedAll(e, [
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
      expect(e.correctCount, 6);
      expect(e.wrongCount, 0);
      expect(e.repeatedCount, 4);
    });

    test('المتسامح يقبل فرق حرف تفريغي والصارم لا', () {
      final tolerant = _engine();
      _feedAll(tolerant, ['الحمد', 'لله', 'رب', 'العالمينن']);
      expect(tolerant.states[3], AlignmentWordState.correct);

      final strict = _engine(tolerant: false);
      for (final w in ['الحمد', 'لله', 'رب', 'العالمينن']) {
        strict.feedWord(w);
      }
      // الصارم لا يقبلها صحيحة، لكنها تبقى مؤقتة بلا ثلاث تاليات.
      expect(strict.states[3], AlignmentWordState.provisionalWrong);
      strict.flush();
      expect(strict.states[3], AlignmentWordState.pending);
      expect(strict.wrongCount, 0);
    });

    test('التشكيل لا يؤثر في المطابقة', () {
      final e = _engine();
      _feedAll(e, ['الْحَمْدُ', 'لِلَّهِ', 'رَبِّ', 'الْعَالَمِينَ']);
      expect(e.correctCount, 4);
    });

    test('التلميح مساعدة لا خطأ ويقدم المؤشر', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله']);
      e.markHint(2);
      expect(e.states[2], AlignmentWordState.hint);
      expect(e.hintsUsed, 1);
      expect(e.cursor, 3);
      _feedAll(e, ['العالمين']);
      expect(e.states[3], AlignmentWordState.correct);
    });

    test('إعادة الآية تمسح الحالات من الموضع', () {
      final e = _engine();
      _feedAll(e, ['الحمد', 'لله', 'ملك', 'العالمين']);
      e.resetTo(2);
      expect(e.cursor, 2);
      expect(e.states[2], AlignmentWordState.pending);
      expect(e.states[0], AlignmentWordState.correct);
      _feedAll(e, ['رب', 'العالمين', 'الرحمن', 'الرحيم']);
      expect(e.correctCount, 6);
      expect(e.wrongCount, 0);
    });

    test('النص الجزئي لا يغذي ذيلًا غير مستقر', () {
      final e = _engine();
      e.feedPartialTranscript(['الحمد', 'لله', 'رب']);
      // ذيل غير مستقر من كلمتين افتراضيًا، فلا تُثبَّت إلا الأولى
      // حتى يستقر تنقيح النموذج لآخر كلمتين.
      expect(e.correctCount, 1);
      expect(e.provisionalCorrectIndex, 1);
      e.feedPartialTranscript(['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن']);
      expect(e.correctCount, 3);
      e.feedPartialTranscript(
        ['الحمد', 'لله', 'رب', 'العالمين', 'الرحمن', 'الرحيم'],
        isFinal: true,
      );
      expect(e.correctCount, 6);
    });

    test('أحداث الخطأ تصل مرة واحدة للتنبيه', () {
      final e = _engine();
      final events = <AlignmentEvent>[];
      for (final w in ['الحمد', 'لله', 'ملك', 'العالمين', 'الرحمن', 'الرحيم']) {
        events.addAll(e.feedWord(w));
      }
      events.addAll(e.flush());
      expect(events.where((ev) => ev.isMistake).length, 1);
    });
  });
}
