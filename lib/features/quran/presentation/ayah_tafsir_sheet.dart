import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/ai/offline_assistant.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mushaf_text/mushaf_text.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/constants/api_keys.dart';
import '../../../core/ai/ai_service.dart';
import '../../../core/ai/chat_message.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/storage/local_storage.dart';
import '../data/ayah_background_player.dart';
import '../data/offline_tafsir_manager.dart';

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
    id: 'words_benefits',
    title: 'معاني الكلمات والفوائد',
    shortTitle: 'معاني الكلمات',
    icon: Icons.lightbulb_outline_rounded,
    color: Color(0xFFEF6C00),
    type: _StudyTabType.aiAnalysis,
    aiPromptTemplate:
        'اذكر معاني الكلمات الغريبة في هذه الآية الكريمة، ثم استخرج أبرز الفوائد التربوية والإيمانية منها في نقاط مختصرة:',
  ),
  _StudySource(
    id: 'jalalayn',
    title: 'تفسير الجلالين',
    shortTitle: 'الجلالين',
    icon: Icons.menu_book_rounded,
    color: Color(0xFF2E7D32),
    type: _StudyTabType.apiTafsir,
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
    id: 'waseet',
    title: 'التفسير الوسيط',
    shortTitle: 'الوسيط',
    icon: Icons.auto_stories_rounded,
    color: Color(0xFF00838F),
    type: _StudyTabType.apiTafsir,
    quranComTafsirId: 93,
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
  _StudySource(id: 'en_sahih', title: 'English — Sahih International', shortTitle: 'English', icon: Icons.translate_rounded, color: Color(0xFF1E88E5), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'fr_hamidullah', title: 'Français — Hamidullah', shortTitle: 'Français', icon: Icons.translate_rounded, color: Color(0xFF3949AB), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'de_bubenheim', title: 'Deutsch — Bubenheim', shortTitle: 'Deutsch', icon: Icons.translate_rounded, color: Color(0xFF546E7A), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'ru_kuliev', title: 'Русский — Кулиев (الروسية)', shortTitle: 'Русский', icon: Icons.translate_rounded, color: Color(0xFF00897B), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'es_cortes', title: 'Español — Julio Cortés (الإسبانية)', shortTitle: 'Español', icon: Icons.translate_rounded, color: Color(0xFFE53935), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'pt_elhayek', title: 'Português — El-Hayek (البرتغالية)', shortTitle: 'Português', icon: Icons.translate_rounded, color: Color(0xFF43A047), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'zh_jian', title: '中文 — Ma Jian (الصينية)', shortTitle: '中文', icon: Icons.translate_rounded, color: Color(0xFFD81B60), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'fa_makarem', title: 'فارسی — مکارم شیرازی (الفارسية)', shortTitle: 'فارسی', icon: Icons.translate_rounded, color: Color(0xFF8E24AA), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'tr_diyanet', title: 'Türkçe — Diyanet (التركية)', shortTitle: 'Türkçe', icon: Icons.translate_rounded, color: Color(0xFFF4511E), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'ur_jalandhry', title: 'اردو — جالندھری (الأردية)', shortTitle: 'اردو', icon: Icons.translate_rounded, color: Color(0xFF2E7D32), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'id_indonesian', title: 'Bahasa Indonesia (الإندونيسية)', shortTitle: 'Indonesia', icon: Icons.translate_rounded, color: Color(0xFF039BE5), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'bn_bengali', title: 'বাংলা (البنغالية)', shortTitle: 'বাংলা', icon: Icons.translate_rounded, color: Color(0xFF00ACC1), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'ms_basmeih', title: 'Bahasa Melayu (الماليزية)', shortTitle: 'Melayu', icon: Icons.translate_rounded, color: Color(0xFF7CB342), type: _StudyTabType.apiTafsir),
  _StudySource(id: 'az_musayev', title: 'Azərbaycan (الأذربيجانية)', shortTitle: 'Azərbaycan', icon: Icons.translate_rounded, color: Color(0xFF5E35B1), type: _StudyTabType.apiTafsir),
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
  static final Map<String, Map<String, dynamic>> _surahSeriesCache = {};
  static Map<String, String>? _muyassarMap;
  static Map<String, String>? _asbabData;

  static const List<Map<String, String>> _ayahReciters = [
    {'id': 'ar.shaatree', 'name': 'أبو بكر الشاطري'},
    {'id': 'ar.husary', 'name': 'محمود الحصري'},
    {'id': 'ar.minshawi', 'name': 'المنشاوي'},
    {'id': 'ar.mahermuaiqly', 'name': 'ماهر المعيقلي'},
    {'id': 'ar.alafasy', 'name': 'مشاري العفاسي'},
    {'id': 'ar.abdulbasitmurattal', 'name': 'عبد الباسط'},
    {'id': 'ar.abdurrahmaansudais', 'name': 'عبد الرحمن السديس'},
    {'id': 'ar.saoodshuraym', 'name': 'سعود الشريم'},
    {'id': 'ar.ahmedajamy', 'name': 'أحمد العجمي'},
    {'id': 'ar.hudhaify', 'name': 'علي الحذيفي'},
    {'id': 'ar.muhammadayyoub', 'name': 'محمد أيوب'},
    {'id': 'ar.muhammadjibreel', 'name': 'محمد جبريل'},
  ];

  final LocalStorage _storage = LocalStorage();
  final AyahBackgroundPlayer _bgPlayer = AyahBackgroundPlayer.instance;

  late int _currentAyahId;
  List<Ayah> _allAyahs = [];
  Ayah? _currentAyah;
  String _surahName = '';

  int _selectedSourceIndex = 0;
  bool _showBooksList = false;
  bool _loadingContent = true;
  bool _contentLoadFailed = false;
  String _contentText = '';
  double _fontSize = 18.0;
  bool _isPlayingAudio = false;
  bool _isContinuousMode = false;
  bool _isLoadingAudio = false;
  bool _isBookmarked = false;
  String _selectedReciterId = 'ar.shaatree';
  int? _rangeStartAyah;
  int? _rangeEndAyah;
  int? _rangeSurah;
  int _rangeMaxRepeats = 0;
  int _rangeCurrentRepeat = 1;
  bool _isSurahAyahsDownloaded = false;
  double? _surahAudioDownloadProgress;
  final Map<String, bool> _downloadedTafsirs = {};
  final Map<String, double> _downloadProgress = {};

  bool get _isRangeLoopActive =>
      _rangeStartAyah != null && _rangeEndAyah != null && _rangeSurah != null;

  String get _selectedReciterName => _ayahReciters.firstWhere(
        (r) => r['id'] == _selectedReciterId,
        orElse: () => _ayahReciters.first,
      )['name']!;

  @override
  void initState() {
    super.initState();
    _currentAyahId = widget.initialAyahId;
    final savedReciter = _storage.getString('ayah_sheet_reciter_id');
    if (savedReciter.isNotEmpty &&
        _ayahReciters.any((r) => r['id'] == savedReciter)) {
      _selectedReciterId = savedReciter;
    }
    _loadHiddenTabs();
    _syncFromBackgroundPlayer(updateAyah: false);
    _bgPlayer.addListener(_onBackgroundPlayerChanged);
    _initAyahData();
    _refreshDownloadedStatus();
  }

  static const String _hiddenTabsStorageKey = 'hidden_tafsir_tabs';
  Set<String> _hiddenTabIds = {};

  void _loadHiddenTabs() {
    final raw = LocalStorage().getString(_hiddenTabsStorageKey, defaultValue: '[]');
    try {
      final list = (jsonDecode(raw) as List).cast<String>();
      _hiddenTabIds = list.toSet();
    } catch (_) {
      _hiddenTabIds = {};
    }
    final visible = _visibleSourceIndices;
    if (!visible.contains(_selectedSourceIndex)) {
      _selectedSourceIndex = visible.first;
    }
  }

  Future<void> _saveHiddenTabs() async {
    await LocalStorage().saveString(
      _hiddenTabsStorageKey,
      jsonEncode(_hiddenTabIds.toList()),
    );
  }

  List<int> get _visibleSourceIndices {
    final indices = <int>[];
    for (int i = 0; i < _kStudySources.length; i++) {
      if (!_hiddenTabIds.contains(_kStudySources[i].id)) {
        indices.add(i);
      }
    }
    return indices.isEmpty ? [0] : indices;
  }

  Future<void> _showCustomizeTabsSheet() async {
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
        builder: (ctx, setModalState) => Directionality(
          textDirection: TextDirection.rtl,
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.9,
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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'تخصيص قوائم التفسير',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          setModalState(() => _hiddenTabIds.clear());
                          setState(() {});
                          await _saveHiddenTabs();
                        },
                        child: const Text('إظهار الكل'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    controller: ctrl,
                    itemCount: _kStudySources.length,
                    itemBuilder: (_, idx) {
                      final src = _kStudySources[idx];
                      final isVisible = !_hiddenTabIds.contains(src.id);
                      return SwitchListTile(
                        activeColor: cs.primary,
                        title: Text(
                          src.title,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 15,
                            color: cs.onSurface,
                          ),
                        ),
                        value: isVisible,
                        onChanged: (val) async {
                          if (!val && _visibleSourceIndices.length <= 1) {
                            return;
                          }
                          setModalState(() {
                            if (val) {
                              _hiddenTabIds.remove(src.id);
                            } else {
                              _hiddenTabIds.add(src.id);
                            }
                          });
                          setState(() {
                            final visible = _visibleSourceIndices;
                            if (!visible.contains(_selectedSourceIndex)) {
                              _selectedSourceIndex = visible.first;
                              _loadCurrentSource();
                            }
                          });
                          await _saveHiddenTabs();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _syncFromBackgroundPlayer({required bool updateAyah}) {
    _isPlayingAudio = _bgPlayer.isPlaying.value;
    _isLoadingAudio = _bgPlayer.isLoading.value;
    _isContinuousMode = _bgPlayer.isContinuousMode.value;
    _rangeSurah = _bgPlayer.rangeSurah.value;
    _rangeStartAyah = _bgPlayer.rangeStartAyah.value;
    _rangeEndAyah = _bgPlayer.rangeEndAyah.value;
    _rangeMaxRepeats = _bgPlayer.rangeMaxRepeats.value;
    _rangeCurrentRepeat = _bgPlayer.rangeCurrentRepeat.value;

    if (updateAyah &&
        _bgPlayer.isPlaying.value &&
        _bgPlayer.currentAyah.value != null &&
        _bgPlayer.currentAyah.value!.id != _currentAyahId &&
        _allAyahs.isNotEmpty) {
      _selectAyahById(_bgPlayer.currentAyah.value!.id);
    }
  }

  void _onBackgroundPlayerChanged() {
    if (!mounted) return;
    setState(() {
      _syncFromBackgroundPlayer(updateAyah: true);
    });
  }

  Future<void> _refreshDownloadedStatus() async {
    final manager = OfflineTafsirManager.instance;
    final Map<String, bool> statuses = {};
    for (final src in _kStudySources) {
      if (manager.isDownloadable(src.id)) {
        statuses[src.id] = await manager.isDownloaded(src.id);
      }
    }
    if (!mounted) return;
    setState(() {
      _downloadedTafsirs
        ..clear()
        ..addAll(statuses);
    });
  }

  Future<void> _startDownloadTafsir(_StudySource src) async {
    if (_downloadProgress.containsKey(src.id)) return;
    setState(() => _downloadProgress[src.id] = 0.0);
    try {
      await OfflineTafsirManager.instance.downloadTafsir(
        src.id,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() => _downloadProgress[src.id] = progress);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadProgress.remove(src.id);
        _downloadedTafsirs[src.id] = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم تحميل ${src.title} للعمل بدون إنترنت',
            textDirection: TextDirection.rtl,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _downloadProgress.remove(src.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر تحميل ${src.title}. تأكد من الاتصال بالإنترنت',
            textDirection: TextDirection.rtl,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _bgPlayer.removeListener(_onBackgroundPlayerChanged);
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
    final prevSurah = _currentAyah?.surah;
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
    if (prevSurah != ayah.surah) {
      unawaited(_checkSurahAudioDownloaded());
    }
    _loadCurrentSource();
  }

  Future<void> _checkSurahAudioDownloaded() async {
    final ayah = _currentAyah;
    if (ayah == null || _allAyahs.isEmpty) return;
    final surahAyahs = _allAyahs.where((a) => a.surah == ayah.surah).toList();
    final downloaded = await _bgPlayer.isSurahAyahsDownloaded(
      _selectedReciterId,
      ayah.surah,
      surahAyahs,
    );
    if (!mounted) return;
    setState(() => _isSurahAyahsDownloaded = downloaded);
  }

  Future<void> _downloadCurrentSurahAyahs() async {
    final ayah = _currentAyah;
    if (ayah == null ||
        _allAyahs.isEmpty ||
        _surahAudioDownloadProgress != null) {
      return;
    }
    final surahAyahs = _allAyahs.where((a) => a.surah == ayah.surah).toList();
    if (surahAyahs.isEmpty) return;

    setState(() => _surahAudioDownloadProgress = 0.0);
    try {
      await _bgPlayer.downloadSurahAyahs(
        _selectedReciterId,
        surahAyahs,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() => _surahAudioDownloadProgress = progress);
        },
      );
      if (!mounted) return;
      setState(() {
        _surahAudioDownloadProgress = null;
        _isSurahAyahsDownloaded = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم تحميل آيات $_surahName للعمل بدون نت',
            textDirection: TextDirection.rtl,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _surahAudioDownloadProgress = null);
      await _checkSurahAudioDownloaded();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعذر تحميل بعض الآيات — تأكد من الاتصال بالإنترنت وحاول مجدداً',
            textDirection: TextDirection.rtl,
          ),
        ),
      );
    }
  }

  void _stepAyah(int delta) {
    if (_allAyahs.isEmpty || _currentAyah == null) return;
    final idx = _allAyahs.indexWhere((a) => a.id == _currentAyah!.id);
    final nextIdx = idx + delta;
    if (nextIdx >= 0 && nextIdx < _allAyahs.length) {
      unawaited(_bgPlayer.stop());
      _selectAyahById(_allAyahs[nextIdx].id);
    }
  }

  Future<File> _getTafsirCacheFile(String cacheKey) async {
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${dir.path}/tafsir_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return File('${cacheDir.path}/$cacheKey.txt');
  }

  Future<String?> _readDiskTafsirCache(String cacheKey) async {
    try {
      final file = await _getTafsirCacheFile(cacheKey);
      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) return content;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _writeDiskTafsirCache(String cacheKey, String content) async {
    try {
      final file = await _getTafsirCacheFile(cacheKey);
      await file.writeAsString(content);
    } catch (_) {}
  }

  Future<String> _loadMuyassarTafsir(int surah, int ayah) async {
    if (_muyassarMap == null) {
      final data = await rootBundle.load('assets/tafsir/muyassar.json.gz');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final jsonStr = utf8.decode(gzip.decode(bytes));
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      _muyassarMap = decoded.map((k, v) => MapEntry(k, v.toString()));
    }
    return _muyassarMap?['$surah:$ayah'] ??
        'لا يتوفر نص لهذا التفسير لهذه الآية حالياً.';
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
        _contentLoadFailed = false;
      });
      return;
    }

    setState(() {
      _loadingContent = true;
      _contentLoadFailed = false;
      _contentText = '';
    });

    // 100% offline bundled Tafsir Al-Muyassar
    if (source.id == 'muyassar') {
      try {
        final text = await _loadMuyassarTafsir(ayah.surah, ayah.number);
        if (!mounted) return;
        _cache[cacheKey] = text;
        setState(() {
          _contentText = text;
          _loadingContent = false;
          _contentLoadFailed = false;
        });
        return;
      } catch (_) {}
    }

    // 100% offline downloaded full-Quran tafsir / irab / balagha / gharib
    final offlineText = await OfflineTafsirManager.instance.getAyahTafsir(
      source.id,
      ayah.surah,
      ayah.number,
    );
    if (offlineText != null && offlineText.trim().isNotEmpty) {
      if (!mounted) return;
      _cache[cacheKey] = offlineText;
      setState(() {
        _contentText = offlineText;
        _loadingContent = false;
        _contentLoadFailed = false;
      });
      return;
    }

    // Check persistent disk cache for other tafsirs & sciences
    final diskCached = await _readDiskTafsirCache(cacheKey);
    if (diskCached != null) {
      if (!mounted) return;
      _cache[cacheKey] = diskCached;
      setState(() {
        _contentText = diskCached;
        _loadingContent = false;
        _contentLoadFailed = false;
      });
      return;
    }

    String result = '';
    bool failed = false;
    try {
      if (OfflineTafsirManager.downloadableSurahSeries.containsKey(source.id)) {
        result = await _fetchSurahSeriesFromCdn(
          source.id,
          ayah.surah,
          ayah.number,
        );
      } else {
        switch (source.type) {
          case _StudyTabType.apiTafsir:
            if (source.quranComTafsirId != null) {
              result = await _fetchQuranComTafsir(
                source.quranComTafsirId!,
                ayah.surah,
                ayah.number,
              );
            } else {
              result = await _fetchAlQuranCloudTafsir(
                source.id,
                ayah.surah,
                ayah.number,
              );
            }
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
      }
    } catch (_) {
      failed = true;
      result = OfflineTafsirManager.instance.isDownloadable(source.id)
          ? 'تعذر تحميل ${source.title} حالياً لعدم توفر اتصال بالإنترنت. يمكنك تحميله للعمل بدون نت.'
          : 'تعذر تحميل المحتوى حالياً. تأكد من اتصالك بالإنترنت وحاول مرة أخرى.';
    }

    if (!mounted) return;
    final isCacheable = !failed &&
        result.isNotEmpty &&
        !result.startsWith('تعذر') &&
        !result.startsWith('لا يتوفر') &&
        !result.startsWith('لا يثبت');
    if (isCacheable) {
      _cache[cacheKey] = result;
      await _writeDiskTafsirCache(cacheKey, result);
    }
    setState(() {
      _contentText = result;
      _loadingContent = false;
      _contentLoadFailed = failed;
    });
  }

  Future<String> _fetchSurahSeriesFromCdn(
    String sourceId,
    int surah,
    int ayah,
  ) async {
    final seriesPath = OfflineTafsirManager.downloadableSurahSeries[sourceId];
    if (seriesPath == null) {
      return 'لا يتوفر نص لهذا المصدر لهذه الآية حالياً.';
    }
    final surahKey = '${sourceId}_$surah';
    Map<String, dynamic>? surahData = _surahSeriesCache[surahKey];
    if (surahData == null) {
      final paddedSurah = surah.toString().padLeft(3, '0');
      final uri = Uri.parse(
        'https://cdn.jsdelivr.net/gh/meibassam/Quran-Data-JSON@main/$seriesPath/$paddedSurah.json',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw Exception('HTTP ${res.statusCode}');
      }
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        surahData = decoded;
        _surahSeriesCache[surahKey] = surahData;
      }
    }
    final ayahsMap = surahData?['ayahs'];
    if (ayahsMap is Map) {
      final raw = ayahsMap['$ayah'];
      if (raw != null) {
        final cleaned = _stripHtml(raw.toString());
        if (cleaned.isNotEmpty) return cleaned;
      }
    }
    return 'لا يتوفر نص لهذا المصدر لهذه الآية حالياً.';
  }

  Future<String> _fetchAlQuranCloudTafsir(
    String sourceId,
    int surah,
    int ayah,
  ) async {
    final edition = OfflineTafsirManager.downloadableEditions[sourceId];
    if (edition == null) {
      return 'لا يتوفر نص لهذا التفسير لهذه الآية حالياً.';
    }
    final uri = Uri.parse(
      'https://api.alquran.cloud/v1/ayah/$surah:$ayah/$edition',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final raw = (data['data']?['text'] as String?) ?? '';
      final cleaned = raw.trim();
      if (cleaned.isNotEmpty) return cleaned;
    }
    return 'لا يتوفر نص لهذا التفسير لهذه الآية حالياً.';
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
    // Local verified data only. The bundled file is a map
    // "surah:ayah" -> text; older code expected a list, never found an
    // entry, then AI-generated a reason and cached it as trusted content.
    // That generation path is removed: no entry means we say so honestly.
    try {
      if (_asbabData == null) {
        final raw =
            await rootBundle.loadString('assets/tafsir/asbab_al_nuzul.json');
        _asbabData = OfflineAssistant.parseAsbab(raw);
      }
      final reason = _asbabData?['$surah:$ayah'];
      if (reason != null && reason.trim().isNotEmpty) return reason.trim();
    } catch (_) {}
    return 'لا يثبت سبب نزول خاص لهذه الآية في المصدر المحلي على جهازك، '
        'ولا نولّد سببًا بالذكاء الاصطناعي ونعرضه كمصدر موثوق. '
        'راجع سياق الآية في التفسير الميسّر.';
  }

  Future<String> _fetchAiAnalysis(
    String instruction,
    String surahName,
    int ayahNum,
    String ayahText,
  ) async {
    try {
      // BYOK only: the user's own saved keys, never an embedded/shared key.
      final geminiKey = AppApiKeys.sanitize(
        _storage.getString('ai_key_gemini').isNotEmpty
            ? _storage.getString('ai_key_gemini')
            : _storage.getString('ai_api_key_gemini'),
      );
      final openRouterKey = AppApiKeys.sanitize(
        _storage.getString('ai_key_openrouter').isNotEmpty
            ? _storage.getString('ai_key_openrouter')
            : _storage.getString('ai_api_key_openrouter'),
      );

      String providerId = '';
      String model = '';
      String apiKey = '';
      if (geminiKey.isNotEmpty) {
        providerId = 'gemini';
        model = 'gemini-2.5-flash';
        apiKey = geminiKey;
      } else if (openRouterKey.isNotEmpty) {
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
    return 'لا يتوفر نص لهذا المصدر لهذه الآية حالياً.';
  }

  Future<void> _playAyahAudio(
    Ayah ayah, {
    required bool continuous,
    int? rangeStart,
    int? rangeEnd,
    int maxRepeats = 0,
  }) async {
    if (_isLoadingAudio) return;
    try {
      await _bgPlayer.playAyah(
        ayah,
        reciterId: _selectedReciterId,
        allAyahs: _allAyahs,
        continuous: continuous,
        rangeStart: rangeStart,
        rangeEnd: rangeEnd,
        maxRepeats: maxRepeats,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر تشغيل الآية — تأكد من الاتصال بالإنترنت لتحميل صوت الآية بدقة',
              textDirection: TextDirection.rtl,
            ),
          ),
        );
      }
    }
  }

  Future<void> _clearRangeLoop() async {
    _bgPlayer.clearRange();
    await _bgPlayer.stop();
  }

  Future<void> _togglePlayAyah() async {
    final ayah = _currentAyah;
    if (ayah == null) return;
    if (_isPlayingAudio) {
      await _bgPlayer.stop();
      return;
    }
    await _playAyahAudio(ayah, continuous: false);
  }

  Future<void> _toggleContinuousPlay() async {
    final ayah = _currentAyah;
    if (ayah == null) return;
    if (_isPlayingAudio && _isContinuousMode && !_isRangeLoopActive) {
      await _bgPlayer.stop();
      return;
    }
    await _playAyahAudio(ayah, continuous: true);
  }

  Future<void> _showReciterPickerSheet() async {
    final night = widget.isNightMode;
    final sheetBg = night ? const Color(0xFF141B29) : const Color(0xFFFBF8F1);
    final cardBg = night ? const Color(0xFF1D2638) : Colors.white;
    final textColor = night ? Colors.white : const Color(0xFF1F1B16);
    final mutedColor = night ? Colors.white60 : Colors.black54;
    final gold = night ? AppColors.gold : Color(0xFFB5892A);

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: mutedColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Text(
                      'اختر القارئ',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                      itemCount: _ayahReciters.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, idx) {
                        final reciter = _ayahReciters[idx];
                        final id = reciter['id']!;
                        final name = reciter['name']!;
                        final selected = id == _selectedReciterId;
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(ctx).pop(id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? gold
                                    : mutedColor.withValues(alpha: 0.15),
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.record_voice_over_rounded,
                                  size: 20,
                                  color: selected ? gold : mutedColor,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontSize: 16,
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(Icons.check_circle_rounded,
                                      color: gold, size: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (picked == null || picked == _selectedReciterId || !mounted) return;
    await _storage.saveString('ayah_sheet_reciter_id', picked);
    final wasPlaying = _isPlayingAudio;
    final wasContinuous = _isContinuousMode;
    final activeRangeStart = _isRangeLoopActive ? _rangeStartAyah : null;
    final activeRangeEnd = _isRangeLoopActive ? _rangeEndAyah : null;
    final activeMaxRepeats = _isRangeLoopActive ? _rangeMaxRepeats : 0;
    setState(() {
      _selectedReciterId = picked;
      _isSurahAyahsDownloaded = false;
    });
    unawaited(_checkSurahAudioDownloaded());
    if (wasPlaying && _currentAyah != null) {
      await _bgPlayer.stop();
      await _playAyahAudio(
        _currentAyah!,
        continuous: wasContinuous,
        rangeStart: activeRangeStart,
        rangeEnd: activeRangeEnd,
        maxRepeats: activeMaxRepeats,
      );
    }
  }

  Future<void> _showRangeLoopDialog() async {
    final ayah = _currentAyah;
    if (ayah == null) return;
    final surahAyahCount = _allAyahs.where((a) => a.surah == ayah.surah).length;
    if (surahAyahCount <= 0) return;

    final defaultFrom =
        (_isRangeLoopActive && _rangeSurah == ayah.surah) ? _rangeStartAyah! : ayah.number;
    final defaultTo = (_isRangeLoopActive && _rangeSurah == ayah.surah)
        ? _rangeEndAyah!
        : math.min(ayah.number + 4, surahAyahCount);
    int selectedMaxRepeats =
        (_isRangeLoopActive && _rangeSurah == ayah.surah) ? _rangeMaxRepeats : 0;
    const repeatOptions = <int>[1, 2, 3, 5, 7, 10, 0];

    final fromController = TextEditingController(text: '$defaultFrom');
    final toController = TextEditingController(text: '$defaultTo');
    String? errorText;

    final night = widget.isNightMode;
    final dialogBg = night ? const Color(0xFF1D2638) : const Color(0xFFFBF8F1);
    final textColor = night ? Colors.white : const Color(0xFF1F1B16);
    final mutedColor = night ? Colors.white60 : Colors.black54;
    final gold = night ? AppColors.gold : Color(0xFFB5892A);

    final result = await showDialog<({int from, int to, int maxRepeats})>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: dialogBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Text(
                  'تحديد نطاق التكرار - $_surahName',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'عدد آيات السورة: $surahAyahCount',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 14,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: fromController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: TextStyle(color: textColor),
                              decoration: InputDecoration(
                                labelText: 'أول آية',
                                labelStyle: TextStyle(
                                  fontFamily: 'Amiri',
                                  color: mutedColor,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: gold, width: 1.5),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: toController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: TextStyle(color: textColor),
                              decoration: InputDecoration(
                                labelText: 'آخر آية',
                                labelStyle: TextStyle(
                                  fontFamily: 'Amiri',
                                  color: mutedColor,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: gold, width: 1.5),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'عدد التكرار',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: repeatOptions.map((opt) {
                          final isSelected = selectedMaxRepeats == opt;
                          final label = opt == 0 ? 'مستمر ∞' : '$opt';
                          return ChoiceChip(
                            label: Text(
                              label,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: isSelected
                                    ? (night ? Colors.black : Colors.white)
                                    : textColor,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: gold,
                            backgroundColor: night
                                ? const Color(0xFF263147)
                                : Colors.white,
                            side: BorderSide(
                              color: isSelected
                                  ? gold
                                  : mutedColor.withValues(alpha: 0.3),
                            ),
                            onSelected: (_) {
                              setDialogState(() => selectedMaxRepeats = opt);
                            },
                          );
                        }).toList(),
                      ),
                      if (errorText != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorText!,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 13,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'إلغاء',
                      style: TextStyle(fontFamily: 'Amiri', color: mutedColor),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: gold,
                      foregroundColor: night ? Colors.black : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      final from = int.tryParse(fromController.text.trim());
                      final to = int.tryParse(toController.text.trim());
                      if (from == null ||
                          to == null ||
                          from < 1 ||
                          to > surahAyahCount ||
                          from > to) {
                        setDialogState(() {
                          errorText =
                              'يرجى إدخال أرقام آيات صحيحة بين 1 و $surahAyahCount بحيث تكون أول آية ≤ آخر آية.';
                        });
                        return;
                      }
                      Navigator.of(ctx).pop((
                        from: from,
                        to: to,
                        maxRepeats: selectedMaxRepeats,
                      ));
                    },
                    child: const Text(
                      'بدء التكرار',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    fromController.dispose();
    toController.dispose();

    if (result == null || !mounted) return;
    final startIdx = _allAyahs.indexWhere(
      (a) => a.surah == ayah.surah && a.number == result.from,
    );
    if (startIdx < 0) return;

    final startAyah = _allAyahs[startIdx];
    await _bgPlayer.stop();
    _selectAyahById(startAyah.id);
    await _playAyahAudio(
      startAyah,
      continuous: true,
      rangeStart: result.from,
      rangeEnd: result.to,
      maxRepeats: result.maxRepeats,
    );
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
    final theme = Theme.of(context);
    final sheetBg = theme.scaffoldBackgroundColor;
    final cardBg = theme.cardColor;
    final textColor = theme.colorScheme.onSurface;
    final mutedColor = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final gold = primary;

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
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: _showReciterPickerSheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: gold.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: gold.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  'القارئ: $_selectedReciterName ▾',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: gold,
                                  ),
                                ),
                              ),
                            ),
                            if (_surahAudioDownloadProgress != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: gold.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: gold.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        value: _surahAudioDownloadProgress,
                                        color: gold,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'جاري التحميل ${(_surahAudioDownloadProgress! * 100).toInt()}%',
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: gold,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (_isSurahAyahsDownloaded)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2E7D32)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFF2E7D32)
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: const Text(
                                  'آيات السورة محمّلة ✓',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF2E7D32),
                                  ),
                                ),
                              )
                            else
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _downloadCurrentSurahAyahs,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: gold.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: gold.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.download_for_offline_outlined,
                                        size: 15,
                                        color: gold,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'تحميل آيات السورة بدون نت',
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: gold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_isRangeLoopActive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2E7D32)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFF2E7D32)
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _rangeMaxRepeats > 0
                                          ? 'نطاق: آية $_rangeStartAyah ← $_rangeEndAyah (تكرار $_rangeCurrentRepeat/$_rangeMaxRepeats)'
                                          : 'نطاق: آية $_rangeStartAyah ← $_rangeEndAyah (تكرار ∞)',
                                      style: const TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2E7D32),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: _clearRangeLoop,
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: Color(0xFF2E7D32),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Divider(height: 1, color: mutedColor.withValues(alpha: 0.15)),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _QuickAction(
                              icon: (_isPlayingAudio && !_isContinuousMode)
                                  ? Icons.stop_circle_rounded
                                  : Icons.play_arrow_rounded,
                              label: (_isPlayingAudio && !_isContinuousMode)
                                  ? 'إيقاف'
                                  : 'استماع',
                              color: gold,
                              textColor: textColor,
                              onTap: _togglePlayAyah,
                            ),
                            _QuickAction(
                              icon: (_isPlayingAudio && _isContinuousMode && !_isRangeLoopActive)
                                  ? Icons.stop_circle_rounded
                                  : Icons.playlist_play_rounded,
                              label: (_isPlayingAudio && _isContinuousMode && !_isRangeLoopActive)
                                  ? 'إيقاف'
                                  : 'قراءة من هنا',
                              color: gold,
                              textColor: textColor,
                              onTap: _toggleContinuousPlay,
                            ),
                            _QuickAction(
                              icon: Icons.repeat_rounded,
                              label: 'نطاق',
                              color: _isRangeLoopActive
                                  ? const Color(0xFF2E7D32)
                                  : gold,
                              textColor: textColor,
                              onTap: _showRangeLoopDialog,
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
                        final isDownloadable =
                            OfflineTafsirManager.instance.isDownloadable(src.id);
                        final isDownloaded = _downloadedTafsirs[src.id] == true;
                        final progress = _downloadProgress[src.id];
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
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
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                if (src.id == 'muyassar')
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2E7D32)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'مُضمّن بدون نت ✓',
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2E7D32),
                                      ),
                                    ),
                                  )
                                else if (isDownloadable && isDownloaded)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2E7D32)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'متاح بدون نت ✓',
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2E7D32),
                                      ),
                                    ),
                                  )
                                else if (isDownloadable && progress != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: gold.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            value: progress > 0 ? progress : null,
                                            color: gold,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${(progress * 100).round()}%',
                                          style: TextStyle(
                                            fontFamily: 'Amiri',
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: gold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (isDownloadable)
                                  InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => _startDownloadTafsir(src),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: gold.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: gold.withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.download_rounded,
                                            size: 14,
                                            color: gold,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'تحميل بدون نت',
                                            style: TextStyle(
                                              fontFamily: 'Amiri',
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: gold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                Icon(Icons.chevron_left, color: mutedColor, size: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else ...[
                  // Horizontal source selector chips (editable show/hide)
                  SizedBox(
                    height: 44,
                    child: Builder(
                      builder: (context) {
                        final visibleIndices = _visibleSourceIndices;
                        return ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          itemCount: visibleIndices.length + 1,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, pos) {
                            if (pos == visibleIndices.length) {
                              return ActionChip(
                                avatar: Icon(
                                  Icons.tune_rounded,
                                  size: 16,
                                  color: primary,
                                ),
                                label: Text(
                                  'تعديل',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: primary,
                                  ),
                                ),
                                backgroundColor: cardBg,
                                side: BorderSide(
                                  color: primary.withValues(alpha: 0.45),
                                ),
                                onPressed: _showCustomizeTabsSheet,
                              );
                            }
                            final idx = visibleIndices[pos];
                            final src = _kStudySources[idx];
                            final selected = idx == _selectedSourceIndex;
                            return ChoiceChip(
                              label: Text(
                                src.shortTitle,
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 14,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: selected ? onPrimary : textColor,
                                ),
                              ),
                              selected: selected,
                              selectedColor: primary,
                              backgroundColor: cardBg,
                              side: BorderSide(
                                color: selected
                                    ? primary
                                    : mutedColor.withValues(alpha: 0.25),
                              ),
                              onSelected: (_) {
                                setState(() => _selectedSourceIndex = idx);
                                _loadCurrentSource();
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Content body
                  Expanded(
                    child: _loadingContent
                        ? Center(child: CircularProgressIndicator(color: primary))
                        : SingleChildScrollView(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: primary.withValues(alpha: 0.35),
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.08),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: primary.withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: primary.withValues(alpha: 0.35),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    _kStudySources[_selectedSourceIndex].icon,
                                                    size: 16,
                                                    color: primary,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    _kStudySources[_selectedSourceIndex].title,
                                                    style: TextStyle(
                                                      fontFamily: 'Amiri',
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.bold,
                                                      color: primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: primary.withValues(alpha: 0.18),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(18),
                                        child: SelectableText(
                                          _contentText,
                                          textAlign: TextAlign.justify,
                                          style: TextStyle(
                                            fontFamily: 'Amiri',
                                            fontSize: _fontSize,
                                            height: 1.95,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_contentLoadFailed &&
                                    OfflineTafsirManager.instance.isDownloadable(
                                      _kStudySources[_selectedSourceIndex].id,
                                    ) &&
                                    _downloadedTafsirs[
                                            _kStudySources[_selectedSourceIndex]
                                                .id] !=
                                        true) ...[
                                  const SizedBox(height: 14),
                                  Center(
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primary,
                                        foregroundColor: onPrimary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      onPressed: () async {
                                        final src = _kStudySources[
                                            _selectedSourceIndex];
                                        await _startDownloadTafsir(src);
                                        if (mounted &&
                                            _downloadedTafsirs[src.id] ==
                                                true) {
                                          _loadCurrentSource();
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.download_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'تحميل بدون نت',
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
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
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
