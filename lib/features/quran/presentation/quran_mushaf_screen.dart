import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mushaf_text/mushaf_text.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/providers/mushaf_style_provider.dart';
import '../../../core/widgets/printed_mushaf_page.dart';
import '../../../core/services/recent_activity_service.dart';
import '../../../data/quran/quran_providers.dart';
import '../../../core/storage/local_storage.dart';
import 'ayah_tafsir_sheet.dart';

class QuranMushafScreen extends ConsumerStatefulWidget {
  final int initialPage;
  final bool tajweedMode;
  const QuranMushafScreen({super.key, this.initialPage = 0, this.tajweedMode = false});

  @override
  ConsumerState<QuranMushafScreen> createState() => _QuranMushafScreenState();
}

class _QuranMushafScreenState extends ConsumerState<QuranMushafScreen> {
  late PageController _pageController;
  int _currentPage = 1;
  final _storage = LocalStorage();
  bool _isNightMode = false;
  int _bookmarkedPage = 0;

  @override
  void initState() {
    super.initState();
    recordActivity(id: 'mushaf', title: 'المصحف الشريف', subtitle: 'قراءة القرآن', route: '/mushaf', icon: '📖');
    final lastPage = _storage.getQuranPage();
    _currentPage = widget.initialPage > 0 ? widget.initialPage : lastPage;
    _pageController = PageController(initialPage: _currentPage - 1);
    _isNightMode = _storage.getBool('mushaf_night_mode', defaultValue: false);
    _bookmarkedPage = _storage.getQuranBookmark();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _saveLastPage(int page) {
    _storage.saveQuranPage(page);
  }

  void _toggleNightMode() {
    setState(() {
      _isNightMode = !_isNightMode;
      _storage.saveBool('mushaf_night_mode', _isNightMode);
    });
  }

  void _onPageChanged(int idx) {
    final page = idx + 1;
    setState(() => _currentPage = page);
    _saveLastPage(page);
  }

  void _toggleBookmark() {
    setState(() {
      _bookmarkedPage = _bookmarkedPage == _currentPage ? 0 : _currentPage;
      _storage.saveQuranBookmark(_bookmarkedPage);
    });
    if (_bookmarkedPage == _currentPage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ الصفحة كعلامة مرجعية', style: TextStyle(fontFamily: 'Amiri')),
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }



  @override
  Widget build(BuildContext context) {
    final mushafColors = _isNightMode ? MushafColors.dark : MushafColors.light;
    final fgColor = _isNightMode ? const Color(0xFFE8DFCE) : const Color(0xFF2C2218);
    final isBookmarked = _bookmarkedPage == _currentPage;
    final surahName = PrintedMushafPage.surahNameForPage(_currentPage);
    final juzHizb = juzHizbForPage(_currentPage);

    return Scaffold(
      backgroundColor: mushafColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            // Slim, non-overlapping top header bar
            Container(
              height: 44,
              color: mushafColors.paper,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                      _currentPage == 605
                          ? 'دعاء ختم القرآن'
                          : 'سورة $surahName • صفحة ${PrintedMushafPage.arabicIndicNumerals(_currentPage)} • جزء ${PrintedMushafPage.arabicIndicNumerals(juzHizb.juz)} • حزب ${PrintedMushafPage.arabicIndicNumerals(juzHizb.hizb)}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(
                        color: fgColor,
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      ),
                    ),
                  ),
                  // تبديل رسمة المصحف (الطبعة) من القارئ مباشرة، بجانب
                  // زر الفهرس، دون الذهاب إلى الملف الشخصي.
                  IconButton(
                    key: const ValueKey('mushaf_edition_button'),
                    icon: Icon(Icons.menu_book_outlined, color: fgColor, size: 20),
                    onPressed: () => _showEditionSheet(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: 'رسمة المصحف',
                  ),
                  IconButton(
                    icon: Icon(Icons.format_list_bulleted, color: fgColor, size: 20),
                    onPressed: () => _showIndexSheet(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: 'فهرس السور',
                  ),
                  IconButton(
                    icon: Icon(
                      isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      color: isBookmarked ? AppColors.gold : fgColor,
                      size: 20,
                    ),
                    onPressed: _toggleBookmark,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: isBookmarked ? 'إزالة العلامة' : 'حفظ الصفحة',
                  ),
                  IconButton(
                    icon: Icon(
                      _isNightMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                      color: fgColor,
                      size: 20,
                    ),
                    onPressed: _toggleNightMode,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: _isNightMode ? 'الوضع النهاري' : 'الوضع الليلي',
                  ),
                ],
              ),
            ),
            // Full, unobstructed 604-page Mushaf view
            Expanded(
              // المصحف العربي يُقلَّب من اليمين إلى اليسار دائمًا مهما
              // كانت لغة الواجهة: الصفحة التالية على اليسار، والسحب
              // نحو اليمين يأتي بها. Directionality.rtl وحدها تحقق
              // ذلك؛ reverse: true فوقها كانت تعكس الاتجاه خطأً في
              // الواجهة العربية.
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: 605,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, idx) {
                    if (idx == 604) {
                      return _DuaKhatmPage(isNightMode: _isNightMode);
                    }
                    return _MushafPage(
                      pageNumber: idx + 1,
                      isNightMode: _isNightMode,
                      tajweedMode: widget.tajweedMode,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditionSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _EditionSheet(isNightMode: _isNightMode),
    );
  }

  void _showIndexSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _IndexSheet(
        onPageSelected: (page) {
          Navigator.pop(context);
          _pageController.jumpToPage(page - 1);
        },
      ),
    );
  }
}

/// ورقة تبديل رسمة المصحف من داخل القارئ: الطبعة المطبوعة 1421
/// (الافتراضية) بجانب الطبعات السابقة، بعلامة على المختارة حاليًا.
/// الاختيار يُحفظ فورًا ويُطبَّق على نفس الصفحة دون مغادرتها.
class _EditionSheet extends ConsumerWidget {
  final bool isNightMode;
  const _EditionSheet({required this.isNightMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeEdition = ref.watch(mushafStyleProvider);
    final bgColor = isNightMode ? AppColors.navy : const Color(0xFFFDF7E7);
    final fgColor = isNightMode ? const Color(0xFFE8DFCE) : const Color(0xFF2C2218);
    final accent = isNightMode ? AppColors.gold : const Color(0xFF2E7D5B);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        key: const ValueKey('mushaf_edition_sheet'),
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: fgColor.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'رسمة المصحف',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: fgColor,
              ),
            ),
            const SizedBox(height: 8),
            for (final edition in MushafScriptEdition.values)
              ListTile(
                key: ValueKey('mushaf_edition_${edition.id}'),
                leading: Icon(
                  edition == activeEdition
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: edition == activeEdition
                      ? accent
                      : fgColor.withValues(alpha: 0.45),
                  size: 22,
                ),
                title: Text(
                  edition.title,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 17,
                    fontWeight: edition == activeEdition
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: fgColor,
                  ),
                ),
                subtitle: Text(
                  edition.subtitle,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    color: fgColor.withValues(alpha: 0.65),
                  ),
                ),
                selected: edition == activeEdition,
                selectedTileColor: accent.withValues(alpha: 0.10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onTap: () {
                  // التبديل فوري على نفس الصفحة والحفظ يكمل في الخلفية؛
                  // لا ننتظر كتابة التخزين قبل إغلاق الورقة.
                  ref.read(mushafStyleProvider.notifier).setEdition(edition);
                  Navigator.pop(context);
                },
              ),
          ],
          ),
          ),
        ),
      ),
    );
  }
}

class _MushafPage extends ConsumerStatefulWidget {
  final int pageNumber;
  final bool isNightMode;
  final bool tajweedMode;
  const _MushafPage({
    required this.pageNumber,
    required this.isNightMode,
    this.tajweedMode = false,
  });

  @override
  ConsumerState<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends ConsumerState<_MushafPage> {
  final _transformController = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transformController.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transformController.removeListener(_onTransformChanged);
    _transformController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final zoomed = _transformController.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed && mounted) {
      setState(() => _zoomed = zoomed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageNumber = widget.pageNumber;
    final isNightMode = widget.isNightMode;
    final tajweedMode = widget.tajweedMode;
    final mushafEdition = ref.watch(mushafStyleProvider);
    final mushafColors = isNightMode ? MushafColors.dark : MushafColors.light;
    final borderColor = isNightMode
        ? const Color(0xFF4A6B5C)
        : const Color(0xFF2E7D5B);
    final innerBorderColor = isNightMode
        ? const Color(0xFFD4AF37).withValues(alpha: 0.45)
        : const Color(0xFFC59B27);

    final pageWidget = mushafEdition.isPrinted
        ? PrintedMushafPage(
            pageNumber: pageNumber.clamp(1, 604),
            isNightMode: isNightMode,
            showPageNumber: true,
            tajweedColors:
                tajweedMode || ref.watch(mushafTajweedColorsProvider),
            onAyahLongPress: (surah, ayah) => AyahTafsirSheet.show(
              context,
              ayahId: globalAyahId(surah, ayah),
              isNightMode: isNightMode,
            ),
          )
        : (!tajweedMode && mushafEdition != MushafScriptEdition.madani1405)
            ? _CustomScriptMushafPage(
                pageNumber: pageNumber.clamp(1, 604),
                edition: mushafEdition,
                isNightMode: isNightMode,
              )
            : MushafPage(
                page: pageNumber.clamp(1, 604),
                tajweed:
                    tajweedMode || ref.watch(mushafTajweedColorsProvider),
                colors: mushafColors,
                maxFontSize: 34 + mushafEdition.fontSizeDelta,
                onAyahTap: (ayahId) => AyahTafsirSheet.show(
                  context,
                  ayahId: ayahId,
                  isNightMode: isNightMode,
                ),
                onTajweedTap: tajweedMode
                    ? (hit) => _showTajweedRuleSheet(context, hit, isNightMode)
                    : null,
              );

    return InteractiveViewer(
      transformationController: _transformController,
      // عند عدم التكبير لا يُفعَّل التحريك حتى لا يسرق سحبة تقليب
      // الصفحة من PageView؛ بعد التكبير بالأصبعين يعود التحريك.
      panEnabled: _zoomed,
      minScale: 1.0,
      maxScale: 3.0,
      child: Container(
        color: mushafColors.paper,
        padding: const EdgeInsets.all(6),
        // الطبعة المطبوعة تحمل إطارها المزخرف الخاص (حدود وترويسة
        // سورة/جزء وصندوق رقم صفحة) فلا يُرسم حولها حدّ ثانٍ؛ بقية
        // الطبعات تبقى بإطارها المزدوج المعتاد كما هي.
        child: mushafEdition.isPrinted
            ? pageWidget
            : Container(
                decoration: BoxDecoration(
                  color: mushafColors.paper,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor, width: 2.2),
                ),
                padding: const EdgeInsets.all(3),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: innerBorderColor, width: 1.2),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: pageWidget,
                ),
              ),
      ),
    );
  }

  void _showTajweedRuleSheet(
    BuildContext context,
    TajweedHit hit,
    bool nightMode,
  ) {
    final rule = hit.rule;
    showModalBottomSheet(
      context: context,
      backgroundColor: nightMode ? AppColors.navy : Color(0xFFFDF7E7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: rule.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      rule.label,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: nightMode ? Colors.white : const Color(0xFF1A252F),
                      ),
                    ),
                  ),
                  if (rule.amount.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: rule.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        rule.amount,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: rule.color,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                rule.definition,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 16,
                  height: 1.6,
                  color: nightMode ? Colors.white70 : Colors.black87,
                ),
              ),
              if (rule.source.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'المرجع: ${rule.source}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: nightMode ? AppColors.gold : Color(0xFF2E7D5B),
                  ),
                ),
              ],
              if (rule.evidence.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  rule.evidence,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: nightMode ? Colors.white60 : Colors.black54,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DuaKhatmPage extends StatelessWidget {
  final bool isNightMode;
  const _DuaKhatmPage({required this.isNightMode});

  @override
  Widget build(BuildContext context) {
    final bgColor = isNightMode ? const Color(0xFF121212) : const Color(0xFFFDF7E7);
    final textColor = isNightMode ? Colors.white70 : const Color(0xFF3A2E1C);
    final accentColor = isNightMode ? AppColors.gold : Color(0xFF8B7355);
    final dividerColor = isNightMode ? Colors.white12 : const Color(0xFFD4C5A9);
    final cardBg = isNightMode ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF5F0E6);

    return Container(
      color: bgColor,
      child: InteractiveViewer(
        minScale: 1.0,
        maxScale: 3.0,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
          child: Column(
            children: [
              // Bismillah
              Text(
                'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: accentColor,
                  fontFamily: 'Amiri',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 32),

              // Title
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: dividerColor),
                ),
                child: Text(
                  'دُعَاءُ خَتْمِ الْقُرْآنِ الْكَرِيمِ',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accentColor,
                    fontFamily: 'Amiri',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 40),

              // Dua text
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: dividerColor),
                ),
                child: Text(
                  'اللَّهُمَّ ارْحَمْنِي بِالْقُرْآنِ الْعَظِيمِ، وَاجْعَلْهُ لِي إِمَامًا وَنُورًا وَهُدًى وَرَحْمَةً، اللَّهُمَّ ذَكِّرْنِي مِنْهُ مَا نَسِيتُ، وَعَلِّمْنِي مِنْهُ مَا جَهِلْتُ، وَارْزُقْنِي تِلَاوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ، وَاجْعَلْهُ لِي حُجَّةً يَا رَبَّ الْعَالَمِينَ.\n\n'
                  'اللَّهُمَّ أَصْلِحْ لِي دِينِي الَّذِي هُوَ عِصْمَةُ أَمْرِي، وَأَصْلِحْ لِي دُنْيَايَ الَّتِي فِيهَا مَعَاشِي، وَأَصْلِحْ لِي آخِرَتِي الَّتِي فِيهَا مَعَادِي، وَاجْعَلِ الْحَيَاةَ زِيَادَةً لِي فِي كُلِّ خَيْرٍ، وَاجْعَلِ الْمَوْتَ رَاحَةً لِي مِنْ كُلِّ شَرٍّ.\n\n'
                  'اللَّهُمَّ اجْعَلْ خَيْرَ عُمْرِي آخِرَهُ، وَخَيْرَ عَمَلِي خَوَاتِمَهُ، وَخَيْرَ أَيَّامِي يَوْمَ أَلْقَاكَ فِيهِ.\n\n'
                  'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِيشَةً هَنِيَّةً، وَمِيتَةً سَوِيَّةً، وَمَرَدًّا غَيْرَ مُخْزٍ وَلَا فَاضِحٍ.\n\n'
                  'اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ الْمَسْأَلَةِ، وَخَيْرَ الدُّعَاءِ، وَخَيْرَ النَّجَاحِ، وَخَيْرَ الْعَمَلِ، وَخَيْرَ الثَّوَابِ، وَخَيْرَ الْحَيَاةِ، وَخَيْرَ الْمَمَاتِ، وَثَبِّتْنِي ثَقِّلْ بِهِ مَوَازِينِي، وَحَقِّقْ بِهِ إِيمَانِي، وَارْفَعْ بِهِ دَرَجَتِي، وَتَقَبَّلْهُ مِنِّي يَا أَرْحَمَ الرَّاحِمِينَ.\n\n'
                  'اللَّهُمَّ لَا تَجْعَلْهُ عَلَيَّ سُلْطَانًا وَلَا حُجَّةً، وَلَا تَجْعَلْهُ لِي شَيْئًا أَخَافُهُ يَوْمَ الْقِيَامَةِ، وَاجْعَلْهُ لِي نُورًا مِنْ بَيْنِ يَدَيَّ، وَمِنْ خَلْفِي، وَعَنْ يَمِينِي، وَعَنْ شِمَالِي، وَمِنْ فَوْقِي، وَمِنْ تَحْتِي، يَا ذَا الْجَلَالِ وَالْإِكْرَامِ.\n\n'
                  'اللَّهُمَّ اغْفِرْ لِي وَلِوَالِدَيَّ وَلِلْمُسْلِمِينَ وَالْمُسْلِمَاتِ، الْأَحْيَاءِ مِنْهُمْ وَالْأَمْوَاتِ، إِنَّكَ سَمِيعٌ قَرِيبٌ مُجِيبُ الدَّعَوَاتِ.\n\n'
                  'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ.\n'
                  'وَصَلَّى اللَّهُ عَلَى سَيِّدِنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ وَسَلَّمَ تَسْلِيمًا كَثِيرًا.\n'
                  'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ.',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textColor,
                    fontFamily: 'Amiri',
                    fontSize: 18,
                    height: 2.2,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 40),

              // App Logo
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/images/app_icon.png', height: 56, width: 56),
              ),
              const SizedBox(height: 12),
              Text(
                'تطبيق إبراهيم',
                style: TextStyle(
                  color: accentColor,
                  fontFamily: 'Amiri',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),

              // Closing dua
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: dividerColor),
                ),
                child: Text(
                  'تقبل الله منا ومنكم صالح الأعمال\nولا تنسونا من صالح دعاكم',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accentColor,
                    fontFamily: 'Amiri',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    height: 1.8,
                  ),
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexSheet extends ConsumerWidget {
  final Function(int) onPageSelected;
  const _IndexSheet({required this.onPageSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surahsAsync = ref.watch(surahListProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          Text('فهرس السور', style: TextStyle(color: AppColors.gold, fontFamily: 'Amiri', fontSize: 20, fontWeight: FontWeight.bold)),
          Divider(color: AppColors.goldMuted, height: 32),
          Expanded(
            child: surahsAsync.when(
              loading: () => Center(child: CircularProgressIndicator(color: AppColors.gold)),
              error: (_, __) => const Center(child: Text('خطأ في تحميل الفهرس', style: TextStyle(color: Colors.red))),
              data: (surahs) => ListView.builder(
                itemCount: surahs.length,
                itemBuilder: (context, index) {
                  final surah = surahs[index];
                  return ListTile(
                    leading: Container(
                      width: 36, height: 36,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.goldMuted)),
                      alignment: Alignment.center,
                      child: Text('${surah.number}', style: TextStyle(color: AppColors.gold, fontSize: 12)),
                    ),
                    title: Text(surah.nameArabic, style: const TextStyle(color: Colors.white, fontFamily: 'Amiri', fontSize: 18)),
                    subtitle: Text('${surah.revelationType == 'Meccan' ? 'مكية' : 'مدنية'} • آياتها ${surah.ayahs}',
                        style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    trailing: Text('صفحة ${surah.startPage}', style: TextStyle(color: AppColors.gold, fontFamily: 'Amiri', fontSize: 14)),
                    onTap: () => onPageSelected(surah.startPage),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomScriptMushafPage extends StatefulWidget {
  final int pageNumber;
  final MushafScriptEdition edition;
  final bool isNightMode;

  const _CustomScriptMushafPage({
    required this.pageNumber,
    required this.edition,
    required this.isNightMode,
  });

  @override
  State<_CustomScriptMushafPage> createState() =>
      _CustomScriptMushafPageState();
}

class _CustomScriptMushafPageState extends State<_CustomScriptMushafPage> {
  late Future<List<Ayah>> _pageFuture;
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _pageFuture = Quran.page(widget.pageNumber);
  }

  @override
  void didUpdateWidget(covariant _CustomScriptMushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _pageFuture = Quran.page(widget.pageNumber);
    }
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  String _toArabicIndic(int n) {
    const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => d[int.tryParse(c) ?? 0]).join();
  }

  static final RegExp _diacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );

  static const Set<String> _divineWords = {
    'الله', 'لله', 'بالله', 'تالله', 'والله', 'فالله', 'اللهم',
    'الرحمن', 'الرحيم', 'رب', 'ربك', 'ربه', 'ربهم', 'بربهم',
    'ربكم', 'ربنا', 'ربي', 'ربها', 'لربهم', 'لربه', 'لربك',
    'وهو', 'هو', 'العزيز', 'الغفور', 'العليم', 'الحكيم', 'القدير',
  };

  bool _isDivineWord(String rawWord) {
    final cleaned = rawWord
        .replaceAll(_diacriticsRegex, '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .trim();
    return _divineWords.contains(cleaned);
  }

  List<InlineSpan> _buildAyahSpans(
    BuildContext context,
    Ayah ayah,
    bool isGolden,
    Color textColor,
    Color accentColor,
  ) {
    final rec = TapGestureRecognizer()
      ..onTap = () => AyahTafsirSheet.show(
            context,
            ayahId: ayah.id,
            isNightMode: widget.isNightMode,
          );
    _recognizers.add(rec);

    if (!isGolden) {
      return [
        TextSpan(text: '${ayah.text.trim()} ', recognizer: rec),
        TextSpan(
          text: '﴿${_toArabicIndic(ayah.number)}﴾ ',
          style: TextStyle(color: accentColor, fontSize: 19),
        ),
      ];
    }

    const divineRed = Color(0xFFC83226);
    final words = ayah.text.trim().split(RegExp(r'\s+'));
    return [
      for (final w in words)
        TextSpan(
          text: '$w ',
          recognizer: rec,
          style: _isDivineWord(w) ? const TextStyle(color: divineRed) : null,
        ),
      TextSpan(
        text: '﴿${_toArabicIndic(ayah.number)}﴾ ',
        style: TextStyle(
          color: accentColor,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isGolden = widget.edition.isGoldenAllah;
    final paperColor = isGolden
        ? (widget.isNightMode
            ? const Color(0xFF1A1712)
            : const Color(0xFFFDF8EC))
        : Colors.transparent;
    final textColor =
        widget.isNightMode ? const Color(0xFFF3EFE6) : const Color(0xFF1A1A1A);
    final accentColor = isGolden
        ? (widget.isNightMode
            ? const Color(0xFFD4AF37)
            : const Color(0xFF9C7830))
        : (widget.isNightMode
            ? const Color(0xFFD4AF37)
            : const Color(0xFF1E6B4B));
    final isOpening = widget.pageNumber == 1 || widget.pageNumber == 2;

    return FutureBuilder<List<Ayah>>(
      future: _pageFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(
            child: CircularProgressIndicator(color: accentColor),
          );
        }

        for (final r in _recognizers) {
          r.dispose();
        }
        _recognizers.clear();

        final ayahs = snapshot.data!;
        final sections =
            <({int surahNumber, bool startsSurah, List<Ayah> ayahs})>[];
        for (final a in ayahs) {
          if (sections.isEmpty || a.number == 1) {
            sections.add((
              surahNumber: a.surah,
              startsSurah: a.number == 1,
              ayahs: [a],
            ));
          } else {
            sections.last.ayahs.add(a);
          }
        }

        return Container(
          color: paperColor,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isOpening ? 16 : 10,
                vertical: isOpening ? 20 : 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final section in sections) ...[
                    if (section.startsSurah) ...[
                      Builder(
                        builder: (context) {
                          final surah = Quran.surah(section.surahNumber);
                          if (isGolden) {
                            return Container(
                              margin: const EdgeInsets.only(top: 4, bottom: 10),
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: accentColor,
                                  width: 1.6,
                                ),
                                gradient: LinearGradient(
                                  colors: [
                                    accentColor.withValues(alpha: 0.25),
                                    accentColor.withValues(alpha: 0.08),
                                    accentColor.withValues(alpha: 0.25),
                                  ],
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: accentColor.withValues(alpha: 0.6),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: paperColor,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: accentColor),
                                      ),
                                      child: Text(
                                        'ترتيبها\n${_toArabicIndic(surah.number)}',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 10,
                                          height: 1.15,
                                          fontWeight: FontWeight.bold,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        'سُورَةُ ${surah.nameArabic}',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: widget.edition.fontFamily,
                                          fontSize: 23,
                                          fontWeight: FontWeight.bold,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: paperColor,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: accentColor),
                                      ),
                                      child: Text(
                                        'آياتها\n${_toArabicIndic(surah.ayahCount)}',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 10,
                                          height: 1.15,
                                          fontWeight: FontWeight.bold,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }
                          return Container(
                            margin: const EdgeInsets.only(top: 4, bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 14,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: accentColor.withValues(alpha: 0.55),
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              'سُورَةُ ${surah.nameArabic}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: widget.edition.fontFamily,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          );
                        },
                      ),
                      if (section.surahNumber != 1 && section.surahNumber != 9)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: isGolden
                              ? RichText(
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                  text: TextSpan(
                                    style: TextStyle(
                                      fontFamily: widget.edition.fontFamily,
                                      fontSize: 23,
                                      color: textColor,
                                    ),
                                    children: const [
                                      TextSpan(text: 'بِسْمِ '),
                                      TextSpan(
                                        text: 'ٱللَّهِ ',
                                        style: TextStyle(
                                          color: Color(0xFFC83226),
                                        ),
                                      ),
                                      TextSpan(text: 'ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'),
                                    ],
                                  ),
                                )
                              : Text(
                                  'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: widget.edition.fontFamily,
                                    fontSize: 22,
                                    color: textColor,
                                  ),
                                ),
                        ),
                    ],
                    RichText(
                      textAlign:
                          isOpening ? TextAlign.center : TextAlign.justify,
                      textDirection: TextDirection.rtl,
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: widget.edition.fontFamily,
                          fontSize: 23 + widget.edition.fontSizeDelta,
                          height: widget.edition.lineHeight,
                          color: textColor,
                        ),
                        children: [
                          for (final ayah in section.ayahs)
                            ..._buildAyahSpans(
                              context,
                              ayah,
                              isGolden,
                              textColor,
                              accentColor,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Center(
                    child: Text(
                      _toArabicIndic(widget.pageNumber),
                      style: TextStyle(
                        fontFamily: widget.edition.fontFamily,
                        fontSize: 15,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
