import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'audio_handler.dart';
import 'audio_focus.dart';

class AudioService {
  QuranAudioHandler? get _activeHandler => _handler ?? QuranAudioHandler.instance;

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
  Stream<ProcessingState> get processingStateStream => _player.processingStateStream;

  bool get useHandler => _activeHandler != null;

  AudioService() {
    _handler = QuranAudioHandler.instance;
  }

  Future<void> play(String url, {int? surahNumber, String? surahName, String? reciterName, String? reciterCode}) async {
    await AudioFocus().claim('quran-surah', () => _player.pause());
    final isLocalFile = url.startsWith('file://');
    final localPath = isLocalFile ? Uri.parse(url).toFilePath() : null;

    final handler = _activeHandler;
    if (handler != null) {
      handler.clearExternalCallbacks();
      if (surahNumber != null) {
        handler.currentSurah = surahNumber;
      }
      handler.updateExternalMedia(
        id: url,
        title: (surahName != null && surahName.isNotEmpty) ? 'سورة $surahName' : 'القرآن الكريم',
        artist: (reciterName != null && reciterName.isNotEmpty) ? reciterName : 'إبراهيم',
        playing: true,
        loading: true,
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
        title: (surahName != null && surahName.isNotEmpty) ? 'سورة $surahName' : 'القرآن الكريم',
        artist: (reciterName != null && reciterName.isNotEmpty) ? reciterName : 'إبراهيم',
        playing: true,
        loading: false,
      );
    }
  }

  Future<void> pause() async => _player.pause();
  Future<void> resume() async {
    await AudioFocus().claim('quran-surah', () => _player.pause());
    await _player.play();
  }
  Future<void> stop() async {
    if (_handler != null) {
      await _handler!.stop();
    } else {
      await _player.stop();
    }
  }

  Future<dynamic> customAction(String name, [Map<String, dynamic>? args]) async {
    if (_handler != null) {
      return _handler!.customAction(name, args);
    }
    return null;
  }
  Future<void> seek(Duration position) async => _player.seek(position);

  Future<void> setVolume(double volume) async {
    if (_handler != null) {
      await _handler!.customAction('setVolume', {'volume': volume});
    }
    await _player.setVolume(volume);
  }

  Future<void> setSpeed(double speed) async {
    if (_handler != null) {
      await _handler!.customAction('setSpeed', {'speed': speed});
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
