import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'audio_focus.dart';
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

class QuranAudioHandler extends BaseAudioHandler {
  static QuranAudioHandler? instance;

  final AudioPlayer player = AudioPlayer();

  VoidCallback? onExternalPlay;
  VoidCallback? onExternalPause;
  VoidCallback? onExternalNext;
  VoidCallback? onExternalPrevious;
  VoidCallback? onExternalStop;

  int? currentSurah;
  String _surahName = '';
  String _reciterName = '';
  String _reciterCode = 'afs';
  double _speed = 1.0;
  double _volume = 1.0;

  QuranAudioHandler() {
    instance = this;
    player.playerStateStream.listen(_onPlayerStateChanged);
    player.processingStateStream.listen((_) {});
    player.positionStream.listen((pos) {
      playbackState.add(playbackState.value.copyWith(
        updatePosition: pos,
      ));
    });
    player.durationStream.listen((dur) {
      if (dur != null) {
        playbackState.add(playbackState.value.copyWith(
          bufferedPosition: dur,
        ));
      }
    });
  }

  void updateExternalMedia({
    required String id,
    required String title,
    required String artist,
    required bool playing,
    required bool loading,
  }) {
    mediaItem.add(MediaItem(
      id: id,
      title: title,
      artist: artist,
      album: 'إبراهيم - القرآن الكريم',
    ));
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.play,
        MediaAction.pause,
        MediaAction.skipToNext,
        MediaAction.skipToPrevious,
        MediaAction.stop,
      },
      playing: playing,
      processingState:
          loading ? AudioProcessingState.loading : AudioProcessingState.ready,
    ));
  }

  void clearExternalCallbacks() {
    onExternalPlay = null;
    onExternalPause = null;
    onExternalNext = null;
    onExternalPrevious = null;
    onExternalStop = null;
  }

  @override
  Future<void> play() async {
    if (onExternalPlay != null) {
      onExternalPlay!();
      return;
    }
    await AudioFocus().claim('quran-surah', () => player.pause());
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
      return;
    }
    await player.stop();
    currentSurah = null;
  }

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (onExternalNext != null) {
      onExternalNext!();
      return;
    }
    final next = (currentSurah ?? 0) + 1;
    if (next <= 114) {
      await _playByNumber(next);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onExternalPrevious != null) {
      onExternalPrevious!();
      return;
    }
    final prev = (currentSurah ?? 2) - 1;
    if (prev >= 1) {
      await _playByNumber(prev);
    }
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? args]) async {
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

  Future<void> _playSurah(int number, String url, {String? nameStr, String? reciter}) async {
    clearExternalCallbacks();
    await AudioFocus().claim('quran-surah', () => player.pause());

    currentSurah = number;
    _surahName = nameStr ?? '';
    _reciterName = reciter ?? '';

    final iconUri = await _getAppIconUri();
    mediaItem.add(MediaItem(
      id: url,
      title: _surahName,
      artist: _reciterName,
      artUri: Uri.parse(iconUri),
    ));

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
    await _playSurah(number, url, nameStr: _surahName, reciter: _reciterName);
  }

  void _onPlayerStateChanged(PlayerState state) {
    playbackState.add(playbackState.value.copyWith(
      playing: state.playing,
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
