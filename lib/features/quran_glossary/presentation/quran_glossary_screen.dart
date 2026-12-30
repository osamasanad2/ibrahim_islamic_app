import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_dimensions.dart';

class _GlossaryEntry {
  final String word;
  final String surah;
  final String meaning;

  const _GlossaryEntry({
    required this.word,
    required this.surah,
    required this.meaning,
  });
}

class QuranGlossaryScreen extends StatefulWidget {
  const QuranGlossaryScreen({super.key});

  @override
  State<QuranGlossaryScreen> createState() => _QuranGlossaryScreenState();
}

class _QuranGlossaryScreenState extends State<QuranGlossaryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  static const List<_GlossaryEntry> _entries = [
    _GlossaryEntry(word: 'الصَّمَدُ', surah: 'الإخلاص: 2', meaning: 'السيد المقصود في الحوائج كلها، المستغني عن كل ما سواه.'),
    _GlossaryEntry(word: 'غَاسِقٍ إِذَا وَقَبَ', surah: 'الفلق: 3', meaning: 'الليل شديد الظلمة إذا أقبل ودخل.'),
    _GlossaryEntry(word: 'النَّفَّاثَاتِ فِي الْعُقَدِ', surah: 'الفلق: 4', meaning: 'السواحر اللاتي ينفثن في عقد الخيوط عند السحر.'),
    _GlossaryEntry(word: 'الْوَسْوَاسِ الْخَنَّاسِ', surah: 'الناس: 4', meaning: 'الشيطان الذي يوسوس ثم يتأخر ويختفي عند ذكر الله.'),
    _GlossaryEntry(word: 'مَسَدٍ', surah: 'المسد: 5', meaning: 'حبل مفتول من ليف شديد خشن.'),
    _GlossaryEntry(word: 'الْكَوْثَرَ', surah: 'الكوثر: 1', meaning: 'الخير الكثير، ومنه نهر الكوثر في الجنة.'),
    _GlossaryEntry(word: 'شَانِئَكَ هُوَ الْأَبْتَرُ', surah: 'الكوثر: 3', meaning: 'مبغضك هو المقطوع الذكر والأثر من كل خير.'),
    _GlossaryEntry(word: 'الْمَاعُونَ', surah: 'الماعون: 7', meaning: 'ما يتعاطاه الناس بينهم من الأواني والمنافع اليسيرة.'),
    _GlossaryEntry(word: 'إِيلَافِ قُرَيْشٍ', surah: 'قريش: 1', meaning: 'اعتياد قريش وألفتهم لرحلتي الشتاء والصيف بأمان.'),
    _GlossaryEntry(word: 'عَصْفٍ مَأْكُولٍ', surah: 'الفيل: 5', meaning: 'كورق زرع أكلته الدواب وداسته فأصبح متفتتاً.'),
    _GlossaryEntry(word: 'الْحُطَمَةِ', surah: 'الهمزة: 4', meaning: 'النار التي تحطم كل ما يُلقى فيها لشدتها.'),
    _GlossaryEntry(word: 'الْعَادِيَاتِ ضَبْحًا', surah: 'العاديات: 1', meaning: 'الخيل المسرعة في الجهاد، والضبح صوت أنفاسها عند العدو.'),
    _GlossaryEntry(word: 'لَكَنُودٌ', surah: 'العاديات: 6', meaning: 'جحود وكفور لنعم ربه، يعدد المصائب وينسى النعم.'),
    _GlossaryEntry(word: 'أَثْقَالَهَا', surah: 'الزلزلة: 2', meaning: 'ما في بطن الأرض من الموتى والكنوز.'),
    _GlossaryEntry(word: 'النَّاصِيَةِ', surah: 'العلق: 15', meaning: 'مقدم الرأس.'),
    _GlossaryEntry(word: 'فَلْيَدْعُ نَادِيَهُ', surah: 'العلق: 17', meaning: 'أهل مجلسه وعشيرته لينصروه.'),
    _GlossaryEntry(word: 'الزَّبَانِيَةَ', surah: 'العلق: 18', meaning: 'ملائكة العذاب الشداد الغلاظ.'),
    _GlossaryEntry(word: 'أَجْرٌ غَيْرُ مَمْنُونٍ', surah: 'التين: 6', meaning: 'ثواب دائم غير مقطوع ولا منقوص.'),
    _GlossaryEntry(word: 'أَنْقَضَ ظَهْرَكَ', surah: 'الشرح: 3', meaning: 'أثقله حتى سُمع له صوت من شدة الثقل.'),
    _GlossaryEntry(word: 'عَائِلًا فَأَغْنَىٰ', surah: 'الضحى: 8', meaning: 'فقيراً فأغناك الله بقناعة النفس والرزق الحلال.'),
    _GlossaryEntry(word: 'الْأَشْقَى', surah: 'الليل: 15', meaning: 'الكافر المكذب المعرض عن الحق.'),
    _GlossaryEntry(word: 'دَسَّاهَا', surah: 'الشمس: 10', meaning: 'أخفاها وأذلّها بالمعاصي والفجور.'),
    _GlossaryEntry(word: 'فِي كَبَدٍ', surah: 'البلد: 4', meaning: 'في مشقة ومكابدة لشدائد الدنيا.'),
    _GlossaryEntry(word: 'مَتْرَبَةٍ', surah: 'البلد: 16', meaning: 'شدة الفقر حتى لصق بالتراب.'),
    _GlossaryEntry(word: 'ذِي حِجْرٍ', surah: 'الفجر: 5', meaning: 'صاحب عقل ولبّ ينهاه عما يضره.'),
    _GlossaryEntry(word: 'لَمًّا', surah: 'الفجر: 19', meaning: 'أكلاً شديداً يجمعون فيه الحلال والحرام.'),
    _GlossaryEntry(word: 'ضَرِيعٍ', surah: 'الغاشية: 6', meaning: 'نبات ذو شوك مرّ كريه الرائحة في النار.'),
    _GlossaryEntry(word: 'غُثَاءً أَحْوَىٰ', surah: 'الأعلى: 5', meaning: 'هشيماً يابساً مائلاً إلى السواد بعد خضرته.'),
    _GlossaryEntry(word: 'الطَّارِقِ', surah: 'الطارق: 1', meaning: 'النجم الثاقب الذي يظهر ليلاً.'),
    _GlossaryEntry(word: 'الْأُخْدُودِ', surah: 'البروج: 4', meaning: 'الشق العظيم المستطيل في الأرض.'),
    _GlossaryEntry(word: 'رَانَ عَلَىٰ قُلُوبِهِمْ', surah: 'المطففين: 14', meaning: 'غطّى قلوبهم وغلب عليها صدأ الذنوب.'),
    _GlossaryEntry(word: 'مُخْتُومٍ', surah: 'المطففين: 25', meaning: 'شراب الجنة المصون المختوم بالمسك.'),
    _GlossaryEntry(word: 'عُطِّلَتْ', surah: 'التكوير: 4', meaning: 'تُركت الإبل النفيسة بلا راعٍ لهول يوم القيامة.'),
    _GlossaryEntry(word: 'أَبًّا', surah: 'عبس: 31', meaning: 'الكلأ والعشب الذي ترعاه الدواب.'),
    _GlossaryEntry(word: 'الطَّامَّةُ الْكُبْرَىٰ', surah: 'النازعات: 34', meaning: 'القيامة التي تطمّ وتعلو على كل شدة وهول.'),
    _GlossaryEntry(word: 'غَسَّاقًا', surah: 'النبأ: 25', meaning: 'صديد أهل النار وزمهريرها البارد.'),
    _GlossaryEntry(word: 'دِهَاقًا', surah: 'النبأ: 34', meaning: 'كأساً مملوءة صافية متتابعة.'),
    _GlossaryEntry(word: 'أَمْشَاجٍ', surah: 'الإنسان: 2', meaning: 'أخلاط ممتزجة من ماء الرجل وماء المرأة.'),
    _GlossaryEntry(word: 'زَمْهَرِيرًا', surah: 'الإنسان: 13', meaning: 'شدة البرد القارس.'),
    _GlossaryEntry(word: 'قَسْوَرَةٍ', surah: 'المدثر: 51', meaning: 'الأسد أو الرماة الصيادون.'),
    _GlossaryEntry(word: 'أَطْوَارًا', surah: 'نوح: 14', meaning: 'مراحل متدرجة: نطفة ثم علقة ثم مضغة.'),
    _GlossaryEntry(word: 'الْوَهَّاجَ', surah: 'النبأ: 13', meaning: 'الشمس شديدة الإضاءة والتوقد.'),
    _GlossaryEntry(word: 'مَنَاكِبِهَا', surah: 'الملك: 15', meaning: 'طرق الأرض وجوانبها وجبالها.'),
    _GlossaryEntry(word: 'فُطُورٍ', surah: 'الملك: 3', meaning: 'شقوق وصدوع وخلل.'),
    _GlossaryEntry(word: 'السِّدْرَةِ الْمُنْتَهَىٰ', surah: 'النجم: 14', meaning: 'شجرة عظيمة في السماء السابعة ينتهي إليها علم الخلائق.'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;
    final q = _query.trim();

    final filtered = _entries.where((e) {
      if (q.isEmpty) return true;
      return e.word.contains(q) ||
          e.surah.contains(q) ||
          e.meaning.contains(q);
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'معجم غريب القرآن',
            style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.lg,
                AppDimensions.sm,
                AppDimensions.lg,
                AppDimensions.md,
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث عن كلمة قرآنية أو سورة...',
                  prefixIcon: Icon(Icons.search_rounded, color: cs.primary),
                  suffixIcon: q.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: theme.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                        color: cs.outlineVariant.withValues(alpha: 0.45)),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.lg,
                  0,
                  AppDimensions.lg,
                  AppDimensions.lg,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: cs.outlineVariant.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.word,
                                style: TextStyle(
                                  fontFamily: 'UthmanicHafs',
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                  color: cs.primary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                item.surah,
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: cs.primary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'نسخ',
                              icon: Icon(Icons.copy_rounded,
                                  size: 18,
                                  color: onSurface.withValues(alpha: 0.6)),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(
                                    text:
                                        '${item.word} (${item.surah}): ${item.meaning}'));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم نسخ المعنى'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.meaning,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 16,
                            height: 1.5,
                            color: onSurface.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
