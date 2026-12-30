import 'dart:async';
// ignore: depend_on_referenced_packages
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/audio_service.dart';
import '../../../core/utils/offline_audio_manager.dart';
import '../../../core/utils/quran_audio.dart';

final surahNames = {
  1: 'الفاتحة', 2: 'البقرة', 3: 'آل عمران', 4: 'النساء', 5: 'المائدة',
  6: 'الأنعام', 7: 'الأعراف', 8: 'الأنفال', 9: 'التوبة', 10: 'يونس',
  11: 'هود', 12: 'يوسف', 13: 'الرعد', 14: 'إبراهيم', 15: 'الحجر',
  16: 'النحل', 17: 'الإسراء', 18: 'الكهف', 19: 'مريم', 20: 'طه',
  21: 'الأنبياء', 22: 'الحج', 23: 'المؤمنون', 24: 'النور', 25: 'الفرقان',
  26: 'الشعراء', 27: 'النمل', 28: 'القصص', 29: 'العنكبوت', 30: 'الروم',
  31: 'لقمان', 32: 'السجدة', 33: 'الأحزاب', 34: 'سبأ', 35: 'فاطر',
  36: 'يس', 37: 'الصافات', 38: 'ص', 39: 'الزمر', 40: 'غافر',
  41: 'فصلت', 42: 'الشورى', 43: 'الزخرف', 44: 'الدخان', 45: 'الجاثية',
  46: 'الأحقاف', 47: 'محمد', 48: 'الفتح', 49: 'الحجرات', 50: 'ق',
  51: 'الذاريات', 52: 'الطور', 53: 'النجم', 54: 'القمر', 55: 'الرحمن',
  56: 'الواقعة', 57: 'الحديد', 58: 'المجادلة', 59: 'الحشر', 60: 'الممتحنة',
  61: 'الصف', 62: 'الجمعة', 63: 'المنافقون', 64: 'التغابن', 65: 'الطلاق',
  66: 'التحريم', 67: 'الملك', 68: 'القلم', 69: 'الحاقة', 70: 'المعارج',
  71: 'نوح', 72: 'الجن', 73: 'المزمل', 74: 'المدثر', 75: 'القيامة',
  76: 'الإنسان', 77: 'المرسلات', 78: 'النبأ', 79: 'النازعات', 80: 'عبس',
  81: 'التكوير', 82: 'الانفطار', 83: 'المطففين', 84: 'الانشقاق', 85: 'البروج',
  86: 'الطارق', 87: 'الأعلى', 88: 'الغاشية', 89: 'الفجر', 90: 'البلد',
  91: 'الشمس', 92: 'الليل', 93: 'الضحى', 94: 'الشرح', 95: 'التين',
  96: 'العلق', 97: 'القدر', 98: 'البينة', 99: 'الزلزلة', 100: 'العاديات',
  101: 'القارعة', 102: 'التكاثر', 103: 'العصر', 104: 'الهمزة', 105: 'الفيل',
  106: 'قريش', 107: 'الماعون', 108: 'الكوثر', 109: 'الكافرون', 110: 'النصر',
  111: 'المسد', 112: 'الإخلاص', 113: 'الفلق', 114: 'الناس',
};

enum RepeatMode {
  none,
  one,
  all,
}

class SurahAudioScreen extends ConsumerStatefulWidget {
  final String? initialReciterCode;

  const SurahAudioScreen({super.key, this.initialReciterCode});

  @override
  ConsumerState<SurahAudioScreen> createState() => _SurahAudioScreenState();
}

class _SurahAudioScreenState extends ConsumerState<SurahAudioScreen> {
  static const List<double> _speedOptions = [0.75, 1.0, 1.25, 1.5];

  /// When null -> View 1 (Reciters Directory).
  /// When non-null -> View 2 (Selected Reciter's 114 Surahs).
  String? _selectedReciterCode;

  /// Reciter currently loaded/playing in the docked bottom player.
  String _playingReciterCode = 'afs';

  final TextEditingController _reciterSearchController =
      TextEditingController();
  final TextEditingController _surahSearchController = TextEditingController();
  String _reciterQuery = '';
  String _surahQuery = '';

  int? _currentSurah;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration? _duration;
  double _volume = 1.0;
  double _speed = 1.0;
  RepeatMode _repeatMode = RepeatMode.none;

  // A-B Range Loop state
  Duration? _loopStart;
  Duration? _loopEnd;
  bool _isLoopSeeking = false;

  // Sleep Timer state
  int? _sleepTimerMinutes;
  Duration? _sleepRemaining;
  Timer? _sleepTimer;

  // Background audio session
  AudioSession? _audioSession;

  // Offline downloads state
  final Map<String, Set<int>> _downloadedByReciter = {};
  final Map<String, Map<int, double>> _downloadProgressByReciter = {};

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<ProcessingState>? _processingSub;

  @override
  void initState() {
    super.initState();
    _selectedReciterCode = widget.initialReciterCode;
    if (widget.initialReciterCode != null) {
      _playingReciterCode = widget.initialReciterCode!;
    }
    _initAudioSession();

    final audio = ref.read(audioServiceProvider);
    _positionSub = audio.positionStream.listen((p) {
      if (!mounted) return;
      setState(() => _position = p);
      if (_loopStart != null &&
          _loopEnd != null &&
          !_isLoopSeeking &&
          p >= _loopEnd!) {
        _isLoopSeeking = true;
        audio.seek(_loopStart!).whenComplete(() {
          _isLoopSeeking = false;
        });
      }
    });
    _durationSub = audio.durationStream.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _stateSub = audio.stateStream.listen((state) {
      if (mounted) setState(() => _isPlaying = state.playing);
    });
    _processingSub = audio.processingStateStream.listen((state) {
      if (state == ProcessingState.completed && _currentSurah != null) {
        _onSurahComplete();
      }
    });

    _refreshAllDownloadedCounts();
    if (_selectedReciterCode != null) {
      _refreshDownloadedSurahs(_selectedReciterCode!);
    }
  }

  Future<void> _initAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _audioSession = session;
    } catch (_) {
      // Gracefully ignore on unsupported platforms
    }
  }

  Future<void> _activateAudioSession() async {
    try {
      final session = _audioSession ?? await AudioSession.instance;
      _audioSession = session;
      await session.configure(const AudioSessionConfiguration.music());
      await session.setActive(true);
    } catch (_) {
      // Gracefully ignore on unsupported platforms
    }
  }

  Future<void> _refreshAllDownloadedCounts() async {
    final entries = QuranAudio.reciters.values.toList();
    final results = await Future.wait(
      entries.map(
        (r) async => MapEntry(
          r.code,
          await OfflineAudioManager.instance.getDownloadedSurahs(r.code),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      for (final entry in results) {
        _downloadedByReciter[entry.key] = entry.value;
      }
    });
  }

  Future<void> _refreshDownloadedSurahs(String reciterCode) async {
    final downloaded =
        await OfflineAudioManager.instance.getDownloadedSurahs(reciterCode);
    if (!mounted) return;
    setState(() {
      _downloadedByReciter[reciterCode] = downloaded;
    });
  }

  Set<int> _downloadedFor(String reciterCode) =>
      _downloadedByReciter[reciterCode] ?? const {};

  double? _progressFor(String reciterCode, int surahNumber) =>
      _downloadProgressByReciter[reciterCode]?[surahNumber];

  Future<void> _downloadSurah(String reciterCode, int number) async {
    if (_progressFor(reciterCode, number) != null) return;
    setState(() {
      _downloadProgressByReciter.putIfAbsent(reciterCode, () => {})[number] =
          0.0;
    });

    try {
      await OfflineAudioManager.instance.downloadSurah(
        reciterCode,
        number,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _downloadProgressByReciter
                .putIfAbsent(reciterCode, () => {})[number] = progress;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadProgressByReciter[reciterCode]?.remove(number);
        _downloadedByReciter[reciterCode] = {
          ..._downloadedFor(reciterCode),
          number,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloadProgressByReciter[reciterCode]?.remove(number);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تحميل السورة، يرجى التحقق من الاتصال بالإنترنت'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _reciterSearchController.dispose();
    _surahSearchController.dispose();
    _sleepTimer?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _stateSub?.cancel();
    _processingSub?.cancel();
    super.dispose();
  }

  void _onSurahComplete() {
    if (_sleepTimerMinutes == 0) {
      _cancelSleepTimer();
      ref.read(audioServiceProvider).stop();
      return;
    }
    if (_repeatMode == RepeatMode.one) {
      _playSurah(_currentSurah!, reciterCode: _playingReciterCode);
      return;
    }
    if (_repeatMode == RepeatMode.all) {
      final next = _currentSurah! >= 114 ? 1 : _currentSurah! + 1;
      _playSurah(next, reciterCode: _playingReciterCode);
    }
  }

  Future<void> _playSurah(int number, {String? reciterCode}) async {
    final targetReciter = reciterCode ?? _selectedReciterCode ?? _playingReciterCode;
    await _activateAudioSession();
    setState(() {
      _currentSurah = number;
      _playingReciterCode = targetReciter;
      _loopStart = null;
      _loopEnd = null;
    });
    final audio = ref.read(audioServiceProvider);
    final isOffline = await OfflineAudioManager.instance
        .isDownloaded(targetReciter, number);
    final String sourceUri;
    if (isOffline) {
      final localFile = await OfflineAudioManager.instance
          .getLocalFile(targetReciter, number);
      sourceUri = localFile.uri.toString();
    } else {
      sourceUri = QuranAudio.getSurahUrl(number, reciterCode: targetReciter);
    }
    await audio.play(
      sourceUri,
      surahNumber: number,
      surahName: surahNames[number],
      reciterName: _reciterNameFor(targetReciter),
      reciterCode: targetReciter,
    );
    if (audio.speed != _speed) {
      await audio.setSpeed(_speed);
    }
  }

  Future<void> _togglePlay() async {
    final audio = ref.read(audioServiceProvider);
    if (_isPlaying) {
      await audio.pause();
    } else {
      await _activateAudioSession();
      await audio.resume();
    }
  }

  Future<void> _nextSurah() async {
    if (_currentSurah == null) return;
    final next = _currentSurah! >= 114 ? 1 : _currentSurah! + 1;
    await _playSurah(next, reciterCode: _playingReciterCode);
  }

  Future<void> _prevSurah() async {
    if (_currentSurah == null) return;
    final prev = _currentSurah! <= 1 ? 114 : _currentSurah! - 1;
    await _playSurah(prev, reciterCode: _playingReciterCode);
  }

  void _toggleAbLoop() {
    if (_loopStart == null) {
      setState(() {
        _loopStart = _position;
        _loopEnd = null;
      });
    } else if (_loopEnd == null) {
      if (_position > _loopStart!) {
        setState(() {
          _loopEnd = _position;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('يجب أن تكون نقطة B بعد نقطة A'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else {
      setState(() {
        _loopStart = null;
        _loopEnd = null;
      });
    }
  }

  void _clearAbLoop() {
    setState(() {
      _loopStart = null;
      _loopEnd = null;
    });
  }

  void _cycleSpeed() {
    final currentIndex = _speedOptions.indexOf(_speed);
    final nextSpeed = _speedOptions[(currentIndex + 1) % _speedOptions.length];
    setState(() => _speed = nextSpeed);
    ref.read(audioServiceProvider).setSpeed(nextSpeed);
  }

  void _startSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    if (minutes == null) {
      setState(() {
        _sleepTimerMinutes = null;
        _sleepRemaining = null;
      });
      return;
    }
    if (minutes == 0) {
      setState(() {
        _sleepTimerMinutes = 0;
        _sleepRemaining = null;
      });
      return;
    }
    setState(() {
      _sleepTimerMinutes = minutes;
      _sleepRemaining = Duration(minutes: minutes);
    });
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final current = _sleepRemaining;
      if (current == null || current.inSeconds <= 1) {
        timer.cancel();
        ref.read(audioServiceProvider).stop();
        setState(() {
          _sleepTimerMinutes = null;
          _sleepRemaining = null;
          _isPlaying = false;
        });
      } else {
        setState(() {
          _sleepRemaining = Duration(seconds: current.inSeconds - 1);
        });
      }
    });
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    setState(() {
      _sleepTimerMinutes = null;
      _sleepRemaining = null;
    });
  }

  String _sleepTimerLabel() {
    if (_sleepTimerMinutes == null) return 'المؤقت';
    if (_sleepTimerMinutes == 0) return 'نهاية السورة';
    final rem = _sleepRemaining ?? Duration(minutes: _sleepTimerMinutes!);
    final m = rem.inMinutes.toString().padLeft(2, '0');
    final s = (rem.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _reciterNameFor(String code) {
    return QuranAudio.reciters.entries
        .firstWhere(
          (e) => e.value.code == code,
          orElse: () => QuranAudio.reciters.entries.first,
        )
        .key;
  }

  String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'ق';
    if (parts.length == 1) {
      return parts.first.substring(0, 1);
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}';
  }

  void _openReciter(String code) {
    setState(() {
      _selectedReciterCode = code;
      _surahQuery = '';
      _surahSearchController.clear();
    });
    _refreshDownloadedSurahs(code);
  }

  void _backToReciters() {
    setState(() {
      _selectedReciterCode = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isViewingReciter = _selectedReciterCode != null;

    return PopScope(
      canPop: !isViewingReciter,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isViewingReciter) {
          _backToReciters();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.appBarTheme.backgroundColor ?? cs.surface,
          foregroundColor: theme.appBarTheme.foregroundColor ?? cs.onSurface,
          elevation: 0,
          leading: isViewingReciter
              ? IconButton(
                  tooltip: 'العودة إلى القراء',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _backToReciters,
                )
              : null,
          title: Text(
            isViewingReciter
                ? QuranAudio.groupForCode(_selectedReciterCode!).name
                : 'القراء',
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: isViewingReciter
                  ? _buildReciterSurahsView(context, _selectedReciterCode!)
                  : _buildRecitersDirectoryView(context),
            ),
            if (_currentSurah != null) _buildDockedPlayerBar(context),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // VIEW 1: شاشة القراء (Reciters Directory - Grouped by Reciter)
  // ===========================================================================
  Widget _buildRecitersDirectoryView(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final query = _reciterQuery.trim();

    final filteredGroups = QuranAudio.reciterGroups.where((group) {
      if (query.isEmpty) return true;
      return group.name.contains(query) ||
          group.riwayat.any((r) => r.riwayah.contains(query));
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.lg,
            AppDimensions.sm,
            AppDimensions.lg,
            AppDimensions.md,
          ),
          child: _buildSearchField(
            context: context,
            controller: _reciterSearchController,
            hintText: 'ابحث عن قارئ...',
            onChanged: (value) => setState(() => _reciterQuery = value),
            onClear: () {
              _reciterSearchController.clear();
              setState(() => _reciterQuery = '');
            },
          ),
        ),
        Expanded(
          child: filteredGroups.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد نتائج مطابقة',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
                      fontFamily: 'Amiri',
                      fontSize: 18,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.lg,
                    0,
                    AppDimensions.lg,
                    AppDimensions.lg,
                  ),
                  itemCount: filteredGroups.length,
                  itemBuilder: (context, index) {
                    final group = filteredGroups[index];
                    final primaryInfo = group.riwayat.first;
                    final downloadedCount = group.riwayat.fold<int>(
                      0,
                      (sum, r) => sum + _downloadedFor(r.code).length,
                    );
                    final isPlayingThisReciter = _currentSurah != null &&
                        group.riwayat
                            .any((r) => r.code == _playingReciterCode);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppDimensions.sm),
                      child: Material(
                        color: isPlayingThisReciter
                            ? cs.primary.withValues(alpha: 0.14)
                            : theme.cardColor,
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusLg),
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(AppDimensions.radiusLg),
                          onTap: () => _openReciter(
                            isPlayingThisReciter
                                ? _playingReciterCode
                                : group.primaryCode,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDimensions.md,
                              vertical: AppDimensions.md,
                            ),
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(AppDimensions.radiusLg),
                              border: Border.all(
                                color: isPlayingThisReciter
                                    ? cs.primary
                                    : cs.outlineVariant.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildReciterAvatar(
                                  context,
                                  group.name,
                                  primaryInfo,
                                ),
                                const SizedBox(width: AppDimensions.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        group.name,
                                        style: TextStyle(
                                          color: isPlayingThisReciter
                                              ? cs.primary
                                              : cs.onSurface,
                                          fontFamily: 'Amiri',
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            group.hasMultipleRiwayat
                                                ? '${group.riwayat.length} روايات متوفرة'
                                                : primaryInfo.riwayah,
                                            style: TextStyle(
                                              color: group.hasMultipleRiwayat
                                                  ? cs.primary
                                                  : cs.onSurface
                                                      .withValues(alpha: 0.65),
                                              fontFamily: 'Amiri',
                                              fontSize: 13,
                                              fontWeight:
                                                  group.hasMultipleRiwayat
                                                      ? FontWeight.w700
                                                      : FontWeight.normal,
                                            ),
                                          ),
                                          if (downloadedCount > 0)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: cs.primary
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.offline_pin_rounded,
                                                    color: cs.primary,
                                                    size: 13,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '$downloadedCount محمّلة',
                                                    style: TextStyle(
                                                      color: cs.primary,
                                                      fontFamily: 'Amiri',
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_left_rounded,
                                  color: cs.onSurface.withValues(alpha: 0.55),
                                  size: 26,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildReciterAvatar(
    BuildContext context,
    String name,
    ReciterInfo info, {
    double size = 56,
  }) {
    final cs = Theme.of(context).colorScheme;
    // أفاتار مصمم: تدرج حتمي ثابت من كود القارئ من لوحة التطبيق،
    // لمن لا صورة حرة موثقة له ولأي فشل تحميل.
    const avatarPalettes = <(Color, Color)>[
      (Color(0xFF0F3D3E), Color(0xFF12836F)),
      (Color(0xFF1A2C4E), Color(0xFFC9A84C)),
      (Color(0xFF123524), Color(0xFF2E9E72)),
      (Color(0xFF3B1F2E), Color(0xFFA85C75)),
      (Color(0xFF10222B), Color(0xFF2B95B5)),
      (Color(0xFF241812), Color(0xFFB45328)),
    ];
    final hash = info.code.codeUnits.fold<int>(0, (a, c) => a * 31 + c);
    final (gradA, gradB) =
        avatarPalettes[hash.abs() % avatarPalettes.length];
    final fallback = Semantics(
      label: 'صورة القارئ $name',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [gradA, gradB],
          ),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white.withValues(alpha: 0.12),
              size: size * 0.8,
            ),
            Text(
              _initialsFor(name),
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'Amiri',
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );

    if (info.imageUrl == null || info.imageUrl!.trim().isEmpty) {
      return fallback;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: ClipOval(
        child: Image.network(
          info.imageUrl!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }

  // ===========================================================================
  // VIEW 2: سور القارئ (Reciter's 114 Surahs + Multi-Riwayah Tabs)
  // ===========================================================================
  Widget _buildReciterSurahsView(BuildContext context, String reciterCode) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final group = QuranAudio.groupForCode(reciterCode);
    final query = _surahQuery.trim();

    final filteredSurahs = surahNames.entries.where((entry) {
      if (query.isEmpty) return true;
      return entry.value.contains(query) || entry.key.toString() == query;
    }).toList();

    return Column(
      children: [
        // Reciter portrait + Riwayat tabs header when reciter has multiple riwayat
        if (group.hasMultipleRiwayat)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(
              AppDimensions.lg,
              AppDimensions.xs,
              AppDimensions.lg,
              AppDimensions.xs,
            ),
            padding: const EdgeInsets.all(AppDimensions.md),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildReciterAvatar(
                      context,
                      group.name,
                      group.riwayat.first,
                      size: 52,
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            group.name,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontFamily: 'Amiri',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'اختر الرواية (${group.riwayat.length} روايات متوفرة)',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.65),
                              fontFamily: 'Amiri',
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: group.riwayat.map((riwayahInfo) {
                      final isSelected = riwayahInfo.code == reciterCode;
                      final dlCount = _downloadedFor(riwayahInfo.code).length;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          selected: isSelected,
                          onSelected: (_) {
                            if (riwayahInfo.code == reciterCode) return;
                            setState(() {
                              _selectedReciterCode = riwayahInfo.code;
                            });
                            _refreshDownloadedSurahs(riwayahInfo.code);
                          },
                          selectedColor: cs.primary,
                          backgroundColor: cs.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                          label: Text(
                            dlCount > 0
                                ? '${riwayahInfo.riwayah} ($dlCount)'
                                : riwayahInfo.riwayah,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? cs.onPrimary : cs.onSurface,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.lg,
            AppDimensions.sm,
            AppDimensions.lg,
            AppDimensions.md,
          ),
          child: _buildSearchField(
            context: context,
            controller: _surahSearchController,
            hintText: 'ابحث عن سورة...',
            onChanged: (value) => setState(() => _surahQuery = value),
            onClear: () {
              _surahSearchController.clear();
              setState(() => _surahQuery = '');
            },
          ),
        ),
        Expanded(
          child: filteredSurahs.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد سورة مطابقة',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
                      fontFamily: 'Amiri',
                      fontSize: 18,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.lg,
                    0,
                    AppDimensions.lg,
                    AppDimensions.lg,
                  ),
                  itemCount: filteredSurahs.length,
                  itemBuilder: (context, index) {
                    final entry = filteredSurahs[index];
                    final number = entry.key;
                    final name = entry.value;
                    final isCurrent = _currentSurah == number &&
                        _playingReciterCode == reciterCode;

                    return GestureDetector(
                      onTap: () => _playSurah(number, reciterCode: reciterCode),
                      child: Container(
                        margin:
                            const EdgeInsets.only(bottom: AppDimensions.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDimensions.md,
                          vertical: AppDimensions.md,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? cs.primary.withValues(alpha: 0.14)
                              : theme.cardColor,
                          borderRadius:
                              BorderRadius.circular(AppDimensions.radiusLg),
                          border: Border.all(
                            color: isCurrent
                                ? cs.primary
                                : cs.outlineVariant.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? cs.primary
                                    : cs.primary.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '$number',
                                  style: TextStyle(
                                    color:
                                        isCurrent ? cs.onPrimary : cs.primary,
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppDimensions.md),
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  color: isCurrent ? cs.primary : cs.onSurface,
                                  fontFamily: 'Amiri',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            _buildSurahDownloadButton(
                              context,
                              reciterCode,
                              number,
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              isCurrent && _isPlaying
                                  ? Icons.pause_circle_rounded
                                  : Icons.play_circle_rounded,
                              color: isCurrent
                                  ? cs.primary
                                  : cs.onSurface.withValues(alpha: 0.6),
                              size: 30,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSearchField({
    required BuildContext context,
    required TextEditingController controller,
    required String hintText,
    required ValueChanged<String> onChanged,
    required VoidCallback onClear,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: TextStyle(
        color: cs.onSurface,
        fontFamily: 'Amiri',
        fontSize: 16,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: cs.onSurface.withValues(alpha: 0.5),
          fontFamily: 'Amiri',
          fontSize: 15,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: cs.primary,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  color: cs.onSurface.withValues(alpha: 0.6),
                  size: 20,
                ),
                onPressed: onClear,
              )
            : null,
        filled: true,
        fillColor: theme.cardColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.md,
          vertical: AppDimensions.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          borderSide: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          borderSide: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          borderSide: BorderSide(color: cs.primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildSurahDownloadButton(
    BuildContext context,
    String reciterCode,
    int number,
  ) {
    final cs = Theme.of(context).colorScheme;
    final isDownloaded = _downloadedFor(reciterCode).contains(number);
    final progress = _progressFor(reciterCode, number);

    if (isDownloaded) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.offline_pin_rounded, color: cs.primary, size: 14),
            const SizedBox(width: 4),
            Text(
              'متاح بدون نت ✓',
              style: TextStyle(
                color: cs.primary,
                fontFamily: 'Amiri',
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    if (progress != null) {
      final percent = (progress * 100).round();
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '$percent%',
          style: TextStyle(
            color: cs.primary,
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _downloadSurah(reciterCode, number),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: cs.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.download_for_offline_outlined,
              color: cs.onSurface.withValues(alpha: 0.7),
              size: 15,
            ),
            const SizedBox(width: 4),
            Text(
              'تحميل بدون نت',
              style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.75),
                fontFamily: 'Amiri',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // DOCKED BOTTOM PRO AUDIO PLAYER (visible in BOTH views when playing/loaded)
  // ===========================================================================
  Widget _buildDockedPlayerBar(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final surahName = _currentSurah != null ? surahNames[_currentSurah!] : '';
    final reciterName = _reciterNameFor(_playingReciterCode);
    final pos = _position;
    final dur = _duration ?? Duration.zero;
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final currentMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.md,
          AppDimensions.sm,
          AppDimensions.md,
          AppDimensions.sm,
        ),
        decoration: BoxDecoration(
          color: theme.cardColor,
          border: Border(
            top: BorderSide(
              color: cs.primary.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'سورة ${surahName ?? ''} • $reciterName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.primary,
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_currentSurah != null) ...[
                  const SizedBox(width: 8),
                  _buildPlayerOfflineBadge(
                    context,
                    _playingReciterCode,
                    _currentSurah!,
                  ),
                ],
              ],
            ),
            if (_loopStart != null) ...[
              const SizedBox(height: 4),
              _buildAbLoopBadge(context),
            ],
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                activeTrackColor: cs.primary,
                inactiveTrackColor: cs.primary.withValues(alpha: 0.2),
                thumbColor: cs.primary,
              ),
              child: Slider(
                value: currentMs,
                min: 0.0,
                max: maxMs,
                onChanged: dur.inMilliseconds > 0
                    ? (val) {
                        ref
                            .read(audioServiceProvider)
                            .seek(Duration(milliseconds: val.round()));
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(pos),
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
                      fontFamily: 'Inter',
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    _formatDuration(dur),
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
                      fontFamily: 'Inter',
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _iconButton(context, Icons.skip_previous_rounded, _prevSurah),
                const SizedBox(width: 4),
                _iconButton(
                  context,
                  Icons.replay_10_rounded,
                  () => _seekRelative(-10),
                ),
                const SizedBox(width: 10),
                _iconButton(
                  context,
                  _isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  _togglePlay,
                  size: 40,
                ),
                const SizedBox(width: 10),
                _iconButton(
                  context,
                  Icons.forward_10_rounded,
                  () => _seekRelative(10),
                ),
                const SizedBox(width: 4),
                _iconButton(context, Icons.skip_next_rounded, _nextSurah),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildAbLoopButton(context),
                _buildSleepTimerButton(context),
                _buildSpeedButton(context),
                _buildRepeatButton(context),
                _buildVolumeButton(context),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAbLoopBadge(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isRangeActive = _loopStart != null && _loopEnd != null;
    final text = isRangeActive
        ? 'نطاق A-B: ${_formatDuration(_loopStart!)} ⇄ ${_formatDuration(_loopEnd!)}'
        : 'نقطة A: ${_formatDuration(_loopStart!)} — اضغط A-B لتحديد B';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
        border: Border.all(color: cs.primary.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.repeat_rounded, color: cs.primary, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: cs.primary,
              fontFamily: 'Amiri',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _clearAbLoop,
            child: Icon(Icons.close_rounded, color: cs.primary, size: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildAbLoopButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isActive = _loopStart != null;
    final label = _loopStart == null
        ? 'A-B'
        : _loopEnd == null
            ? 'A→B'
            : 'A⇄B';
    return Tooltip(
      message: 'تحديد النطاق A ↔ B',
      child: GestureDetector(
        onTap: _toggleAbLoop,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isActive
                ? cs.primary.withValues(alpha: 0.18)
                : cs.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: isActive
                ? Border.all(color: cs.primary.withValues(alpha: 0.5))
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.loop_rounded, color: cs.primary, size: 15),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconButton(
    BuildContext context,
    IconData icon,
    VoidCallback onPressed, {
    double size = 24,
  }) {
    final cs = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(icon, color: cs.primary, size: size),
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    );
  }

  Future<void> _seekRelative(int seconds) async {
    final audio = ref.read(audioServiceProvider);
    final maxSeconds = _duration?.inSeconds ?? 0;
    final targetSeconds =
        (_position.inSeconds + seconds).clamp(0, maxSeconds > 0 ? maxSeconds : 0);
    await audio.seek(Duration(seconds: targetSeconds));
  }

  Widget _buildVolumeButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () {
        _volume = _volume > 0 ? 0 : 1.0;
        ref.read(audioServiceProvider).setVolume(_volume);
        setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: cs.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _volume > 0 ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: cs.primary,
              size: 15,
            ),
            const SizedBox(width: 4),
            Text(
              _volume > 0 ? 'صوت' : 'كتم',
              style: TextStyle(
                color: cs.primary,
                fontFamily: 'Amiri',
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpeedButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isCustomSpeed = _speed != 1.0;
    return Tooltip(
      message: 'سرعة التشغيل',
      child: GestureDetector(
        onTap: _cycleSpeed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isCustomSpeed
                ? cs.primary.withValues(alpha: 0.18)
                : cs.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.speed_rounded, color: cs.primary, size: 15),
              const SizedBox(width: 4),
              Text(
                '${_speed}x',
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRepeatButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final String label;
    final String tooltip;
    final IconData icon;
    if (_repeatMode == RepeatMode.one) {
      label = 'تكرار السورة';
      tooltip = 'تكرار السورة الحالية';
      icon = Icons.repeat_one_rounded;
    } else if (_repeatMode == RepeatMode.all) {
      label = 'تلقائي للتالية';
      tooltip = 'تشغيل تلقائي للسورة التالية';
      icon = Icons.playlist_play_rounded;
    } else {
      label = 'إيقاف التكرار';
      tooltip = 'إيقاف التكرار';
      icon = Icons.repeat_rounded;
    }
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _repeatMode = switch (_repeatMode) {
              RepeatMode.none => RepeatMode.one,
              RepeatMode.one => RepeatMode.all,
              RepeatMode.all => RepeatMode.none,
            };
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _repeatMode != RepeatMode.none
                ? cs.primary.withValues(alpha: 0.18)
                : cs.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: cs.primary, size: 15),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Amiri',
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSleepTimerButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isActive = _sleepTimerMinutes != null;
    final isCountdown = isActive && _sleepTimerMinutes! > 0;
    return GestureDetector(
      onTap: _showSleepTimerPicker,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive
              ? cs.primary.withValues(alpha: 0.18)
              : cs.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: isActive
              ? Border.all(color: cs.primary.withValues(alpha: 0.5))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_rounded, color: cs.primary, size: 15),
            const SizedBox(width: 4),
            Text(
              _sleepTimerLabel(),
              style: TextStyle(
                color: cs.primary,
                fontFamily: isCountdown ? 'Inter' : 'Amiri',
                fontSize: isCountdown ? 11 : 12,
                fontWeight: isCountdown ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSleepTimerPicker() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(AppDimensions.lg),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppDimensions.radiusXl),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'مؤقت النوم',
              style: TextStyle(
                color: cs.primary,
                fontFamily: 'Amiri',
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Divider(color: cs.outlineVariant.withValues(alpha: 0.5), height: 24),
            _timerOption(ctx, 'إيقاف', null),
            _timerOption(ctx, '15 دقيقة', 15),
            _timerOption(ctx, '30 دقيقة', 30),
            _timerOption(ctx, '45 دقيقة', 45),
            _timerOption(ctx, '60 دقيقة', 60),
            _timerOption(ctx, 'نهاية السورة', 0),
          ],
        ),
      ),
    );
  }

  Widget _timerOption(BuildContext ctx, String label, int? minutes) {
    final cs = Theme.of(ctx).colorScheme;
    final selected = _sleepTimerMinutes == minutes;
    return ListTile(
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: cs.primary,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: cs.onSurface,
          fontFamily: 'Amiri',
          fontSize: 16,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      onTap: () {
        Navigator.pop(ctx);
        if (minutes == null) {
          _cancelSleepTimer();
        } else {
          _startSleepTimer(minutes);
        }
      },
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _buildPlayerOfflineBadge(
    BuildContext context,
    String reciterCode,
    int number,
  ) {
    final cs = Theme.of(context).colorScheme;
    final isDownloaded = _downloadedFor(reciterCode).contains(number);
    final progress = _progressFor(reciterCode, number);

    if (isDownloaded) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.offline_pin_rounded, color: cs.primary, size: 13),
            const SizedBox(width: 4),
            Text(
              'متاح بدون نت ✓',
              style: TextStyle(
                color: cs.primary,
                fontFamily: 'Amiri',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (progress != null) {
      final percent = (progress * 100).round();
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: cs.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '$percent%',
          style: TextStyle(
            color: cs.primary,
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _downloadSurah(reciterCode, number),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: cs.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.download_for_offline_outlined,
              color: cs.primary,
              size: 13,
            ),
            const SizedBox(width: 4),
            Text(
              'تحميل بدون نت',
              style: TextStyle(
                color: cs.primary,
                fontFamily: 'Amiri',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
