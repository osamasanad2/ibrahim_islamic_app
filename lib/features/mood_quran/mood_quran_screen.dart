import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_colors.dart';

class MoodQuranScreen extends StatefulWidget {
  const MoodQuranScreen({super.key});

  @override
  State<MoodQuranScreen> createState() => _MoodQuranScreenState();
}

class _MoodQuranScreenState extends State<MoodQuranScreen> {
  _MoodCategory? _selectedMood;

  void _copyText(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نسخ $label',
          style: const TextStyle(fontFamily: 'Amiri', fontSize: 15),
        ),
        backgroundColor: AppColors.navyLight,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _shareText(String text) {
    Share.share(text);
  }

  void _handleBack() {
    if (_selectedMood != null) {
      setState(() => _selectedMood = null);
    } else if (context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
        canPop: _selectedMood == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _selectedMood != null) {
            setState(() => _selectedMood = null);
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.Dark.background,
          appBar: AppBar(
            backgroundColor: AppColors.navy,
            elevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: AppColors.goldLight),
              onPressed: _handleBack,
            ),
            title: Text(
              _selectedMood == null
                  ? 'خريطة المشاعر والقرآن'
                  : _selectedMood!.title,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.goldLight,
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                height: 1,
                color: AppColors.gold.withValues(alpha: 0.25),
              ),
            ),
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _selectedMood == null
                ? _buildMoodGrid()
                : _buildMoodDetail(_selectedMood!),
          ),
        ),
      ),
    );
  }

  Widget _buildMoodGrid() {
    return CustomScrollView(
      key: const ValueKey('mood_grid'),
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.navy, AppColors.navyLight],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.goldMuted,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.goldLight,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'آية لحالتك الآن',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.goldLight,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اختر ما يشعر به قلبك الآن لتجد آياتٍ مطمئنة وأدعية نبوية صحيحة وتأملًا يعينك.',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.Dark.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.05,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final mood = _moodCategories[index];
                return _MoodGridCard(
                  mood: mood,
                  onTap: () => setState(() => _selectedMood = mood),
                );
              },
              childCount: _moodCategories.length,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMoodDetail(_MoodCategory mood) {
    return ListView(
      key: ValueKey('mood_detail_${mood.id}'),
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
      children: [
        // Header banner
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.navy,
                mood.accentColor.withValues(alpha: 0.22),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: mood.accentColor.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: mood.accentColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: mood.accentColor.withValues(alpha: 0.5),
                  ),
                ),
                child: Icon(mood.icon, color: mood.accentColor, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mood.title,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mood.subtitle,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 14,
                        color: AppColors.Dark.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),
        const _SectionHeader(
          title: 'آياتٌ لقلبك',
          icon: Icons.auto_stories_rounded,
          color: AppColors.goldLight,
        ),
        const SizedBox(height: 10),
        ...mood.ayahs.map(
          (ayah) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _AyahCard(
              ayah: ayah,
              accentColor: mood.accentColor,
              onCopy: () => _copyText(
                '${ayah.text}\n— ${ayah.surah} (${ayah.ayahNumber})',
                'الآية الكريمة',
              ),
              onShare: () => _shareText(
                '${ayah.text}\n— ${ayah.surah} (${ayah.ayahNumber})\n\nمن تطبيق إبراهيم — خريطة المشاعر والقرآن',
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),
        _SectionHeader(
          title: 'أدعية نبوية صحيحة',
          icon: Icons.volunteer_activism_rounded,
          color: mood.accentColor,
        ),
        const SizedBox(height: 10),
        ...mood.duas.map(
          (dua) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _DuaCard(
              dua: dua,
              accentColor: mood.accentColor,
              onCopy: () => _copyText(
                '${dua.text}\n[${dua.source}]',
                'الدعاء',
              ),
              onShare: () => _shareText(
                '${dua.text}\n[${dua.source}]\n\nمن تطبيق إبراهيم — خريطة المشاعر والقرآن',
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),
        const _SectionHeader(
          title: 'تذكيرٌ عملي وتأمل',
          icon: Icons.lightbulb_outline_rounded,
          color: AppColors.gold,
        ),
        const SizedBox(height: 10),
        _ReflectionCard(
          reflection: mood.reflection,
          moodTitle: mood.title,
          onCopy: () => _copyText(
            'تأمل عند ${mood.title}:\n${mood.reflection}',
            'التأمل',
          ),
          onShare: () => _shareText(
            'تأمل عند ${mood.title}:\n${mood.reflection}\n\nمن تطبيق إبراهيم — خريطة المشاعر والقرآن',
          ),
        ),
      ],
    );
  }
}

class _MoodGridCard extends StatelessWidget {
  const _MoodGridCard({
    required this.mood,
    required this.onTap,
  });

  final _MoodCategory mood;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.Dark.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: mood.accentColor.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: mood.accentColor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: mood.accentColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(mood.icon, color: mood.accentColor, size: 26),
              ),
              const SizedBox(height: 12),
              Text(
                mood.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                mood.subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 12.5,
                  color: AppColors.Dark.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.color,
  });

  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _AyahCard extends StatelessWidget {
  const _AyahCard({
    required this.ayah,
    required this.accentColor,
    required this.onCopy,
    required this.onShare,
  });

  final _MoodAyah ayah;
  final Color accentColor;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.Dark.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ayah.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 21,
              height: 1.9,
              fontWeight: FontWeight.w600,
              color: AppColors.offWhite,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            ayah.briefMeaning,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 14,
              height: 1.5,
              color: AppColors.Dark.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Divider(color: AppColors.Dark.border, height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.goldMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${ayah.surah} • آية ${ayah.ayahNumber}',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.goldLight,
                  ),
                ),
              ),
              const Spacer(),
              _CardActionButton(
                icon: Icons.copy_rounded,
                label: 'نسخ',
                onTap: onCopy,
              ),
              const SizedBox(width: 8),
              _CardActionButton(
                icon: Icons.share_rounded,
                label: 'مشاركة',
                onTap: onShare,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard({
    required this.dua,
    required this.accentColor,
    required this.onCopy,
    required this.onShare,
  });

  final _MoodDua dua;
  final Color accentColor;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.Dark.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            dua.text,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 18.5,
              height: 1.8,
              color: AppColors.offWhite,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: AppColors.Dark.border, height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  dua.source,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _CardActionButton(
                icon: Icons.copy_rounded,
                label: 'نسخ',
                onTap: onCopy,
              ),
              const SizedBox(width: 8),
              _CardActionButton(
                icon: Icons.share_rounded,
                label: 'مشاركة',
                onTap: onShare,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReflectionCard extends StatelessWidget {
  const _ReflectionCard({
    required this.reflection,
    required this.moodTitle,
    required this.onCopy,
    required this.onShare,
  });

  final String reflection;
  final String moodTitle;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyLight],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            reflection,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 17,
              height: 1.75,
              color: AppColors.offWhite,
            ),
          ),
          const SizedBox(height: 14),
          Divider(color: AppColors.gold.withValues(alpha: 0.2), height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _CardActionButton(
                icon: Icons.copy_rounded,
                label: 'نسخ',
                onTap: onCopy,
              ),
              const SizedBox(width: 8),
              _CardActionButton(
                icon: Icons.share_rounded,
                label: 'مشاركة',
                onTap: onShare,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.navyLight.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.gold.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.goldLight),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 13,
                color: AppColors.goldLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodAyah {
  const _MoodAyah({
    required this.text,
    required this.surah,
    required this.ayahNumber,
    required this.briefMeaning,
  });

  final String text;
  final String surah;
  final String ayahNumber;
  final String briefMeaning;
}

class _MoodDua {
  const _MoodDua({
    required this.text,
    required this.source,
  });

  final String text;
  final String source;
}

class _MoodCategory {
  const _MoodCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.ayahs,
    required this.duas,
    required this.reflection,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<_MoodAyah> ayahs;
  final List<_MoodDua> duas;
  final String reflection;
}

const List<_MoodCategory> _moodCategories = [
  _MoodCategory(
    id: 'anxiety',
    title: 'قلق وتوتر',
    subtitle: 'سكينة للقلب وطمأنينة للروح',
    icon: Icons.waves_rounded,
    accentColor: Color(0xFF3A9D8C),
    ayahs: [
      _MoodAyah(
        text:
            '﴿الَّذِينَ آمَنُوا وَتَطْمَئِنُّ قُلُوبُهُم بِذِكْرِ اللَّهِ ۗ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ﴾',
        surah: 'سورة الرعد',
        ayahNumber: '٢٨',
        briefMeaning: 'ذكر الله هو المرساة التي يسكن عندها اضطراب القلب.',
      ),
      _MoodAyah(
        text:
            '﴿وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ ۚ إِنَّ اللَّهَ بَالِغُ أَمْرِهِ ۚ قَدْ جَعَلَ اللَّهُ لِكُلِّ شَيْءٍ قَدْرًا﴾',
        surah: 'سورة الطلاق',
        ayahNumber: '٣',
        briefMeaning: 'كفاية الله تملأ القلب أمانًا حين تسلّم أمرك إليه.',
      ),
      _MoodAyah(
        text: '﴿لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا﴾',
        surah: 'سورة البقرة',
        ayahNumber: '٢٨٦',
        briefMeaning: 'ما تمرّ به اليوم هو في حدود ما أعانك الله على احتماله.',
      ),
    ],
    duas: [
      _MoodDua(
        text:
            '«اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْبُخْلِ وَالْجُبْنِ، وَضَلَعِ الدَّيْنِ وَغَلَبَةِ الرِّجَالِ»',
        source: 'صحيح البخاري',
      ),
      _MoodDua(
        text:
            '«يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ، وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ»',
        source: 'سنن النسائي الكبرى (حسن صحيح)',
      ),
    ],
    reflection:
        'توضّأ وصلِّ ركعتين، وتنفّس بهدوء مع ترديد «حسبي الله ونعم الوكيل». القلق يشتد حين نحمل همَّ الغد وحدنا، ويخفّ حين نوكله لمدبّر الكون مع بذل الأسباب.',
  ),
  _MoodCategory(
    id: 'sadness',
    title: 'حزن وضيق',
    subtitle: 'جبر للخاطر وبشرى بالفرج',
    icon: Icons.cloud_outlined,
    accentColor: Color(0xFF5B8DEF),
    ayahs: [
      _MoodAyah(
        text: '﴿فَإِنَّ مَعَ الْعُسْرِ يُسْرًا ۝ إِنَّ مَعَ الْعُسْرِ يُسْرًا﴾',
        surah: 'سورة الشرح',
        ayahNumber: '٥-٦',
        briefMeaning: 'مع كل ضيقٍ يسران، والفرج مقارنٌ للشدة لا يتأخر عنها.',
      ),
      _MoodAyah(
        text:
            '﴿قَالَ إِنَّمَا أَشْكُو بَثِّي وَحُزْنِي إِلَى اللَّهِ وَأَعْلَمُ مِنَ اللَّهِ مَا لَا تَعْلَمُونَ﴾',
        surah: 'سورة يوسف',
        ayahNumber: '٨٦',
        briefMeaning: 'رفع الشكوى إلى الله هو أعظم أبواب السلوة واليقين.',
      ),
      _MoodAyah(
        text:
            '﴿مَا وَدَّعَكَ رَبُّكَ وَمَا قَلَىٰ ۝ وَلَلْآخِرَةُ خَيْرٌ لَّكَ مِنَ الْأُولَىٰ ۝ وَلَسَوْفَ يُعْطِيكَ رَبُّكَ فَتَرْضَىٰ﴾',
        surah: 'سورة الضحى',
        ayahNumber: '٣-٥',
        briefMeaning: 'ربك لم يتركك، وعطاؤه القادم سيجبر قلبك حتى ترضى.',
      ),
    ],
    duas: [
      _MoodDua(
        text:
            '«اللَّهُمَّ إِنِّي عَبْدُكَ، ابْنُ عَبْدِكَ، ابْنُ أَمَتِكَ، نَاصِيَتِي بِيَدِكَ، مَاضٍ فِيَّ حُكْمُكَ، عَدْلٌ فِيَّ قَضَاؤُكَ، أَسْأَلُكَ بِكُلِّ اسْمٍ هُوَ لَكَ... أَنْ تَجْعَلَ الْقُرْآنَ رَبِيعَ قَلْبِي، وَنُورَ صَدْرِي، وَجَلَاءَ حُزْنِي، وَذَهَابَ هَمِّي»',
        source: 'مسند أحمد (صحيح)',
      ),
      _MoodDua(
        text: '«لَا إِلَٰهَ إِلَّا أَنتَ سُبْحَانَكَ إِنِّي كُنتُ مِنَ الظَّالِمِينَ»',
        source: 'سنن الترمذي (صحيح) — دعوة ذي النون',
      ),
    ],
    reflection:
        'الحزن شعور إنساني لا ينافي الإيمان؛ فقد حزن الأنبياء وبثّوا شكواهم لله. افتح المصحف واقرأ سورتي الضحى والشرح بتدبّر، وتذكّر أن الله أرحم بك من نفسك.',
  ),
  _MoodCategory(
    id: 'gratitude',
    title: 'شكر وامتنان',
    subtitle: 'حفظٌ للنعم ومزيدٌ من الفضل',
    icon: Icons.wb_sunny_outlined,
    accentColor: Color(0xFFD4AF37),
    ayahs: [
      _MoodAyah(
        text: '﴿وَإِذْ تَأَذَّنَ رَبُّكُمْ لَئِن شَكَرْتُمْ لَأَزِيدَنَّكُمْ﴾',
        surah: 'سورة إبراهيم',
        ayahNumber: '٧',
        briefMeaning: 'وعدٌ إلهي مؤكد بأن الشكر سببٌ لدوام النعمة وزيادتها.',
      ),
      _MoodAyah(
        text: '﴿فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ﴾',
        surah: 'سورة البقرة',
        ayahNumber: '١٥٢',
        briefMeaning: 'أعظم شرف أن يذكرك الله في الملأ الأعلى حين تذكره وتشكره.',
      ),
      _MoodAyah(
        text: '﴿وَمَا بِكُم مِّن نِّعْمَةٍ فَمِنَ اللَّهِ﴾',
        surah: 'سورة النحل',
        ayahNumber: '٥٣',
        briefMeaning: 'كل خيرٍ تنعم به اليوم هو محض فضلٍ ومنّة من الله وحده.',
      ),
    ],
    duas: [
      _MoodDua(
        text: '«اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ، وَشُكْرِكَ، وَحُسْنِ عِبَادَتِكَ»',
        source: 'سنن أبي داود (صحيح)',
      ),
      _MoodDua(
        text: '«الْحَمْدُ لِلَّهِ الَّذِي بِنِعْمَتِهِ تَتِمُّ الصَّالِحَاتُ»',
        source: 'سنن ابن ماجه (صحيح)',
      ),
    ],
    reflection:
        'الشكر قيدٌ للنعم الموجودة وصيدٌ للنعم المفقودة. اسجد لله سجدة شكر، أو تصدّق بصدقة يسيرة، واذكر ثلاث نعمٍ أنعم الله بها عليك اليوم.',
  ),
  _MoodCategory(
    id: 'fatigue',
    title: 'فتور وتعب',
    subtitle: 'تجديد الهمة وإحياء الإيمان',
    icon: Icons.battery_2_bar_rounded,
    accentColor: Color(0xFF9C7CF4),
    ayahs: [
      _MoodAyah(
        text:
            '﴿قُلْ يَا عِبَادِيَ الَّذِينَ أَسْرَفُوا عَلَىٰ أَنفُسِهِمْ لَا تَقْنَطُوا مِن رَّحْمَةِ اللَّهِ ۚ إِنَّ اللَّهَ يَغْفِرُ الذُّنُوبَ جَمِيعًا ۚ إِنَّهُ هُوَ الْغَفُورُ الرَّحِيمُ﴾',
        surah: 'سورة الزمر',
        ayahNumber: '٥٣',
        briefMeaning: 'باب التوبة والعودة مفتوحٌ دائمًا، فلا تدع اليأس يبعدك عن الله.',
      ),
      _MoodAyah(
        text:
            '﴿وَالَّذِينَ جَاهَدُوا فِينَا لَنَهْدِيَنَّهُمْ سُبُلَنَا ۚ وَإِنَّ اللَّهَ لَمَعَ الْمُحْسِنِينَ﴾',
        surah: 'سورة العنكبوت',
        ayahNumber: '٦٩',
        briefMeaning: 'خطوة صادقة نحو الله تفتح لك أبواب الهداية والعون.',
      ),
      _MoodAyah(
        text:
            '﴿أَلَمْ يَأْنِ لِلَّذِينَ آمَنُوا أَن تَخْشَعَ قُلُوبُهُمْ لِذِكْرِ اللَّهِ وَمَا نَزَلَ مِنَ الْحَقِّ﴾',
        surah: 'سورة الحديد',
        ayahNumber: '١٦',
        briefMeaning: 'نداءٌ حانٍ لإيقاظ القلب والعودة إلى حلاوة الذكر.',
      ),
    ],
    duas: [
      _MoodDua(
        text: '«يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ»',
        source: 'سنن الترمذي (صحيح)',
      ),
      _MoodDua(
        text:
            '«اللَّهُمَّ إِنِّي أَسْأَلُكَ إِيمَانًا لَا يَرْتَدُّ، وَنَعِيمًا لَا يَنْفَدُ، وَمُرَافَقَةَ نَبِيِّنَا مُحَمَّدٍ فِي أَعْلَى جَنَّةِ الْخُلْدِ»',
        source: 'مسند أحمد (صحيح)',
      ),
    ],
    reflection:
        'الإيمان يزيد وينقص، وأحب الأعمال إلى الله أدومها وإن قلّ. لا تُثقل على نفسك؛ ابدأ بوردٍ قصير ثابت من القرآن والاستغفار، وستعود جذوة القلب بإذن الله.',
  ),
  _MoodCategory(
    id: 'confusion',
    title: 'تشتت وحيرة',
    subtitle: 'طلب الرشد والهداية للصواب',
    icon: Icons.explore_outlined,
    accentColor: Color(0xFF4FB3D9),
    ayahs: [
      _MoodAyah(
        text:
            '﴿رَبَّنَا آتِنَا مِن لَّدُنكَ رَحْمَةً وَهَيِّئْ لَنَا مِنْ أَمْرِنَا رَشَدًا﴾',
        surah: 'سورة الكهف',
        ayahNumber: '١٠',
        briefMeaning: 'دعاء الفتية حين اشتدت الحيرة فهداهم الله وأرشدهم.',
      ),
      _MoodAyah(
        text:
            '﴿قَالَ رَبِّ اشْرَحْ لِي صَدْرِي ۝ وَيَسِّرْ لِي أَمْرِي ۝ وَاحْلُلْ عُقْدَةً مِّن لِّسَانِي ۝ يَفْقَهُوا قَوْلِي﴾',
        surah: 'سورة طه',
        ayahNumber: '٢٥-٢٨',
        briefMeaning: 'انشراح الصدر وتيسير الأمر مفتاح كل قرارٍ سديد.',
      ),
      _MoodAyah(
        text:
            '﴿وَعَسَىٰ أَن تَكْرَهُوا شَيْئًا وَهُوَ خَيْرٌ لَّكُمْ ۖ وَعَسَىٰ أَن تُحِبُّوا شَيْئًا وَهُوَ شَرٌّ لَّكُمْ ۗ وَاللَّهُ يَعْلَمُ وَأَنتُمْ لَا تَعْلَمُونَ﴾',
        surah: 'سورة البقرة',
        ayahNumber: '٢١٦',
        briefMeaning: 'علم الله المحيط يختار لك ما هو أصلح لك وإن خفيت حكمته الآن.',
      ),
    ],
    duas: [
      _MoodDua(
        text:
            '«اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ، وَأَسْتَقْدِرُكَ بِقُدْرَتِكَ، وَأَسْأَلُكَ مِنْ فَضْلِكَ الْعَظِيمِ، فَإِنَّكَ تَقْدِرُ وَلَا أَقْدِرُ، وَتَعْلَمُ وَلَا أَعْلَمُ، وَأَنْتَ عَلَّامُ الْغُيُوبِ»',
        source: 'صحيح البخاري (دعاء الاستخارة)',
      ),
      _MoodDua(
        text: '«اللَّهُمَّ اهْدِنِي وَسَدِّدْنِي»',
        source: 'صحيح مسلم',
      ),
    ],
    reflection:
        'ما خاب من استخار ولا ندم من استشار. صلِّ ركعتي الاستخارة، واستشر أهل الحكمة والخبرة، ثم امضِ متوكلًا على الله؛ فإن كان خيرًا يسّره وإن كان شرًا صرفه عنك.',
  ),
  _MoodCategory(
    id: 'fear',
    title: 'خوف ورهبة',
    subtitle: 'أمانٌ بمعيّة الله وحفظه',
    icon: Icons.shield_outlined,
    accentColor: Color(0xFFE07A5F),
    ayahs: [
      _MoodAyah(
        text:
            '﴿الَّذِينَ قَالَ لَهُمُ النَّاسُ إِنَّ النَّاسَ قَدْ جَمَعُوا لَكُمْ فَاخْشَوْهُمْ فَزَادَهُمْ إِيمَانًا وَقَالُوا حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ﴾',
        surah: 'سورة آل عمران',
        ayahNumber: '١٧٣',
        briefMeaning: 'اليقين بكفاية الله يحوّل الخوف إلى ثباتٍ وقوة.',
      ),
      _MoodAyah(
        text: '﴿لَا تَحْزَنْ إِنَّ اللَّهَ مَعَنَا﴾',
        surah: 'سورة التوبة',
        ayahNumber: '٤٠',
        briefMeaning: 'من كان الله معه بالحفظ والنصر فمِمَّ يخاف؟',
      ),
      _MoodAyah(
        text: '﴿قَالَ لَا تَخَافَا ۖ إِنَّنِي مَعَكُمَا أَسْمَعُ وَأَرَىٰ﴾',
        surah: 'سورة طه',
        ayahNumber: '٤٦',
        briefMeaning: 'الله يسمعك ويراك ويحيط بك برعايته في كل لحظة.',
      ),
    ],
    duas: [
      _MoodDua(
        text:
            '«بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ» (ثلاث مرات)',
        source: 'سنن أبي داود والترمذي (صحيح)',
      ),
      _MoodDua(
        text: '«أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ»',
        source: 'صحيح مسلم',
      ),
    ],
    reflection:
        'استشعر معيّة الله وحفظه؛ حافظ على أذكار الصباح والمساء، وآية الكرسي، والمعوّذات، فهي حصن المؤمن المتين الذي يبعث الأمان في القلب.',
  ),
  _MoodCategory(
    id: 'anger',
    title: 'غضب وانفعال',
    subtitle: 'حِلمٌ وكظمٌ للغيظ وسلام للصدر',
    icon: Icons.local_fire_department_outlined,
    accentColor: Color(0xFFC47272),
    ayahs: [
      _MoodAyah(
        text:
            '﴿وَالْكَاظِمِينَ الْغَيْظَ وَالْعَافِينَ عَنِ النَّاسِ ۗ وَاللَّهُ يُحِبُّ الْمُحْسِنِينَ﴾',
        surah: 'سورة آل عمران',
        ayahNumber: '١٣٤',
        briefMeaning: 'ضبط النفس عند الغضب طريقٌ مباشر لنيل محبة الله.',
      ),
      _MoodAyah(
        text:
            '﴿ادْفَعْ بِالَّتِي هِيَ أَحْسَنُ فَإِذَا الَّذِي بَيْنَكَ وَبَيْنَهُ عَدَاوَةٌ كَأَنَّهُ وَلِيٌّ حَمِيمٌ﴾',
        surah: 'سورة فصلت',
        ayahNumber: '٣٤',
        briefMeaning: 'الحِلم والرفق يطفئان نار الخصومة ويحفظان القلوب.',
      ),
      _MoodAyah(
        text:
            '﴿وَإِمَّا يَنزَغَنَّكَ مِنَ الشَّيْطَانِ نَزْغٌ فَاسْتَعِذْ بِاللَّهِ ۚ إِنَّهُ سَمِيعٌ عَلِيمٌ﴾',
        surah: 'سورة الأعراف',
        ayahNumber: '٢٠٠',
        briefMeaning: 'الاستعاذة بالله هي العلاج الفوري لنزغات الغضب.',
      ),
    ],
    duas: [
      _MoodDua(
        text: '«أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ»',
        source: 'صحيح البخاري ومسلم',
      ),
      _MoodDua(
        text: '«اللَّهُمَّ إِنِّي أَسْأَلُكَ كَلِمَةَ الْحَقِّ فِي الرِّضَا وَالْغَضَبِ»',
        source: 'سنن النسائي (صحيح)',
      ),
    ],
    reflection:
        'الغضب جمرة من الشيطان؛ أطفئها بالاستعاذة بالله، وتغيير هيئتك (اجلس إن كنت قائمًا)، وتوضّأ بماء بارد، وامتنع عن الكلام أو اتخاذ القرار حتى تهدأ نفسك.',
  ),
  _MoodCategory(
    id: 'joy',
    title: 'فرح وسعادة',
    subtitle: 'فرحٌ بفضل الله وبركةٌ في الرزق',
    icon: Icons.auto_awesome_outlined,
    accentColor: Color(0xFF3DAA78),
    ayahs: [
      _MoodAyah(
        text:
            '﴿قُلْ بِفَضْلِ اللَّهِ وَبِرَحْمَتِهِ فَبِذَٰلِكَ فَلْيَفْرَحُوا هُوَ خَيْرٌ مِّمَّا يَجْمَعُونَ﴾',
        surah: 'سورة يونس',
        ayahNumber: '٥٨',
        briefMeaning: 'أصدق الفرح ما كان بفضل الله ورحمته وهدايته.',
      ),
      _MoodAyah(
        text:
            '﴿هَٰذَا مِن فَضْلِ رَبِّي لِيَبْلُوَنِي أَأَشْكُرُ أَمْ أَكْفُرُ ۖ وَمَن شَكَرَ فَإِنَّمَا يَشْكُرُ لِنَفْسِهِ﴾',
        surah: 'سورة النمل',
        ayahNumber: '٤٠',
        briefMeaning: 'نسبة الفضل إلى الله تزيد السعادة بركةً وتواضعًا.',
      ),
      _MoodAyah(
        text:
            '﴿مَنْ عَمِلَ صَالِحًا مِّن ذَكَرٍ أَوْ أُنثَىٰ وَهُوَ مُؤْمِنٌ فَلَنُحْيِيَنَّهُ حَيَاةً طَيِّبَةً﴾',
        surah: 'سورة النحل',
        ayahNumber: '٩٧',
        briefMeaning: 'الإيمان والعمل الصالح هما أصل الحياة الطيبة والسرور الدائم.',
      ),
    ],
    duas: [
      _MoodDua(
        text: '«الْحَمْدُ لِلَّهِ الَّذِي بِنِعْمَتِهِ تَتِمُّ الصَّالِحَاتُ»',
        source: 'سنن ابن ماجه (صحيح)',
      ),
      _MoodDua(
        text:
            '«اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ خَيْرِ مَا سَأَلَكَ مِنْهُ نَبِيُّكَ مُحَمَّدٌ ﷺ، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا اسْتَعَاذَ مِنْهُ نَبِيُّكَ مُحَمَّدٌ ﷺ، وَأَنْتَ الْمُسْتَعَانُ وَعَلَيْكَ الْبَلَاغُ»',
        source: 'سنن الترمذي (حسن)',
      ),
    ],
    reflection:
        'اجعل فرحك طاعةً لله؛ شارك سرورك مع أهلك وأحبتك، وادعُ الله أن يبارك لك فيما آتاك، وأدخل السرور على قلب محتاج ليدوم لك الأنس والبركة.',
  ),
];
