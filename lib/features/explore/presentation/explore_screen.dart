import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_dimensions.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _selectedFilter = 0;

  final List<String> _filters = ['الكل', 'الأذكار', 'الأدعية', 'الأحاديث', 'العبادات', 'الكتب', 'التفسير', 'السيرة'];

  final List<Map<String, dynamic>> _items = [
    {'icon': Icons.mic_rounded, 'color': const Color(0xFF10B981), 'name': 'تسميع القرآن بالذكاء الاصطناعي', 'detail': 'اختبر حفظك مع تصحيح فوري', 'category': 'الكل', 'route': '/quran-recitation'},
    {'icon': Icons.auto_stories_rounded, 'color': const Color(0xFFD97706), 'name': 'مصحف التجويد الملون', 'detail': '604 صفحة بألوان أحكام التجويد', 'category': 'الكل', 'route': '/mushaf-tajweed'},
    {'icon': Icons.psychology_rounded, 'color': const Color(0xFF8B5CF6), 'name': 'المُحفّظ الذكي', 'detail': 'مراجعة بالتكرار المتباعد', 'category': 'الكل', 'route': '/hifz-coach'},
    {'icon': Icons.event_available_rounded, 'color': const Color(0xFF3B82F6), 'name': 'مُتتبع الختمة الذكي', 'detail': 'خطة مرنة تعيد توزيع الورد', 'category': 'الكل', 'route': '/smart-khatmah'},
    {'icon': Icons.favorite_rounded, 'color': const Color(0xFFEC4899), 'name': 'آية لحالتك الآن', 'detail': 'خريطة المشاعر والقرآن والدعاء', 'category': 'الكل', 'route': '/mood-quran'},
    {'icon': Icons.palette_rounded, 'color': const Color(0xFFF59E0B), 'name': 'استوديو بطاقات الآيات', 'detail': 'صمّم وشارك بطاقات قرآنية كصور', 'category': 'الكل', 'route': '/ayah-card-studio'},
    {'icon': Icons.bedtime_rounded, 'color': const Color(0xFF6366F1), 'name': 'وضع السكينة قبل النوم', 'detail': 'تلاوات هادئة مع مؤقت إيقاف', 'category': 'الكل', 'route': '/sleep-audio'},
    {'icon': Icons.repeat_rounded, 'color': const Color(0xFF0EA5E9), 'name': 'تكرار الآيات وصدى الحفظ', 'detail': 'تكرار آيات وترديد للحفظ', 'category': 'الكل', 'route': '/quran-loop'},
    {'icon': Icons.account_tree_rounded, 'color': const Color(0xFF10B981), 'name': 'المصحف الموضوعي', 'detail': 'آيات القرآن مصنفة بالمواضيع', 'category': 'الكل', 'route': '/thematic-quran'},
    {'icon': Icons.nights_stay_rounded, 'color': const Color(0xFFD97706), 'name': 'رمضان والعبادات الموسمية', 'detail': 'عداد رمضان وأيام البيض والصيام', 'category': 'العبادات', 'route': '/seasonal-worship'},
    {'icon': Icons.edit_note_rounded, 'color': const Color(0xFF8B5CF6), 'name': 'مُفكّرة التدبر والخواطر', 'detail': 'دوّن خواطرك حول الآيات', 'category': 'الكل', 'route': '/quran-journal'},
    {'icon': Icons.quiz_rounded, 'color': const Color(0xFFF59E0B), 'name': 'مسابقات إسلامية', 'detail': 'اختبر معلوماتك بالنقاط والمستويات', 'category': 'الكل', 'route': '/islamic-quiz'},
    {'icon': Icons.insights_rounded, 'color': const Color(0xFFEC4899), 'name': 'بطاقة الإنجاز الأسبوعية', 'detail': 'ملخص عباداتك قابل للمشاركة', 'category': 'الكل', 'route': '/weekly-report'},
    {'icon': Icons.calculate_rounded, 'color': const Color(0xFF14B8A6), 'name': 'حاسبة الزكاة', 'detail': 'احسب زكاتك بدقة', 'category': 'الكل', 'route': '/zakat'},
    {'icon': Icons.calendar_month_rounded, 'color': const Color(0xFF0EA5E9), 'name': 'التقويم الهجري', 'detail': 'المناسبات والتواريخ', 'category': 'الكل', 'route': '/calendar'},
    {'icon': Icons.mosque_rounded, 'color': const Color(0xFFD4AF37), 'name': 'دليل الحج والعمرة', 'detail': 'خطوات النسك بوضوح', 'category': 'الكل', 'route': '/hajj'},
    {'icon': Icons.auto_awesome_rounded, 'color': const Color(0xFFEAB308), 'name': 'أسماء الله الحسنى', 'detail': '99 اسماً ومعانيها', 'category': 'الكل', 'route': '/names'},
    {'icon': Icons.explore_rounded, 'color': const Color(0xFF06B6D4), 'name': 'اتجاه القبلة', 'detail': 'بوصلة دقيقة', 'category': 'الكل', 'route': '/qibla'},
    {'icon': Icons.fingerprint_rounded, 'color': const Color(0xFF22C55E), 'name': 'المسبحة الذكية', 'detail': 'عداد + تنبيه', 'category': 'الكل', 'route': '/tasbeeh'},
    {'icon': Icons.wb_sunny_rounded, 'color': const Color(0xFFF97316), 'name': 'أذكار الصباح', 'detail': 'أذكار الصباح', 'category': 'الأذكار', 'route': '/morning-adhkar'},
    {'icon': Icons.nights_stay_rounded, 'color': const Color(0xFF6366F1), 'name': 'أذكار المساء', 'detail': 'أذكار المساء', 'category': 'الأذكار', 'route': '/evening-adhkar'},
    {'icon': Icons.spa_rounded, 'color': const Color(0xFF10B981), 'name': 'الأذكار المنوعة', 'detail': 'أذكار المناسبات', 'category': 'الأذكار', 'route': '/occasions-adhkar'},
    {'icon': Icons.volunteer_activism_rounded, 'color': const Color(0xFFEC4899), 'name': 'أدعية القرآن', 'detail': '40+ دعاء', 'category': 'الأدعية', 'route': '/dua'},
    {'icon': Icons.menu_book_rounded, 'color': const Color(0xFF14B8A6), 'name': 'الأربعون النووية', 'detail': '42 حديثاً', 'category': 'الأحاديث', 'route': '/hadith/3'},
    {'icon': Icons.library_books_rounded, 'color': const Color(0xFFD97706), 'name': 'صحيح البخاري', 'detail': '7277 حديثاً', 'category': 'الأحاديث', 'route': '/hadith/1'},
    {'icon': Icons.library_books_rounded, 'color': const Color(0xFF0D9488), 'name': 'صحيح مسلم', 'detail': '7459 حديثاً', 'category': 'الأحاديث', 'route': '/hadith/2'},
    {'icon': Icons.star_rounded, 'color': const Color(0xFFEAB308), 'name': 'رياض الصالحين', 'detail': '1903 حديث', 'category': 'الأحاديث', 'route': '/hadith'},
    {'icon': Icons.location_on_rounded, 'color': const Color(0xFFEF4444), 'name': 'خريطة المساجد', 'detail': 'مساجد قريبة منك', 'category': 'الكل', 'route': '/mosque-map'},
    {'icon': Icons.headphones_rounded, 'color': const Color(0xFF3B82F6), 'name': 'استماع القرآن', 'detail': 'تلاوة السور بدون نت', 'category': 'الكل', 'route': '/surah-audio'},
    {'icon': Icons.card_giftcard_rounded, 'color': const Color(0xFF22C55E), 'name': 'تتبع الصدقة', 'detail': 'سجل صدقاتك', 'category': 'الكل', 'route': '/sadaqah'},
    {'icon': Icons.balance_rounded, 'color': const Color(0xFF8B5CF6), 'name': 'فقه العبادات', 'detail': 'أحكام الصلاة والطهارة والصوم والزكاة والحج', 'category': 'العبادات', 'route': '/fiqh'},
    {'icon': Icons.checklist_rounded, 'color': const Color(0xFF06B6D4), 'name': 'الورد اليومي', 'detail': 'برنامجك الروحي', 'category': 'الكل', 'route': '/wird'},
    {'icon': Icons.search_rounded, 'color': const Color(0xFF3B82F6), 'name': 'البحث في القرآن', 'detail': 'ابحث عن أي آية', 'category': 'الكل', 'route': '/quran-search'},
    {'icon': Icons.bookmark_rounded, 'color': const Color(0xFFF59E0B), 'name': 'العلامات المرجعية', 'detail': 'آياتك المحفوظة', 'category': 'الكل', 'route': '/bookmarks'},
    {'icon': Icons.history_edu_rounded, 'color': const Color(0xFF0284C7), 'name': 'كتاب أسباب النزول', 'detail': 'أسباب نزول الآيات والسور', 'category': 'التفسير', 'route': '/asbab-book'},
    {'icon': Icons.local_library_rounded, 'color': const Color(0xFFD97706), 'name': 'المكتبة الإسلامية', 'detail': '200+ كتاب', 'category': 'الكتب', 'route': '/books'},
    {'icon': Icons.account_balance_rounded, 'color': const Color(0xFF10B981), 'name': 'السيرة النبوية', 'detail': 'الرحيق المختوم ومصادر أخرى', 'category': 'السيرة', 'route': '/seerah'},
    {'icon': Icons.import_contacts_rounded, 'color': const Color(0xFF14B8A6), 'name': 'الرحيق المختوم', 'detail': 'السيرة النبوية الكاملة', 'category': 'السيرة', 'route': '/seerah'},
    {'icon': Icons.description_rounded, 'color': const Color(0xFF8B5CF6), 'name': 'زاد المعاد', 'detail': 'فقه السيرة والهدي النبوي', 'category': 'السيرة', 'route': '/book-reader/9'},
    {'icon': Icons.female_rounded, 'color': const Color(0xFFEC4899), 'name': 'قسم المرأة', 'detail': 'أحكام وأدعية خاصة', 'category': 'الكل', 'route': '/womens-section'},
    {'icon': Icons.shield_rounded, 'color': const Color(0xFF22C55E), 'name': 'الرقية الشرعية', 'detail': 'آيات وأدعية للتحصين', 'category': 'الكل', 'route': '/ruqyah'},
    {'icon': Icons.emoji_events_rounded, 'color': const Color(0xFFEAB308), 'name': 'التحديات', 'detail': 'إنجازات ومسابقات قرآنية', 'category': 'الكل', 'route': '/social'},
  ];

  List<Map<String, dynamic>> get _filtered {
    final filter = _filters[_selectedFilter];
    List<Map<String, dynamic>> result = filter == 'الكل' ? _items : _items.where((i) => i['category'] == filter).toList();
    final q = _searchCtrl.text;
    if (q.isNotEmpty) result = result.where((i) => (i['name'] as String).contains(q)).toList();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final primaryMuted = primary.withValues(alpha: 0.3);
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('استكشف'),
        elevation: 0,
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
              child: Column(
                children: [
                  // Search
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    textDirection: TextDirection.rtl,
                    style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16),
                    decoration: InputDecoration(
                      hintText: 'ابحث في المكتبة...',
                      hintStyle: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 16),
                      prefixIcon: Icon(Icons.search, color: primary),
                      filled: true,
                      fillColor: cardBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                        borderSide: BorderSide(color: primaryMuted),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),
                  // Filter chips
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _filters.length,
                      itemBuilder: (context, i) {
                        final selected = i == _selectedFilter;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedFilter = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(left: AppDimensions.sm),
                            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
                            decoration: BoxDecoration(
                              color: selected ? primary : cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                              border: Border.all(color: selected ? primary : primaryMuted),
                            ),
                            child: Text(
                              _filters[i],
                              style: TextStyle(
                                color: selected ? onPrimary : onSurface,
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppDimensions.lg),
                  // AI Featured card
                  _FeaturedAICard(),
                  const SizedBox(height: AppDimensions.lg),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.3,
                crossAxisSpacing: AppDimensions.md,
                mainAxisSpacing: AppDimensions.md,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final item = _filtered[index];
                  return _ExploreCard(item: item);
                },
                childCount: _filtered.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppDimensions.xxl)),
        ],
      ),
    );
  }
}

class _FeaturedAICard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final mutedText = theme.colorScheme.onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: () => context.push('/ai-assistant'),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.xl),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              cardBg,
              Color.lerp(cardBg, primary, 0.14) ?? cardBg,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
          border: Border.all(color: primary, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(color: primary, width: 2),
              ),
              child: Icon(Icons.mosque, color: primary, size: 28),
            ),
            const SizedBox(width: AppDimensions.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إبراهيم AI',
                    style: TextStyle(
                      color: primary,
                      fontFamily: 'Amiri',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'مساعدك الإسلامي الذكي — اسألني أي شيء',
                    style: TextStyle(
                      color: mutedText,
                      fontFamily: 'Amiri',
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: primary, size: 16),
          ],
        ),
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _ExploreCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: () {
        final route = item['route'] as String?;
        if (route != null) context.push(route);
      },
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.md),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: primary.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Builder(
              builder: (_) {
                final iconColor = (item['color'] as Color?) ?? primary;
                final iconData = (item['icon'] as IconData?) ?? Icons.auto_awesome_rounded;
                return Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        iconColor.withValues(alpha: 0.22),
                        iconColor.withValues(alpha: 0.08),
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: iconColor.withValues(alpha: 0.45),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(iconData, color: iconColor, size: 22),
                );
              },
            ),
            const SizedBox(height: AppDimensions.sm),
            Text(
              item['name'] as String,
              style: TextStyle(
                color: onSurface,
                fontFamily: 'Amiri',
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
            ),
            Text(
              item['detail'] as String,
              style: TextStyle(
                color: mutedText,
                fontFamily: 'Inter',
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
