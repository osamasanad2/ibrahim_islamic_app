import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'audio_handler.dart';
import 'audio_focus.dart';
import 'media_notification.dart';
import 'notification_service.dart';
import 'quran_audio.dart';

class AudioService {
  QuranAudioHandler? get _activeHandler =>
      _handler ?? QuranAudioHandler.instance;

  AudioPlayer get _player {
    final handler = _activeHandler;
    if (handler != null) return handler.player;
    return _fallbackPlayer;
  }

  final AudioPlayer _fallbackPlayer = AudioPlayer();
  QuranAudioHandler? _handler;

  PlayerState get state => _player.playerState;
  Stream<PlayerState> get stateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  ProcessingState get processingState => _player.processingState;
  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;

  bool get useHandler => _activeHandler != null;

  AudioService() {
    _handler = QuranAudioHandler.instance;
  }

  Future<void> play(String url,
      {int? surahNumber,
      String? surahName,
      String? reciterName,
      String? reciterCode}) async {
    if (!await AudioFocus().claim('quran-surah', () => _player.pause())) return;
    final isLocalFile = url.startsWith('file://');
    final localPath = isLocalFile ? Uri.parse(url).toFilePath() : null;

    // إذن الإشعارات (أندرويد 13+) عند أول تشغيل حتى يظهر تحكم
    // الوسائط؛ النظام يعرض الطلب مرة واحدة ولا يعطّل التشغيل.
    unawaited(NotificationService().requestNotificationPermissionOnly());

    final handler = _activeHandler;
    final title = surahNumber != null
        ? surahMediaTitle(surahNumber)
        : (surahName != null && surahName.isNotEmpty)
            ? 'سورة $surahName'
            : 'القرآن الكريم';
    final artist = (reciterName != null && reciterName.isNotEmpty)
        ? reciterName
        : 'إبراهيم';
    final artUri = reciterCode == null
        ? null
        : Uri.tryParse(QuranAudio.reciterImageUrl(reciterCode) ?? '');
    if (handler != null) {
      handler.clearExternalCallbacks();
      if (surahNumber != null) {
        handler.noteSurahPlayback(
          surahNumber: surahNumber,
          surahName: surahName,
          reciterName: reciterName,
          reciterCode: reciterCode,
        );
      }
      handler.updateExternalMedia(
        id: url,
        title: title,
        artist: artist,
        playing: true,
        loading: true,
        artUri: artUri,
        position: Duration.zero,
      );
    }

    await _player.stop();
    if (localPath != null) {
      await _player.setFilePath(localPath);
    } else {
      await _player.setUrl(url).timeout(const Duration(seconds: 20));
    }
    unawaited(_player.play());
    if (handler != null) {
      handler.updateExternalMedia(
        id: url,
        title: title,
        artist: artist,
        playing: true,
        loading: false,
        artUri: artUri,
        duration: _player.duration,
      );
    }
  }

  Future<void> pause() async => _player.pause();
  Future<void> resume() async {
    if (!await AudioFocus().claim('quran-surah', () => _player.pause())) return;
    await _player.play();
  }

  Future<void> stop() async {
    final handler = _activeHandler;
    if (handler != null) {
      await handler.stop();
    } else {
      await _player.stop();
    }
  }

  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? args]) async {
    final handler = _activeHandler;
    if (handler != null) {
      return handler.customAction(name, args);
    }
    return null;
  }

  Future<void> seek(Duration position) async => _player.seek(position);

  Future<void> setVolume(double volume) async {
    final handler = _activeHandler;
    if (handler != null) {
      await handler.customAction('setVolume', {'volume': volume});
    }
    await _player.setVolume(volume);
  }

  Future<void> setSpeed(double speed) async {
    final handler = _activeHandler;
    if (handler != null) {
      await handler.customAction('setSpeed', {'speed': speed});
    }
    await _player.setSpeed(speed);
  }

  double get speed => _player.speed;

  void dispose() {
    _fallbackPlayer.dispose();
  }
}

final audioServiceProvider = Provider<AudioService>((ref) {
  final service = AudioService();
  ref.onDispose(() => service.dispose());
  return service;
});

final isPlayingProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(audioServiceProvider);
  return service.stateStream.map((state) => state.playing);
});
