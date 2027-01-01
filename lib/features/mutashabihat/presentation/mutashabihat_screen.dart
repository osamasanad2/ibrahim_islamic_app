import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mushaf_text/mushaf_text.dart';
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

class _AutoMutashabihMatch {
  final Ayah source;
  final List<Ayah> matches;
  final String sharedPhrase;

  const _AutoMutashabihMatch({
    required this.source,
    required this.matches,
    required this.sharedPhrase,
  });
}

/// Fast offline index over all 6,236 ayahs (114 Surahs) using normalized
/// 4-word (and 3-word for short ayahs) n-grams to find real Mutashabihat.
class _QuranMutashabihatIndex {
  static _QuranMutashabihatIndex? _cached;
  static final RegExp _diacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );

  final Map<int, List<Ayah>> bySurah;
  final Map<String, List<Ayah>> phraseMap;

  _QuranMutashabihatIndex._(this.bySurah, this.phraseMap);

  static String _normalize(String s) {
    return s
        .replaceAll(_diacritics, '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Future<_QuranMutashabihatIndex> load() async {
    if (_cached != null) return _cached!;
    final all = await Quran.ayahs();
    final bySurah = <int, List<Ayah>>{};
    final phraseMap = <String, List<Ayah>>{};

    for (final a in all) {
      bySurah.putIfAbsent(a.surah, () => []).add(a);
      final words = _normalize(a.text).split(' ').where((w) => w.isNotEmpty).toList();
      final n = words.length >= 4 ? 4 : (words.length >= 3 ? 3 : 0);
      if (n == 0) continue;
      final seenInAyah = <String>{};
      for (int i = 0; i <= words.length - n; i++) {
        final gram = words.sublist(i, i + n).join(' ');
        if (gram.length < 11) continue;
        if (seenInAyah.add(gram)) {
          phraseMap.putIfAbsent(gram, () => []).add(a);
        }
      }
    }

    // Keep only phrases that occur in 2..25 ayahs (filters out generic formulas)
    phraseMap.removeWhere((_, list) => list.length < 2 || list.length > 25);

    _cached = _QuranMutashabihatIndex._(bySurah, phraseMap);
    return _cached!;
  }

  List<_AutoMutashabihMatch> matchesForSurah(int surahNumber) {
    final ayahs = bySurah[surahNumber] ?? const [];
    final results = <_AutoMutashabihMatch>[];

    for (final a in ayahs) {
      final words = _normalize(a.text).split(' ').where((w) => w.isNotEmpty).toList();
      final n = words.length >= 4 ? 4 : (words.length >= 3 ? 3 : 0);
      if (n == 0) continue;

      final matchedById = <int, Ayah>{};
      String bestPhrase = '';

      for (int i = 0; i <= words.length - n; i++) {
        final gram = words.sublist(i, i + n).join(' ');
        final hits = phraseMap[gram];
        if (hits == null) continue;
        for (final h in hits) {
          if (h.id != a.id) {
            matchedById[h.id] = h;
            if (bestPhrase.isEmpty) bestPhrase = gram;
          }
        }
      }

      if (matchedById.isNotEmpty) {
        final sorted = matchedById.values.toList()
          ..sort((x, y) => x.id.compareTo(y.id));
        results.add(_AutoMutashabihMatch(
          source: a,
          matches: sorted.take(6).toList(),
          sharedPhrase: bestPhrase,
        ));
      }
    }
    return results;
  }
}

class MutashabihatScreen extends StatefulWidget {
  const MutashabihatScreen({super.key});

  @override
  State<MutashabihatScreen> createState() => _MutashabihatScreenState();
}

class _MutashabihatScreenState extends State<MutashabihatScreen> {
  final _searchCtrl = TextEditingController();
  final _surahStripCtrl = ScrollController();
  String _query = '';
  int _selectedSurah = 2; // البقرة by default
  _QuranMutashabihatIndex? _index;
  bool _loadingIndex = true;

  static const double _surahChipApproxWidth = 112.0;

  static const List<_MutashabihGroup> _curatedGroups = [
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
          'ضابط شهير: «البقرة بها بِهِ» — في سورة البقرة وحدها تقدّمت «بِهِ» على «لِغَيْرِ اللَّهِ»، وفي بقية السور تقدّمت «لِغَيْرِ اللَّهِ» على «بِهِ».',
    ),
    _MutashabihGroup(
      title: 'وَيَقْتُلُونَ النَّبِيِّينَ بِغَيْرِ الْحَقِّ / الْأَنبِيَاءَ بِغَيْرِ حَقٍّ',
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
          'في الأنعام الخطاب للفقير بالفعل («مِنْ إملاق») فبدأ برزقهم «نَرْزُقُكُمْ وَإِيَّاهُمْ»؛ وفي الإسراء للغني الذي يخشى الفقر («خشية إملاق») فبدأ برزق الأولاد «نَرْزُقُهُمْ وَإِيَّاكُمْ».',
    ),
    _MutashabihGroup(
      title: 'إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ / وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
      category: 'خواتيم الآيات',
      verses: [
        _SimilarVerse(
          surahRef: 'البقرة: 20، 106، 109، 148، 259',
          text: 'إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
          highlightPhrase: 'إِنَّ اللَّهَ',
        ),
        _SimilarVerse(
          surahRef: 'البقرة: 284 / آل عمران: 29، 189',
          text: 'وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
          highlightPhrase: 'وَاللَّهُ',
        ),
      ],
      memorizationTip:
          'في سورة البقرة كلها جاءت «إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ» إلا في الموضع الأخير (آية 284) فجاءت «وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ».',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initIndex();
  }

  Future<void> _initIndex() async {
    final idx = await _QuranMutashabihatIndex.load();
    if (!mounted) return;
    setState(() {
      _index = idx;
      _loadingIndex = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelectedSurah(_selectedSurah, animate: false);
    });
  }

  void _selectSurah(int surahNumber) {
    if (surahNumber < 1 || surahNumber > 114) return;
    setState(() => _selectedSurah = surahNumber);
    _scrollToSelectedSurah(surahNumber);
  }

  void _scrollToSelectedSurah(int surahNumber, {bool animate = true}) {
    if (!_surahStripCtrl.hasClients) return;
    final viewport = _surahStripCtrl.position.viewportDimension;
    final maxScroll = _surahStripCtrl.position.maxScrollExtent;
    final target = ((surahNumber - 1) * _surahChipApproxWidth -
            (viewport / 2) +
            (_surahChipApproxWidth / 2))
        .clamp(0.0, maxScroll);
    if (animate) {
      _surahStripCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _surahStripCtrl.jumpTo(target);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _surahStripCtrl.dispose();
    super.dispose();
  }

  Future<void> _showSurahPicker() async {
    final search = TextEditingController();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final q = search.text.trim();
          final surahs = Quran.surahs.where((s) {
            if (q.isEmpty) return true;
            return s.nameArabic.contains(q) || '${s.number}' == q;
          }).toList();

          return Directionality(
            textDirection: TextDirection.rtl,
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              maxChildSize: 0.92,
              builder: (_, ctrl) => Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurface.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: TextField(
                      controller: search,
                      onChanged: (_) => setModal(() {}),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن أي سورة (1 - 114)...',
                        prefixIcon: Icon(Icons.search_rounded, color: cs.primary),
                        filled: true,
                        fillColor: theme.cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: ctrl,
                      itemCount: surahs.length,
                      itemBuilder: (_, i) {
                        final s = surahs[i];
                        final selected = s.number == _selectedSurah;
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: selected
                                ? cs.primary
                                : cs.primary.withValues(alpha: 0.14),
                            child: Text(
                              '${s.number}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: selected ? cs.onPrimary : cs.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            'سورة ${s.nameArabic}',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: selected ? cs.primary : cs.onSurface,
                            ),
                          ),
                          trailing: Text(
                            '${s.ayahCount} آية',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 12,
                              color: cs.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                          onTap: () {
                            _selectSurah(s.number);
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    search.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            title: const Text(
              'متشابهات القرآن الكريم',
              style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
            ),
            bottom: TabBar(
              indicatorColor: cs.primary,
              labelColor: cs.primary,
              unselectedLabelColor: cs.onSurface.withValues(alpha: 0.65),
              labelStyle: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              tabs: const [
                Tab(text: 'جميع السور (114 سورة)'),
                Tab(text: 'ضوابط الحفظ المشهورة'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _buildAllSurahsTab(context),
              _buildCuratedTab(context),
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _glassCardDecoration(ThemeData theme, ColorScheme cs) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Color.alphaBlend(cs.primary.withValues(alpha: 0.14), theme.cardColor),
          theme.cardColor,
        ],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: cs.primary.withValues(alpha: 0.45),
        width: 1.1,
      ),
      boxShadow: [
        BoxShadow(
          color: cs.primary.withValues(alpha: 0.14),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  Widget _buildSurahScrollStrip(ThemeData theme, ColorScheme cs) {
    final surahs = Quran.surahs;
    return SizedBox(
      height: 46,
      child: ListView.builder(
        controller: _surahStripCtrl,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
        itemCount: surahs.length,
        itemBuilder: (context, index) {
          final s = surahs[index];
          final selected = s.number == _selectedSurah;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _selectSurah(s.number),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: selected
                      ? LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            cs.primary,
                            Color.alphaBlend(
                              cs.primary.withValues(alpha: 0.78),
                              theme.cardColor,
                            ),
                          ],
                        )
                      : LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Color.alphaBlend(
                              cs.primary.withValues(alpha: 0.08),
                              theme.cardColor,
                            ),
                            theme.cardColor,
                          ],
                        ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? cs.primary
                        : cs.primary.withValues(alpha: 0.30),
                    width: selected ? 1.3 : 1.0,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: cs.primary.withValues(alpha: 0.30),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? cs.onPrimary.withValues(alpha: 0.22)
                            : cs.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${s.number}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: selected ? cs.onPrimary : cs.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.nameArabic,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: selected ? cs.onPrimary : cs.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAllSurahsTab(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;
    final surah = Quran.surah(_selectedSurah);

    if (_loadingIndex || _index == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: cs.primary),
            const SizedBox(height: 12),
            Text(
              'جاري فهرسة متشابهات السور الـ 114...',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 15,
                color: onSurface.withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      );
    }

    final q = _query.trim();
    final allMatches = _index!.matchesForSurah(_selectedSurah);
    final matches = q.isEmpty
        ? allMatches
        : allMatches
            .where((m) =>
                m.source.text.contains(q) ||
                m.matches.any((h) => h.text.contains(q)))
            .toList();

    return Column(
      children: [
        const SizedBox(height: AppDimensions.sm),
        // Fast Horizontal Surah Scroll Strip (1..114)
        _buildSurahScrollStrip(theme, cs),
        // Active Surah summary + glowing count pill + quick "فهرس 114" button
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.lg,
            AppDimensions.sm,
            AppDimensions.lg,
            AppDimensions.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'سورة ${surah.nameArabic}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color.alphaBlend(
                              cs.primary.withValues(alpha: 0.22),
                              theme.cardColor,
                            ),
                            Color.alphaBlend(
                              cs.primary.withValues(alpha: 0.10),
                              theme.cardColor,
                            ),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: cs.primary.withValues(alpha: 0.50),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: cs.primary.withValues(alpha: 0.20),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        '${matches.length} متشابه',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _showSurahPicker,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color.alphaBlend(
                          cs.primary.withValues(alpha: 0.16),
                          theme.cardColor,
                        ),
                        theme.cardColor,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: 0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: cs.primary.withValues(alpha: 0.12),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'فهرس 114',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: cs.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.lg,
            0,
            AppDimensions.lg,
            AppDimensions.sm,
          ),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث داخل متشابهات السورة...',
              prefixIcon: Icon(Icons.search_rounded, color: cs.primary),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'مسح البحث',
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: onSurface.withValues(alpha: 0.6),
                      ),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Color.alphaBlend(
                cs.primary.withValues(alpha: 0.06),
                theme.cardColor,
              ),
              isDense: true,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: cs.primary.withValues(alpha: 0.30),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: cs.primary,
                  width: 1.3,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: matches.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'لا توجد آيات متشابهة لفظياً في سورة ${surah.nameArabic}. اختر سورة أخرى من الشريط بالأعلى.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 16,
                        color: onSurface.withValues(alpha: 0.68),
                      ),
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
                  itemCount: matches.length,
                  itemBuilder: (context, index) {
                    final item = matches[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(15),
                      decoration: _glassCardDecoration(theme, cs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      cs.primary.withValues(alpha: 0.22),
                                      cs.primary.withValues(alpha: 0.10),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: cs.primary.withValues(alpha: 0.40),
                                  ),
                                ),
                                child: Text(
                                  '${surah.nameArabic} • آية ${item.source.number}',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: cs.primary,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'نسخ',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.copy_rounded,
                                  size: 18,
                                  color: cs.primary.withValues(alpha: 0.8),
                                ),
                                onPressed: () {
                                  final buf = StringBuffer()
                                    ..writeln(
                                        '${surah.nameArabic} (${item.source.number}): ${item.source.text}')
                                    ..writeln('\nالآيات المتشابهة:');
                                  for (final m in item.matches) {
                                    buf.writeln(
                                        '• ${Quran.surah(m.surah).nameArabic} (${m.number}): ${m.text}');
                                  }
                                  Clipboard.setData(
                                      ClipboardData(text: buf.toString()));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تم نسخ المتشابهات'),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.source.text,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'UthmanicHafs',
                              fontSize: 19.5,
                              height: 1.9,
                              color: onSurface,
                            ),
                          ),
                          Divider(
                            height: 20,
                            color: cs.primary.withValues(alpha: 0.22),
                          ),
                          Text(
                            'المواضع المتشابهة في القرآن (${item.matches.length}):',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: cs.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final m in item.matches)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: Color.alphaBlend(
                                  cs.primary.withValues(alpha: 0.05),
                                  theme.cardColor,
                                ),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: cs.primary.withValues(alpha: 0.24),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            cs.primary.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'سورة ${Quran.surah(m.surah).nameArabic} • آية ${m.number}',
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: cs.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    m.text,
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      fontFamily: 'UthmanicHafs',
                                      fontSize: 17.5,
                                      height: 1.85,
                                      color: onSurface.withValues(alpha: 0.92),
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
    );
  }

  Widget _buildCuratedTab(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;

    return ListView.builder(
      padding: const EdgeInsets.all(AppDimensions.lg),
      itemCount: _curatedGroups.length,
      itemBuilder: (context, index) {
        final group = _curatedGroups[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(15),
          decoration: _glassCardDecoration(theme, cs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      group.title,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: cs.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: cs.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      group.category,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: cs.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final v in group.verses)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      cs.primary.withValues(alpha: 0.05),
                      theme.cardColor,
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            v.surahRef,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: cs.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        v.text,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'UthmanicHafs',
                          fontSize: 18.5,
                          height: 1.85,
                          color: onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      cs.primary.withValues(alpha: 0.16),
                      cs.primary.withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'ضابط الحفظ: ${group.memorizationTip}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 14,
                    height: 1.55,
                    color: onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
