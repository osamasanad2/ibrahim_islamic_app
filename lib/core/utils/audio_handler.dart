import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'audio_focus.dart';
import 'media_notification.dart';
import 'quran_audio.dart';

const String _appIconPath = 'assets/images/app_icon.png';
String? _cachedIconPath;

Future<String> _getAppIconUri() async {
  if (_cachedIconPath != null) return _cachedIconPath!;
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/app_icon.png');
  if (!file.existsSync()) {
    final data = await rootBundle.load(_appIconPath);
    await file.writeAsBytes(data.buffer.asUint8List());
  }
  _cachedIconPath = file.uri.toString();
  return _cachedIconPath!;
}

/// معالج الوسائط للنظام: إشعار تحكم بأسلوب Spotify (تشغيل/إيقاف،
/// التالي/السابق، صورة وعنوان وقارئ، شريط تقدم) في شريط الإشعارات
/// وشاشة القفل، مع تشغيل في الخلفية عبر خدمة أمامية mediaPlayback.
///
/// مصدرا تشغيل يتشاركان هذا الإشعار:
/// 1. مشغّل السورة الداخلي [player] (just_audio، يعالج تركيز الصوت
///    والمقاطعات افتراضيًا: مكالمة/تطبيق آخر يوقف مؤقتًا ثم يستأنف،
///    ونزع السماعة يوقف).
/// 2. مشغّل خارجي (الآيات) يسجّل callbacks عبر onExternal* ويحدّث
///    العرض عبر [updateExternalMedia]؛ أثناء نشاطه لا تكتب تدفقات
///    المشغّل الداخلي فوق حالة الإشعار.
class QuranAudioHandler extends BaseAudioHandler {
  static QuranAudioHandler? instance;

  final AudioPlayer player = AudioPlayer();

  VoidCallback? onExternalPlay;
  VoidCallback? onExternalPause;
  VoidCallback? onExternalNext;
  VoidCallback? onExternalPrevious;
  VoidCallback? onExternalStop;
  void Function(Duration position)? onExternalSeek;

  int? currentSurah;
  String _surahName = '';
  String _reciterName = '';
  String _reciterCode = 'afs';
  double _speed = 1.0;
  double _volume = 1.0;

  /// هل المشغّل الخارجي (الآيات) هو صاحب الإشعار الآن؟
  bool get _externalActive => onExternalPlay != null;

  QuranAudioHandler() {
    instance = this;
    player.playerStateStream.listen(_onPlayerStateChanged);
    player.positionStream.listen((pos) {
      if (_externalActive) return;
      playbackState.add(playbackState.value.copyWith(updatePosition: pos));
    });
    player.bufferedPositionStream.listen((pos) {
      if (_externalActive) return;
      playbackState.add(playbackState.value.copyWith(bufferedPosition: pos));
    });
    player.durationStream.listen((dur) {
      if (_externalActive || dur == null) return;
      final item = mediaItem.value;
      if (item != null && item.duration != dur) {
        mediaItem.add(item.copyWith(duration: dur));
      }
    });
  }

  /// تحديث عرض الإشعار من مشغّل خارجي (الآيات) أو من خدمة الصوت.
  /// [artUri] صورة القارئ إن توفرت، وإلا أيقونة التطبيق.
  void updateExternalMedia({
    required String id,
    required String title,
    required String artist,
    required bool playing,
    required bool loading,
    Uri? artUri,
    Duration? duration,
    Duration? position,
  }) {
    mediaItem.add(buildQuranMediaItem(
      id: id,
      title: title,
      artist: artist,
      artUri: artUri,
      duration: duration,
    ));
    if (artUri == null) unawaited(_attachAppIconArtwork(id));
    playbackState.add(PlaybackState(
      controls: buildMediaControls(playing: playing),
      androidCompactActionIndices: kCompactActionIndices,
      systemActions: kMediaSystemActions,
      playing: playing,
      processingState:
          loading ? AudioProcessingState.loading : AudioProcessingState.ready,
      updatePosition: position ?? playbackState.value.position,
      speed: _speed,
    ));
  }

  /// تحديث موضع التقدم فقط من المشغّل الخارجي (لشريط تقدم الإشعار).
  void updateExternalPosition(Duration position, {Duration? buffered}) {
    if (!_externalActive) return;
    playbackState.add(playbackState.value.copyWith(
      updatePosition: position,
      bufferedPosition: buffered ?? playbackState.value.bufferedPosition,
    ));
  }

  Future<void> _attachAppIconArtwork(String id) async {
    try {
      final iconUri = await _getAppIconUri();
      final item = mediaItem.value;
      // لا نكتب فوق عنصر أحدث أو صورة قارئ وصلت في الأثناء.
      if (item != null && item.id == id && item.artUri == null) {
        mediaItem.add(item.copyWith(artUri: Uri.parse(iconUri)));
      }
    } catch (_) {
      // الصورة تحسين بصري؛ غيابها لا يوقف التشغيل ولا التحكم.
    }
  }

  /// تسجيل بيانات السورة الجارية (من خدمة الصوت) حتى يعمل
  /// التالي/السابق من الإشعار بنفس القارئ والاسم الصحيح.
  void noteSurahPlayback({
    required int surahNumber,
    String? surahName,
    String? reciterName,
    String? reciterCode,
  }) {
    currentSurah = surahNumber;
    _surahName = surahName ?? kSurahNamesArabic[surahNumber] ?? '';
    if (reciterName != null && reciterName.isNotEmpty) {
      _reciterName = reciterName;
    }
    if (reciterCode != null && reciterCode.isNotEmpty) {
      _reciterCode = reciterCode;
    }
  }

  void clearExternalCallbacks() {
    onExternalPlay = null;
    onExternalPause = null;
    onExternalNext = null;
    onExternalPrevious = null;
    onExternalStop = null;
    onExternalSeek = null;
  }

  @override
  Future<void> play() async {
    if (onExternalPlay != null) {
      onExternalPlay!();
      return;
    }
    if (!await AudioFocus().claim('quran-surah', () => player.pause())) return;
    // إعادة التشغيل من الإشعار بعد انتهاء السورة تبدأ من الأول.
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero);
    }
    await player.play();
  }

  @override
  Future<void> pause() async {
    if (onExternalPause != null) {
      onExternalPause!();
      return;
    }
    await player.pause();
  }

  @override
  Future<void> stop() async {
    if (onExternalStop != null) {
      onExternalStop!();
    } else {
      await player.stop();
      currentSurah = null;
    }
    // إخفاء إشعار التحكم بعد الإيقاف الكامل مثل Spotify.
    playbackState.add(playbackState.value.copyWith(
      controls: buildMediaControls(playing: false),
      androidCompactActionIndices: kCompactActionIndices,
      systemActions: kMediaSystemActions,
      playing: false,
      processingState: AudioProcessingState.idle,
      updatePosition: Duration.zero,
    ));
  }

  @override
  Future<void> seek(Duration position) async {
    if (onExternalSeek != null) {
      onExternalSeek!(position);
      return;
    }
    await player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    if (onExternalNext != null) {
      onExternalNext!();
      return;
    }
    await _playByNumber(nextSurahNumber(currentSurah));
  }

  @override
  Future<void> skipToPrevious() async {
    if (onExternalPrevious != null) {
      onExternalPrevious!();
      return;
    }
    await _playByNumber(previousSurahNumber(currentSurah));
  }

  /// مسح التطبيق من «الأخيرة» أثناء التشغيل لا يوقف التلاوة
  /// (الخدمة الأمامية تبقيها)؛ وإن كان متوقفًا مؤقتًا نغلق نظيفًا.
  @override
  Future<void> onTaskRemoved() async {
    final playing =
        _externalActive ? playbackState.value.playing : player.playing;
    if (!playing) await stop();
  }

  @override
  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? args]) async {
    switch (name) {
      case 'playSurah':
        final number = args?['number'] as int;
        final url = args?['url'] as String;
        final nameStr = args?['name'] as String?;
        final reciter = args?['reciter'] as String?;
        _reciterCode = args?['reciterCode'] as String? ?? 'afs';
        await _playSurah(number, url, nameStr: nameStr, reciter: reciter);
        break;
      case 'setSpeed':
        _speed = (args?['speed'] as num?)?.toDouble() ?? 1.0;
        await player.setSpeed(_speed);
        break;
      case 'setVolume':
        _volume = (args?['volume'] as num?)?.toDouble() ?? 1.0;
        await player.setVolume(_volume);
        break;
      case 'getState':
        return {
          'currentSurah': currentSurah,
          'isPlaying': player.playing,
          'position': player.position.inMilliseconds,
          'duration': player.duration?.inMilliseconds,
          'speed': _speed,
          'volume': _volume,
          'reciterCode': _reciterCode,
          'surahName': _surahName,
        };
    }
    return null;
  }

  Future<void> _playSurah(int number, String url,
      {String? nameStr, String? reciter}) async {
    clearExternalCallbacks();
    if (!await AudioFocus().claim('quran-surah', () => player.pause())) return;

    currentSurah = number;
    _surahName = nameStr ?? kSurahNamesArabic[number] ?? '';
    if (reciter != null && reciter.isNotEmpty) _reciterName = reciter;

    final reciterArt = QuranAudio.reciterImageUrl(_reciterCode);
    mediaItem.add(buildQuranMediaItem(
      id: url,
      title: surahMediaTitle(number),
      artist: _reciterName,
      artUri: reciterArt == null ? null : Uri.tryParse(reciterArt),
    ));
    if (reciterArt == null) unawaited(_attachAppIconArtwork(url));

    await player.setAudioSource(AudioSource.uri(Uri.parse(url)));
    if (player.speed != _speed) {
      await player.setSpeed(_speed);
    }
    if (player.volume != _volume) {
      await player.setVolume(_volume);
    }
    await player.play();
  }

  Future<void> _playByNumber(int number) async {
    final url = QuranAudio.getSurahUrl(number, reciterCode: _reciterCode);
    await _playSurah(number, url,
        nameStr: kSurahNamesArabic[number], reciter: _reciterName);
  }

  void _onPlayerStateChanged(PlayerState state) {
    if (_externalActive) return;
    playbackState.add(playbackState.value.copyWith(
      controls: buildMediaControls(playing: state.playing),
      androidCompactActionIndices: kCompactActionIndices,
      systemActions: kMediaSystemActions,
      playing: state.playing,
      speed: _speed,
      processingState: switch (state.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
    ));
  }

  void dispose() {
    player.dispose();
  }
}
