import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'offline_book_manager.dart';

class BookContent {
  final int bookId;
  final String? externalRoute;
  final List<BookChapter> chapters;

  const BookContent({
    required this.bookId,
    this.externalRoute,
    this.chapters = const [],
  });

  factory BookContent.fromJson(Map<String, dynamic> json) => BookContent(
        bookId: json['id'] as int,
        externalRoute: json['external_route'] as String?,
        chapters: (json['chapters'] as List?)
                ?.map((e) => BookChapter.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );
}

class BookChapter {
  final String title;
  final List<BookSection> sections;

  const BookChapter({required this.title, this.sections = const []});

  factory BookChapter.fromJson(Map<String, dynamic> json) => BookChapter(
        title: json['title'] as String,
        sections: (json['sections'] as List?)
                ?.map((e) => BookSection.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );
}

class BookSection {
  final String? title;
  final String text;

  const BookSection({this.title, required this.text});

  factory BookSection.fromJson(Map<String, dynamic> json) => BookSection(
        title: json['title'] as String?,
        text: json['text'] as String,
      );
}

class BookRepository {
  List<Map<String, dynamic>>? _booksMeta;
  Map<int, BookContent>? _contents;

  static const Map<int, String> _separateContentFiles = {
    6: 'assets/books/tafsir_ibn_kathir.json.gz',
    7: 'assets/books/tafsir_tabari.json.gz',
    23: 'assets/books/tafsir_saadi.json.gz',
    27: 'assets/books/ibn_qayyim_27.json.gz',
    28: 'assets/books/ibn_qayyim_28.json.gz',
    29: 'assets/books/ibn_qayyim_29.json.gz',
    30: 'assets/books/ibn_qayyim_30.json.gz',
    31: 'assets/books/ibn_qayyim_31.json.gz',
    32: 'assets/books/ibn_qayyim_32.json.gz',
    33: 'assets/books/ibn_qayyim_33.json.gz',
    34: 'assets/books/ibn_qayyim_34.json.gz',
  };

  Future<String> _loadGzipAsset(String path) async {
    final byteData = await rootBundle.load(path);
    return utf8.decode(gzip.decode(byteData.buffer.asUint8List()));
  }

  Future<List<Map<String, dynamic>>> loadBooksMeta() async {
    if (_booksMeta != null) return _booksMeta!;
    final json = await _loadGzipAsset('assets/books/islamic_books.json.gz');
    final list = jsonDecode(json) as List;
    _booksMeta = list.cast<Map<String, dynamic>>();
    return _booksMeta!;
  }

  Future<Map<int, BookContent>> loadAllContent() async {
    if (_contents != null) return _contents!;
    final json = await _loadGzipAsset('assets/books/book_contents.json.gz');
    final data = jsonDecode(json) as Map<String, dynamic>;
    _contents = data.map((key, value) =>
        MapEntry(int.parse(key), BookContent.fromJson(value as Map<String, dynamic>)));
    return _contents!;
  }

  Future<Map<String, dynamic>?> loadBookMeta(int bookId) async {
    final meta = await loadBooksMeta();
    for (final b in meta) {
      if (b['id'] as int == bookId) return b;
    }
    return null;
  }

  Future<BookContent?> _loadHadithBook(int bookId, String assetPath) async {
    try {
      final raw = await _loadGzipAsset(assetPath);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final rawChapters = (data['chapters'] as List?) ?? const [];
      final rawHadiths = (data['hadiths'] as List?) ?? const [];

      final Map<int, String> chapterTitles = {};
      for (final ch in rawChapters) {
        if (ch is Map) {
          final id = ch['id'];
          final title = (ch['arabic'] as String?)?.trim();
          if (id is int && title != null && title.isNotEmpty) {
            chapterTitles[id] = title;
          }
        }
      }

      final Map<int, List<BookSection>> grouped = {};
      for (final h in rawHadiths) {
        if (h is Map) {
          final chId = (h['chapterId'] as int?) ?? 0;
          final num = h['number'] ?? h['id'] ?? '';
          final arabic = (h['arabic'] as String?)?.trim() ?? '';
          if (arabic.isEmpty) continue;
          grouped.putIfAbsent(chId, () => []).add(
                BookSection(
                  title: 'حديث رقم $num',
                  text: arabic,
                ),
              );
        }
      }

      final chapters = <BookChapter>[];
      final orderedIds = grouped.keys.toList()..sort();
      for (final chId in orderedIds) {
        chapters.add(BookChapter(
          title: chapterTitles[chId] ?? 'باب $chId',
          sections: grouped[chId]!,
        ));
      }

      return BookContent(bookId: bookId, chapters: chapters);
    } catch (_) {
      return null;
    }
  }

  Future<BookContent?> loadContent(int bookId) async {
    final downloaded = await OfflineBookManager.instance.loadDownloadedBook(bookId);
    if (downloaded != null && downloaded.chapters.isNotEmpty) return downloaded;

    if (bookId == 2) {
      final full = await _loadHadithBook(2, 'assets/hadith/bukhari.json.gz');
      if (full != null && full.chapters.isNotEmpty) return full;
    }
    if (bookId == 3) {
      final full = await _loadHadithBook(3, 'assets/hadith/muslim.json.gz');
      if (full != null && full.chapters.isNotEmpty) return full;
    }
    final separateFile = _separateContentFiles[bookId];
    if (separateFile != null) {
      try {
        final json = await _loadGzipAsset(separateFile);
        return BookContent.fromJson(jsonDecode(json) as Map<String, dynamic>);
      } catch (_) {
        return null;
      }
    }
    final all = await loadAllContent();
    return all[bookId];
  }
}
