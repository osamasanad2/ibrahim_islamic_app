import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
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

  @override
  Widget build(BuildContext context) {
    final surahsAsync = ref.watch(surahListProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.mic_rounded, color: AppColors.gold),
            tooltip: 'تسميع القرآن بالذكاء الاصطناعي',
            onPressed: () => context.push('/quran-recitation'),
          ),
          IconButton(
            icon: const Icon(Icons.menu_book, color: AppColors.gold),
            tooltip: 'وضع المصحف',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QuranMushafScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearch(),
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
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.55),
                  ),
                ),
                child: const Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.goldMuted,
                      child: Icon(
                        Icons.mic_rounded,
                        color: AppColors.gold,
                        size: 22,
                      ),
                    ),
                    SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'تسميع القرآن بالذكاء الاصطناعي',
                            style: TextStyle(
                              color: AppColors.gold,
                              fontFamily: 'Amiri',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'اختبر حفظك صوتياً مع تصحيح الأخطاء وملاحظات التجويد',
                            style: TextStyle(
                              color: AppColors.textOnDarkMuted,
                              fontFamily: 'Amiri',
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      Icons.chevron_left,
                      color: AppColors.gold,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: surahsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
              error: (e, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off, color: AppColors.textOnDarkMuted, size: 48),
                    const SizedBox(height: AppDimensions.md),
                    const Text('تعذّر تحميل القرآن', style: TextStyle(color: AppColors.textOnDark, fontFamily: 'Amiri', fontSize: 20)),
                    const SizedBox(height: AppDimensions.md),
                    Text(e.toString(), style: const TextStyle(color: AppColors.textOnDarkMuted, fontFamily: 'Inter', fontSize: 12)),
                    const SizedBox(height: AppDimensions.md),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(surahListProvider),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold),
                      child: const Text('إعادة المحاولة', style: TextStyle(color: AppColors.navy)),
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
                    return _SurahTile(surah: surah, storage: _storage);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.lg),
      child: TextField(
        controller: _searchCtrl,
        textDirection: TextDirection.rtl,
        style: const TextStyle(color: AppColors.textOnDark, fontFamily: 'Amiri', fontSize: 16),
        decoration: InputDecoration(
          hintText: 'ابحث عن سورة...',
          hintStyle: const TextStyle(color: AppColors.textOnDarkMuted, fontFamily: 'Amiri', fontSize: 16),
          prefixIcon: const Icon(Icons.search, color: AppColors.gold),
          filled: true,
          fillColor: Theme.of(context).cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            borderSide: const BorderSide(color: AppColors.goldMuted),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            borderSide: const BorderSide(color: AppColors.gold),
          ),
        ),
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  final SurahMeta surah;
  final LocalStorage storage;
  const _SurahTile({required this.surah, required this.storage});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QuranMushafScreen(initialPage: surah.startPage)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppDimensions.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.lg,
          vertical: AppDimensions.md,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: AppColors.goldMuted),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.goldMuted,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
              ),
              child: Center(
                child: Text(
                  '${surah.number}',
                  style: const TextStyle(color: AppColors.gold, fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700),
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
                    style: const TextStyle(color: AppColors.textOnDark, fontFamily: 'Amiri', fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${surah.revelationType == 'Meccan' ? 'مكية' : 'مدنية'} • ${surah.ayahs} آية',
                    style: const TextStyle(color: AppColors.textOnDarkMuted, fontFamily: 'Inter', fontSize: 11),
                  ),
                ],
              ),
            ),
            Text(
              surah.nameEnglish,
              style: const TextStyle(color: AppColors.textOnDarkMuted, fontFamily: 'Inter', fontSize: 12),
            ),
            const SizedBox(width: AppDimensions.sm),
            const Icon(Icons.arrow_forward_ios, color: AppColors.gold, size: 14),
          ],
        ),
      ),
    );
  }
}
