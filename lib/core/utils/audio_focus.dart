import 'dart:async';

/// Central single-audio arbitration.
///
/// Every playback entry point (Quran surah player, mushaf ayah player,
/// adhkar/duas TTS, azkar audio, sleep audio, quran loop, adhan preview,
/// recording playback) claims focus with a stable owner id before starting.
/// Claiming pauses/stops every other registered player, so two audios can
/// never play at the same time.
///
/// Recitation additionally takes an *exclusive* lock
/// ([claimExclusive]): it stops every registered player and, while held,
/// ordinary [claim] calls from other owners are refused (return false)
/// so no playback — including from the media notification — can start
/// over the microphone. Callers must honor a false return by not playing.
class AudioFocus {
  static final AudioFocus _instance = AudioFocus._();
  factory AudioFocus() => _instance;
  AudioFocus._();

  final Map<String, FutureOr<void> Function()> _stoppers = {};
  String? _activeOwner;
  String? _exclusiveOwner;

  String? get activeOwner => _activeOwner;
  String? get exclusiveOwner => _exclusiveOwner;
  bool get isExclusiveHeld => _exclusiveOwner != null;

  /// Register [owner]'s pause/stop callback without claiming focus.
  void register(String owner, FutureOr<void> Function() stop) {
    _stoppers[owner] = stop;
  }

  /// Claim focus for [owner]: pause/stop all other registered players.
  ///
  /// Returns false when another owner holds the exclusive lock; the
  /// caller must then refuse playback. The stopper is still registered
  /// so a later exclusive claim can stop this player if it ever plays.
  Future<bool> claim(String owner, FutureOr<void> Function() stop) async {
    _stoppers[owner] = stop;
    final exclusive = _exclusiveOwner;
    if (exclusive != null && exclusive != owner) return false;
    _activeOwner = owner;
    await _stopOthers(owner);
    return true;
  }

  /// Take the exclusive lock for [owner] (recitation): stop every
  /// other registered player and refuse ordinary claims until
  /// [releaseExclusive]. Returns false if another owner already holds
  /// the exclusive lock.
  Future<bool> claimExclusive(
    String owner,
    FutureOr<void> Function() stop,
  ) async {
    final exclusive = _exclusiveOwner;
    if (exclusive != null && exclusive != owner) return false;
    _stoppers[owner] = stop;
    _exclusiveOwner = owner;
    _activeOwner = owner;
    await _stopOthers(owner);
    return true;
  }

  Future<void> _stopOthers(String owner) async {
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
  /// no owner is given, for legacy callers). Releasing the exclusive
  /// owner's ordinary focus does not drop the exclusive lock; use
  /// [releaseExclusive] for that.
  void release([String? owner]) {
    if (owner == null || _activeOwner == owner) {
      _activeOwner = null;
    }
    if (owner == null) _exclusiveOwner = null;
  }

  /// Release the exclusive lock if [owner] holds it.
  void releaseExclusive(String owner) {
    if (_exclusiveOwner == owner) {
      _exclusiveOwner = null;
      if (_activeOwner == owner) _activeOwner = null;
    }
  }

  /// Test helper: clear all registrations.
  void resetForTest() {
    _stoppers.clear();
    _activeOwner = null;
    _exclusiveOwner = null;
  }
}
