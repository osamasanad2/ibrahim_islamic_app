import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'book_model.dart';

/// Manages on-demand downloading and offline caching of full Islamic books.
class OfflineBookManager {
  OfflineBookManager._();
  static final OfflineBookManager instance = OfflineBookManager._();

  final Dio _dio = Dio();

  /// Books that have verified open-source full-text JSON downloads available.
  static const Map<int, String> downloadableBookUrls = {
    4: 'https://cdn.jsdelivr.net/gh/AhmedBaset/hadith-json@main/db/by_book/other_books/riyad_assalihin.json',
    5: 'https://cdn.jsdelivr.net/gh/AhmedBaset/hadith-json@main/db/by_book/forties/nawawi40.json',
    20: 'https://cdn.jsdelivr.net/gh/AhmedBaset/hadith-json@main/db/by_book/other_books/bulugh_almaram.json',
  };

  /// Books already bundled in full inside the APK.
  static const Set<int> bundledFullBookIds = {
    2, // صحيح البخاري
    3, // صحيح مسلم
    6, // تفسير ابن كثير
    7, // تفسير الطبري
    23, // تفسير السعدي
    27, 28, 29, 30, 31, 32, 33, 34, // كتب ابن القيم
  };

  bool isDownloadable(int bookId) => downloadableBookUrls.containsKey(bookId);

  bool isBundledFull(int bookId) => bundledFullBookIds.contains(bookId);

  Future<File> _getBookFile(int bookId) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/offline_books');
    if (!folder.existsSync()) {
      folder.createSync(recursive: true);
    }
    return File('${folder.path}/book_$bookId.json.gz');
  }

  Future<bool> isDownloaded(int bookId) async {
    final file = await _getBookFile(bookId);
    return file.existsSync() && file.lengthSync() > 100;
  }

  Future<BookContent?> loadDownloadedBook(int bookId) async {
    try {
      final file = await _getBookFile(bookId);
      if (!file.existsSync() || file.lengthSync() <= 100) return null;
      final bytes = await file.readAsBytes();
      final decoded = utf8.decode(gzip.decode(bytes));
      final json = jsonDecode(decoded) as Map<String, dynamic>;
      return BookContent.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<void> downloadBook(
    int bookId, {
    void Function(double progress)? onProgress,
  }) async {
    final url = downloadableBookUrls[bookId];
    if (url == null) {
      throw Exception('لا يوجد رابط تحميل متاح لهذا الكتاب حالياً');
    }

    final response = await _dio.get<String>(
      url,
      options: Options(responseType: ResponseType.plain),
      onReceiveProgress: (received, total) {
        if (total > 0 && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      },
    );

    final rawStr = response.data;
    if (rawStr == null || rawStr.isEmpty) {
      throw Exception('فشل تحميل محتوى الكتاب');
    }

    final rawData = jsonDecode(rawStr) as Map<String, dynamic>;
    final converted = _convertHadithJsonToBookContentJson(bookId, rawData);
    final compressed = gzip.encode(utf8.encode(jsonEncode(converted)));

    final file = await _getBookFile(bookId);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(compressed, flush: true);
    await tmp.rename(file.path);
  }

  Future<void> deleteDownloadedBook(int bookId) async {
    final file = await _getBookFile(bookId);
    if (file.existsSync()) {
      await file.delete();
    }
  }

  Map<String, dynamic> _convertHadithJsonToBookContentJson(
    int bookId,
    Map<String, dynamic> data,
  ) {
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

    final Map<int, List<Map<String, dynamic>>> grouped = {};
    for (final h in rawHadiths) {
      if (h is Map) {
        final chId = (h['chapterId'] as int?) ?? 0;
        final num = h['idInBook'] ?? h['number'] ?? h['id'] ?? '';
        final arabic = (h['arabic'] as String?)?.trim() ?? '';
        if (arabic.isEmpty) continue;
        grouped.putIfAbsent(chId, () => []).add({
          'title': 'حديث رقم $num',
          'text': arabic,
        });
      }
    }

    final chapters = <Map<String, dynamic>>[];
    final orderedIds = grouped.keys.toList()..sort();
    for (final chId in orderedIds) {
      chapters.add({
        'title': chapterTitles[chId] ?? 'باب $chId',
        'sections': grouped[chId]!,
      });
    }

    return {
      'id': bookId,
      'chapters': chapters,
    };
  }
}
