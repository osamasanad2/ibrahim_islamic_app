import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../core/ai/ai_config_providers.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/storage/local_storage.dart';
import '../../data/quran/ayah_model.dart';
import '../../data/quran/quran_providers.dart';
import '../../data/quran/surah_meta.dart';
import 'recitation_ai_service.dart';
import 'recitation_diff_service.dart';

enum _WordRevealState {
  hidden,
  hint,
  correct,
  wrong,
  missing,
}

class _MushafWord {
  final int index;
  final String text;
  final int ayahNumber;
  final bool isLastInAyah;

  const _MushafWord({
    required this.index,
    required this.text,
    required this.ayahNumber,
    required this.isLastInAyah,
  });
}

class QuranRecitationScreen extends ConsumerStatefulWidget {
  final int initialSurahNumber;

  const QuranRecitationScreen({
    super.key,
    this.initialSurahNumber = 1,
  });

  @override
  ConsumerState<QuranRecitationScreen> createState() =>
      _QuranRecitationScreenState();
}

class _QuranRecitationScreenState extends ConsumerState<QuranRecitationScreen> {
  final _storage = LocalStorage();
  final _recorder = AudioRecorder();
  final _textController = TextEditingController();

  late int _selectedSurahNumber;
  int _fromAyah = 1;
  int _toAyah = 7;

  /// Tarteel-style hide/blur mode: hidden by default.
  bool _hideMode = true;

  /// Cumulative per-word reveal state indexed by expected word index.
  final Map<int, _WordRevealState> _wordStates = {};

  /// Stores what the user recited when a word was marked wrong.
  final Map<int, String> _wrongRecitedMap = {};

  bool _isRecording = false;
  bool _isAnalyzing = false;
  bool _showTextFallback = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _timer;
  String? _activeRecordingPath;

  RecitationDiffResult? _diffResult;
  String? _tajweedFeedback;
  String? _transcriptText;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _selectedSurahNumber = widget.initialSurahNumber;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _textController.dispose();
    super.dispose();
  }

  // ── Spaced-repetition stats in LocalStorage ───────────────
  double _getBestAccuracy(int surahNumber) =>
      _storage.getDouble('recitation_best_$surahNumber', defaultValue: 0.0);

  int _getMistakeCount(int surahNumber) =>
      int.tryParse(
        _storage.getString(
          'recitation_mistakes_$surahNumber',
          defaultValue: '0',
        ),
      ) ??
      0;

  int _getAttempts(int surahNumber) =>
      int.tryParse(
        _storage.getString(
          'recitation_attempts_$surahNumber',
          defaultValue: '0',
        ),
      ) ??
      0;

  Future<void> _saveRecitationStats(
    int surahNumber,
    RecitationDiffResult result,
  ) async {
    final prevBest = _getBestAccuracy(surahNumber);
    if (result.accuracy > prevBest) {
      await _storage.saveDouble(
        'recitation_best_$surahNumber',
        result.accuracy,
      );
    }
    final prevMistakes = _getMistakeCount(surahNumber);
    await _storage.saveString(
      'recitation_mistakes_$surahNumber',
      '${prevMistakes + result.mistakeCount}',
    );
    final prevAttempts = _getAttempts(surahNumber);
    await _storage.saveString(
      'recitation_attempts_$surahNumber',
      '${prevAttempts + 1}',
    );
  }

  void _resetSession() {
    setState(() {
      _wordStates.clear();
      _wrongRecitedMap.clear();
      _diffResult = null;
      _tajweedFeedback = null;
      _transcriptText = null;
      _statusMessage = null;
      _hideMode = true;
    });
  }

  void _onSurahSelected(SurahMeta surah) {
    setState(() {
      _selectedSurahNumber = surah.number;
      _fromAyah = 1;
      _toAyah = surah.ayahs < 5 ? surah.ayahs : 5;
      _wordStates.clear();
      _wrongRecitedMap.clear();
      _diffResult = null;
      _tajweedFeedback = null;
      _transcriptText = null;
      _statusMessage = null;
    });
  }

  List<AyahModel> _selectedAyahs(List<AyahModel> allAyahs) {
    if (allAyahs.isEmpty) return [];
    final maxAyah = allAyahs.length;
    final start = _fromAyah.clamp(1, maxAyah);
    final end = _toAyah.clamp(start, maxAyah);
    return allAyahs
        .where((a) => a.numberInSurah >= start && a.numberInSurah <= end)
        .toList();
  }

  List<_MushafWord> _buildMushafWords(List<AyahModel> selectedAyahs) {
    final result = <_MushafWord>[];
    var idx = 0;
    for (final ayah in selectedAyahs) {
      final words = RecitationDiffService.extractWords(ayah.text);
      for (var i = 0; i < words.length; i++) {
        result.add(
          _MushafWord(
            index: idx++,
            text: words[i],
            ayahNumber: ayah.numberInSurah,
            isLastInAyah: i == words.length - 1,
          ),
        );
      }
    }
    return result;
  }

  String _expectedTextFrom(List<AyahModel> ayahs) {
    return ayahs.map((a) => a.text.trim()).join(' ');
  }

  String _toArabicDigits(int number) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((ch) => digits[int.parse(ch)])
        .join();
  }

  /// Merges a new [RecitationDiffResult] cumulatively into [_wordStates],
  /// keeping previously revealed words intact and revealing newly recited
  /// chunks on top of them.
  void _applyDiffCumulatively(RecitationDiffResult diff) {
    // Map each diff entry that corresponds to an expected word to its index.
    final indexed = <(int, RecitationDiffWord)>[];
    var expIdx = 0;
    for (final w in diff.words) {
      if (w.status == RecitationWordStatus.extra) continue;
      indexed.add((expIdx, w));
      expIdx++;
    }

    int firstTouched = -1;
    int lastTouched = -1;
    for (final (idx, w) in indexed) {
      if (w.status == RecitationWordStatus.correct ||
          w.status == RecitationWordStatus.wrong) {
        if (firstTouched == -1) firstTouched = idx;
        lastTouched = idx;
      }
    }

    if (lastTouched == -1) return;

    for (final (idx, w) in indexed) {
      if (idx < firstTouched || idx > lastTouched) continue;
      final existing = _wordStates[idx];

      switch (w.status) {
        case RecitationWordStatus.correct:
          _wordStates[idx] = _WordRevealState.correct;
          _wrongRecitedMap.remove(idx);
          break;
        case RecitationWordStatus.wrong:
          if (existing != _WordRevealState.correct) {
            _wordStates[idx] = _WordRevealState.wrong;
            _wrongRecitedMap[idx] = w.recited;
          }
          break;
        case RecitationWordStatus.missing:
          if (existing != _WordRevealState.correct &&
              existing != _WordRevealState.wrong) {
            _wordStates[idx] = _WordRevealState.missing;
          }
          break;
        case RecitationWordStatus.extra:
          break;
      }
    }
  }

  void _revealNextHintWord(int totalWords) {
    for (var i = 0; i < totalWords; i++) {
      final state = _wordStates[i] ?? _WordRevealState.hidden;
      if (state == _WordRevealState.hidden) {
        setState(() {
          _wordStates[i] = _WordRevealState.hint;
        });
        return;
      }
    }
  }

  void _onTapWord(_MushafWord word) {
    final current = _wordStates[word.index] ?? _WordRevealState.hidden;
    if (current == _WordRevealState.hidden) {
      setState(() {
        _wordStates[word.index] = _WordRevealState.hint;
      });
    } else if (current == _WordRevealState.wrong) {
      final recited = _wrongRecitedMap[word.index];
      if (recited != null && recited.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                'الكلمة الصحيحة: «${word.text}» • ما تلوْتَه: «$recited»',
                style: const TextStyle(fontFamily: 'Amiri', fontSize: 16),
              ),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  int _revealedCount(int totalWords) {
    if (!_hideMode) return totalWords;
    var count = 0;
    for (var i = 0; i < totalWords; i++) {
      final s = _wordStates[i] ?? _WordRevealState.hidden;
      if (s != _WordRevealState.hidden) count++;
    }
    return count;
  }

  double _currentAccuracy(int totalWords) {
    if (totalWords == 0) return 0;
    var correct = 0;
    var attempted = 0;
    for (var i = 0; i < totalWords; i++) {
      final s = _wordStates[i] ?? _WordRevealState.hidden;
      if (s == _WordRevealState.correct) {
        correct++;
        attempted++;
      } else if (s == _WordRevealState.wrong || s == _WordRevealState.missing) {
        attempted++;
      }
    }
    if (attempted > 0) {
      return (correct / attempted * 100.0).clamp(0.0, 100.0);
    }
    return _diffResult?.accuracy ?? 0.0;
  }

  Future<void> _toggleRecording(
    SurahMeta surah,
    List<AyahModel> selectedAyahs,
  ) async {
    if (_isAnalyzing) return;

    if (_isRecording) {
      _timer?.cancel();
      final path = await _recorder.stop();
      setState(() => _isRecording = false);
      final filePath = path ?? _activeRecordingPath;
      if (filePath != null) {
        await _analyzeRecordedAudio(filePath, surah, selectedAyahs);
      }
      return;
    }

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        setState(() {
          _statusMessage = 'يرجى السماح بالوصول إلى الميكروفون للتسجيل.';
          _showTextFallback = true;
        });
        return;
      }

      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final path = '${dir.path}/recitation_$timestamp.m4a';
      _activeRecordingPath = path;

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );

      setState(() {
        _isRecording = true;
        _recordingDuration = Duration.zero;
        _statusMessage = null;
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _recordingDuration += const Duration(seconds: 1));
        }
      });
    } catch (e) {
      setState(() {
        _isRecording = false;
        _statusMessage =
            'تعذّر بدء التسجيل الصوتي على هذا الجهاز. يمكنك استخدام الإدخال النصي بالأسفل.';
        _showTextFallback = true;
      });
    }
  }

  Future<void> _analyzeRecordedAudio(
    String filePath,
    SurahMeta surah,
    List<AyahModel> selectedAyahs,
  ) async {
    final expectedText = _expectedTextFrom(selectedAyahs);
    if (expectedText.isEmpty) return;

    final geminiKey = RecitationAiService.resolveGeminiApiKey();
    if (geminiKey.isEmpty) {
      setState(() {
        _showTextFallback = true;
        _statusMessage =
            'لتحليل التسجيل الصوتي مباشرة، أضف مفتاح Gemini API في إعدادات المساعد الذكي، أو جرّب التسميع النصي أدناه.';
      });
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _statusMessage = 'جاري تحليل التلاوة بالذكاء الاصطناعي...';
    });

    try {
      final file = File(filePath);
      final bytes = await file.readAsBytes();
      final aiService = ref.read(recitationAiServiceProvider);

      final evaluation = await aiService.evaluateAudio(
        audioBytes: bytes,
        mimeType: 'audio/mp4',
        expectedText: expectedText,
        surahName: surah.nameArabic,
        geminiApiKey: geminiKey,
      );

      final diff = RecitationDiffService.compare(
        expectedText,
        evaluation.transcript,
      );
      await _saveRecitationStats(surah.number, diff);

      if (mounted) {
        setState(() {
          _applyDiffCumulatively(diff);
          _diffResult = diff;
          _transcriptText = evaluation.transcript;
          _tajweedFeedback = evaluation.tajweedFeedback;
          _statusMessage = null;
        });
      }

      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'تعذّر تحليل الصوت: $e';
          _showTextFallback = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  Future<void> _evaluateTextRecitation(
    SurahMeta surah,
    List<AyahModel> selectedAyahs,
  ) async {
    final recited = _textController.text.trim();
    if (recited.isEmpty) {
      setState(() => _statusMessage = 'اكتب أو الصق التسميع أولاً للتحقق منه.');
      return;
    }

    final expectedText = _expectedTextFrom(selectedAyahs);
    if (expectedText.isEmpty) return;

    setState(() {
      _isAnalyzing = true;
      _statusMessage = 'جاري مقارنة التسميع وإعداد ملاحظات التجويد...';
    });

    try {
      final diff = RecitationDiffService.compare(expectedText, recited);
      await _saveRecitationStats(surah.number, diff);

      final providerId = ref.read(selectedAiProviderId);
      final model = ref.read(selectedAiModel);
      final apiKey = ref.read(effectiveApiKeyProvider);

      final feedback =
          await ref.read(recitationAiServiceProvider).getTextTajweedFeedback(
                providerId: providerId,
                model: model,
                apiKey: apiKey,
                expectedText: expectedText,
                recitedText: recited,
                surahName: surah.nameArabic,
                accuracy: diff.accuracy,
              );

      if (mounted) {
        setState(() {
          _applyDiffCumulatively(diff);
          _diffResult = diff;
          _transcriptText = recited;
          _tajweedFeedback = feedback;
          _statusMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statusMessage = 'حدث خطأ أثناء التحقق: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _showSurahPicker(List<SurahMeta> surahs) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final searchCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = searchCtrl.text.trim();
            final filtered = q.isEmpty
                ? surahs
                : surahs
                    .where((s) =>
                        s.nameArabic.contains(q) ||
                        s.number.toString() == q)
                    .toList();
            return Directionality(
              textDirection: TextDirection.rtl,
              child: DraggableScrollableSheet(
                initialChildSize: 0.75,
                minChildSize: 0.5,
                maxChildSize: 0.92,
                expand: false,
                builder: (_, scrollCtrl) => Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppDimensions.md),
                      child: Text(
                        'اختر السورة للتسميع',
                        style: TextStyle(
                          color: cs.primary,
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.lg,
                      ),
                      child: TextField(
                        controller: searchCtrl,
                        onChanged: (_) => setSheetState(() {}),
                        style: TextStyle(
                          color: cs.onSurface,
                          fontFamily: 'Amiri',
                        ),
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم السورة أو رقمها...',
                          hintStyle: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontFamily: 'Amiri',
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            color: cs.primary,
                          ),
                          filled: true,
                          fillColor: cs.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimensions.sm),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollCtrl,
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final s = filtered[index];
                          final best = _getBestAccuracy(s.number);
                          final mistakes = _getMistakeCount(s.number);
                          final isSelected = s.number == _selectedSurahNumber;
                          return ListTile(
                            selected: isSelected,
                            selectedTileColor:
                                cs.primary.withValues(alpha: 0.14),
                            leading: CircleAvatar(
                              backgroundColor:
                                  cs.primary.withValues(alpha: 0.18),
                              child: Text(
                                '${s.number}',
                                style: TextStyle(
                                  color: cs.primary,
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              s.nameArabic,
                              style: TextStyle(
                                color: cs.onSurface,
                                fontFamily: 'Amiri',
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${s.ayahs} آية${best > 0 ? ' • أفضل دقة: ${best.toStringAsFixed(0)}%' : ''}${mistakes > 0 ? ' • أخطاء: $mistakes' : ''}',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontFamily: 'Inter',
                                fontSize: 12,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              _onSurahSelected(s);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final surahsAsync = ref.watch(surahListProvider);
    final ayahsAsync = ref.watch(surahContentProvider(_selectedSurahNumber));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'التسميع الذكي (ترتيل)',
            style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
          ),
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          actions: [
            IconButton(
              icon: Icon(
                _showTextFallback ? Icons.keyboard_hide : Icons.keyboard,
                color: cs.primary,
              ),
              tooltip: 'التسميع النصي',
              onPressed: () =>
                  setState(() => _showTextFallback = !_showTextFallback),
            ),
          ],
        ),
        body: surahsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: cs.primary),
          ),
          error: (e, _) => Center(
            child: Text(
              'تعذّر تحميل قائمة السور: $e',
              style: TextStyle(color: cs.onSurface),
            ),
          ),
          data: (surahs) {
            final currentSurah = surahs.firstWhere(
              (s) => s.number == _selectedSurahNumber,
              orElse: () => surahs.first,
            );
            final totalAyahs = currentSurah.ayahs;
            if (_toAyah > totalAyahs) _toAyah = totalAyahs;
            if (_fromAyah > _toAyah) _fromAyah = 1;

            return ayahsAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: cs.primary),
              ),
              error: (e, _) => Center(
                child: Text(
                  'تعذّر تحميل آيات السورة: $e',
                  style: TextStyle(color: cs.onSurface),
                ),
              ),
              data: (allAyahs) {
                final selectedAyahs = _selectedAyahs(allAyahs);
                final mushafWords = _buildMushafWords(selectedAyahs);
                final totalWords = mushafWords.length;
                final revealed = _revealedCount(totalWords);
                final accuracy = _currentAccuracy(totalWords);

                return ListView(
                  padding: const EdgeInsets.all(AppDimensions.lg),
                  children: [
                    _buildSurahAndRangeCard(
                      theme,
                      surahs,
                      currentSurah,
                      totalAyahs,
                    ),
                    const SizedBox(height: AppDimensions.md),
                    _buildProgressHeader(
                      theme,
                      revealed: revealed,
                      totalWords: totalWords,
                      accuracy: accuracy,
                    ),
                    const SizedBox(height: AppDimensions.md),
                    _buildMushafPageCanvas(
                      theme,
                      currentSurah: currentSurah,
                      mushafWords: mushafWords,
                    ),
                    const SizedBox(height: AppDimensions.md),
                    _buildMushafActionControls(theme, totalWords),
                    const SizedBox(height: AppDimensions.lg),
                    _buildRecorderSection(theme, currentSurah, selectedAyahs),
                    if (_showTextFallback) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildTextFallbackCard(
                        theme,
                        currentSurah,
                        selectedAyahs,
                      ),
                    ],
                    if (_statusMessage != null) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildStatusBanner(theme, _statusMessage!),
                    ],
                    if (_transcriptText != null &&
                        _transcriptText!.isNotEmpty) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildTranscriptCard(theme, _transcriptText!),
                    ],
                    if (_tajweedFeedback != null) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildTajweedCard(theme, _tajweedFeedback!),
                    ],
                    const SizedBox(height: AppDimensions.md),
                    _buildStatsRow(theme, currentSurah.number),
                    const SizedBox(height: AppDimensions.xl),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildSurahAndRangeCard(
    ThemeData theme,
    List<SurahMeta> surahs,
    SurahMeta currentSurah,
    int totalAyahs,
  ) {
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _showSurahPicker(surahs),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.menu_book, color: cs.primary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سورة ${currentSurah.nameArabic}',
                          style: TextStyle(
                            color: cs.onSurface,
                            fontFamily: 'Amiri',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'عدد الآيات: $totalAyahs • اضغط لتغيير السورة',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down, color: cs.primary),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          Row(
            children: [
              Expanded(
                child: _buildAyahStepper(
                  theme: theme,
                  label: 'من الآية',
                  value: _fromAyah,
                  min: 1,
                  max: totalAyahs,
                  onChanged: (v) {
                    setState(() {
                      _fromAyah = v;
                      if (_toAyah < _fromAyah) _toAyah = _fromAyah;
                      _wordStates.clear();
                      _wrongRecitedMap.clear();
                      _diffResult = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: _buildAyahStepper(
                  theme: theme,
                  label: 'إلى الآية',
                  value: _toAyah,
                  min: _fromAyah,
                  max: totalAyahs,
                  onChanged: (v) {
                    setState(() {
                      _toAyah = v;
                      _wordStates.clear();
                      _wrongRecitedMap.clear();
                      _diffResult = null;
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAyahStepper({
    required ThemeData theme,
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontFamily: 'Amiri',
              fontSize: 14,
            ),
          ),
          Row(
            children: [
              IconButton(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.remove_circle_outline,
                  color: cs.primary,
                  size: 20,
                ),
                onPressed: value > min ? () => onChanged(value - 1) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$value',
                  style: TextStyle(
                    color: cs.onSurface,
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.add_circle_outline,
                  color: cs.primary,
                  size: 20,
                ),
                onPressed: value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressHeader(
    ThemeData theme, {
    required int revealed,
    required int totalWords,
    required double accuracy,
  }) {
    final cs = theme.colorScheme;
    final progress =
        totalWords == 0 ? 0.0 : (revealed / totalWords).clamp(0.0, 1.0);
    final accuracyColor = accuracy >= 90
        ? AppColors.success
        : (accuracy >= 70 ? AppColors.warning : cs.primary);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_stories_rounded, color: cs.primary, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'تم كشف $revealed / $totalWords كلمة',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: accuracyColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: accuracyColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  'الدقة ${accuracy.toStringAsFixed(0)}%',
                  style: TextStyle(
                    color: accuracyColor,
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: cs.primary.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
            ),
          ),
        ],
      ),
    );
  }

  /// Tarteel-style Mushaf Page Canvas with ornamental border, Surah banner,
  /// blurred unrevealed words, progressive reveal, and tap-to-peek.
  Widget _buildMushafPageCanvas(
    ThemeData theme, {
    required SurahMeta currentSurah,
    required List<_MushafWord> mushafWords,
  }) {
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pageBg = isDark
        ? Color.alphaBlend(
            cs.primary.withValues(alpha: 0.05),
            cs.surface,
          )
        : Color.alphaBlend(
            cs.primary.withValues(alpha: 0.04),
            cs.surface,
          );

    final showBismillah =
        _fromAyah == 1 && _selectedSurahNumber != 1 && _selectedSurahNumber != 9;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: pageBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.55),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg - 4),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.28),
            width: 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Ornamental Surah Header Banner ──
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    cs.primary.withValues(alpha: 0.10),
                    cs.primary.withValues(alpha: 0.22),
                    cs.primary.withValues(alpha: 0.10),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: cs.primary.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '۞',
                    style: TextStyle(color: cs.primary, fontSize: 18),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'سُورَةُ ${currentSurah.nameArabic}',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontFamily: 'Amiri',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '۞',
                    style: TextStyle(color: cs.primary, fontSize: 18),
                  ),
                ],
              ),
            ),

            if (showBismillah) ...[
              const SizedBox(height: 12),
              Text(
                'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Amiri',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],

            const SizedBox(height: 12),
            Divider(
              color: cs.primary.withValues(alpha: 0.22),
              height: 1,
            ),
            const SizedBox(height: 14),

            // ── Flowing RTL Mushaf Words ──
            Wrap(
              textDirection: TextDirection.rtl,
              alignment: WrapAlignment.center,
              runAlignment: WrapAlignment.start,
              spacing: 6,
              runSpacing: 10,
              children: [
                for (final word in mushafWords) ...[
                  _buildMushafWordWidget(theme, word),
                  if (word.isLastInAyah)
                    _buildAyahEndMarker(theme, word.ayahNumber),
                ],
              ],
            ),

            if (_hideMode) ...[
              const SizedBox(height: 14),
              Text(
                'اضغط على أي كلمة مطموسة لكشفها كتلميح، أو ابدأ التلاوة لكشف الآيات تلقائياً',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontFamily: 'Amiri',
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMushafWordWidget(ThemeData theme, _MushafWord word) {
    final cs = theme.colorScheme;
    final state = _wordStates[word.index] ?? _WordRevealState.hidden;
    final isHidden = _hideMode && state == _WordRevealState.hidden;

    if (isHidden) {
      return GestureDetector(
        onTap: () => _onTapWord(word),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: cs.primary.withValues(alpha: 0.16),
            ),
          ),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 6.5, sigmaY: 6.5),
            child: Opacity(
              opacity: 0.45,
              child: Text(
                word.text,
                style: TextStyle(
                  color: cs.onSurface,
                  fontFamily: 'Amiri',
                  fontSize: 25,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Revealed word styling based on reveal state
    Color? bgColor;
    Color textColor = cs.onSurface;
    TextDecoration? decoration;
    Color? decorationColor;

    switch (state) {
      case _WordRevealState.correct:
        bgColor = AppColors.success.withValues(alpha: 0.14);
        textColor = cs.onSurface;
        break;
      case _WordRevealState.wrong:
        bgColor = AppColors.error.withValues(alpha: 0.16);
        textColor = AppColors.error;
        decoration = TextDecoration.underline;
        decorationColor = AppColors.error;
        break;
      case _WordRevealState.missing:
        bgColor = AppColors.warning.withValues(alpha: 0.16);
        textColor = AppColors.warning;
        decoration = TextDecoration.underline;
        decorationColor = AppColors.warning;
        break;
      case _WordRevealState.hint:
        bgColor = cs.primary.withValues(alpha: 0.16);
        textColor = cs.primary;
        break;
      case _WordRevealState.hidden:
        // Only reached when _hideMode == false (Show All)
        bgColor = Colors.transparent;
        textColor = cs.onSurface;
        break;
    }

    return GestureDetector(
      onTap: () => _onTapWord(word),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          word.text,
          style: TextStyle(
            color: textColor,
            fontFamily: 'Amiri',
            fontSize: 25,
            height: 1.5,
            decoration: decoration,
            decorationColor: decorationColor,
            decorationThickness: 2,
          ),
        ),
      ),
    );
  }

  Widget _buildAyahEndMarker(ThemeData theme, int ayahNumber) {
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Text(
        '﴿${_toArabicDigits(ayahNumber)}﴾',
        style: TextStyle(
          color: cs.primary,
          fontFamily: 'Amiri',
          fontSize: 22,
          height: 1.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMushafActionControls(ThemeData theme, int totalWords) {
    final cs = theme.colorScheme;
    final hasHidden = _hideMode && _revealedCount(totalWords) < totalWords;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: hasHidden ? () => _revealNextHintWord(totalWords) : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: cs.primary,
            side: BorderSide(color: cs.primary.withValues(alpha: 0.7)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.lightbulb_outline, size: 18),
          label: const Text(
            'تلميح الكلمة التالية',
            style: TextStyle(fontFamily: 'Amiri', fontSize: 15),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => setState(() => _hideMode = !_hideMode),
          style: OutlinedButton.styleFrom(
            foregroundColor: cs.onSurface,
            side: BorderSide(color: cs.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: Icon(
            _hideMode ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 18,
            color: cs.primary,
          ),
          label: Text(
            _hideMode ? 'إظهار الكل' : 'إخفاء الكل',
            style: const TextStyle(fontFamily: 'Amiri', fontSize: 15),
          ),
        ),
        OutlinedButton.icon(
          onPressed: _resetSession,
          style: OutlinedButton.styleFrom(
            foregroundColor: cs.onSurfaceVariant,
            side: BorderSide(color: cs.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text(
            'إعادة من البداية',
            style: TextStyle(fontFamily: 'Amiri', fontSize: 15),
          ),
        ),
      ],
    );
  }

  Widget _buildRecorderSection(
    ThemeData theme,
    SurahMeta currentSurah,
    List<AyahModel> selectedAyahs,
  ) {
    final cs = theme.colorScheme;
    final activeColor = _isRecording ? Colors.redAccent : cs.primary;

    return Column(
      children: [
        GestureDetector(
          onTap: _isAnalyzing
              ? null
              : () => _toggleRecording(currentSurah, selectedAyahs),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isAnalyzing ? cs.surface : activeColor,
              boxShadow: [
                BoxShadow(
                  color: activeColor.withValues(alpha: 0.35),
                  blurRadius: _isRecording ? 28 : 16,
                  spreadRadius: _isRecording ? 6 : 2,
                ),
              ],
            ),
            child: _isAnalyzing
                ? Padding(
                    padding: const EdgeInsets.all(28),
                    child: CircularProgressIndicator(
                      color: cs.primary,
                      strokeWidth: 3,
                    ),
                  )
                : Icon(
                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                    color: _isRecording ? Colors.white : cs.onPrimary,
                    size: 48,
                  ),
          ),
        ),
        const SizedBox(height: AppDimensions.sm),
        Text(
          _isAnalyzing
              ? 'جاري تحليل التلاوة...'
              : (_isRecording
                  ? 'جاري التسجيل • ${_formatDuration(_recordingDuration)}'
                  : 'اضغط للبدء بالتسميع الصوتي'),
          style: TextStyle(
            color: _isRecording ? Colors.redAccent : cs.onSurface,
            fontFamily: 'Amiri',
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: () =>
              setState(() => _showTextFallback = !_showTextFallback),
          icon: Icon(Icons.edit_note, color: cs.primary, size: 18),
          label: Text(
            _showTextFallback
                ? 'إخفاء الإدخال النصي'
                : 'أو اختبر التسميع بالكتابة / الإملاء الصوتي',
            style: TextStyle(
              color: cs.primary,
              fontFamily: 'Amiri',
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextFallbackCard(
    ThemeData theme,
    SurahMeta currentSurah,
    List<AyahModel> selectedAyahs,
  ) {
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'التسميع النصي (أو الإملاء الصوتي)',
            style: TextStyle(
              color: cs.primary,
              fontFamily: 'Amiri',
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _textController,
            maxLines: 4,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: cs.onSurface,
              fontFamily: 'Amiri',
              fontSize: 18,
            ),
            decoration: InputDecoration(
              hintText: 'اكتب أو الصق ما حفظته من الآيات هنا...',
              hintStyle: TextStyle(
                color: cs.onSurfaceVariant,
                fontFamily: 'Amiri',
              ),
              filled: true,
              fillColor: theme.scaffoldBackgroundColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _isAnalyzing
                ? null
                : () => _evaluateTextRecitation(currentSurah, selectedAyahs),
            style: ElevatedButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text(
              'تحقق من التسميع',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(ThemeData theme, String message) {
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: cs.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: cs.onSurface,
                fontFamily: 'Amiri',
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptCard(ThemeData theme, String transcript) {
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.record_voice_over_outlined,
                  color: cs.primary, size: 18),
              const SizedBox(width: 8),
              Text(
                'آخر تلاوة مسجّلة',
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            transcript,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontFamily: 'Amiri',
              fontSize: 16,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTajweedCard(ThemeData theme, String feedback) {
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'ملاحظات التجويد والحفظ',
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Amiri',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            feedback,
            style: TextStyle(
              color: cs.onSurface,
              fontFamily: 'Amiri',
              fontSize: 16,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(ThemeData theme, int surahNumber) {
    final cs = theme.colorScheme;
    final best = _getBestAccuracy(surahNumber);
    final mistakes = _getMistakeCount(surahNumber);
    final attempts = _getAttempts(surahNumber);

    return Row(
      children: [
        Expanded(
          child: _StatChip(
            icon: Icons.verified_outlined,
            label: 'أفضل دقة',
            value: '${best.toStringAsFixed(0)}%',
            color: AppColors.success,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatChip(
            icon: Icons.error_outline,
            label: 'الأخطاء المسجلة',
            value: '$mistakes',
            color: AppColors.error,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatChip(
            icon: Icons.replay,
            label: 'المراجعات',
            value: '$attempts',
            color: cs.primary,
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontFamily: 'Amiri',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
