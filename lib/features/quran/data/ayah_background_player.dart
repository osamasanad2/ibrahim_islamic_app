import 'dart:async';
import 'dart:io';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/utils/audio_handler.dart';
import '../../../core/utils/audio_focus.dart';
import '../../../core/utils/offline_audio_manager.dart';
import '../../../core/utils/notification_service.dart';

class AyahBackgroundPlayer extends ChangeNotifier {
  AyahBackgroundPlayer._() {
    _init();
  }

  static final AyahBackgroundPlayer instance = AyahBackgroundPlayer._();

  static const Map<String, String> _reciterArabicNames = {
    'ar.shaatree': 'أبو بكر الشاطري',
    'ar.husary': 'محمود الحصري',
    'ar.minshawi': 'المنشاوي',
    'ar.mahermuaiqly': 'ماهر المعيقلي',
    'ar.alafasy': 'مشاري العفاسي',
    'ar.abdulbasitmurattal': 'عبد الباسط',
    'ar.abdurrahmaansudais': 'عبد الرحمن السديس',
    'ar.saoodshuraym': 'سعود الشريم',
    'ar.ahmedajamy': 'أحمد العجمي',
    'ar.hudhaify': 'علي الحذيفي',
    'ar.muhammadayyoub': 'محمد أيوب',
    'ar.muhammadjibreel': 'محمد جبريل',
  };

  final AudioPlayer _player = AudioPlayer();
  bool _sessionConfigured = false;
  bool _isAdvancing = false;

  /// True while playing the whole-surah file downloaded in the listening
  /// player because the per-ayah file is not on device. Completion then
  /// ends playback instead of advancing ayah by ayah over the same file.
  bool _playingWholeSurahFile = false;
  List<Ayah> _allAyahs = [];

  final ValueNotifier<bool> isPlaying = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isLoading = ValueNotifier<bool>(false);
  final ValueNotifier<Ayah?> currentAyah = ValueNotifier<Ayah?>(null);
  final ValueNotifier<String> reciterId = ValueNotifier<String>('ar.shaatree');
  final ValueNotifier<int?> rangeSurah = ValueNotifier<int?>(null);
  final ValueNotifier<int?> rangeStartAyah = ValueNotifier<int?>(null);
  final ValueNotifier<int?> rangeEndAyah = ValueNotifier<int?>(null);
  final ValueNotifier<int> rangeMaxRepeats = ValueNotifier<int>(0);
  final ValueNotifier<int> rangeCurrentRepeat = ValueNotifier<int>(1);
  final ValueNotifier<bool> isContinuousMode = ValueNotifier<bool>(false);

  bool get isRangeLoopActive =>
      rangeStartAyah.value != null &&
      rangeEndAyah.value != null &&
      rangeSurah.value != null;

  void _init() {
    isPlaying.addListener(_syncNotification);
    isLoading.addListener(_syncNotification);
    currentAyah.addListener(_syncNotification);

    // موضع التقدم في إشعار الوسائط أثناء تشغيل الآيات.
    _player.positionStream.listen((pos) {
      QuranAudioHandler.instance
          ?.updateExternalPosition(pos, buffered: _player.bufferedPosition);
    });
    _player.durationStream.listen((_) => _syncNotification());

    _player.playerStateStream.listen((state) {
      final playing =
          state.playing && state.processingState != ProcessingState.completed;
      if (isPlaying.value != playing) {
        isPlaying.value = playing;
        notifyListeners();
      }
      if (state.processingState == ProcessingState.completed &&
          _playingWholeSurahFile) {
        _playingWholeSurahFile = false;
        isContinuousMode.value = false;
        isPlaying.value = false;
        notifyListeners();
      } else if (state.processingState == ProcessingState.completed &&
          !_isAdvancing &&
          (isContinuousMode.value || isRangeLoopActive)) {
        unawaited(_handleCompleted());
      }
    });
  }

  void _registerAudioHandlerCallbacks() {
    final handler = QuranAudioHandler.instance;
    if (handler == null) return;
    handler.onExternalPlay = () => unawaited(resume());
    handler.onExternalPause = () => unawaited(pause());
    handler.onExternalNext = () => unawaited(_playNextAyah());
    handler.onExternalPrevious = () => unawaited(_playPreviousAyah());
    handler.onExternalStop = () => unawaited(stop());
    handler.onExternalSeek = (pos) => unawaited(_player.seek(pos));
  }

  void _syncNotification() {
    final handler = QuranAudioHandler.instance;
    final ayah = currentAyah.value;
    if (handler == null || ayah == null) return;
    final surah = Quran.surahs.firstWhere(
      (s) => s.number == ayah.surah,
      orElse: () => Quran.surahs.first,
    );
    final surahName = surah.nameArabic;
    final title = surahName.startsWith('سورة')
        ? '$surahName - آية ${ayah.number}'
        : 'سورة $surahName - آية ${ayah.number}';
    final artist = _reciterArabicNames[reciterId.value] ?? 'القرآن الكريم';
    handler.updateExternalMedia(
      id: 'ayah_${ayah.surah}_${ayah.number}',
      title: title,
      artist: artist,
      playing: isPlaying.value,
      loading: isLoading.value,
      duration: _player.duration,
      position: _player.position,
    );
  }

  Future<void> _playNextAyah() async {
    final ayah = currentAyah.value;
    if (ayah == null || _allAyahs.isEmpty) return;
    final idx = _allAyahs.indexWhere((a) => a.id == ayah.id);
    if (idx >= 0 && idx + 1 < _allAyahs.length) {
      final nextAyah = _allAyahs[idx + 1];
      currentAyah.value = nextAyah;
      notifyListeners();
      await _playInternal(nextAyah, reciterId.value);
    }
  }

  Future<void> _playPreviousAyah() async {
    final ayah = currentAyah.value;
    if (ayah == null || _allAyahs.isEmpty) return;
    final idx = _allAyahs.indexWhere((a) => a.id == ayah.id);
    if (idx > 0) {
      final prevAyah = _allAyahs[idx - 1];
      currentAyah.value = prevAyah;
      notifyListeners();
      await _playInternal(prevAyah, reciterId.value);
    }
  }

  Future<void> _ensureAudioSession() async {
    if (_sessionConfigured) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      await session.setActive(true);
      _sessionConfigured = true;
    } catch (_) {
      // Ignore audio session configuration errors on unsupported platforms.
    }
  }

  Future<Directory> _getAyahAudioDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${dir.path}/ayah_audio');
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    return audioDir;
  }

  Future<File> getAyahAudioFile(String reciter, int ayahId) async {
    final audioDir = await _getAyahAudioDir();
    return File('${audioDir.path}/${reciter}_$ayahId.mp3');
  }

  String getAyahAudioUrl(String reciter, int ayahId) {
    return 'https://cdn.islamic.network/quran/audio/128/$reciter/$ayahId.mp3';
  }

  Future<void> playAyah(
    Ayah ayah, {
    required String reciterId,
    required List<Ayah> allAyahs,
    required bool continuous,
    int? rangeStart,
    int? rangeEnd,
    int maxRepeats = 0,
  }) async {
    _allAyahs = allAyahs;
    this.reciterId.value = reciterId;
    isContinuousMode.value = continuous;

    if (rangeStart != null && rangeEnd != null) {
      final isSameRange = rangeSurah.value == ayah.surah &&
          rangeStartAyah.value == rangeStart &&
          rangeEndAyah.value == rangeEnd &&
          rangeMaxRepeats.value == maxRepeats;
      rangeSurah.value = ayah.surah;
      rangeStartAyah.value = rangeStart;
      rangeEndAyah.value = rangeEnd;
      rangeMaxRepeats.value = maxRepeats;
      if (!isSameRange) {
        rangeCurrentRepeat.value = 1;
      }
    } else {
      rangeSurah.value = null;
      rangeStartAyah.value = null;
      rangeEndAyah.value = null;
      rangeMaxRepeats.value = 0;
      rangeCurrentRepeat.value = 1;
    }

    if (!await AudioFocus().claim('mushaf-ayah', pause)) return;
    unawaited(NotificationService().requestNotificationPermissionOnly());
    _registerAudioHandlerCallbacks();
    currentAyah.value = ayah;
    _syncNotification();
    notifyListeners();

    await _playInternal(ayah, reciterId);
  }

  Future<void> _playInternal(Ayah ayah, String reciter) async {
    if (isLoading.value) return;
    isLoading.value = true;
    notifyListeners();

    try {
      await _ensureAudioSession();
      final url = getAyahAudioUrl(reciter, ayah.id);
      final file = await getAyahAudioFile(reciter, ayah.id);

      _playingWholeSurahFile = false;
      if (await file.exists() && await file.length() > 1024) {
        await _player.setFilePath(file.path);
      } else {
        var played = false;
        try {
          final res = await http
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 20));
          if (res.statusCode == 200 && res.bodyBytes.length > 1024) {
            try {
              await file.writeAsBytes(res.bodyBytes, flush: true);
              await _player.setFilePath(file.path);
            } catch (_) {
              await _player.setUrl(url);
            }
            played = true;
          }
        } catch (_) {
          // Offline: fall through to the shared whole-surah download.
        }
        if (!played) {
          // Same surah already downloaded in the listening player:
          // play it offline instead of asking to download again.
          final surahFile = await OfflineAudioManager.instance
              .downloadedSurahFileForAyahReciter(reciter, ayah.surah);
          if (surahFile != null) {
            _playingWholeSurahFile = true;
            await _player.setFilePath(surahFile.path);
          } else {
            await _player.setUrl(url);
          }
        }
      }

      unawaited(_player.play());
    } catch (e) {
      isContinuousMode.value = false;
      isPlaying.value = false;
      notifyListeners();
      rethrow;
    } finally {
      isLoading.value = false;
      notifyListeners();
    }
  }

  Future<void> _handleCompleted() async {
    final ayah = currentAyah.value;
    if (ayah == null || _allAyahs.isEmpty) return;

    _isAdvancing = true;
    try {
      if (isRangeLoopActive) {
        final rSurah = rangeSurah.value!;
        final rStart = rangeStartAyah.value!;
        final rEnd = rangeEndAyah.value!;
        final maxRep = rangeMaxRepeats.value;

        int nextNumber;
        if (ayah.surah == rSurah && ayah.number >= rEnd) {
          if (maxRep == 0 || rangeCurrentRepeat.value < maxRep) {
            rangeCurrentRepeat.value = rangeCurrentRepeat.value + 1;
            nextNumber = rStart;
          } else {
            await stop();
            return;
          }
        } else if (ayah.surah == rSurah) {
          nextNumber = ayah.number + 1;
        } else {
          nextNumber = rStart;
        }

        final nextIdx = _allAyahs.indexWhere(
          (a) => a.surah == rSurah && a.number == nextNumber,
        );
        if (nextIdx >= 0) {
          final nextAyah = _allAyahs[nextIdx];
          currentAyah.value = nextAyah;
          notifyListeners();
          await _playInternal(nextAyah, reciterId.value);
          return;
        } else {
          await stop();
          return;
        }
      }

      if (isContinuousMode.value) {
        final idx = _allAyahs.indexWhere((a) => a.id == ayah.id);
        final nextIdx = idx + 1;
        if (nextIdx >= 0 && nextIdx < _allAyahs.length) {
          final nextAyah = _allAyahs[nextIdx];
          currentAyah.value = nextAyah;
          notifyListeners();
          await _playInternal(nextAyah, reciterId.value);
        } else {
          isContinuousMode.value = false;
          isPlaying.value = false;
          notifyListeners();
        }
      }
    } catch (_) {
      isContinuousMode.value = false;
      isPlaying.value = false;
      notifyListeners();
    } finally {
      _isAdvancing = false;
    }
  }

  Future<void> pause() async {
    await _player.pause();
    isPlaying.value = false;
    notifyListeners();
  }

  Future<void> resume() async {
    if (!await AudioFocus().claim('mushaf-ayah', pause)) return;
    await _ensureAudioSession();
    unawaited(_player.play());
  }

  Future<void> stop() async {
    isContinuousMode.value = false;
    isPlaying.value = false;
    await _player.stop();
    QuranAudioHandler.instance?.clearExternalCallbacks();
    notifyListeners();
  }

  void clearRange() {
    rangeSurah.value = null;
    rangeStartAyah.value = null;
    rangeEndAyah.value = null;
    rangeMaxRepeats.value = 0;
    rangeCurrentRepeat.value = 1;
    isContinuousMode.value = false;
    notifyListeners();
  }

  Future<bool> isSurahAyahsDownloaded(
    String reciterId,
    int surahNumber,
    List<Ayah> surahAyahs,
  ) async {
    if (surahAyahs.isEmpty) return false;
    // Downloaded as one file in the listening player counts as downloaded.
    if (await OfflineAudioManager.instance
        .isSurahDownloadedForAyahReciter(reciterId, surahNumber)) {
      return true;
    }
    final audioDir = await _getAyahAudioDir();
    for (final ayah in surahAyahs) {
      if (ayah.surah != surahNumber) continue;
      final file = File('${audioDir.path}/${reciterId}_${ayah.id}.mp3');
      if (!await file.exists() || await file.length() <= 1024) {
        return false;
      }
    }
    return true;
  }

  Future<void> downloadSurahAyahs(
    String reciterId,
    List<Ayah> surahAyahs, {
    void Function(double progress)? onProgress,
  }) async {
    if (surahAyahs.isEmpty) return;
    // Already on device via the listening player: nothing to re-download.
    if (await OfflineAudioManager.instance.isSurahDownloadedForAyahReciter(
        reciterId, surahAyahs.first.surah)) {
      onProgress?.call(1.0);
      return;
    }
    final audioDir = await _getAyahAudioDir();
    final total = surahAyahs.length;
    int completed = 0;
    int failed = 0;

    onProgress?.call(0.0);

    const batchSize = 5;
    for (int i = 0; i < total; i += batchSize) {
      final batch = surahAyahs.sublist(
        i,
        (i + batchSize) > total ? total : (i + batchSize),
      );
      await Future.wait(
        batch.map((ayah) async {
          final file = File('${audioDir.path}/${reciterId}_${ayah.id}.mp3');
          if (await file.exists() && await file.length() > 1024) {
            completed++;
            onProgress?.call(completed / total);
            return;
          }
          try {
            final url = getAyahAudioUrl(reciterId, ayah.id);
            final res = await http
                .get(Uri.parse(url))
                .timeout(const Duration(seconds: 25));
            if (res.statusCode == 200 && res.bodyBytes.length > 1024) {
              await file.writeAsBytes(res.bodyBytes, flush: true);
            } else {
              failed++;
            }
          } catch (_) {
            failed++;
          } finally {
            completed++;
            onProgress?.call(completed / total);
          }
        }),
      );
    }

    if (failed > 0) {
      throw Exception('تعذر تحميل $failed آية');
    }
  }
}
