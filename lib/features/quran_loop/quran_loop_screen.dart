import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/audio_focus.dart';

/// خطوة التكرار التالية: إعادة الآية، أو الانتقال تتابعًا للآية التالية
/// داخل النطاق، أو توسيع النطاق للآية التالية في السورة، أو الانتهاء.
enum RepeatStep { repeatSame, nextInRange, expandToNextAyah, finished }

RepeatStep repeatNextStep({
  required int currentRepeat,
  required int repeatPerAyah,
  required int currentIndex,
  required int rangeLength,
  required bool hasNextAyahInSurah,
}) {
  if (currentRepeat < repeatPerAyah) return RepeatStep.repeatSame;
  if (currentIndex < rangeLength - 1) return RepeatStep.nextInRange;
  if (hasNextAyahInSurah) return RepeatStep.expandToNextAyah;
  return RepeatStep.finished;
}

class QuranLoopScreen extends StatefulWidget {
  const QuranLoopScreen({super.key});

  @override
  State<QuranLoopScreen> createState() => _QuranLoopScreenState();
}

class _QuranLoopScreenState extends State<QuranLoopScreen> {
  static const List<int> _repeatOptions = [1, 2, 3, 5, 7];
  static const List<int> _echoOptions = [0, 3, 5, 8];

  final AudioPlayer _audioPlayer = AudioPlayer();
  final Dio _dio = Dio();

  late final List<Surah> _surahs;
  Surah? _selectedSurah;
  List<Ayah> _surahAyahs = [];
  bool _loadingAyahs = true;

  int _fromAyah = 1;
  int _toAyah = 1;
  int _repeatPerAyah = 3;
  int _echoSeconds = 5;

  bool _isSessionActive = false;
  bool _isPaused = false;
  bool _isDownloading = false;
  bool _isEchoing = false;
  int _echoRemaining = 0;

  static const Map<String, String> _reciters = {
    'ar.alafasy': 'مشاري العفاسي',
    'ar.shaatree': 'أبو بكر الشاطري',
    'ar.husary': 'محمود الحصري',
    'ar.minshawi': 'المنشاوي',
    'ar.mahermuaiqly': 'ماهر المعيقلي',
    'ar.abdulbasitmurattal': 'عبد الباسط عبد الصمد',
    'ar.abdurrahmaansudais': 'عبد الرحمن السديس',
    'ar.saoodshuraym': 'سعود الشريم',
    'ar.ahmedajamy': 'أحمد العجمي',
    'ar.hudhaify': 'علي الحذيفي',
    'ar.muhammadayyoub': 'محمد أيوب',
    'ar.muhammadjibreel': 'محمد جبريل',
  };
  String _reciterId = 'ar.alafasy';

  int _currentAyahIndex = 0;
  int _currentRepeat = 1;
  String? _errorMessage;

  Timer? _echoTimer;
  StreamSubscription<PlayerState>? _playerStateSub;
  int _sessionToken = 0;

  @override
  void initState() {
    super.initState();
    _surahs = Quran.surahs;
    if (_surahs.isNotEmpty) {
      _selectedSurah = _surahs.first;
      _loadSurahAyahs(_surahs.first.number);
    } else {
      _loadingAyahs = false;
    }

    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getString('quran_loop_reciter');
      if (saved != null && _reciters.containsKey(saved) && mounted) {
        setState(() => _reciterId = saved);
      }
    });

    _playerStateSub = _audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          _isSessionActive &&
          !_isPaused &&
          !_isEchoing) {
        _onAyahAudioCompleted(_sessionToken);
      }
    });
  }

  @override
  void dispose() {
    _sessionToken++;
    _echoTimer?.cancel();
    _playerStateSub?.cancel();
    _audioPlayer.dispose();
    _dio.close();
    super.dispose();
  }

  Future<void> _loadSurahAyahs(int surahNumber) async {
    _stopSession();
    setState(() {
      _loadingAyahs = true;
      _errorMessage = null;
    });

    try {
      final ayahs = await Quran.surahAyahs(surahNumber);
      if (!mounted) return;
      setState(() {
        _surahAyahs = ayahs;
        _fromAyah = ayahs.isNotEmpty ? ayahs.first.number : 1;
        _toAyah = ayahs.isNotEmpty
            ? (ayahs.length >= 5 ? ayahs[4].number : ayahs.last.number)
            : 1;
        _currentAyahIndex = 0;
        _currentRepeat = 1;
        _loadingAyahs = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAyahs = false;
        _errorMessage = 'تعذر تحميل آيات السورة';
      });
    }
  }

  List<Ayah> get _selectedRangeAyahs {
    if (_surahAyahs.isEmpty) return const [];
    return _surahAyahs
        .where((a) => a.number >= _fromAyah && a.number <= _toAyah)
        .toList();
  }

  Ayah? get _currentAyah {
    final range = _selectedRangeAyahs;
    if (range.isEmpty) return null;
    final idx = _currentAyahIndex.clamp(0, range.length - 1);
    return range[idx];
  }

  Future<File> _getCachedAudioFile(int ayahId) async {
    final dir = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${dir.path}/ayah_audio');
    if (!audioDir.existsSync()) {
      await audioDir.create(recursive: true);
    }
    final file = File('${audioDir.path}/${_reciterId}_$ayahId.mp3');
    if (file.existsSync() && file.lengthSync() > 0) {
      return file;
    }

    final url =
        'https://cdn.islamic.network/quran/audio/128/$_reciterId/$ayahId.mp3';
    final tmpFile = File('${audioDir.path}/${_reciterId}_$ayahId.mp3.tmp');
    await _dio.download(url, tmpFile.path);
    if (tmpFile.existsSync() && tmpFile.lengthSync() > 0) {
      return tmpFile.rename(file.path);
    }
    throw Exception('فشل تحميل ملف الصوت');
  }

  Future<void> _startOrResumeSession() async {
    final range = _selectedRangeAyahs;
    if (range.isEmpty) return;

    if (_isSessionActive && _isPaused) {
      setState(() {
        _isPaused = false;
        _errorMessage = null;
      });
      if (_isEchoing) {
        _startEchoCountdown(_sessionToken, remaining: _echoRemaining);
      } else {
        if (!await AudioFocus().claim('quran-loop', _pauseSession)) {
          // رُفض التشغيل (قفل تسميع حصري): ابقَ متوقفًا مؤقتًا.
          if (mounted) setState(() => _isPaused = true);
          return;
        }
        await _audioPlayer.play();
      }
      return;
    }

    _sessionToken++;
    final token = _sessionToken;
    _echoTimer?.cancel();

    setState(() {
      _isSessionActive = true;
      _isPaused = false;
      _isEchoing = false;
      _echoRemaining = 0;
      _currentAyahIndex = 0;
      _currentRepeat = 1;
      _errorMessage = null;
    });

    await _playCurrentAyah(token);
  }

  Future<void> _pauseSession() async {
    if (!_isSessionActive || _isPaused) return;
    _echoTimer?.cancel();
    setState(() {
      _isPaused = true;
    });
    if (_audioPlayer.playing) {
      await _audioPlayer.pause();
    }
  }

  void _stopSession() {
    _sessionToken++;
    _echoTimer?.cancel();
    _audioPlayer.stop();
    if (!mounted) return;
    setState(() {
      _isSessionActive = false;
      _isPaused = false;
      _isDownloading = false;
      _isEchoing = false;
      _echoRemaining = 0;
      _currentRepeat = 1;
    });
  }

  Future<void> _playCurrentAyah(int token) async {
    if (!mounted || token != _sessionToken) return;
    final ayah = _currentAyah;
    if (ayah == null) {
      _stopSession();
      return;
    }

    setState(() {
      _isDownloading = true;
      _isEchoing = false;
      _errorMessage = null;
    });

    try {
      final file = await _getCachedAudioFile(ayah.id);
      if (!mounted || token != _sessionToken) return;

      setState(() {
        _isDownloading = false;
      });

      await _audioPlayer.setFilePath(file.path);
      if (!mounted || token != _sessionToken) return;

      if (!_isPaused) {
        if (!await AudioFocus().claim('quran-loop', _pauseSession)) return;
        await _audioPlayer.play();
      }
    } catch (e) {
      if (!mounted || token != _sessionToken) return;
      setState(() {
        _isDownloading = false;
        _isSessionActive = false;
        _isPaused = false;
        _errorMessage = 'تعذر تشغيل الصوت. تحقق من الاتصال بالإنترنت.';
      });
    }
  }

  void _onAyahAudioCompleted(int token) {
    if (!mounted || token != _sessionToken || _isPaused) return;

    if (_echoSeconds > 0) {
      _startEchoCountdown(token, remaining: _echoSeconds);
    } else {
      _advanceLoop(token);
    }
  }

  void _startEchoCountdown(int token, {required int remaining}) {
    _echoTimer?.cancel();
    if (!mounted || token != _sessionToken) return;

    setState(() {
      _isEchoing = true;
      _echoRemaining = remaining;
    });

    _echoTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || token != _sessionToken || _isPaused) {
        timer.cancel();
        return;
      }

      if (_echoRemaining <= 1) {
        timer.cancel();
        setState(() {
          _isEchoing = false;
          _echoRemaining = 0;
        });
        _advanceLoop(token);
      } else {
        setState(() {
          _echoRemaining--;
        });
      }
    });
  }

  void _advanceLoop(int token) {
    if (!mounted || token != _sessionToken) return;
    final range = _selectedRangeAyahs;
    if (range.isEmpty) {
      _stopSession();
      return;
    }
    final current = _currentAyah;
    final hasNextInSurah = current != null &&
        _surahAyahs.isNotEmpty &&
        current.number < _surahAyahs.last.number;
    switch (repeatNextStep(
      currentRepeat: _currentRepeat,
      repeatPerAyah: _repeatPerAyah,
      currentIndex: _currentAyahIndex,
      rangeLength: range.length,
      hasNextAyahInSurah: hasNextInSurah,
    )) {
      case RepeatStep.repeatSame:
        setState(() => _currentRepeat++);
        _playCurrentAyah(token);
      case RepeatStep.nextInRange:
        setState(() {
          _currentAyahIndex++;
          _currentRepeat = 1;
        });
        _playCurrentAyah(token);
      case RepeatStep.expandToNextAyah:
        // تتابع تلقائي: بعد إتمام تكرار آخر آية في النطاق نكمل للآية
        // التالية في السورة ونوسّع النطاق ليشملها.
        setState(() {
          _toAyah = current!.number + 1;
          _currentAyahIndex = _selectedRangeAyahs.length - 1;
          _currentRepeat = 1;
        });
        _playCurrentAyah(token);
      case RepeatStep.finished:
        _stopSession();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('أحسنت! تم إتمام جلسة التكرار والحفظ بنجاح.'),
            ),
          );
        }
    }
  }

  void _jumpToAyah(int delta) {
    final range = _selectedRangeAyahs;
    if (range.isEmpty || _surahAyahs.isEmpty) return;
    var nextIndex = _currentAyahIndex + delta;
    // عند حدود النطاق نوسّعه لآية مجاورة في السورة بدل تعطيل الزر.
    if (nextIndex >= range.length) {
      if (_toAyah >= _surahAyahs.last.number) return;
      setState(() => _toAyah++);
      nextIndex = _selectedRangeAyahs.length - 1;
    } else if (nextIndex < 0) {
      if (_fromAyah <= _surahAyahs.first.number) return;
      setState(() => _fromAyah--);
      nextIndex = 0;
    }

    _sessionToken++;
    final token = _sessionToken;
    _echoTimer?.cancel();
    _audioPlayer.stop();

    setState(() {
      _currentAyahIndex = nextIndex;
      _currentRepeat = 1;
      _isEchoing = false;
      _echoRemaining = 0;
    });

    if (_isSessionActive && !_isPaused) {
      _playCurrentAyah(token);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final range = _selectedRangeAyahs;
    final currentAyah = _currentAyah;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تكرار الآيات وصدى الحفظ'),
          centerTitle: true,
        ),
        body: _loadingAyahs
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildSelectionCard(theme, colorScheme),
                  const SizedBox(height: 16),
                  _buildLoopSettingsCard(theme, colorScheme),
                  const SizedBox(height: 16),
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  _buildAyahDisplayCard(theme, colorScheme, currentAyah, range),
                  const SizedBox(height: 20),
                  _buildControlsBar(theme, colorScheme, range),
                ],
              ),
      ),
    );
  }

  Widget _buildSelectionCard(ThemeData theme, ColorScheme colorScheme) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.menu_book_rounded, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'نطاق الحفظ',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey('surah_${_selectedSurah?.number}'),
              initialValue: _selectedSurah?.number,
              decoration: InputDecoration(
                labelText: 'السورة',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: _surahs.map((surah) {
                return DropdownMenuItem<int>(
                  value: surah.number,
                  child: Text('${surah.number}. ${surah.nameArabic}'),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) return;
                final surah = _surahs.firstWhere((s) => s.number == value);
                setState(() {
                  _selectedSurah = surah;
                });
                _loadSurahAyahs(value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('reciter_$_reciterId'),
              initialValue: _reciterId,
              decoration: InputDecoration(
                labelText: 'القارئ المفضل',
                prefixIcon: const Icon(Icons.record_voice_over_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: _reciters.entries.map((e) {
                return DropdownMenuItem<String>(
                  value: e.key,
                  child: Text(e.value),
                );
              }).toList(),
              onChanged: (value) async {
                if (value == null) return;
                setState(() => _reciterId = value);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('quran_loop_reciter', value);
                if (_isSessionActive && !_isPaused && !_isEchoing) {
                  _sessionToken++;
                  _playCurrentAyah(_sessionToken);
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('from_${_selectedSurah?.number}_$_fromAyah'),
                    initialValue: _fromAyah,
                    decoration: InputDecoration(
                      labelText: 'من الآية',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: _surahAyahs.map((ayah) {
                      return DropdownMenuItem<int>(
                        value: ayah.number,
                        child: Text('آية ${ayah.number}'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      _stopSession();
                      setState(() {
                        _fromAyah = value;
                        if (_toAyah < _fromAyah) {
                          _toAyah = _fromAyah;
                        }
                        _currentAyahIndex = 0;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(
                        'to_${_selectedSurah?.number}_${_fromAyah}_$_toAyah'),
                    initialValue: _toAyah,
                    decoration: InputDecoration(
                      labelText: 'إلى الآية',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: _surahAyahs
                        .where((ayah) => ayah.number >= _fromAyah)
                        .map((ayah) {
                      return DropdownMenuItem<int>(
                        value: ayah.number,
                        child: Text('آية ${ayah.number}'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      _stopSession();
                      setState(() {
                        _toAyah = value;
                        _currentAyahIndex = 0;
                      });
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoopSettingsCard(ThemeData theme, ColorScheme colorScheme) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.repeat_rounded, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'تكرار كل آية',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _repeatOptions.map((count) {
                final selected = _repeatPerAyah == count;
                return ChoiceChip(
                  label: Text('$count مرات'),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _repeatPerAyah = count;
                      if (_currentRepeat > _repeatPerAyah) {
                        _currentRepeat = _repeatPerAyah;
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.record_voice_over_rounded,
                    color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'وقفة الصدى (للترديد خلف القارئ)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _echoOptions.map((sec) {
                final selected = _echoSeconds == sec;
                final label = sec == 0 ? 'إيقاف' : '$sec ثوانٍ';
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _echoSeconds = sec;
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAyahDisplayCard(
    ThemeData theme,
    ColorScheme colorScheme,
    Ayah? currentAyah,
    List<Ayah> range,
  ) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: _isEchoing
              ? colorScheme.tertiary
              : colorScheme.primary.withValues(alpha: 0.25),
          width: _isEchoing ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    currentAyah != null
                        ? '${_selectedSurah?.nameArabic ?? ''} • آية ${currentAyah.number}'
                        : 'لا توجد آيات',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'التكرار $_currentRepeat من $_repeatPerAyah',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (currentAyah != null)
              Text(
                currentAyah.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 26,
                  height: 2.0,
                ),
              ),
            const SizedBox(height: 20),
            if (_isDownloading)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'جاري تحميل وحفظ الصوت للتشغيل دون إنترنت...',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            if (_isEchoing)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.mic_rounded,
                          color: colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'ردّد الآية الآن... ($_echoRemaining ث)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value:
                          _echoSeconds > 0 ? _echoRemaining / _echoSeconds : 0,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ),
              ),
            if (range.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'الآية ${_currentAyahIndex + 1} من ${range.length} في النطاق المحدد',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildControlsBar(
    ThemeData theme,
    ColorScheme colorScheme,
    List<Ayah> range,
  ) {
    final canPlay = range.isNotEmpty && !_isDownloading;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.filledTonal(
          onPressed: range.isNotEmpty ? () => _jumpToAyah(-1) : null,
          icon: const Icon(Icons.skip_next_rounded),
          tooltip: 'الآية السابقة',
        ),
        const SizedBox(width: 16),
        FilledButton.icon(
          onPressed: !canPlay
              ? null
              : (_isSessionActive && !_isPaused
                  ? _pauseSession
                  : _startOrResumeSession),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          ),
          icon: Icon(
            _isSessionActive && !_isPaused
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
          ),
          label: Text(
            _isSessionActive && !_isPaused
                ? 'إيقاف مؤقت'
                : (_isSessionActive && _isPaused ? 'استئناف' : 'ابدأ التكرار'),
          ),
        ),
        const SizedBox(width: 16),
        IconButton.filledTonal(
          onPressed: _isSessionActive ? _stopSession : null,
          icon: const Icon(Icons.stop_rounded),
          tooltip: 'إيقاف',
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          onPressed: range.isNotEmpty ? () => _jumpToAyah(1) : null,
          icon: const Icon(Icons.skip_previous_rounded),
          tooltip: 'الآية التالية',
        ),
      ],
    );
  }
}
