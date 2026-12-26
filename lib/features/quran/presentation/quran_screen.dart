import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/storage/local_storage.dart';
import '../../../data/quran/quran_providers.dart';
import '../../../data/quran/surah_meta.dart';
import 'quran_mushaf_screen.dart';

class QuranScreen extends ConsumerStatefulWidget {
  const QuranScreen({super.key});

  @override
  ConsumerState<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends ConsumerState<QuranScreen> {
  List<SurahMeta> _filtered = [];
  bool _loaded = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final _storage = LocalStorage();

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearch() {
    final surahs = ref.read(surahListProvider).valueOrNull ?? [];
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = q.isEmpty
          ? surahs
          : surahs.where((s) =>
              s.nameArabic.contains(q) ||
              s.nameEnglish.toLowerCase().contains(q) ||
              s.number.toString() == q).toList();
    });
  }

  Future<void> _openMushafResume() async {
    await context.push('/mushaf');
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final surahsAsync = ref.watch(surahListProvider);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final onSurface = theme.colorScheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.65);
    final cardColor = theme.cardColor;
    final lastPage = _storage.getQuranPage();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.mic_rounded, color: primary),
            tooltip: 'تسميع القرآن بالذكاء الاصطناعي',
            onPressed: () => context.push('/quran-recitation'),
          ),
          IconButton(
            icon: Icon(Icons.menu_book, color: primary),
            tooltip: 'وضع المصحف',
            onPressed: _openMushafResume,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearch(theme),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.lg,
              0,
              AppDimensions.lg,
              AppDimensions.sm,
            ),
            child: InkWell(
              onTap: _openMushafResume,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.md,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                  border: Border.all(
                    color: primary.withValues(alpha: 0.55),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: primary.withValues(alpha: 0.14),
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'متابعة القراءة من صفحة $lastPage',
                            style: TextStyle(
                              color: primary,
                              fontFamily: 'Amiri',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'افتح المصحف مباشرة عند آخر صفحة توقفت عندها',
                            style: TextStyle(
                              color: muted,
                              fontFamily: 'Amiri',
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_left,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (LocalStorage().getQuranBookmark() > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.lg,
                0,
                AppDimensions.lg,
                AppDimensions.sm,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                onTap: () async {
                  final bm = LocalStorage().getQuranBookmark();
                  await context.push('/mushaf?page=$bm');
                  if (mounted) setState(() {});
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                    border: Border.all(color: primary.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.bookmark_rounded, color: primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'الانتقال للصفحة المحفوظة (ص ${LocalStorage().getQuranBookmark()})',
                          style: TextStyle(
                            color: primary,
                            fontFamily: 'Amiri',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_left, color: primary, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.lg,
              0,
              AppDimensions.lg,
              AppDimensions.md,
            ),
            child: InkWell(
              onTap: () => context.push('/quran-recitation'),
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.md,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                  border: Border.all(
                    color: primary.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: primary.withValues(alpha: 0.14),
                      child: Icon(
                        Icons.mic_rounded,
                        color: primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'تسميع القرآن بالذكاء الاصطناعي',
                            style: TextStyle(
                              color: primary,
                              fontFamily: 'Amiri',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'اختبر حفظك صوتياً مع تصحيح الأخطاء وملاحظات التجويد',
                            style: TextStyle(
                              color: muted,
                              fontFamily: 'Amiri',
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_left,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: surahsAsync.when(
              loading: () => Center(child: CircularProgressIndicator(color: primary)),
              error: (e, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.wifi_off, color: muted, size: 48),
                    const SizedBox(height: AppDimensions.md),
                    Text(
                      'تعذّر تحميل القرآن',
                      style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 20),
                    ),
                    const SizedBox(height: AppDimensions.md),
                    Text(
                      e.toString(),
                      style: TextStyle(color: muted, fontFamily: 'Inter', fontSize: 12),
                    ),
                    const SizedBox(height: AppDimensions.md),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(surahListProvider),
                      style: ElevatedButton.styleFrom(backgroundColor: primary),
                      child: Text('إعادة المحاولة', style: TextStyle(color: onPrimary)),
                    ),
                  ],
                ),
              ),
              data: (surahs) {
                if (!_loaded) {
                  _filtered = surahs;
                  _loaded = true;
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
                  itemCount: _filtered.length,
                  itemBuilder: (context, index) {
                    final surah = _filtered[index];
                    return _SurahTile(
                      surah: surah,
                      storage: _storage,
                      onReturn: () {
                        if (mounted) setState(() {});
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(ThemeData theme) {
    final primary = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.all(AppDimensions.lg),
      child: TextField(
        controller: _searchCtrl,
        textDirection: TextDirection.rtl,
        style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16),
        decoration: InputDecoration(
          hintText: 'ابحث عن سورة...',
          hintStyle: TextStyle(color: muted, fontFamily: 'Amiri', fontSize: 16),
          prefixIcon: Icon(Icons.search, color: primary),
          filled: true,
          fillColor: theme.cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            borderSide: BorderSide(color: primary.withValues(alpha: 0.25)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            borderSide: BorderSide(color: primary),
          ),
        ),
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  final SurahMeta surah;
  final LocalStorage storage;
  final VoidCallback onReturn;
  const _SurahTile({
    required this.surah,
    required this.storage,
    required this.onReturn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => QuranMushafScreen(initialPage: surah.startPage)),
        );
        onReturn();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: AppDimensions.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.lg,
          vertical: AppDimensions.md,
        ),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: primary.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: primary.withValues(alpha: 0.4)),
              ),
              child: Center(
                child: Text(
                  '${surah.number}',
                  style: TextStyle(color: primary, fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: AppDimensions.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surah.nameArabic,
                    style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${surah.revelationType == 'Meccan' ? 'مكية' : 'مدنية'} • ${surah.ayahs} آية',
                    style: TextStyle(color: muted, fontFamily: 'Inter', fontSize: 11),
                  ),
                ],
              ),
            ),
            Text(
              surah.nameEnglish,
              style: TextStyle(color: muted, fontFamily: 'Inter', fontSize: 12),
            ),
            const SizedBox(width: AppDimensions.sm),
            Icon(Icons.arrow_forward_ios, color: primary, size: 14),
          ],
        ),
      ),
    );
  }
}
