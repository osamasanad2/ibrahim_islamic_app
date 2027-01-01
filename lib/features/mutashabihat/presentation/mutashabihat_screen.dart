import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_dimensions.dart';

class _SimilarVerse {
  final String surahRef;
  final String text;
  final String highlightPhrase;

  const _SimilarVerse({
    required this.surahRef,
    required this.text,
    required this.highlightPhrase,
  });
}

class _MutashabihGroup {
  final String title;
  final String category;
  final List<_SimilarVerse> verses;
  final String memorizationTip;

  const _MutashabihGroup({
    required this.title,
    required this.category,
    required this.verses,
    required this.memorizationTip,
  });
}

class MutashabihatScreen extends StatefulWidget {
  const MutashabihatScreen({super.key});

  @override
  State<MutashabihatScreen> createState() => _MutashabihatScreenState();
}

class _MutashabihatScreenState extends State<MutashabihatScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedCategory = 'الكل';

  static const List<String> _categories = [
    'الكل',
    'البقرة',
    'آل عمران والنساء',
    'الأنعام والأعراف',
    'القصص والأنبياء',
    'خواتيم الآيات',
  ];

  static const List<_MutashabihGroup> _groups = [
    _MutashabihGroup(
      title: 'خَالِدِينَ فِيهَا — بزيادة «أَبَدًا» أو بدونها',
      category: 'البقرة',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 25',
          text: 'وَلَهُمْ فِيهَا أَزْوَاجٌ مُّطَهَّرَةٌ ۖ وَهُمْ فِيهَا خَالِدُونَ',
          highlightPhrase: 'وَهُمْ فِيهَا خَالِدُونَ',
        ),
        _SimilarVerse(
          surahRef: 'آل عمران: 15',
          text: 'وَأَزْوَاجٌ مُّطَهَّرَةٌ وَرِضْوَانٌ مِّنَ اللَّهِ',
          highlightPhrase: 'وَرِضْوَانٌ مِّنَ اللَّهِ',
        ),
        _SimilarVerse(
          surahRef: 'النساء: 57',
          text: 'لَهُمْ فِيهَا أَزْوَاجٌ مُّطَهَّرَةٌ ۖ وَنُدْخِلُهُمْ ظِلًّا ظَلِيلًا',
          highlightPhrase: 'وَنُدْخِلُهُمْ ظِلًّا ظَلِيلًا',
        ),
      ],
      memorizationTip:
          'قاعدة الترتيب: في البقرة (الخلود)، وفي آل عمران (الرضوان)، وفي النساء (الظل الظليل).',
    ),
    _MutashabihGroup(
      title: 'وَمَا أُهِلَّ بِهِ لِغَيْرِ اللَّهِ / لِغَيْرِ اللَّهِ بِهِ',
      category: 'البقرة',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 173',
          text: 'إِنَّمَا حَرَّمَ عَلَيْكُمُ الْمَيْتَةَ وَالدَّمَ وَلَحْمَ الْخِنزِيرِ وَمَا أُهِلَّ بِهِ لِغَيْرِ اللَّهِ',
          highlightPhrase: 'أُهِلَّ بِهِ لِغَيْرِ اللَّهِ',
        ),
        _SimilarVerse(
          surahRef: 'المائدة: 3 / الأنعام: 145 / النحل: 115',
          text: 'وَمَا أُهِلَّ لِغَيْرِ اللَّهِ بِهِ',
          highlightPhrase: 'أُهِلَّ لِغَيْرِ اللَّهِ بِهِ',
        ),
      ],
      memorizationTip:
          'ضابط شهير: «البقرة بها بِهِ» — في سورة البقرة وحدها تقدّمت «بِهِ» على «لِغَيْرِ اللَّهِ»، وفي بقية السور (المائدة، الأنعام، النحل) تقدّمت «لِغَيْرِ اللَّهِ» على «بِهِ».',
    ),
    _MutashabihGroup(
      title: 'ذَٰلِكَ بِأَنَّهُمْ كَانُوا يَكْفُرُونَ — بِمَا عَصَوا وَّكَانُوا يَعْتَدُونَ',
      category: 'البقرة',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 61',
          text: 'وَيَقْتُلُونَ النَّبِيِّينَ بِغَيْرِ الْحَقِّ ۗ ذَٰلِكَ بِمَا عَصَوا وَّكَانُوا يَعْتَدُونَ',
          highlightPhrase: 'بِغَيْرِ الْحَقِّ',
        ),
        _SimilarVerse(
          surahRef: 'آل عمران: 112',
          text: 'وَيَقْتُلُونَ الْأَنبِيَاءَ بِغَيْرِ حَقٍّ ۚ ذَٰلِكَ بِمَا عَصَوا وَّكَانُوا يَعْتَدُونَ',
          highlightPhrase: 'الْأَنبِيَاءَ بِغَيْرِ حَقٍّ',
        ),
      ],
      memorizationTip:
          'في البقرة «النَّبِيِّينَ بِغَيْرِ الْحَقِّ» (معرّفة بـ ال)، وفي آل عمران «الْأَنبِيَاءَ بِغَيْرِ حَقٍّ» (نكرة بدون ال).',
    ),
    _MutashabihGroup(
      title: 'وَاتَّقُوا يَوْمًا لَّا تَجْزِي نَفْسٌ عَن نَّفْسٍ شَيْئًا',
      category: 'البقرة',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 48',
          text: 'وَلَا يُقْبَلُ مِنْهَا شَفَاعَةٌ وَلَا يُؤْخَذُ مِنْهَا عَدْلٌ وَلَا هُمْ يُنصَرُونَ',
          highlightPhrase: 'شَفَاعَةٌ وَلَا يُؤْخَذُ مِنْهَا عَدْلٌ',
        ),
        _SimilarVerse(
          surahRef: 'البقرة: 123',
          text: 'وَلَا يُقْبَلُ مِنْهَا عَدْلٌ وَلَا تَنفَعُهَا شَفَاعَةٌ وَلَا هُمْ يُنصَرُونَ',
          highlightPhrase: 'عَدْلٌ وَلَا تَنفَعُهَا شَفَاعَةٌ',
        ),
      ],
      memorizationTip:
          'في الآية الأولى (48) تبدأ بـ «شفاعة» ثم «عدل»، وفي الثانية (123) تبدأ بـ «عدل» ثم «تنفعها شفاعة».',
    ),
    _MutashabihGroup(
      title: 'يَا أَيُّهَا النَّاسُ اتَّقُوا رَبَّكُمُ / اعْبُدُوا رَبَّكُمُ',
      category: 'آل عمران والنساء',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 21',
          text: 'يَا أَيُّهَا النَّاسُ اعْبُدُوا رَبَّكُمُ الَّذِي خَلَقَكُمْ',
          highlightPhrase: 'اعْبُدُوا رَبَّكُمُ',
        ),
        _SimilarVerse(
          surahRef: 'النساء: 1',
          text: 'يَا أَيُّهَا النَّاسُ اتَّقُوا رَبَّكُمُ الَّذِي خَلَقَكُم مِّن نَّفْسٍ وَاحِدَةٍ',
          highlightPhrase: 'اتَّقُوا رَبَّكُمُ الَّذِي خَلَقَكُم',
        ),
        _SimilarVerse(
          surahRef: 'الحج: 1',
          text: 'يَا أَيُّهَا النَّاسُ اتَّقُوا رَبَّكُمْ ۚ إِنَّ زَلْزَلَةَ السَّاعَةِ شَيْءٌ عَظِيمٌ',
          highlightPhrase: 'إِنَّ زَلْزَلَةَ السَّاعَةِ',
        ),
      ],
      memorizationTip:
          'أول نداء للناس في القرآن (البقرة) بالأمر بالعبادة، وفي النساء بالتقوى وذكر خلق النفس الواحدة، وفي الحج بالتقوى وذكر زلزلة الساعة.',
    ),
    _MutashabihGroup(
      title: 'قُلْ أَطِيعُوا اللَّهَ وَالرَّسُولَ / وَأَطِيعُوا الرَّسُولَ',
      category: 'آل عمران والنساء',
      verses: [
        _SimilarVerse(
          surahRef: 'آل عمران: 32',
          text: 'قُلْ أَطِيعُوا اللَّهَ وَالرَّسُولَ ۖ فَإِن تَوَلَّوْا فَإِنَّ اللَّهَ لَا يُحِبُّ الْكَافِرِينَ',
          highlightPhrase: 'وَأَطِيعُوا (بدون تكرار) — لَا يُحِبُّ الْكَافِرِينَ',
        ),
        _SimilarVerse(
          surahRef: 'النساء: 59',
          text: 'يَا أَيُّهَا الَّذِينَ آمَنُوا أَطِيعُوا اللَّهَ وَأَطِيعُوا الرَّسُولَ وَأُولِي الْأَمْرِ مِنكُمْ',
          highlightPhrase: 'وَأَطِيعُوا الرَّسُولَ وَأُولِي الْأَمْرِ',
        ),
      ],
      memorizationTip:
          'في آل عمران جاءت مختصرة «أَطِيعُوا اللَّهَ وَالرَّسُولَ»، وفي النساء تكرّر فعل «وَأَطِيعُوا» مع ذكر أولي الأمر.',
    ),
    _MutashabihGroup(
      title: 'وَلَا تَقْتُلُوا أَوْلَادَكُم مِّنْ إِمْلَاقٍ / خَشْيَةَ إِمْلَاقٍ',
      category: 'الأنعام والأعراف',
      verses: [
        _SimilarVerse(
          surahRef: 'الأنعام: 151',
          text: 'وَلَا تَقْتُلُوا أَوْلَادَكُم مِّنْ إِمْلَاقٍ ۖ نَّحْنُ نَرْزُقُكُمْ وَإِيَّاهُمْ',
          highlightPhrase: 'مِّنْ إِمْلَاقٍ — نَرْزُقُكُمْ وَإِيَّاهُمْ',
        ),
        _SimilarVerse(
          surahRef: 'الإسراء: 31',
          text: 'وَلَا تَقْتُلُوا أَوْلَادَكُمْ خَشْيَةَ إِمْلَاقٍ ۖ نَّحْنُ نَرْزُقُهُمْ وَإِيَّاكُمْ',
          highlightPhrase: 'خَشْيَةَ إِمْلَاقٍ — نَرْزُقُهُمْ وَإِيَّاكُمْ',
        ),
      ],
      memorizationTip:
          'ضابط بديع: في الأنعام الخطاب للفقير بالفعل («مِنْ إملاق») فبدأ برزقهم «نَرْزُقُكُمْ وَإِيَّاهُمْ»؛ وفي الإسراء للغني الذي يخشى الفقر («خشية إملاق») فبدأ برزق الأولاد «نَرْزُقُهُمْ وَإِيَّاكُمْ».',
    ),
    _MutashabihGroup(
      title: 'فَأَلْقَىٰ عَصَاهُ فَإِذَا هِيَ ثُعْبَانٌ مُّبِينٌ',
      category: 'الأنعام والأعراف',
      verses: [
        _SimilarVerse(
          surahRef: 'الأعراف: 107 / الشعراء: 32',
          text: 'فَأَلْقَىٰ عَصَاهُ فَإِذَا هِيَ ثُعْبَانٌ مُّبِينٌ ﴿١٠٧﴾ وَنَزَعَ يَدَهُ فَإِذَا هِيَ بَيْضَاءُ لِلنَّاظِرِينَ',
          highlightPhrase: 'ثُعْبَانٌ مُّبِينٌ — لِلنَّاظِرِينَ',
        ),
        _SimilarVerse(
          surahRef: 'النمل: 10 / القصص: 31',
          text: 'فَلَمَّا رَآهَا تَهْتَزُّ كَأَنَّهَا جَانٌّ وَلَّىٰ مُدْبِرًا وَلَمْ يُعَقِّبْ',
          highlightPhrase: 'تَهْتَزُّ كَأَنَّهَا جَانٌّ',
        ),
      ],
      memorizationTip:
          'في مشهد فرعون (الأعراف والشعراء) وُصفت بـ «ثعبان مبين» لعِظمها وإرهابها، وفي مشهد الوادي المقدس (النمل والقصص) وُصفت بـ «جانّ» لسرعة حركتها.',
    ),
    _MutashabihGroup(
      title: 'فَاتَّقُوا اللَّهَ وَأَطِيعُونِ (سورة الشعراء)',
      category: 'القصص والأنبياء',
      verses: [
        _SimilarVerse(
          surahRef: 'الشعراء: 108، 126، 144، 163، 179',
          text: 'إِنِّي لَكُمْ رَسُولٌ أَمِينٌ ﴿١٠٧﴾ فَاتَّقُوا اللَّهَ وَأَطِيعُونِ',
          highlightPhrase: 'فَاتَّقُوا اللَّهَ وَأَطِيعُونِ',
        ),
        _SimilarVerse(
          surahRef: 'الشعراء: 110، 131، 150 (تكرار ثانٍ)',
          text: 'فَاتَّقُوا اللَّهَ وَأَطِيعُونِ',
          highlightPhrase: 'تتكرر مرتين عند نوح وهود وصالح فقط',
        ),
      ],
      memorizationTip:
          'ضابط الشعراء: تتكرر «فَاتَّقُوا اللَّهَ وَأَطِيعُونِ» مرتين في قصص الأنبياء الثلاثة الأوائل (نوح، هود، صالح)، ومرة واحدة فقط عند لوط وشعيب.',
    ),
    _MutashabihGroup(
      title: 'إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ / وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
      category: 'خواتيم الآيات',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 20، 106، 109، 148، 259',
          text: 'إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
          highlightPhrase: 'إِنَّ اللَّهَ (بالتوكيد)',
        ),
        _SimilarVerse(
          surahRef: 'البقرة: 284 / آل عمران: 29، 189',
          text: 'وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
          highlightPhrase: 'وَاللَّهُ (بالواو)',
        ),
      ],
      memorizationTip:
          'في سورة البقرة كلها جاءت «إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ» إلا في الموضع الأخير (آية 284) فجاءت «وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ».',
    ),
    _MutashabihGroup(
      title: 'وَاللَّهُ بِمَا تَعْمَلُونَ خَبِيرٌ / بَصِيرٌ / عَلِيمٌ',
      category: 'خواتيم الآيات',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 234، 271',
          text: 'وَاللَّهُ بِمَا تَعْمَلُونَ خَبِيرٌ',
          highlightPhrase: 'خَبِيرٌ (في العدة والصدقات)',
        ),
        _SimilarVerse(
          surahRef: 'البقرة: 96، 110، 233، 237، 265',
          text: 'إِنَّ اللَّهَ بِمَا تَعْمَلُونَ بَصِيرٌ',
          highlightPhrase: 'بَصِيرٌ (في الأعمال الظاهرة)',
        ),
      ],
      memorizationTip:
          'تأتي «خَبِيرٌ» غالباً مع ما يتعلق بالسرائر والنفقة والعدة، بينما تأتي «بَصِيرٌ» مع الأعمال الظاهرة والمواقف المشاهدة.',
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  TextSpan _buildHighlightedVerse(
    String text,
    String phrase,
    Color textColor,
    Color highlightColor,
  ) {
    final idx = text.indexOf(phrase);
    if (idx < 0) {
      return TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'UthmanicHafs',
          fontSize: 19,
          height: 1.85,
          color: textColor,
        ),
      );
    }
    return TextSpan(
      style: TextStyle(
        fontFamily: 'UthmanicHafs',
        fontSize: 19,
        height: 1.85,
        color: textColor,
      ),
      children: [
        if (idx > 0) TextSpan(text: text.substring(0, idx)),
        TextSpan(
          text: text.substring(idx, idx + phrase.length),
          style: TextStyle(
            color: highlightColor,
            fontWeight: FontWeight.bold,
            backgroundColor: highlightColor.withValues(alpha: 0.14),
          ),
        ),
        if (idx + phrase.length < text.length)
          TextSpan(text: text.substring(idx + phrase.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;
    final q = _query.trim();

    final filtered = _groups.where((g) {
      final catOk =
          _selectedCategory == 'الكل' || g.category == _selectedCategory;
      if (!catOk) return false;
      if (q.isEmpty) return true;
      return g.title.contains(q) ||
          g.memorizationTip.contains(q) ||
          g.verses.any((v) => v.text.contains(q) || v.surahRef.contains(q));
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'متشابهات القرآن الكريم',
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
                AppDimensions.sm,
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث عن آية أو سورة أو ضابط حفظ...',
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
                      color: cs.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = _categories[index];
                  final selected = cat == _selectedCategory;
                  return ChoiceChip(
                    selected: selected,
                    selectedColor: cs.primary,
                    backgroundColor: theme.cardColor,
                    label: Text(
                      cat,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: selected ? cs.onPrimary : onSurface,
                      ),
                    ),
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد متشابهات مطابقة للبحث',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 17,
                          color: onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        AppDimensions.lg,
                        4,
                        AppDimensions.lg,
                        AppDimensions.xl,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final group = filtered[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.compare_arrows_rounded,
                                    color: cs.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      group.title,
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: cs.primary,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'نسخ',
                                    icon: Icon(
                                      Icons.copy_rounded,
                                      size: 18,
                                      color: onSurface.withValues(alpha: 0.6),
                                    ),
                                    onPressed: () {
                                      final buf = StringBuffer()
                                        ..writeln(group.title)
                                        ..writeln();
                                      for (final v in group.verses) {
                                        buf.writeln('• ${v.surahRef}: ${v.text}');
                                      }
                                      buf.writeln('\nضابط الحفظ: ${group.memorizationTip}');
                                      Clipboard.setData(
                                          ClipboardData(text: buf.toString()));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('تم نسخ المتشابه وضابط الحفظ'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              for (final v in group.verses)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: cs.surface.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: cs.outlineVariant
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        v.surahRef,
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: cs.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      RichText(
                                        textDirection: TextDirection.rtl,
                                        text: _buildHighlightedVerse(
                                          v.text,
                                          v.highlightPhrase,
                                          onSurface,
                                          cs.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: cs.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.lightbulb_outline_rounded,
                                      size: 18,
                                      color: cs.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'ضابط الحفظ: ${group.memorizationTip}',
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 14,
                                          height: 1.5,
                                          color: onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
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
