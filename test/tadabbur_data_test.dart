import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/features/quran/data/tadabbur_data.dart';

void main() {
  test('empty entries give honest copyright note, no fabricated text', () {
    final data = TadabburData.parse('{"entries":{}}');
    final text = data.textForPage(203);
    expect(text, contains('القرآن تدبر وعمل'));
    expect(text, contains('مركز المنهاج'));
    expect(text, contains('الوحدة الدراسية 203'));
    expect(text, contains('حقوق الكتاب محفوظة'));
    expect(text, contains('لا نولّد تدبرًا'));
  });

  test('licensed entries render by mushaf page with attribution', () {
    final data = TadabburData.parse(
      '{"entries":{"1":{"reflections":["وقفة"],"actions":["عمل"]},'
      '"999":{"reflections":["خارج النطاق"]}}}',
    );
    final text = data.textForPage(1);
    expect(text, contains('وقفات تدبرية'));
    expect(text, contains('• وقفة'));
    expect(text, contains('العمل بالآيات'));
    expect(text, contains('بإذن أصحابه'));
    expect(data.entriesByPage.containsKey(999), isFalse);
  });

  test('malformed data falls back to honest note', () {
    expect(TadabburData.parse('[]').textForPage(1), contains('محفوظة'));
  });
}
