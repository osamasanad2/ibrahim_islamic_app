import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/services/recent_activity_service.dart';
import '../../../core/storage/local_storage.dart';
import '../data/offline_book_manager.dart';
import '../../quran/data/offline_tafsir_manager.dart';

class IslamicBooksScreen extends StatefulWidget {
  const IslamicBooksScreen({super.key});

  @override
  State<IslamicBooksScreen> createState() => _IslamicBooksScreenState();
}

class _IslamicBooksScreenState extends State<IslamicBooksScreen> {
  List<Map<String, dynamic>> _allBooks = [];
  List<Map<String, dynamic>> _filteredBooks = [];
  List<String> _categories = [];
  String _selectedCategory = 'الكل';
  final TextEditingController _searchCtrl = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadBooks();
    _searchCtrl.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBooks() async {
    try {
      final byteData = await rootBundle.load('assets/books/islamic_books.json.gz');
      final json = utf8.decode(gzip.decode(byteData.buffer.asUint8List()));
      final list = jsonDecode(json) as List;
      setState(() {
        _allBooks = list.cast<Map<String, dynamic>>();
        _categories = ['الكل', ...{for (final b in _allBooks) b['category'] as String}];
        _filteredBooks = List.from(_allBooks);
        _loaded = true;
      });
    } catch (e) {
      setState(() => _loaded = true);
    }
  }

  void _onSearch() {
    _applyFilter();
  }

  void _applyFilter() {
    final q = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filteredBooks = _allBooks.where((b) {
        final matchCategory = _selectedCategory == 'الكل' || b['category'] == _selectedCategory;
        if (!matchCategory) return false;
        if (q.isEmpty) return true;
        return (b['title'] as String).toLowerCase().contains(q) ||
               (b['author'] as String).toLowerCase().contains(q);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('المكتبة الإسلامية'),
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator(color: AppColors.gold)),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('المكتبة الإسلامية'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppDimensions.lg, 0, AppDimensions.lg, AppDimensions.md),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(color: AppColors.textOnDark, fontFamily: 'Amiri', fontSize: 16),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن كتاب...',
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
                        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      itemBuilder: (context, i) {
                        final selected = _categories[i] == _selectedCategory;
                        return GestureDetector(
                          onTap: () {
                            setState(() => _selectedCategory = _categories[i]);
                            _applyFilter();
                          },
                          child: Container(
                            margin: const EdgeInsets.only(left: AppDimensions.sm),
                            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
                            decoration: BoxDecoration(
                              color: selected ? Theme.of(context).colorScheme.primary : Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                              border: Border.all(color: selected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              _categories[i],
                              style: TextStyle(
                                color: selected ? AppColors.navy : AppColors.textOnDark,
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
                  const SizedBox(height: AppDimensions.md),
                  GestureDetector(
                    onTap: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const _TafsirLibrarySheet(),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                        border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.6)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.cloud_download_rounded, color: AppColors.gold, size: 26),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'مكتبة التفاسير وعلوم القرآن',
                                  style: TextStyle(
                                    color: AppColors.gold,
                                    fontFamily: 'Amiri',
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'حمّل التفاسير والإعراب والبلاغة للقراءة بدون نت',
                                  style: TextStyle(
                                    color: AppColors.textOnDarkMuted,
                                    fontFamily: 'Amiri',
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, color: AppColors.gold, size: 15),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),
                  Row(
                    children: [
                      Text(
                        '${_filteredBooks.length} كتاب',
                        style: const TextStyle(color: AppColors.goldMuted, fontFamily: 'Amiri', fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.sm),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final book = _filteredBooks[index];
                  final extRoute = book['external_route'] as String?;
                  return _BookCard(
                    book: book,
                      onTap: () {
                      recordActivity(
                        id: 'book-${book['id']}',
                        title: book['title'] as String? ?? 'كتاب',
                        subtitle: book['author'] as String? ?? '',
                        route: extRoute ?? '/book-reader/${book['id']}',
                        icon: '📚',
                      );
                      if (extRoute != null) {
                        context.push(extRoute);
                      } else {
                        context.push('/book-reader/${book['id']}');
                      }
                    },
                  );
                },
                childCount: _filteredBooks.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppDimensions.xxl)),
        ],
      ),
    );
  }
}

class _BookCard extends StatefulWidget {
  final Map<String, dynamic> book;
  final VoidCallback onTap;

  const _BookCard({required this.book, required this.onTap});

  @override
  State<_BookCard> createState() => _BookCardState();
}

class _BookCardState extends State<_BookCard> {
  int _readCount = 0;
  int _totalChapters = 0;
  int _savedPage = 0;
  bool _isDownloaded = false;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _loadProgress();
    _checkDownloadStatus();
  }

  Future<void> _checkDownloadStatus() async {
    final bookId = widget.book['id'] as int;
    if (!OfflineBookManager.instance.isDownloadable(bookId)) return;
    final downloaded = await OfflineBookManager.instance.isDownloaded(bookId);
    if (mounted) {
      setState(() => _isDownloaded = downloaded);
    }
  }

  Future<void> _handleDownload() async {
    final bookId = widget.book['id'] as int;
    if (_isDownloading) return;
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
    });
    try {
      await OfflineBookManager.instance.downloadBook(
        bookId,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      if (mounted) {
        setState(() {
          _isDownloaded = true;
          _isDownloading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تحميل "${widget.book['title']}" كاملاً للقراءة بدون نت'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isDownloading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحميل الكتاب، تأكد من الاتصال بالإنترنت')),
        );
      }
    }
  }

  void _loadProgress() {
    final storage = LocalStorage();
    final bookId = widget.book['id'] as int;
    final hasExternal = widget.book['external_route'] != null;
    if (!hasExternal) {
      _readCount = storage.getBookReadCount(bookId);
      _totalChapters = storage.getBookTotalChapters(bookId);
      final bm = int.tryParse(storage.getString('book_${bookId}_bookmark_page', defaultValue: '0')) ?? 0;
      final lp = int.tryParse(storage.getString('book_${bookId}_last_page', defaultValue: '0')) ?? 0;
      _savedPage = bm > 0 ? bm : lp;
    }
  }

  IconData _categoryIcon(String category) {
    if (category.contains('تفسير')) return Icons.menu_book;
    if (category.contains('حديث')) return Icons.chat;
    if (category.contains('فقه')) return Icons.balance;
    if (category.contains('عقيدة')) return Icons.star;
    if (category.contains('سيرة') || category.contains('تاريخ')) return Icons.timeline;
    if (category.contains('رقائق') || category.contains('تزكية')) return Icons.self_improvement;
    if (category.contains('أذكار') || category.contains('دعاء')) return Icons.volunteer_activism;
    return Icons.library_books;
  }

  Color _categoryColor(String category) {
    if (category.contains('تفسير')) return const Color(0xFF4CAF50);
    if (category.contains('حديث')) return const Color(0xFFFF9800);
    if (category.contains('فقه')) return const Color(0xFF00BCD4);
    if (category.contains('عقيدة')) return const Color(0xFF9C27B0);
    if (category.contains('سيرة') || category.contains('تاريخ')) return const Color(0xFF2196F3);
    if (category.contains('رقائق') || category.contains('تزكية')) return const Color(0xFFE91E63);
    if (category.contains('أذكار') || category.contains('دعاء')) return const Color(0xFFFF5722);
    return AppColors.gold;
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.book['category'] as String;
    final color = _categoryColor(category);

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppDimensions.sm),
        padding: const EdgeInsets.all(AppDimensions.md),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48, height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
              ),
              child: Icon(_categoryIcon(category), color: color, size: 24),
            ),
            const SizedBox(width: AppDimensions.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.book['title'] as String,
                    style: const TextStyle(color: AppColors.textOnDark, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.book['author'] as String,
                    style: const TextStyle(color: AppColors.goldMuted, fontFamily: 'Inter', fontSize: 12),
                  ),
                  const SizedBox(height: AppDimensions.xs),
                  Text(
                    widget.book['description'] as String,
                    style: const TextStyle(color: AppColors.textOnDarkMuted, fontFamily: 'Amiri', fontSize: 13, height: 1.5),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  if (_savedPage > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.bookmark_rounded, size: 13, color: AppColors.gold),
                          const SizedBox(width: 4),
                          Text(
                            'توقفت عند ص $_savedPage',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontFamily: 'Amiri',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        if (_totalChapters > 0) ...[
                          Icon(Icons.check_circle, size: 12,
                            color: _readCount == _totalChapters ? AppColors.success : AppColors.goldMuted),
                          const SizedBox(width: 4),
                          Text('$_readCount / $_totalChapters فصول',
                            style: TextStyle(
                              color: _readCount == _totalChapters ? AppColors.success : AppColors.textOnDarkMuted,
                              fontFamily: 'Inter', fontSize: 11,
                            )),
                          const Spacer(),
                        ],
                        if (OfflineBookManager.instance.isBundledFull(widget.book['id'] as int))
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'كامل بدون نت ✓',
                              style: TextStyle(color: AppColors.success, fontFamily: 'Amiri', fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          )
                        else if (OfflineBookManager.instance.isDownloadable(widget.book['id'] as int))
                          _isDownloading
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${(_downloadProgress * 100).round()}%',
                                      style: const TextStyle(color: AppColors.gold, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                )
                              : _isDownloaded
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.success.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'تم التحميل بدون نت ✓',
                                        style: TextStyle(color: AppColors.success, fontFamily: 'Amiri', fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    )
                                  : InkWell(
                                      onTap: _handleDownload,
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.gold.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.download_rounded, size: 13, color: AppColors.gold),
                                            SizedBox(width: 4),
                                            Text(
                                              'تحميل الكتاب الكامل',
                                              style: TextStyle(color: AppColors.gold, fontFamily: 'Amiri', fontSize: 11, fontWeight: FontWeight.bold),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TafsirLibrarySheet extends StatefulWidget {
  const _TafsirLibrarySheet();

  @override
  State<_TafsirLibrarySheet> createState() => _TafsirLibrarySheetState();
}

class _TafsirLibrarySheetState extends State<_TafsirLibrarySheet> {
  static const List<Map<String, String>> _tafsirItems = [
    {'id': 'saadi', 'title': 'تفسير السعدي (تيسير الكريم الرحمن)', 'subtitle': 'الشيخ عبد الرحمن السعدي • 6,236 آية'},
    {'id': 'ibn_kathir', 'title': 'تفسير ابن كثير', 'subtitle': 'الحافظ ابن كثير • 6,236 آية'},
    {'id': 'tabari', 'title': 'تفسير الطبري', 'subtitle': 'جامع البيان • 6,236 آية'},
    {'id': 'jalalayn', 'title': 'تفسير الجلالين', 'subtitle': 'جلال الدين المحلي والسيوطي • 6,236 آية'},
    {'id': 'qurtubi', 'title': 'تفسير القرطبي', 'subtitle': 'الجامع لأحكام القرآن • 6,236 آية'},
    {'id': 'baghawi', 'title': 'تفسير البغوي', 'subtitle': 'معالم التنزيل • 6,236 آية'},
    {'id': 'waseet', 'title': 'التفسير الوسيط', 'subtitle': 'محمد سيد طنطاوي • 6,236 آية'},
    {'id': 'miqbas', 'title': 'تنوير المقباس', 'subtitle': 'منسوب لابن عباس • 6,236 آية'},
    {'id': 'irab', 'title': 'الإعراب الميسر للقرآن', 'subtitle': 'إعراب جميع آيات القرآن بدون نت'},
    {'id': 'balagha', 'title': 'الكشاف للزمخشري (البلاغة)', 'subtitle': 'البلاغة والبيان القرآني بدون نت'},
    {'id': 'words_benefits', 'title': 'الميسر في غريب القرآن', 'subtitle': 'معاني الكلمات القرآنية بدون نت'},
    {'id': 'en_sahih', 'title': 'الترجمة الإنجليزية (English)', 'subtitle': 'Sahih International • 6,236 آية'},
    {'id': 'fr_hamidullah', 'title': 'الترجمة الفرنسية (Français)', 'subtitle': 'Muhammad Hamidullah • 6,236 آية'},
    {'id': 'de_bubenheim', 'title': 'الترجمة الألمانية (Deutsch)', 'subtitle': 'Bubenheim & Elyas • 6,236 آية'},
    {'id': 'ru_kuliev', 'title': 'الترجمة الروسية (Русский)', 'subtitle': 'Elmir Kuliev • 6,236 آية'},
    {'id': 'es_cortes', 'title': 'الترجمة الإسبانية (Español)', 'subtitle': 'Julio Cortés • 6,236 آية'},
    {'id': 'pt_elhayek', 'title': 'الترجمة البرتغالية (Português)', 'subtitle': 'Samir El-Hayek • 6,236 آية'},
    {'id': 'zh_jian', 'title': 'الترجمة الصينية (中文)', 'subtitle': 'Ma Jian • 6,236 آية'},
    {'id': 'fa_makarem', 'title': 'الترجمة الفارسية (فارسی)', 'subtitle': 'مكارم شيرازي • 6,236 آية'},
    {'id': 'tr_diyanet', 'title': 'الترجمة التركية (Türkçe)', 'subtitle': 'Diyanet İşleri • 6,236 آية'},
    {'id': 'ur_jalandhry', 'title': 'الترجمة الأردية (اردو)', 'subtitle': 'فتح محمد جالندھری • 6,236 آية'},
    {'id': 'id_indonesian', 'title': 'الترجمة الإندونيسية (Indonesia)', 'subtitle': 'Bahasa Indonesia • 6,236 آية'},
    {'id': 'bn_bengali', 'title': 'الترجمة البنغالية (বাংলা)', 'subtitle': 'Muhiuddin Khan • 6,236 آية'},
    {'id': 'ms_basmeih', 'title': 'الترجمة الماليزية (Melayu)', 'subtitle': 'Abdullah Basmeih • 6,236 آية'},
    {'id': 'az_musayev', 'title': 'الترجمة الأذربيجانية (Azərbaycan)', 'subtitle': 'Alikhan Musayev • 6,236 آية'},
  ];

  final Map<String, bool> _downloaded = {};
  final Map<String, double?> _progress = {};

  @override
  void initState() {
    super.initState();
    _loadStates();
  }

  Future<void> _loadStates() async {
    for (final item in _tafsirItems) {
      final id = item['id']!;
      final ok = await OfflineTafsirManager.instance.isDownloaded(id);
      if (mounted) {
        setState(() => _downloaded[id] = ok);
      }
    }
  }

  Future<void> _download(String id, String title) async {
    if (_progress[id] != null) return;
    setState(() => _progress[id] = 0.0);
    try {
      await OfflineTafsirManager.instance.downloadTafsir(
        id,
        onProgress: (p) {
          if (mounted) setState(() => _progress[id] = p);
        },
      );
      if (mounted) {
        setState(() {
          _progress[id] = null;
          _downloaded[id] = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحميل "$title" كاملاً للعمل بدون نت')),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _progress[id] = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر التحميل، تأكد من الاتصال بالإنترنت')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (context, controller) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  'مكتبة التفاسير وعلوم القرآن (بدون نت)',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'بعد التحميل تعمل هذه المصادر تلقائياً بدون إنترنت عند الضغط على أي آية في المصحف',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textOnDarkMuted,
                    fontFamily: 'Amiri',
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _tafsirItems.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = _tafsirItems[index];
                    final id = item['id']!;
                    final title = item['title']!;
                    final subtitle = item['subtitle']!;
                    final isDone = _downloaded[id] ?? false;
                    final prog = _progress[id];

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDone
                              ? AppColors.success.withValues(alpha: 0.5)
                              : AppColors.goldMuted.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.menu_book_rounded, color: AppColors.gold, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    color: AppColors.textOnDark,
                                    fontFamily: 'Amiri',
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  subtitle,
                                  style: const TextStyle(
                                    color: AppColors.textOnDarkMuted,
                                    fontFamily: 'Amiri',
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (prog != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.gold,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${(prog * 100).round()}%',
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          else if (isDone)
                            const Text(
                              'محمّل ✓',
                              style: TextStyle(
                                color: AppColors.success,
                                fontFamily: 'Amiri',
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: () => _download(id, title),
                              icon: const Icon(Icons.download_rounded, size: 16),
                              label: const Text('تحميل', style: TextStyle(fontFamily: 'Amiri')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: AppColors.navy,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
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
      ),
    );
  }
}
