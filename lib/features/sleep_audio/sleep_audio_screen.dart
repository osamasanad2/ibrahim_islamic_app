import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/offline_audio_manager.dart';
import '../../core/utils/quran_audio.dart';
import '../../core/utils/audio_focus.dart';

class _SleepSurah {
  final int number;
  final String name;
  final String subtitle;
  final int ayahCount;

  const _SleepSurah({
    required this.number,
    required this.name,
    required this.subtitle,
    required this.ayahCount,
  });
}

class SleepAudioScreen extends StatefulWidget {
  const SleepAudioScreen({super.key});

  @override
  State<SleepAudioScreen> createState() => _SleepAudioScreenState();
}

class _SleepAudioScreenState extends State<SleepAudioScreen> {
  static const Color _oledBg = Color(0xFF05070B);
  static const Color _oledSurface = Color(0xFF0E131D);
  static const Color _oledCard = Color(0xFF141B29);

  static const List<_SleepSurah> _curatedSurahs = [
    _SleepSurah(
      number: 67,
      name: 'سورة الملك',
      subtitle: 'المنجية من عذاب القبر',
      ayahCount: 30,
    ),
    _SleepSurah(
      number: 36,
      name: 'سورة يس',
      subtitle: 'قلب القرآن',
      ayahCount: 83,
    ),
    _SleepSurah(
      number: 55,
      name: 'سورة الرحمن',
      subtitle: 'عروس القرآن',
      ayahCount: 78,
    ),
    _SleepSurah(
      number: 18,
      name: 'سورة الكهف',
      subtitle: 'نور ما بين الجمعتين',
      ayahCount: 110,
    ),
    _SleepSurah(
      number: 2,
      name: 'سورة البقرة',
      subtitle: 'السكينة والبركة',
      ayahCount: 286,
    ),
    _SleepSurah(
      number: 56,
      name: 'سورة الواقعة',
      subtitle: 'سورة الطمأنينة والغنى',
      ayahCount: 96,
    ),
    _SleepSurah(
      number: 32,
      name: 'سورة السجدة',
      subtitle: 'من هدي النبي قبل النوم',
      ayahCount: 30,
    ),
    _SleepSurah(
      number: 70,
      name: 'سورة المعارج',
      subtitle: 'تأمل وخشوع',
      ayahCount: 44,
    ),
  ];

  static const List<int?> _timerOptions = [null, 15, 30, 45, 60];

  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  int _selectedSurahIndex = 0;
  String _selectedReciterName = QuranAudio.reciters.keys.first;
  String _selectedReciterCode = QuranAudio.reciters.values.first.code;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isRepeat = false;
  bool _hasLoadedCurrent = false;
  String? _errorMessage;

  Timer? _sleepTimer;
  int? _selectedTimerMinutes;
  int? _remainingSeconds;

  Set<int> _downloadedSurahs = {};
  final Map<int, double> _downloadProgress = {};

  _SleepSurah get _currentSurah => _curatedSurahs[_selectedSurahIndex];

  @override
  void initState() {
    super.initState();
    _setupAudioListeners();
    _refreshDownloadedSurahs();
  }

  Future<void> _refreshDownloadedSurahs() async {
    final code = _selectedReciterCode;
    final downloaded =
        await OfflineAudioManager.instance.getDownloadedSurahs(code);
    if (!mounted || code != _selectedReciterCode) return;
    setState(() => _downloadedSurahs = downloaded);
  }

  Future<void> _downloadSurah(int surahNumber) async {
    if (_downloadProgress.containsKey(surahNumber)) return;
    final reciterCode = _selectedReciterCode;
    setState(() {
      _downloadProgress[surahNumber] = 0.0;
    });

    try {
      await OfflineAudioManager.instance.downloadSurah(
        reciterCode,
        surahNumber,
        onProgress: (progress) {
          if (!mounted || reciterCode != _selectedReciterCode) return;
          setState(() {
            _downloadProgress[surahNumber] = progress;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadProgress.remove(surahNumber);
        if (reciterCode == _selectedReciterCode) {
          _downloadedSurahs = {..._downloadedSurahs, surahNumber};
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloadProgress.remove(surahNumber);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تحميل السورة، يرجى التحقق من الاتصال بالإنترنت'),
        ),
      );
    }
  }

  void _setupAudioListeners() {
    _positionSub = _player.positionStream.listen((pos) {
      if (!mounted) return;
      setState(() => _position = pos);
    });

    _durationSub = _player.durationStream.listen((dur) {
      if (!mounted) return;
      setState(() => _duration = dur ?? Duration.zero);
    });

    _playerStateSub = _player.playerStateStream.listen((state) {
      if (!mounted) return;
      final processing = state.processingState;
      final loading = processing == ProcessingState.loading ||
          processing == ProcessingState.buffering;

      if (processing == ProcessingState.completed && !_isRepeat) {
        _player.seek(Duration.zero);
        _player.pause();
      }

      setState(() {
        _isPlaying = state.playing;
        _isLoading = loading;
      });
    });
  }

  Future<void> _loadAndPlay({bool autoPlay = true}) async {
    final surahNumber = _currentSurah.number;
    final reciterCode = _selectedReciterCode;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _position = Duration.zero;
      _duration = Duration.zero;
    });

    try {
      await _player.setVolume(1.0);
      final isOffline = await OfflineAudioManager.instance
          .isDownloaded(reciterCode, surahNumber);
      if (isOffline) {
        final localFile = await OfflineAudioManager.instance
            .getLocalFile(reciterCode, surahNumber);
        await _player.setFilePath(localFile.path);
      } else {
        final url = QuranAudio.getSurahUrl(
          surahNumber,
          reciterCode: reciterCode,
        );
        await _player.setUrl(url);
      }
      await _player.setLoopMode(_isRepeat ? LoopMode.one : LoopMode.off);
      _hasLoadedCurrent = true;
      if (autoPlay) {
        await AudioFocus().claim('sleep-audio', () => _player.pause());
        await _player.play();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasLoadedCurrent = false;
        _errorMessage = 'تعذر تحميل التلاوة، يرجى التحقق من الاتصال بالإنترنت';
      });
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isLoading) return;
    if (!_hasLoadedCurrent) {
      await _loadAndPlay(autoPlay: true);
      return;
    }

    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.setVolume(1.0);
      await AudioFocus().claim('sleep-audio', () => _player.pause());
      await _player.play();
    }
  }

  Future<void> _seekBy(int seconds) async {
    if (!_hasLoadedCurrent) return;
    final target = _position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (_duration > Duration.zero && target > _duration ? _duration : target);
    await _player.seek(clamped);
  }

  Future<void> _toggleRepeat() async {
    final next = !_isRepeat;
    setState(() => _isRepeat = next);
    await _player.setLoopMode(next ? LoopMode.one : LoopMode.off);
  }

  Future<void> _selectSurah(int index) async {
    if (index == _selectedSurahIndex && _hasLoadedCurrent) {
      await _togglePlayPause();
      return;
    }
    setState(() {
      _selectedSurahIndex = index;
      _hasLoadedCurrent = false;
    });
    await _loadAndPlay(autoPlay: true);
  }

  Future<void> _selectReciter(String name, ReciterInfo info) async {
    if (_selectedReciterCode == info.code) return;
    final wasPlaying = _isPlaying;
    setState(() {
      _selectedReciterName = name;
      _selectedReciterCode = info.code;
      _hasLoadedCurrent = false;
      _downloadedSurahs = {};
      _downloadProgress.clear();
    });
    _refreshDownloadedSurahs();
    if (wasPlaying) {
      await _loadAndPlay(autoPlay: true);
    }
  }

  void _setSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _player.setVolume(1.0);

    if (minutes == null) {
      setState(() {
        _selectedTimerMinutes = null;
        _remainingSeconds = null;
      });
      return;
    }

    setState(() {
      _selectedTimerMinutes = minutes;
      _remainingSeconds = minutes * 60;
    });

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final current = _remainingSeconds ?? 0;
      if (current <= 1) {
        timer.cancel();
        _sleepTimer = null;
        _player.pause();
        _player.setVolume(1.0);
        setState(() {
          _remainingSeconds = null;
          _selectedTimerMinutes = null;
        });
        return;
      }

      final next = current - 1;
      if (next <= 10) {
        _player.setVolume((next / 10.0).clamp(0.0, 1.0));
      }

      setState(() => _remainingSeconds = next);
    });
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  String _formatCountdown(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showReciterPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _oledSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final entries = QuranAudio.reciters.entries.toList();
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.68,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.Dark.borderLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'اختر القارئ',
                    style: TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Amiri',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final selected =
                            entry.value.code == _selectedReciterCode;
                        return Material(
                          color: selected ? AppColors.goldMuted : _oledCard,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.of(context).pop();
                              _selectReciter(entry.key, entry.value);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.gold
                                      : AppColors.Dark.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.graphic_eq_rounded
                                        : Icons.mic_none_rounded,
                                    color: selected
                                        ? AppColors.goldLight
                                        : AppColors.Dark.textSecondary,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      entry.key,
                                      style: TextStyle(
                                        color: selected
                                            ? AppColors.goldLight
                                            : AppColors.Dark.textPrimary,
                                        fontSize: 17,
                                        fontWeight: selected
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.gold,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _playerStateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxSlider =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final currentSlider = _position.inMilliseconds
        .toDouble()
        .clamp(0.0, maxSlider);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _oledBg,
        appBar: AppBar(
          backgroundColor: _oledBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: AppColors.Dark.textPrimary),
          title: Text(
            'وضع السكينة والنوم',
            style: TextStyle(
              color: AppColors.goldLight,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              fontFamily: 'Amiri',
            ),
          ),
          actions: [
            if (_remainingSeconds != null)
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldMuted,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bedtime_rounded,
                          size: 14,
                          color: AppColors.goldLight,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _formatCountdown(_remainingSeconds!),
                          style: TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildNowPlayingCard(currentSlider, maxSlider),
                const SizedBox(height: 20),
                _buildSleepTimerSection(),
                const SizedBox(height: 24),
                _buildSurahListSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNowPlayingCard(double currentSlider, double maxSlider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: _oledSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.Dark.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.goldMuted,
              border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            child: Icon(
              _isPlaying ? Icons.nights_stay_rounded : Icons.bedtime_outlined,
              color: AppColors.goldLight,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _currentSurah.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.Dark.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              fontFamily: 'Amiri',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_currentSurah.subtitle} • ${_currentSurah.ayahCount} آية',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.Dark.textSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: _showReciterPicker,
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: _oledCard,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.record_voice_over_rounded,
                    color: AppColors.gold,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'القارئ: $_selectedReciterName',
                    style: TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.goldLight,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildOfflineDownloadChip(_currentSurah.number),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.Dark.error.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.Dark.error.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.Dark.error,
                  fontSize: 13,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.gold,
              inactiveTrackColor: AppColors.Dark.border,
              thumbColor: AppColors.goldLight,
              overlayColor: AppColors.goldMuted,
              trackHeight: 5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            ),
            child: Slider(
              value: currentSlider,
              min: 0.0,
              max: maxSlider,
              onChanged: _hasLoadedCurrent
                  ? (value) {
                      _player.seek(Duration(milliseconds: value.round()));
                    }
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(_position),
                  style: TextStyle(
                    color: AppColors.Dark.textSecondary,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  _formatDuration(_duration),
                  style: TextStyle(
                    color: AppColors.Dark.textSecondary,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildControlButton(
                icon: Icons.repeat_one_rounded,
                label: 'تكرار',
                isActive: _isRepeat,
                onTap: _toggleRepeat,
              ),
              _buildControlButton(
                icon: Icons.replay_rounded,
                label: '15- ث',
                onTap: () => _seekBy(-15),
              ),
              _buildPlayPauseButton(),
              _buildControlButton(
                icon: Icons.forward_rounded,
                label: '15+ ث',
                onTap: () => _seekBy(15),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlayPauseButton() {
    return Material(
      color: AppColors.gold,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: AppColors.gold.withValues(alpha: 0.35),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _togglePlayPause,
        child: SizedBox(
          width: 78,
          height: 78,
          child: Center(
            child: _isLoading
                ? const SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: _oledBg,
                    ),
                  )
                : Icon(
                    _isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: _oledBg,
                    size: 42,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Material(
      color: isActive ? AppColors.goldMuted : _oledCard,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isActive ? AppColors.gold : AppColors.Dark.border,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isActive
                    ? AppColors.goldLight
                    : AppColors.Dark.textPrimary,
                size: 24,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: isActive
                      ? AppColors.goldLight
                      : AppColors.Dark.textSecondary,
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

  Widget _buildSleepTimerSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _oledSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.Dark.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.timer_outlined,
                color: AppColors.gold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'مؤقت النوم',
                style: TextStyle(
                  color: AppColors.Dark.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (_remainingSeconds != null)
                Text(
                  'يتوقف بعد ${_formatCountdown(_remainingSeconds!)}',
                  style: TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                )
              else
                Text(
                  'تلاشي تدريجي آخر 10 ثوانٍ',
                  style: TextStyle(
                    color: AppColors.Dark.textMuted,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _timerOptions.map((minutes) {
              final isSelected = _selectedTimerMinutes == minutes;
              final label = minutes == null ? 'إيقاف' : '$minutes دقيقة';
              return InkWell(
                onTap: () => _setSleepTimer(minutes),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.goldMuted : _oledCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color:
                          isSelected ? AppColors.gold : AppColors.Dark.border,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isSelected
                          ? AppColors.goldLight
                          : AppColors.Dark.textSecondary,
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSurahListSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 12),
          child: Text(
            'سور السكينة قبل النوم',
            style: TextStyle(
              color: AppColors.Dark.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              fontFamily: 'Amiri',
            ),
          ),
        ),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _curatedSurahs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final surah = _curatedSurahs[index];
            final isSelected = index == _selectedSurahIndex;
            return Material(
              color: isSelected ? AppColors.goldMuted : _oledSurface,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _selectSurah(index),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.gold
                          : AppColors.Dark.border.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.gold
                              : _oledCard,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            '${surah.number}',
                            style: TextStyle(
                              color: isSelected
                                  ? _oledBg
                                  : AppColors.goldLight,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              surah.name,
                              style: TextStyle(
                                color: isSelected
                                    ? AppColors.goldLight
                                    : AppColors.Dark.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Amiri',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${surah.subtitle} • ${surah.ayahCount} آية',
                              style: TextStyle(
                                color: AppColors.Dark.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildSurahItemDownloadAction(surah.number),
                      const SizedBox(width: 6),
                      Icon(
                        isSelected && _isPlaying
                            ? Icons.graphic_eq_rounded
                            : Icons.play_circle_outline_rounded,
                        color: isSelected
                            ? AppColors.goldLight
                            : AppColors.Dark.textMuted,
                        size: 28,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildOfflineDownloadChip(int surahNumber) {
    final isDownloaded = _downloadedSurahs.contains(surahNumber);
    final progress = _downloadProgress[surahNumber];

    if (isDownloaded) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.goldMuted,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.offline_pin_rounded,
              color: AppColors.goldLight,
              size: 16,
            ),
            SizedBox(width: 6),
            Text(
              'متاح بدون نت ✓',
              style: TextStyle(
                color: AppColors.goldLight,
                fontSize: 13,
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _oledCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                value: progress > 0 ? progress : null,
                strokeWidth: 2,
                color: AppColors.goldLight,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'جاري التحميل $percent%',
              style: TextStyle(
                color: AppColors.goldLight,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: () => _downloadSurah(surahNumber),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _oledCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.Dark.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.download_for_offline_outlined,
              color: AppColors.goldLight,
              size: 17,
            ),
            const SizedBox(width: 6),
            Text(
              'تحميل بدون نت',
              style: TextStyle(
                color: AppColors.Dark.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahItemDownloadAction(int surahNumber) {
    final isDownloaded = _downloadedSurahs.contains(surahNumber);
    final progress = _downloadProgress[surahNumber];

    if (isDownloaded) {
      return Tooltip(
        message: 'متاح بدون نت ✓',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.goldMuted,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'متاح بدون نت ✓',
            style: TextStyle(
              color: AppColors.goldLight,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    if (progress != null) {
      final percent = (progress * 100).round();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          '$percent%',
          style: TextStyle(
            color: AppColors.goldLight,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    return IconButton(
      tooltip: 'تحميل بدون نت',
      onPressed: () => _downloadSurah(surahNumber),
      icon: Icon(
        Icons.download_for_offline_outlined,
        color: AppColors.Dark.textSecondary,
        size: 22,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    );
  }
}
