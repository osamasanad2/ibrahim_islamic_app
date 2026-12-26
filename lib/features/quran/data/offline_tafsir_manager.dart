import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

class OfflineTafsirManager {
  OfflineTafsirManager._();

  static final OfflineTafsirManager instance = OfflineTafsirManager._();

  static const Map<String, String> downloadableEditions = {
    'jalalayn': 'ar.jalalayn',
    'qurtubi': 'ar.qurtubi',
    'baghawi': 'ar.baghawi',
    'waseet': 'ar.waseet',
    'miqbas': 'ar.miqbas',
    'en_sahih': 'en.sahih',
    'fr_hamidullah': 'fr.hamidullah',
    'de_bubenheim': 'de.bubenheim',
    'ru_kuliev': 'ru.kuliev',
    'es_cortes': 'es.cortes',
    'pt_elhayek': 'pt.elhayek',
    'zh_jian': 'zh.jian',
    'fa_makarem': 'fa.makarem',
    'tr_diyanet': 'tr.diyanet',
    'ur_jalandhry': 'ur.jalandhry',
    'id_indonesian': 'id.indonesian',
    'bn_bengali': 'bn.bengali',
    'ms_basmeih': 'ms.basmeih',
    'az_musayev': 'az.musayev',
  };

  static const Map<String, String> downloadableSurahSeries = {
    'saadi': 'tafsir/ar/saadi',
    'ibn_kathir': 'tafsir/ar/ibn-kathir',
    'tabari': 'tafsir/ar/tabari',
    'irab': 'irab/ar/al-i-rab-al-muyassar',
    'balagha': 'tafsir/ar/al-kashshaf-al-zamakhshari',
    'words_benefits': 'gharib/ar/al-muyassar-fi-al-gharib',
  };

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 3),
    ),
  );

  final Map<String, Map<String, String>> _memoryCache = {};

  bool isDownloadable(String id) =>
      downloadableEditions.containsKey(id) ||
      downloadableSurahSeries.containsKey(id);

  Future<File> _getTafsirFile(String id) async {
    final dir = await getApplicationDocumentsDirectory();
    final tafsirDir = Directory('${dir.path}/offline_tafsir');
    if (!await tafsirDir.exists()) {
      await tafsirDir.create(recursive: true);
    }
    return File('${tafsirDir.path}/$id.json.gz');
  }

  Future<bool> isDownloaded(String id) async {
    try {
      final file = await _getTafsirFile(id);
      return file.existsSync() && file.lengthSync() > 1000;
    } catch (_) {
      return false;
    }
  }

  Future<void> downloadTafsir(
    String id, {
    void Function(double progress)? onProgress,
  }) async {
    final seriesPath = downloadableSurahSeries[id];
    if (seriesPath != null) {
      await _downloadSurahSeries(id, seriesPath, onProgress: onProgress);
      return;
    }

    final edition = downloadableEditions[id];
    if (edition == null) {
      throw ArgumentError('Unsupported offline tafsir id: $id');
    }

    onProgress?.call(0.01);
    final url = 'https://api.alquran.cloud/v1/quran/$edition';
    final response = await _dio.get<String>(
      url,
      options: Options(responseType: ResponseType.plain),
      onReceiveProgress: (received, total) {
        if (onProgress == null) return;
        if (total > 0) {
          onProgress((received / total).clamp(0.01, 0.92));
        } else if (received > 0) {
          // Estimate progress when Content-Length is omitted
          final estimated = (received / (6 * 1024 * 1024)).clamp(0.05, 0.90);
          onProgress(estimated);
        }
      },
    );

    final raw = response.data;
    if (raw == null || raw.isEmpty) {
      throw Exception('Empty response while downloading tafsir: $id');
    }

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>?;
    final surahs = data?['surahs'] as List<dynamic>?;
    if (surahs == null || surahs.isEmpty) {
      throw Exception('Invalid tafsir payload for: $id');
    }

    final Map<String, String> map = {};
    for (final s in surahs) {
      if (s is! Map<String, dynamic>) continue;
      final surahNum = s['number'];
      final ayahs = s['ayahs'];
      if (surahNum == null || ayahs is! List) continue;
      for (final a in ayahs) {
        if (a is! Map<String, dynamic>) continue;
        final ayahNum = a['numberInSurah'];
        final text = (a['text'] ?? '').toString().trim();
        if (ayahNum != null && text.isNotEmpty) {
          map['$surahNum:$ayahNum'] = text;
        }
      }
    }

    if (map.isEmpty) {
      throw Exception('No ayahs parsed for tafsir: $id');
    }

    final file = await _getTafsirFile(id);
    final tmpFile = File('${file.path}.tmp');
    final gzBytes = gzip.encode(utf8.encode(jsonEncode(map)));
    await tmpFile.writeAsBytes(gzBytes, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tmpFile.rename(file.path);

    _memoryCache[id] = map;
    onProgress?.call(1.0);
  }

  Future<void> _downloadSurahSeries(
    String id,
    String seriesPath, {
    void Function(double progress)? onProgress,
  }) async {
    const int totalSurahs = 114;
    const int batchSize = 10;
    final Map<String, String> map = {};
    int completed = 0;

    onProgress?.call(0.01);

    for (int start = 1; start <= totalSurahs; start += batchSize) {
      final end = (start + batchSize - 1) <= totalSurahs
          ? (start + batchSize - 1)
          : totalSurahs;
      final futures = <Future<void>>[];

      for (int surah = start; surah <= end; surah++) {
        final padded = surah.toString().padLeft(3, '0');
        final url =
            'https://cdn.jsdelivr.net/gh/meibassam/Quran-Data-JSON@main/$seriesPath/$padded.json';
        futures.add(
          _dio
              .get<String>(
                url,
                options: Options(responseType: ResponseType.plain),
              )
              .then((response) {
            final raw = response.data;
            if (raw != null && raw.isNotEmpty) {
              final decoded = jsonDecode(raw) as Map<String, dynamic>;
              final ayahs = decoded['ayahs'];
              if (ayahs is Map<String, dynamic>) {
                ayahs.forEach((ayahKey, value) {
                  final text = (value ?? '').toString().trim();
                  if (text.isNotEmpty) {
                    map['$surah:$ayahKey'] = text;
                  }
                });
              }
            }
            completed++;
            onProgress?.call((completed / totalSurahs).clamp(0.01, 0.98));
          }),
        );
      }

      await Future.wait(futures);
    }

    if (map.isEmpty) {
      throw Exception('No ayahs parsed for surah series: $id');
    }

    final file = await _getTafsirFile(id);
    final tmpFile = File('${file.path}.tmp');
    final gzBytes = gzip.encode(utf8.encode(jsonEncode(map)));
    await tmpFile.writeAsBytes(gzBytes, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tmpFile.rename(file.path);

    _memoryCache[id] = map;
    onProgress?.call(1.0);
  }

  Future<String?> getAyahTafsir(String id, int surah, int ayah) async {
    var map = _memoryCache[id];
    if (map == null) {
      if (!await isDownloaded(id)) return null;
      try {
        final file = await _getTafsirFile(id);
        final bytes = await file.readAsBytes();
        final jsonStr = utf8.decode(gzip.decode(bytes));
        final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        map = decoded.map((k, v) => MapEntry(k, v.toString()));
        _memoryCache[id] = map;
      } catch (_) {
        return null;
      }
    }
    return map['$surah:$ayah'];
  }

  Future<void> deleteTafsir(String id) async {
    _memoryCache.remove(id);
    try {
      final file = await _getTafsirFile(id);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
