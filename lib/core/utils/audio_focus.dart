import 'dart:async';

/// Central single-audio arbitration.
///
/// Every playback entry point (Quran surah player, mushaf ayah player,
/// adhkar/duas TTS, azkar audio, sleep audio, quran loop, adhan preview,
/// recording playback) claims focus with a stable owner id before starting.
/// Claiming pauses/stops every other registered player, so two audios can
/// never play at the same time.
class AudioFocus {
  static final AudioFocus _instance = AudioFocus._();
  factory AudioFocus() => _instance;
  AudioFocus._();

  final Map<String, FutureOr<void> Function()> _stoppers = {};
  String? _activeOwner;

  String? get activeOwner => _activeOwner;

  /// Register [owner]'s pause/stop callback without claiming focus.
  void register(String owner, FutureOr<void> Function() stop) {
    _stoppers[owner] = stop;
  }

  /// Claim focus for [owner]: pause/stop all other registered players.
  Future<void> claim(String owner, FutureOr<void> Function() stop) async {
    _stoppers[owner] = stop;
    _activeOwner = owner;
    final others = _stoppers.entries.where((e) => e.key != owner).toList();
    for (final entry in others) {
      try {
        await entry.value();
      } catch (_) {
        // A failing player must not block the new playback.
      }
    }
  }

  /// Backwards-compatible API: claim with an anonymous owner.
  void request(void Function() stopCurrent, {String owner = 'legacy'}) {
    unawaited(claim(owner, stopCurrent));
  }

  /// Release focus if [owner] currently holds it (or unconditionally when
  /// no owner is given, for legacy callers).
  void release([String? owner]) {
    if (owner == null || _activeOwner == owner) {
      _activeOwner = null;
    }
  }

  /// Test helper: clear all registrations.
  void resetForTest() {
    _stoppers.clear();
    _activeOwner = null;
  }
}
