import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/services/recent_activity_service.dart';
import '../../../core/storage/local_storage.dart';
import '../data/book_model.dart';

class _BookPageItem {
  final bool isCover;
  final int chapterIndex;
  final String chapterTitle;
  final String? sectionTitle;
  final String body;
  final int pageNumber; // 0 for cover, 1..N for content pages

  const _BookPageItem({
    required this.isCover,
    required this.chapterIndex,
    required this.chapterTitle,
    this.sectionTitle,
    required this.body,
    required this.pageNumber,
  });
}

class BookReaderScreen extends StatefulWidget {
  final int bookId;

  const BookReaderScreen({super.key, required this.bookId});

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final BookRepository _repo = BookRepository();
  final LocalStorage _storage = LocalStorage();
  final TextEditingController _tocSearchController = TextEditingController();

  Map<String, dynamic>? _bookMeta;
  BookContent? _content;
  bool _loading = true;

  List<_BookPageItem> _pages = [];
  Map<int, int> _chapterStartPage = {};
  Set<int> _readChapters = {};
  int _totalChapters = 0;

  late PageController _pageController;
  int _currentPageIndex = 0;
  int _bookmarkedPage = 0;
  bool _isNightMode = false;
  double _fontSize = 19.0;
  String _tocQuery = '';

  @override
  void initState() {
    super.initState();
    _isNightMode = _storage.getBool('book_reader_night_mode', defaultValue: false);
    final savedSize = _storage.getDouble('book_reader_font_size', defaultValue: 19.0);
    _fontSize = savedSize.clamp(15.0, 28.0);
    _pageController = PageController(initialPage: 0);
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _tocSearchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final meta = await _repo.loadBookMeta(widget.bookId);
      final content = await _repo.loadContent(widget.bookId);
      if (!mounted) return;

      final total = content?.chapters.length ?? 0;
      final savedChapters = _storage.getBookProgress(widget.bookId);
      _storage.saveBookTotalChapters(widget.bookId, total);

      final pages = <_BookPageItem>[];
      final chapterStarts = <int, int>{};

      if (meta != null && content != null && content.chapters.isNotEmpty) {
        // Page 0: Book cover
        pages.add(_BookPageItem(
          isCover: true,
          chapterIndex: -1,
          chapterTitle: meta['title'] as String? ?? 'الكتاب',
          body: meta['description'] as String? ?? '',
          pageNumber: 0,
        ));

        int pageNum = 1;
        for (int cIdx = 0; cIdx < content.chapters.length; cIdx++) {
          final chapter = content.chapters[cIdx];
          chapterStarts[cIdx] = pageNum;

          if (chapter.sections.isEmpty) {
            pages.add(_BookPageItem(
              isCover: false,
              chapterIndex: cIdx,
              chapterTitle: chapter.title,
              body: '',
              pageNumber: pageNum++,
            ));
            continue;
          }

          for (final section in chapter.sections) {
            final chunks = _paginateText(section.text, maxChars: 750);
            for (int k = 0; k < chunks.length; k++) {
              pages.add(_BookPageItem(
                isCover: false,
                chapterIndex: cIdx,
                chapterTitle: chapter.title,
                sectionTitle: k == 0 ? section.title : null,
                body: chunks[k],
                pageNumber: pageNum++,
              ));
            }
          }
        }
      }

      final savedPageStr = _storage.getString('book_${widget.bookId}_last_page', defaultValue: '0');
      final bookmarkStr = _storage.getString('book_${widget.bookId}_bookmark_page', defaultValue: '0');
      final maxPage = pages.isEmpty ? 0 : pages.length - 1;
      final savedBookmark = (int.tryParse(bookmarkStr) ?? 0).clamp(0, maxPage);
      final savedPage = (int.tryParse(savedPageStr) ?? 0).clamp(0, maxPage);
      final initialPage = savedPage > 0 ? savedPage : savedBookmark;

      _pageController.dispose();
      _pageController = PageController(initialPage: initialPage);

      setState(() {
        _bookMeta = meta;
        _content = content;
        _totalChapters = total;
        _readChapters = savedChapters;
        _pages = pages;
        _chapterStartPage = chapterStarts;
        _currentPageIndex = initialPage;
        _bookmarkedPage = savedBookmark;
        _loading = false;
      });

      if (meta != null) {
        recordActivity(
          id: 'book-${widget.bookId}',
          title: meta['title'] as String? ?? 'كتاب',
          subtitle: meta['author'] as String? ?? '',
          route: '/book-reader/${widget.bookId}',
          icon: '📚',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  /// Splits long Arabic text into clean book-sized pages without cutting words.
  List<String> _paginateText(String text, {int maxChars = 750}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return [''];
    if (trimmed.length <= maxChars) return [trimmed];

    final result = <String>[];
    final paragraphs = trimmed.split(RegExp(r'\n+'));
    final buffer = StringBuffer();

    void flush() {
      final chunk = buffer.toString().trim();
      if (chunk.isNotEmpty) result.add(chunk);
      buffer.clear();
    }

    for (final para in paragraphs) {
      final p = para.trim();
      if (p.isEmpty) continue;

      if (buffer.isNotEmpty && buffer.length + p.length + 2 > maxChars) {
        flush();
      }

      if (p.length <= maxChars) {
        if (buffer.isNotEmpty) buffer.write('\n\n');
        buffer.write(p);
      } else {
        // Split long paragraph on word boundaries
        final words = p.split(RegExp(r'\s+'));
        for (final word in words) {
          if (buffer.length + word.length + 1 > maxChars && buffer.isNotEmpty) {
            flush();
          }
          if (buffer.isNotEmpty) buffer.write(' ');
          buffer.write(word);
        }
      }
    }
    flush();
    return result.isEmpty ? [trimmed] : result;
  }

  void _onPageChanged(int index) {
    setState(() => _currentPageIndex = index);
    _storage.saveString('book_${widget.bookId}_last_page', index.toString());

    if (index >= 0 && index < _pages.length) {
      final chapterIdx = _pages[index].chapterIndex;
      if (chapterIdx >= 0 && !_readChapters.contains(chapterIdx)) {
        setState(() => _readChapters.add(chapterIdx));
        _storage.saveBookProgress(widget.bookId, _readChapters);
      }
    }
  }

  void _jumpToPage(int pageIndex) {
    if (_pages.isEmpty) return;
    final target = pageIndex.clamp(0, _pages.length - 1);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _jumpToChapter(int chapterIndex) {
    final page = _chapterStartPage[chapterIndex];
    if (page != null) {
      Navigator.of(context).pop(); // close side drawer
      _jumpToPage(page);
    }
  }

  void _toggleNightMode() {
    setState(() => _isNightMode = !_isNightMode);
    _storage.saveBool('book_reader_night_mode', _isNightMode);
  }

  void _changeFontSize(double delta) {
    final next = (_fontSize + delta).clamp(15.0, 28.0);
    setState(() => _fontSize = next);
    _storage.saveDouble('book_reader_font_size', next);
  }

  void _toggleBookmarkPage() {
    if (_currentPageIndex <= 0) return;
    final nextBookmark = _bookmarkedPage == _currentPageIndex ? 0 : _currentPageIndex;
    setState(() => _bookmarkedPage = nextBookmark);
    _storage.saveString('book_${widget.bookId}_bookmark_page', nextBookmark.toString());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextBookmark > 0
              ? 'تم حفظ الصفحة $nextBookmark للرجوع إليها لاحقاً'
              : 'تم إزالة علامة الحفظ',
          textDirection: TextDirection.rtl,
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paperBg = _isNightMode ? const Color(0xFF141A26) : const Color(0xFFFBF5E6);
    final appBarBg = _isNightMode ? AppColors.navy : const Color(0xFF2B2118);
    final bookTitle = _bookMeta?['title'] as String? ?? 'الكتاب';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: paperBg,
        drawer: _pages.isEmpty ? null : _buildTocDrawer(bookTitle),
        appBar: AppBar(
          backgroundColor: appBarBg,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'رجوع',
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            bookTitle,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: AppColors.gold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (_pages.isNotEmpty) ...[
              if (_bookmarkedPage > 0 && _currentPageIndex != _bookmarkedPage)
                IconButton(
                  icon: const Icon(Icons.bookmark_added_rounded, color: AppColors.gold),
                  tooltip: 'الانتقال للصفحة المحفوظة (ص $_bookmarkedPage)',
                  onPressed: () => _jumpToPage(_bookmarkedPage),
                ),
              if (_currentPageIndex > 0)
                IconButton(
                  icon: Icon(
                    _bookmarkedPage == _currentPageIndex
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: _bookmarkedPage == _currentPageIndex
                        ? AppColors.gold
                        : Colors.white,
                  ),
                  tooltip: 'حفظ الصفحة الحالية',
                  onPressed: _toggleBookmarkPage,
                ),
              IconButton(
                icon: const Icon(Icons.text_decrease, size: 20),
                tooltip: 'تصغير الخط',
                onPressed: () => _changeFontSize(-1.5),
              ),
              IconButton(
                icon: const Icon(Icons.text_increase, size: 20),
                tooltip: 'تكبير الخط',
                onPressed: () => _changeFontSize(1.5),
              ),
              IconButton(
                icon: Icon(_isNightMode ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined),
                tooltip: _isNightMode ? 'الوضع النهاري' : 'الوضع الليلي',
                onPressed: _toggleNightMode,
              ),
              IconButton(
                icon: const Icon(Icons.menu_book_rounded),
                tooltip: 'فهرس الكتاب',
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
            ],
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
            : _bookMeta == null
                ? const Center(
                    child: Text(
                      'الكتاب غير موجود',
                      style: TextStyle(color: AppColors.textOnDarkMuted, fontFamily: 'Amiri', fontSize: 18),
                    ),
                  )
                : _pages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.menu_book, color: AppColors.goldMuted, size: 64),
                            const SizedBox(height: AppDimensions.lg),
                            Text(
                              'محتوى هذا الكتاب قيد الإضافة',
                              style: TextStyle(
                                color: _isNightMode ? AppColors.textOnDarkMuted : Colors.black54,
                                fontFamily: 'Amiri',
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: _pages.length,
                              onPageChanged: _onPageChanged,
                              itemBuilder: (context, index) {
                                final item = _pages[index];
                                if (item.isCover) {
                                  return _buildCoverPage();
                                }
                                return _buildBookPage(item);
                              },
                            ),
                          ),
                          _buildBottomBar(),
                        ],
                      ),
      ),
    );
  }

  Widget _buildTocDrawer(String bookTitle) {
    final chapters = _content?.chapters ?? [];
    final currentChapterIdx = (_currentPageIndex >= 0 && _currentPageIndex < _pages.length)
        ? _pages[_currentPageIndex].chapterIndex
        : -1;
    final drawerBg = _isNightMode ? AppColors.navy : const Color(0xFFF6EFE0);
    final textColor = _isNightMode ? Colors.white : const Color(0xFF2B2118);
    final mutedColor = _isNightMode ? Colors.white60 : Colors.black54;

    final filtered = <MapEntry<int, BookChapter>>[];
    for (int i = 0; i < chapters.length; i++) {
      if (_tocQuery.isEmpty || chapters[i].title.contains(_tocQuery)) {
        filtered.add(MapEntry(i, chapters[i]));
      }
    }

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.82,
      backgroundColor: drawerBg,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: _isNightMode ? AppColors.navyLight : const Color(0xFF2B2118),
                border: Border(
                  bottom: BorderSide(color: AppColors.gold.withValues(alpha: 0.35)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.format_list_bulleted_rounded, color: AppColors.gold, size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'فهرس الكتاب',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.gold,
                          ),
                        ),
                      ),
                      Text(
                        '${_readChapters.length} / $_totalChapters',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    bookTitle,
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 15,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _totalChapters > 0 ? _readChapters.length / _totalChapters : 0,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
                      minHeight: 5,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                controller: _tocSearchController,
                onChanged: (v) => setState(() => _tocQuery = v.trim()),
                style: TextStyle(color: textColor, fontFamily: 'Amiri', fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'ابحث في الفهرس...',
                  hintStyle: TextStyle(color: mutedColor, fontFamily: 'Amiri'),
                  prefixIcon: Icon(Icons.search, color: mutedColor, size: 20),
                  suffixIcon: _tocQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close, color: mutedColor, size: 18),
                          onPressed: () {
                            _tocSearchController.clear();
                            setState(() => _tocQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: _isNightMode
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.05),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.auto_stories, color: AppColors.gold, size: 20),
              title: Text(
                'غلاف الكتاب',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  fontWeight: _currentPageIndex == 0 ? FontWeight.bold : FontWeight.normal,
                  color: _currentPageIndex == 0 ? AppColors.gold : textColor,
                ),
              ),
              onTap: () {
                Navigator.of(context).pop();
                _jumpToPage(0);
              },
            ),
            if (_bookmarkedPage > 0)
              ListTile(
                dense: true,
                leading: const Icon(Icons.bookmark_rounded, color: AppColors.gold, size: 20),
                title: Text(
                  'العودة للصفحة المحفوظة (ص $_bookmarkedPage)',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                  ),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _jumpToPage(_bookmarkedPage);
                },
              ),
            Divider(height: 1, color: mutedColor.withValues(alpha: 0.2)),
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: mutedColor.withValues(alpha: 0.12),
                ),
                itemBuilder: (context, idx) {
                  final entry = filtered[idx];
                  final cIdx = entry.key;
                  final chapter = entry.value;
                  final isCurrent = cIdx == currentChapterIdx;
                  final isRead = _readChapters.contains(cIdx);
                  final startPage = _chapterStartPage[cIdx] ?? 1;

                  return ListTile(
                    selected: isCurrent,
                    selectedTileColor: AppColors.gold.withValues(alpha: 0.14),
                    leading: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? AppColors.gold
                            : (isRead
                                ? Colors.green.withValues(alpha: 0.18)
                                : AppColors.gold.withValues(alpha: 0.12)),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: isRead && !isCurrent
                            ? const Icon(Icons.check, color: Colors.green, size: 16)
                            : Text(
                                '${cIdx + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isCurrent ? Colors.black : AppColors.gold,
                                ),
                              ),
                      ),
                    ),
                    title: Text(
                      chapter.title,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                        color: isCurrent ? AppColors.gold : textColor,
                      ),
                    ),
                    trailing: Text(
                      'ص $startPage',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 12,
                        color: mutedColor,
                      ),
                    ),
                    onTap: () => _jumpToChapter(cIdx),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverPage() {
    final textColor = _isNightMode ? Colors.white : const Color(0xFF2B2118);
    final mutedColor = _isNightMode ? Colors.white70 : Colors.black54;
    final borderColor = _isNightMode
        ? AppColors.gold.withValues(alpha: 0.45)
        : const Color(0xFFB8860B);
    final author = _bookMeta?['author'] as String? ?? '';
    final century = _bookMeta?['century'] as String? ?? '';
    final description = _bookMeta?['description'] as String? ?? '';
    final title = _bookMeta?['title'] as String? ?? '';

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 2),
          color: _isNightMode ? AppColors.navyLight : const Color(0xFFFFFDF7),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 16),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.gold, width: 1.5),
                ),
                child: const Icon(Icons.menu_book_rounded, color: AppColors.gold, size: 36),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: _isNightMode ? AppColors.gold : const Color(0xFF2B2118),
                ),
              ),
              if (author.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  author,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 17,
                    color: mutedColor,
                  ),
                ),
              ],
              if (century.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    century,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: _isNightMode ? AppColors.gold : const Color(0xFF7A5901),
                    ),
                  ),
                ),
              ],
              if (description.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    height: 1.75,
                    color: textColor,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                '${_pages.length - 1} صفحة • $_totalChapters فصول',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 14,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pages.length > 1 ? () => _jumpToPage(1) : null,
                    icon: const Icon(Icons.auto_stories_rounded, size: 18),
                    label: const Text(
                      'ابدأ القراءة',
                      style: TextStyle(fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    icon: const Icon(Icons.format_list_bulleted_rounded, size: 18),
                    label: const Text(
                      'الفهرس',
                      style: TextStyle(fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _isNightMode ? AppColors.gold : const Color(0xFF2B2118),
                      side: BorderSide(color: borderColor),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBookPage(_BookPageItem item) {
    final textColor = _isNightMode ? const Color(0xFFEAEAEA) : const Color(0xFF231B12);
    final mutedColor = _isNightMode ? Colors.white54 : Colors.black45;
    final pageBg = _isNightMode ? const Color(0xFF182030) : const Color(0xFFFFFDF7);
    final borderColor = _isNightMode
        ? AppColors.gold.withValues(alpha: 0.25)
        : const Color(0xFFD8C7A2);
    final accentColor = _isNightMode ? AppColors.gold : const Color(0xFF7A5901);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Container(
        decoration: BoxDecoration(
          color: pageBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _isNightMode ? 0.28 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            // Running page header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: borderColor, width: 0.8)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.chapterTitle,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    'ص ${item.pageNumber}',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 12,
                      color: mutedColor,
                    ),
                  ),
                ],
              ),
            ),
            // Page body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (item.sectionTitle != null && item.sectionTitle!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border(
                            right: BorderSide(color: accentColor, width: 3),
                          ),
                        ),
                        child: Text(
                          item.sectionTitle!,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: _fontSize + 1,
                            fontWeight: FontWeight.bold,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ],
                    SelectableText(
                      item.body,
                      textAlign: TextAlign.justify,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: _fontSize,
                        height: 1.9,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final barBg = _isNightMode ? AppColors.navy : const Color(0xFF2B2118);
    final totalContentPages = _pages.length - 1;
    final pageLabel = _currentPageIndex == 0
        ? 'الغلاف'
        : 'صفحة $_currentPageIndex من $totalContentPages';

    return Container(
      color: barBg,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_pages.length > 1)
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                  activeTrackColor: AppColors.gold,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: AppColors.gold,
                ),
                child: Slider(
                  value: _currentPageIndex.toDouble(),
                  min: 0,
                  max: (_pages.length - 1).toDouble(),
                  onChanged: (v) => _pageController.jumpToPage(v.round()),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                  tooltip: 'الصفحة السابقة',
                  onPressed: _currentPageIndex > 0
                      ? () => _jumpToPage(_currentPageIndex - 1)
                      : null,
                ),
                GestureDetector(
                  onTap: () => _scaffoldKey.currentState?.openDrawer(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.format_list_bulleted_rounded, color: AppColors.gold, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          pageLabel,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 14,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                  tooltip: 'الصفحة التالية',
                  onPressed: _currentPageIndex < _pages.length - 1
                      ? () => _jumpToPage(_currentPageIndex + 1)
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
