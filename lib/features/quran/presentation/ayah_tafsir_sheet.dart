import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/ai/ai_service.dart';
import '../../../core/ai/chat_message.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/utils/quran_audio.dart';

enum _StudyTabType { apiTafsir, asbab, aiAnalysis }

class _StudySource {
  final String id;
  final String title;
  final String shortTitle;
  final IconData icon;
  final Color color;
  final _StudyTabType type;
  final int? quranComTafsirId;
  final String? aiPromptTemplate;

  const _StudySource({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.icon,
    required this.color,
    required this.type,
    this.quranComTafsirId,
    this.aiPromptTemplate,
  });
}

const List<_StudySource> _kStudySources = [
  _StudySource(
    id: 'muyassar',
    title: 'التفسير الميسر',
    shortTitle: 'الميسر',
    icon: Icons.menu_book_rounded,
    color: Color(0xFF2E7D32),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 16,
  ),
  _StudySource(
    id: 'saadi',
    title: 'تفسير السعدي (تيسير الكريم الرحمن)',
    shortTitle: 'السعدي',
    icon: Icons.menu_book_rounded,
    color: Color(0xFF388E3C),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 91,
  ),
  _StudySource(
    id: 'ibn_kathir',
    title: 'تفسير ابن كثير',
    shortTitle: 'ابن كثير',
    icon: Icons.menu_book_rounded,
    color: Color(0xFF1B5E20),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 14,
  ),
  _StudySource(
    id: 'tabari',
    title: 'تفسير الطبري',
    shortTitle: 'الطبري',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF00695C),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 15,
  ),
  _StudySource(
    id: 'qurtubi',
    title: 'تفسير القرطبي',
    shortTitle: 'القرطبي',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF00796B),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 90,
  ),
  _StudySource(
    id: 'baghawi',
    title: 'تفسير البغوي',
    shortTitle: 'البغوي',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF2E7D5B),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 94,
  ),
  _StudySource(
    id: 'asbab',
    title: 'أسباب النزول',
    shortTitle: 'أسباب النزول',
    icon: Icons.history_edu_rounded,
    color: Color(0xFF0288D1),
    type: _StudyTabType.asbab,
  ),
  _StudySource(
    id: 'irab',
    title: 'إعراب الآية',
    shortTitle: 'الإعراب',
    icon: Icons.spellcheck_rounded,
    color: Color(0xFF8D6E63),
    type: _StudyTabType.aiAnalysis,
    aiPromptTemplate:
        'أعرب هذه الآية الكريمة إعراباً نحوياً دقيقاً ومفصلاً كلمة بكلمة مع بيان محل الجمل من الإعراب، باللغة العربية الفصحى فقط بدون مقدمات:',
  ),
  _StudySource(
    id: 'balagha',
    title: 'البلاغة والبيان',
    shortTitle: 'البلاغة',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFFC62828),
    type: _StudyTabType.aiAnalysis,
    aiPromptTemplate:
        'اشرح أوجه البلاغة والبيان والبديع والإعجاز اللغوي في هذه الآية الكريمة بشكل واضح ومنظم في نقاط:',
  ),
  _StudySource(
    id: 'words_benefits',
    title: 'معاني الكلمات والفوائد',
    shortTitle: 'المعاني والفوائد',
    icon: Icons.lightbulb_outline_rounded,
    color: Color(0xFFEF6C00),
    type: _StudyTabType.aiAnalysis,
    aiPromptTemplate:
        'اذكر معاني الكلمات الغريبة في هذه الآية الكريمة، ثم استخرج أبرز الفوائد التربوية والإيمانية منها في نقاط مختصرة:',
  ),
];

class AyahTafsirSheet extends StatefulWidget {
  final int initialAyahId;
  final bool isNightMode;

  const AyahTafsirSheet({
    super.key,
    required this.initialAyahId,
    required this.isNightMode,
  });

  static Future<void> show(
    BuildContext context, {
    required int ayahId,
    required bool isNightMode,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AyahTafsirSheet(
        initialAyahId: ayahId,
        isNightMode: isNightMode,
      ),
    );
  }

  @override
  State<AyahTafsirSheet> createState() => _AyahTafsirSheetState();
}

class _AyahTafsirSheetState extends State<AyahTafsirSheet> {
  static final Map<String, String> _cache = {};
  static List<dynamic>? _asbabData;

  final LocalStorage _storage = LocalStorage();
  final AudioPlayer _audioPlayer = AudioPlayer();

  late int _currentAyahId;
  List<Ayah> _allAyahs = [];
  Ayah? _currentAyah;
  String _surahName = '';

  int _selectedSourceIndex = 0;
  bool _showBooksList = false;
  bool _loadingContent = true;
  String _contentText = '';
  double _fontSize = 18.0;
  bool _isPlayingAudio = false;
  bool _isBookmarked = false;

  @override
  void initState() {
    super.initState();
    _currentAyahId = widget.initialAyahId;
    _audioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlayingAudio = state.playing &&
            state.processingState != ProcessingState.completed;
      });
    });
    _initAyahData();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _initAyahData() async {
    final ayahs = await Quran.ayahs();
    if (!mounted) return;
    _allAyahs = ayahs;
    _selectAyahById(_currentAyahId);
  }

  void _selectAyahById(int ayahId) {
    if (_allAyahs.isEmpty) return;
    final idx = _allAyahs.indexWhere((a) => a.id == ayahId);
    if (idx < 0) return;
    final ayah = _allAyahs[idx];
    final surah = Quran.surahs.firstWhere(
      (s) => s.number == ayah.surah,
      orElse: () => Quran.surahs.first,
    );
    final key = '${ayah.surah}:${ayah.number}';
    setState(() {
      _currentAyahId = ayah.id;
      _currentAyah = ayah;
      _surahName = surah.nameArabic;
      _isBookmarked = _storage.isBookmarked(key);
    });
    _loadCurrentSource();
  }

  void _stepAyah(int delta) {
    if (_allAyahs.isEmpty || _currentAyah == null) return;
    final idx = _allAyahs.indexWhere((a) => a.id == _currentAyah!.id);
    final nextIdx = idx + delta;
    if (nextIdx >= 0 && nextIdx < _allAyahs.length) {
      _audioPlayer.stop();
      _selectAyahById(_allAyahs[nextIdx].id);
    }
  }

  Future<void> _loadCurrentSource() async {
    final ayah = _currentAyah;
    if (ayah == null) return;
    final source = _kStudySources[_selectedSourceIndex];
    final cacheKey = '${source.id}_${ayah.surah}_${ayah.number}';

    if (_cache.containsKey(cacheKey)) {
      setState(() {
        _contentText = _cache[cacheKey]!;
        _loadingContent = false;
      });
      return;
    }

    setState(() {
      _loadingContent = true;
      _contentText = '';
    });

    String result = '';
    try {
      switch (source.type) {
        case _StudyTabType.apiTafsir:
          result = await _fetchQuranComTafsir(
            source.quranComTafsirId!,
            ayah.surah,
            ayah.number,
          );
          break;
        case _StudyTabType.asbab:
          result = await _loadAsbabAlNuzul(ayah.surah, ayah.number, ayah.text);
          break;
        case _StudyTabType.aiAnalysis:
          result = await _fetchAiAnalysis(
            source.aiPromptTemplate!,
            _surahName,
            ayah.number,
            ayah.text,
          );
          break;
      }
    } catch (e) {
      result = 'تعذر تحميل المحتوى حالياً. تأكد من اتصالك بالإنترنت وحاول مرة أخرى.';
    }

    if (!mounted) return;
    if (result.isNotEmpty && !result.startsWith('تعذر')) {
      _cache[cacheKey] = result;
    }
    setState(() {
      _contentText = result;
      _loadingContent = false;
    });
  }

  Future<String> _fetchQuranComTafsir(int tafsirId, int surah, int ayah) async {
    final uri = Uri.parse(
      'https://api.quran.com/api/v4/tafsirs/$tafsirId/by_ayah/$surah:$ayah',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final raw = (data['tafsir']?['text'] as String?) ?? '';
      final cleaned = _stripHtml(raw);
      if (cleaned.isNotEmpty) return cleaned;
    }
    return 'لا يتوفر نص لهذا التفسير لهذه الآية حالياً.';
  }

  String _stripHtml(String html) {
    return html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<String> _loadAsbabAlNuzul(int surah, int ayah, String text) async {
    try {
      if (_asbabData == null) {
        final raw = await rootBundle.loadString('assets/tafsir/asbab_al_nuzul.json');
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _asbabData = decoded;
        } else if (decoded is Map && decoded['items'] is List) {
          _asbabData = decoded['items'] as List;
        } else {
          _asbabData = [];
        }
      }
      for (final item in _asbabData ?? const []) {
        if (item is Map) {
          final s = item['surah'] ?? item['surah_number'];
          final a = item['ayah'] ?? item['ayah_number'];
          if (s == surah && a == ayah) {
            final reason = item['reason'] ?? item['text'] ?? item['asbab'];
            if (reason is String && reason.trim().isNotEmpty) {
              return reason.trim();
            }
          }
        }
      }
    } catch (_) {}

    // Fallback to AI for Asbab Al-Nuzul if not in local file
    return _fetchAiAnalysis(
      'اذكر سبب نزول هذه الآية الكريمة إن ثبت فيها سبب نزول صحيح من كتب أسباب النزول (مثل الواحدي والسيوطي)، وإن لم يثبت سبب نزول خاص فوضّح ذلك مع ذكر سياقها ومناسبتها:',
      _surahName,
      ayah,
      text,
    );
  }

  Future<String> _fetchAiAnalysis(
    String instruction,
    String surahName,
    int ayahNum,
    String ayahText,
  ) async {
    try {
      final geminiKey = _storage.getString('ai_api_key_gemini').isNotEmpty
          ? _storage.getString('ai_api_key_gemini')
          : (dotenv.env['GEMINI_API_KEY'] ?? '');
      final openRouterKey = _storage.getString('ai_api_key_openrouter').isNotEmpty
          ? _storage.getString('ai_api_key_openrouter')
          : (dotenv.env['OPENROUTER_API_KEY'] ?? '');

      String providerId = '';
      String model = '';
      String apiKey = '';
      if (geminiKey.isNotEmpty) {
        providerId = 'gemini';
        model = 'gemini-2.5-flash';
        apiKey = geminiKey;
      } else if (openRouterKey.isNotEmpty && !openRouterKey.contains('your-key')) {
        providerId = 'openrouter';
        model = 'google/gemini-2.5-flash';
        apiKey = openRouterKey;
      }

      if (providerId.isNotEmpty) {
        final prompt =
            '$instruction\n\nسورة $surahName - آية $ayahNum:\n﴿$ayahText﴾';
        final response = await AIService(Dio()).generateResponse(
          providerId: providerId,
          model: model,
          apiKey: apiKey,
          messages: [
            ChatMessage(
              content: prompt,
              isUser: true,
              timestamp: DateTime.now(),
            ),
          ],
          systemPrompt: 'أنت عالم متخصص في علوم القرآن والتفسير والإعراب والبلاغة. أجب بدقة ووضوح باللغة العربية الفصحى.',
        );
        if (response.trim().isNotEmpty) return response.trim();
      }
    } catch (_) {}
    return 'لعرض الإعراب والبلاغة ومعاني الكلمات بالذكاء الاصطناعي، يرجى إضافة مفتاح API (Gemini أو OpenRouter) في إعدادات المساعد الذكي والتأكد من الاتصال بالإنترنت.';
  }

  Future<void> _togglePlayAyah() async {
    final ayah = _currentAyah;
    if (ayah == null) return;
    if (_isPlayingAudio) {
      await _audioPlayer.pause();
      return;
    }
    try {
      final url = QuranAudio.getAyahUrl(ayah.surah, ayah.number);
      await _audioPlayer.setUrl(url);
      await _audioPlayer.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تشغيل صوت الآية')),
        );
      }
    }
  }

  Future<void> _toggleBookmark() async {
    final ayah = _currentAyah;
    if (ayah == null) return;
    final key = '${ayah.surah}:${ayah.number}';
    if (_isBookmarked) {
      await _storage.removeBookmark(key);
    } else {
      await _storage.addBookmark(key);
    }
    if (mounted) {
      setState(() => _isBookmarked = !_isBookmarked);
    }
  }

  void _copyText(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, textDirection: TextDirection.rtl)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.isNightMode;
    final sheetBg = night ? const Color(0xFF141B29) : const Color(0xFFFBF8F1);
    final cardBg = night ? const Color(0xFF1D2638) : Colors.white;
    final textColor = night ? Colors.white : const Color(0xFF1F1B16);
    final mutedColor = night ? Colors.white60 : Colors.black54;
    final gold = night ? AppColors.gold : const Color(0xFFB5892A);

    final ayah = _currentAyah;
    final headerTitle = ayah != null ? '$_surahName ${ayah.number}' : '...';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.82,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: mutedColor.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Top header (Surah + Ayah number + close button)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          _showBooksList ? Icons.article_outlined : Icons.library_books_outlined,
                          color: gold,
                        ),
                        tooltip: _showBooksList ? 'عرض التفسير' : 'قائمة التفاسير والعلوم',
                        onPressed: () => setState(() => _showBooksList = !_showBooksList),
                      ),
                      Expanded(
                        child: Text(
                          headerTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: mutedColor),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                // Ayah text + quick actions card
                if (ayah != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: gold.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          ayah.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 21,
                            height: 1.7,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Divider(height: 1, color: mutedColor.withValues(alpha: 0.15)),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _QuickAction(
                              icon: _isPlayingAudio
                                  ? Icons.pause_circle_filled
                                  : Icons.play_arrow_rounded,
                              label: _isPlayingAudio ? 'إيقاف' : 'استماع',
                              color: gold,
                              textColor: textColor,
                              onTap: _togglePlayAyah,
                            ),
                            _QuickAction(
                              icon: _isBookmarked
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              label: 'علامة',
                              color: gold,
                              textColor: textColor,
                              onTap: _toggleBookmark,
                            ),
                            _QuickAction(
                              icon: Icons.copy_rounded,
                              label: 'نسخ',
                              color: gold,
                              textColor: textColor,
                              onTap: () => _copyText(
                                '${ayah.text}\n[$_surahName: ${ayah.number}]',
                                'تم نسخ الآية',
                              ),
                            ),
                            _QuickAction(
                              icon: Icons.share_outlined,
                              label: 'مشاركة',
                              color: gold,
                              textColor: textColor,
                              onTap: () => Share.share(
                                '${ayah.text}\n[$_surahName: ${ayah.number}]\n\n${_kStudySources[_selectedSourceIndex].title}:\n$_contentText',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                // Either full list of books/sciences OR horizontal chips + content
                if (_showBooksList)
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                      itemCount: _kStudySources.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final src = _kStudySources[idx];
                        final selected = idx == _selectedSourceIndex;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setState(() {
                              _selectedSourceIndex = idx;
                              _showBooksList = false;
                            });
                            _loadCurrentSource();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? gold
                                    : mutedColor.withValues(alpha: 0.15),
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(src.icon, color: src.color, size: 22),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    src.title,
                                    style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontSize: 16,
                                      fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                Icon(Icons.chevron_left, color: mutedColor, size: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else ...[
                  // Horizontal source selector chips
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: _kStudySources.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final src = _kStudySources[idx];
                        final selected = idx == _selectedSourceIndex;
                        return ChoiceChip(
                          label: Text(
                            src.shortTitle,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 14,
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                              color: selected ? (night ? Colors.black : const Color(0xFF5D4200)) : textColor,
                            ),
                          ),
                          selected: selected,
                          selectedColor: gold.withValues(alpha: night ? 0.9 : 0.22),
                          backgroundColor: cardBg,
                          side: BorderSide(
                            color: selected ? gold : mutedColor.withValues(alpha: 0.2),
                          ),
                          onSelected: (_) {
                            setState(() => _selectedSourceIndex = idx);
                            _loadCurrentSource();
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Content body
                  Expanded(
                    child: _loadingContent
                        ? Center(child: CircularProgressIndicator(color: gold))
                        : SingleChildScrollView(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                            child: SelectableText(
                              _contentText,
                              textAlign: TextAlign.justify,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: _fontSize,
                                height: 1.85,
                                color: textColor,
                              ),
                            ),
                          ),
                  ),
                ],
                // Bottom navigation bar (Previous / Next Ayah + Copy + Font size)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(
                      top: BorderSide(color: mutedColor.withValues(alpha: 0.15)),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.text_fields_rounded, color: gold),
                          tooltip: 'تغيير حجم الخط',
                          onPressed: () {
                            setState(() {
                              _fontSize = _fontSize >= 24 ? 16 : _fontSize + 2;
                            });
                          },
                        ),
                        IconButton(
                          icon: Icon(Icons.copy_all_rounded, color: gold),
                          tooltip: 'نسخ التفسير',
                          onPressed: _contentText.isEmpty
                              ? null
                              : () => _copyText(_contentText, 'تم نسخ النص'),
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: () => _stepAyah(-1),
                          icon: const Icon(Icons.keyboard_arrow_up, size: 18),
                          label: const Text('السابق', style: TextStyle(fontFamily: 'Amiri')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            side: BorderSide(color: mutedColor.withValues(alpha: 0.25)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _stepAyah(1),
                          icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                          label: const Text('التالي', style: TextStyle(fontFamily: 'Amiri')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            side: BorderSide(color: mutedColor.withValues(alpha: 0.25)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 12,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
