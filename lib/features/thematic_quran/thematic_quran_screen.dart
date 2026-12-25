import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

class _ThematicAyah {
  final String text;
  final String surahName;
  final int ayahNumber;

  const _ThematicAyah({
    required this.text,
    required this.surahName,
    required this.ayahNumber,
  });
}

class _QuranTopic {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<_ThematicAyah> ayahs;

  const _QuranTopic({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.ayahs,
  });
}

const List<_QuranTopic> _kQuranTopics = [
  _QuranTopic(
    id: 'aqeedah',
    title: 'العقيدة والتوحيد',
    subtitle: 'إفراد الله بالعبادة والربوبية والأسماء الحسنى',
    icon: Icons.mosque_rounded,
    color: Color(0xFF1B5E20),
    ayahs: [
      _ThematicAyah(
        text:
            'قُلْ هُوَ اللَّهُ أَحَدٌ ۝ اللَّهُ الصَّمَدُ ۝ لَمْ يَلِدْ وَلَمْ يُولَدْ ۝ وَلَمْ يَكُن لَّهُ كُفُوًا أَحَدٌ',
        surahName: 'الإخلاص',
        ayahNumber: 1,
      ),
      _ThematicAyah(
        text:
            'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ',
        surahName: 'البقرة',
        ayahNumber: 255,
      ),
      _ThematicAyah(
        text:
            'وَإِلَٰهُكُمْ إِلَٰهٌ وَاحِدٌ ۖ لَّا إِلَٰهَ إِلَّا هُوَ الرَّحْمَٰنُ الرَّحِيمُ',
        surahName: 'البقرة',
        ayahNumber: 163,
      ),
      _ThematicAyah(
        text: 'وَمَا خَلَقْتُ الْجِنَّ وَالْإِنسَ إِلَّا لِيَعْبُدُونِ',
        surahName: 'الذاريات',
        ayahNumber: 56,
      ),
    ],
  ),
  _QuranTopic(
    id: 'akhlaq',
    title: 'الأخلاق والآداب',
    subtitle: 'مكارم الأخلاق وحسن التعامل ولين القول',
    icon: Icons.favorite_rounded,
    color: Color(0xFF00695C),
    ayahs: [
      _ThematicAyah(
        text: 'وَإِنَّكَ لَعَلَىٰ خُلُقٍ عَظِيمٍ',
        surahName: 'القلم',
        ayahNumber: 4,
      ),
      _ThematicAyah(
        text:
            'ادْفَعْ بِالَّتِي هِيَ أَحْسَنُ فَإِذَا الَّذِي بَيْنَكَ وَبَيْنَهُ عَدَاوَةٌ كَأَنَّهُ وَلِيٌّ حَمِيمٌ',
        surahName: 'فصلت',
        ayahNumber: 34,
      ),
      _ThematicAyah(
        text:
            'وَقُولُوا لِلنَّاسِ حُسْنًا وَأَقِيمُوا الصَّلَاةَ وَآتُوا الزَّكَاةَ',
        surahName: 'البقرة',
        ayahNumber: 83,
      ),
      _ThematicAyah(
        text: 'خُذِ الْعَفْوَ وَأْمُرْ بِالْعُرْفِ وَأَعْرِضْ عَنِ الْجَاهِلِينَ',
        surahName: 'الأعراف',
        ayahNumber: 199,
      ),
    ],
  ),
  _QuranTopic(
    id: 'prophets',
    title: 'قصص الأنبياء',
    subtitle: 'عبر ودروس من سير الرسل والأنبياء عليهم السلام',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF4E342E),
    ayahs: [
      _ThematicAyah(
        text:
            'لَقَدْ كَانَ فِي قَصَصِهِمْ عِبْرَةٌ لِّأُولِي الْأَلْبَابِ ۗ مَا كَانَ حَدِيثًا يُفْتَرَىٰ',
        surahName: 'يوسف',
        ayahNumber: 111,
      ),
      _ThematicAyah(
        text:
            'قُلْنَا يَا نَارُ كُونِي بَرْدًا وَسَلَامًا عَلَىٰ إِبْرَاهِيمَ',
        surahName: 'الأنبياء',
        ayahNumber: 69,
      ),
      _ThematicAyah(
        text: 'قَالَ كَلَّا ۖ إِنَّ مَعِيَ رَبِّي سَيَهْدِينِ',
        surahName: 'الشعراء',
        ayahNumber: 62,
      ),
      _ThematicAyah(
        text:
            'فَنَادَىٰ فِي الظُّلُمَاتِ أَن لَّا إِلَٰهَ إِلَّا أَنتَ سُبْحَانَكَ إِنِّي كُنتُ مِنَ الظَّالِمِينَ',
        surahName: 'الأنبياء',
        ayahNumber: 87,
      ),
    ],
  ),
  _QuranTopic(
    id: 'dua',
    title: 'الدعاء والمناجاة',
    subtitle: 'أدعية قرآنية جامعة للخير في الدنيا والآخرة',
    icon: Icons.volunteer_activism_rounded,
    color: Color(0xFF1565C0),
    ayahs: [
      _ThematicAyah(
        text:
            'وَإِذَا سَأَلَكَ عِبَادِي عَنِّي فَإِنِّي قَرِيبٌ ۖ أُجِيبُ دَعْوَةَ الدَّاعِ إِذَا دَعَانِ',
        surahName: 'البقرة',
        ayahNumber: 186,
      ),
      _ThematicAyah(
        text:
            'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
        surahName: 'البقرة',
        ayahNumber: 201,
      ),
      _ThematicAyah(
        text:
            'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِن لَّدُنكَ رَحْمَةً ۚ إِنَّكَ أَنتَ الْوَهَّابُ',
        surahName: 'آل عمران',
        ayahNumber: 8,
      ),
      _ThematicAyah(
        text:
            'رَبِّ اشْرَحْ لِي صَدْرِي ۝ وَيَسِّرْ لِي أَمْرِي',
        surahName: 'طه',
        ayahNumber: 25,
      ),
    ],
  ),
  _QuranTopic(
    id: 'patience',
    title: 'الصبر والفرج',
    subtitle: 'الثبات عند الابتلاء واليقين بفرج الله القريب',
    icon: Icons.wb_sunny_rounded,
    color: Color(0xFFE65100),
    ayahs: [
      _ThematicAyah(
        text: 'فَإِنَّ مَعَ الْعُسْرِ يُسْرًا ۝ إِنَّ مَعَ الْعُسْرِ يُسْرًا',
        surahName: 'الشرح',
        ayahNumber: 5,
      ),
      _ThematicAyah(
        text: 'إِنَّمَا يُوَفَّى الصَّابِرُونَ أَجْرَهُم بِغَيْرِ حِسَابٍ',
        surahName: 'الزمر',
        ayahNumber: 10,
      ),
      _ThematicAyah(
        text: 'يَا أَيُّهَا الَّذِينَ آمَنُوا اسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ ۚ إِنَّ اللَّهَ مَعَ الصَّابِرِينَ',
        surahName: 'البقرة',
        ayahNumber: 153,
      ),
      _ThematicAyah(
        text: 'وَبَشِّرِ الصَّابِرِينَ',
        surahName: 'البقرة',
        ayahNumber: 155,
      ),
    ],
  ),
  _QuranTopic(
    id: 'family',
    title: 'بر الوالدين والأسرة',
    subtitle: 'الإحسان إلى الوالدين وبناء المودة والرحمة الأسرية',
    icon: Icons.family_restroom_rounded,
    color: Color(0xFFAD1457),
    ayahs: [
      _ThematicAyah(
        text:
            'وَقَضَىٰ رَبُّكَ أَلَّا تَعْبُدُوا إِلَّا إِيَّاهُ وَبِالْوَالِدَيْنِ إِحْسَانًا',
        surahName: 'الإسراء',
        ayahNumber: 23,
      ),
      _ThematicAyah(
        text: 'وَقُل رَّبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا',
        surahName: 'الإسراء',
        ayahNumber: 24,
      ),
      _ThematicAyah(
        text:
            'وَمِنْ آيَاتِهِ أَنْ خَلَقَ لَكُم مِّنْ أَنفُسِكُمْ أَزْوَاجًا لِّتَسْكُنُوا إِلَيْهَا وَجَعَلَ بَيْنَكُم مَّوَدَّةً وَرَحْمَةً',
        surahName: 'الروم',
        ayahNumber: 21,
      ),
      _ThematicAyah(
        text:
            'رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا',
        surahName: 'الفرقان',
        ayahNumber: 74,
      ),
    ],
  ),
  _QuranTopic(
    id: 'rizq',
    title: 'الرزق والتوكل',
    subtitle: 'الأخذ بالأسباب مع صدق الاعتماد على الرزاق سبحانه',
    icon: Icons.spa_rounded,
    color: Color(0xFF2E7D32),
    ayahs: [
      _ThematicAyah(
        text:
            'وَمَن يَتَّقِ اللَّهَ يَجْعَل لَّهُ مَخْرَجًا ۝ وَيَرْزُقْهُ مِنْ حَيْثُ لَا يَحْتَسِبُ ۚ وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ',
        surahName: 'الطلاق',
        ayahNumber: 2,
      ),
      _ThematicAyah(
        text: 'وَمَا مِن دَابَّةٍ فِي الْأَرْضِ إِلَّا عَلَى اللَّهِ رِزْقُهَا',
        surahName: 'هود',
        ayahNumber: 6,
      ),
      _ThematicAyah(
        text:
            'فَقُلْتُ اسْتَغْفِرُوا رَبَّكُمْ إِنَّهُ كَانَ غَفَّارًا ۝ يُرْسِلِ السَّمَاءَ عَلَيْكُم مِّدْرَارًا',
        surahName: 'نوح',
        ayahNumber: 10,
      ),
    ],
  ),
  _QuranTopic(
    id: 'hereafter',
    title: 'الجنة والنار',
    subtitle: 'الترغيب في نعيم الجنة والترهيب من عذاب النار',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFF6A1B9A),
    ayahs: [
      _ThematicAyah(
        text:
            'فَلَا تَعْلَمُ نَفْسٌ مَّا أُخْفِيَ لَهُم مِّن قُرَّةِ أَعْيُنٍ جَزَاءً بِمَا كَانُوا يَعْمَلُونَ',
        surahName: 'السجدة',
        ayahNumber: 17,
      ),
      _ThematicAyah(
        text:
            'وَسَارِعُوا إِلَىٰ مَغْفِرَةٍ مِّن رَّبِّكُمْ وَجَنَّةٍ عَرْضُهَا السَّمَاوَاتُ وَالْأَرْضُ أُعِدَّتْ لِلْمُتَّقِينَ',
        surahName: 'آل عمران',
        ayahNumber: 133,
      ),
      _ThematicAyah(
        text:
            'فَمَن زُحْزِحَ عَنِ النَّارِ وَأُدْخِلَ الْجَنَّةَ فَقَدْ فَازَ',
        surahName: 'آل عمران',
        ayahNumber: 185,
      ),
    ],
  ),
  _QuranTopic(
    id: 'knowledge',
    title: 'العلم والتفكر',
    subtitle: 'رفعة أهل العلم والتأمل في آيات الله الكونية',
    icon: Icons.lightbulb_rounded,
    color: Color(0xFF0277BD),
    ayahs: [
      _ThematicAyah(
        text: 'وَقُل رَّبِّ زِدْنِي عِلْمًا',
        surahName: 'طه',
        ayahNumber: 114,
      ),
      _ThematicAyah(
        text:
            'يَرْفَعِ اللَّهُ الَّذِينَ آمَنُوا مِنكُمْ وَالَّذِينَ أُوتُوا الْعِلْمَ دَرَجَاتٍ',
        surahName: 'المجادلة',
        ayahNumber: 11,
      ),
      _ThematicAyah(
        text:
            'إِنَّ فِي خَلْقِ السَّمَاوَاتِ وَالْأَرْضِ وَاخْتِلَافِ اللَّيْلِ وَالنَّهَارِ لَآيَاتٍ لِّأُولِي الْأَلْبَابِ',
        surahName: 'آل عمران',
        ayahNumber: 190,
      ),
      _ThematicAyah(
        text:
            'قُلْ هَلْ يَسْتَوِي الَّذِينَ يَعْلَمُونَ وَالَّذِينَ لَا يَعْلَمُونَ',
        surahName: 'الزمر',
        ayahNumber: 9,
      ),
    ],
  ),
  _QuranTopic(
    id: 'justice',
    title: 'المعاملات والعدل',
    subtitle: 'أداء الأمانات والقسط والوفاء بالعقود والعهود',
    icon: Icons.balance_rounded,
    color: Color(0xFF37474F),
    ayahs: [
      _ThematicAyah(
        text:
            'إِنَّ اللَّهَ يَأْمُرُ بِالْعَدْلِ وَالْإِحْسَانِ وَإِيتَاءِ ذِي الْقُرْبَىٰ',
        surahName: 'النحل',
        ayahNumber: 90,
      ),
      _ThematicAyah(
        text:
            'إِنَّ اللَّهَ يَأْمُرُكُمْ أَن تُؤَدُّوا الْأَمَانَاتِ إِلَىٰ أَهْلِهَا وَإِذَا حَكَمْتُم بَيْنَ النَّاسِ أَن تَحْكُمُوا بِالْعَدْلِ',
        surahName: 'النساء',
        ayahNumber: 58,
      ),
      _ThematicAyah(
        text: 'يَا أَيُّهَا الَّذِينَ آمَنُوا أَوْفُوا بِالْعُقُودِ',
        surahName: 'المائدة',
        ayahNumber: 1,
      ),
      _ThematicAyah(
        text:
            'وَتَعَاوَنُوا عَلَى الْبِرِّ وَالتَّقْوَىٰ ۖ وَلَا تَعَاوَنُوا عَلَى الْإِثْمِ وَالْعُدْوَانِ',
        surahName: 'المائدة',
        ayahNumber: 2,
      ),
    ],
  ),
];

class ThematicQuranScreen extends StatefulWidget {
  const ThematicQuranScreen({super.key});

  @override
  State<ThematicQuranScreen> createState() => _ThematicQuranScreenState();
}

class _ThematicQuranScreenState extends State<ThematicQuranScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_QuranTopic> get _filteredTopics {
    final q = _query.trim();
    if (q.isEmpty) return _kQuranTopics;
    return _kQuranTopics.where((topic) {
      if (topic.title.contains(q) || topic.subtitle.contains(q)) {
        return true;
      }
      return topic.ayahs.any(
        (ayah) => ayah.text.contains(q) || ayah.surahName.contains(q),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final topics = _filteredTopics;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المصحف الموضوعي'),
          centerTitle: true,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'ابحث في المواضيع أو الآيات أو السور...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor:
                      colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: topics.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 56,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'لا توجد مواضيع مطابقة لبحثك',
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.92,
                      ),
                      itemCount: topics.length,
                      itemBuilder: (context, index) {
                        final topic = topics[index];
                        return _TopicGridCard(
                          topic: topic,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    _ThematicTopicDetailScreen(topic: topic),
                              ),
                            );
                          },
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

class _TopicGridCard extends StatelessWidget {
  final _QuranTopic topic;
  final VoidCallback onTap;

  const _TopicGridCard({
    required this.topic,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: topic.color.withValues(alpha: 0.28)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: topic.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  topic.icon,
                  color: topic.color,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                topic.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  topic.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: topic.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${topic.ayahs.length} آيات',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: topic.color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 14,
                    color: topic.color,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThematicTopicDetailScreen extends StatelessWidget {
  final _QuranTopic topic;

  const _ThematicTopicDetailScreen({required this.topic});

  String _formatAyahForShare(_ThematicAyah ayah) {
    return '﴿${ayah.text}﴾\n[سورة ${ayah.surahName}: ${ayah.ayahNumber}]\n— ${topic.title}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(topic.title),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: topic.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: topic.color.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: topic.color,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(topic.icon, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topic.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          topic.subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ...topic.ayahs.map((ayah) {
              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '﴿${ayah.text}﴾',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 22,
                          height: 2.0,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: topic.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'سورة ${ayah.surahName} • آية ${ayah.ayahNumber}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: topic.color,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'نسخ الآية',
                            icon: const Icon(Icons.copy_rounded, size: 20),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: _formatAyahForShare(ayah)),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('تم نسخ الآية الكريمة'),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'مشاركة الآية',
                            icon: const Icon(Icons.share_rounded, size: 20),
                            onPressed: () {
                              Share.share(_formatAyahForShare(ayah));
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
