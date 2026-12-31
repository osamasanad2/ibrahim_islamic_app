import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'quran_audio.dart';

/// Single source of truth for offline Quran audio.
///
/// The listening player downloads one MP3 per surah under
/// `quran_audio/<playerCode>/<001>.mp3`, while ayah playback uses
/// per-ayah files keyed by islamic.network reciter ids (`ar.shaatree`…).
/// [playerCodeForAyahReciter] bridges the two key spaces so a surah
/// downloaded in the player is recognised by the mushaf ayah sheet
/// (and vice versa) instead of asking to download it again.
class OfflineAudioManager {
  OfflineAudioManager._();

  static final OfflineAudioManager instance = OfflineAudioManager._();

  /// Ayah-playback reciter id → listening-player reciter code.
  static const Map<String, String> ayahReciterToPlayerCode = {
    'ar.shaatree': 'shatri',
    'ar.husary': 'husr',
    'ar.minshawi': 'minsh',
    'ar.mahermuaiqly': 'maher',
    'ar.alafasy': 'afs',
    'ar.abdulbasitmurattal': 'basit',
    'ar.abdurrahmaansudais': 'sds',
    'ar.saoodshuraym': 'shur',
    'ar.ahmedajamy': 'ajm',
    'ar.hudhaify': 'hthfi',
    'ar.muhammadayyoub': 'ayyub',
    'ar.muhammadjibreel': 'jbrl',
  };

  static String? playerCodeForAyahReciter(String ayahReciterId) =>
      ayahReciterToPlayerCode[ayahReciterId];

  /// Test seam: override the documents directory.
  @visibleForTesting
  Directory? documentsDirOverride;

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 5),
    ),
  );

  Future<Directory> _getReciterDir(String reciterCode) async {
    final appDocsDir =
        documentsDirOverride ?? await getApplicationDocumentsDirectory();
    return Directory('${appDocsDir.path}/quran_audio/$reciterCode');
  }

  /// Whole-surah file downloaded by the listening player for the reciter
  /// known to ayah playback as [ayahReciterId], or null when that reciter
  /// has no player counterpart or the surah was never downloaded there.
  /// Existing downloads are recognised in place — no migration or
  /// re-download needed.
  Future<File?> downloadedSurahFileForAyahReciter(
    String ayahReciterId,
    int surahNumber,
  ) async {
    final code = playerCodeForAyahReciter(ayahReciterId);
    if (code == null) return null;
    if (!await isDownloaded(code, surahNumber)) return null;
    return getLocalFile(code, surahNumber);
  }

  Future<bool> isSurahDownloadedForAyahReciter(
    String ayahReciterId,
    int surahNumber,
  ) async =>
      await downloadedSurahFileForAyahReciter(ayahReciterId, surahNumber) !=
      null;

  /// Returns the local file path `<appDocsDir>/quran_audio/<reciterCode>/<001>.mp3`.
  Future<File> getLocalFile(String reciterCode, int surahNumber) async {
    final reciterDir = await _getReciterDir(reciterCode);
    final padded = surahNumber.toString().padLeft(3, '0');
    return File('${reciterDir.path}/$padded.mp3');
  }

  /// Returns true if the surah audio exists locally and is larger than 1000 bytes.
  Future<bool> isDownloaded(String reciterCode, int surahNumber) async {
    final file = await getLocalFile(reciterCode, surahNumber);
    return file.existsSync() && file.lengthSync() > 1000;
  }

  /// Downloads the surah MP3 to a temporary `.tmp` file and atomically renames it.
  Future<File> downloadSurah(
    String reciterCode,
    int surahNumber, {
    void Function(double progress)? onProgress,
  }) async {
    final targetFile = await getLocalFile(reciterCode, surahNumber);
    await targetFile.parent.create(recursive: true);

    final tmpFile = File('${targetFile.path}.tmp');
    if (tmpFile.existsSync()) {
      await tmpFile.delete();
    }

    final url = QuranAudio.getSurahUrl(
      surahNumber,
      reciterCode: reciterCode,
    );

    try {
      await _dio.download(
        url,
        tmpFile.path,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            onProgress?.call((received / total).clamp(0.0, 1.0));
          }
        },
      );

      if (!tmpFile.existsSync() || tmpFile.lengthSync() <= 1000) {
        if (tmpFile.existsSync()) {
          await tmpFile.delete();
        }
        throw Exception('Downloaded audio file is invalid or empty.');
      }

      if (targetFile.existsSync()) {
        await targetFile.delete();
      }
      final renamed = await tmpFile.rename(targetFile.path);
      onProgress?.call(1.0);
      return renamed;
    } catch (e) {
      if (tmpFile.existsSync()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Deletes a downloaded surah audio file if it exists.
  Future<void> deleteSurah(String reciterCode, int surahNumber) async {
    final file = await getLocalFile(reciterCode, surahNumber);
    if (file.existsSync()) {
      await file.delete();
    }
    final tmpFile = File('${file.path}.tmp');
    if (tmpFile.existsSync()) {
      await tmpFile.delete();
    }
  }

  /// Returns the set of downloaded surah numbers for the given reciter.
  Future<Set<int>> getDownloadedSurahs(String reciterCode) async {
    final reciterDir = await _getReciterDir(reciterCode);
    if (!reciterDir.existsSync()) {
      return <int>{};
    }

    final downloaded = <int>{};
    for (final entity in reciterDir.listSync()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.endsWith('.mp3')) continue;
      if (entity.lengthSync() <= 1000) continue;
      final numberPart = name.substring(0, name.length - 4);
      final surahNumber = int.tryParse(numberPart);
      if (surahNumber != null && surahNumber >= 1 && surahNumber <= 114) {
        downloaded.add(surahNumber);
      }
    }
    return downloaded;
  }
}
