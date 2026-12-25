import 'dart:async';
import 'dart:io';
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

  bool _hideText = true;
  int _revealedHintCount = 0;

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
        _storage.getString('recitation_mistakes_$surahNumber', defaultValue: '0'),
      ) ??
      0;

  int _getAttempts(int surahNumber) =>
      int.tryParse(
        _storage.getString('recitation_attempts_$surahNumber', defaultValue: '0'),
      ) ??
      0;

  Future<void> _saveRecitationStats(
    int surahNumber,
    RecitationDiffResult result,
  ) async {
    final prevBest = _getBestAccuracy(surahNumber);
    if (result.accuracy > prevBest) {
      await _storage.saveDouble('recitation_best_$surahNumber', result.accuracy);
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

  void _onSurahSelected(SurahMeta surah) {
    setState(() {
      _selectedSurahNumber = surah.number;
      _fromAyah = 1;
      _toAyah = surah.ayahs < 5 ? surah.ayahs : 5;
      _revealedHintCount = 0;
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

  String _expectedTextFrom(List<AyahModel> ayahs) {
    return ayahs.map((a) => a.text.trim()).join(' ');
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
        _diffResult = null;
        _tajweedFeedback = null;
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
          _diffResult = diff;
          _transcriptText = evaluation.transcript;
          _tajweedFeedback = evaluation.tajweedFeedback;
          _statusMessage = null;
        });
      }

      // Clean up temporary audio file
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
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navy,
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
                        color: AppColors.goldMuted,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.all(AppDimensions.md),
                      child: Text(
                        'اختر السورة للتسميع',
                        style: TextStyle(
                          color: AppColors.gold,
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
                        style: const TextStyle(
                          color: AppColors.textOnDark,
                          fontFamily: 'Amiri',
                        ),
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم السورة أو رقمها...',
                          hintStyle: const TextStyle(
                            color: AppColors.textOnDarkMuted,
                            fontFamily: 'Amiri',
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: AppColors.gold,
                          ),
                          filled: true,
                          fillColor: AppColors.navyLight,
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
                            selectedTileColor: AppColors.goldMuted,
                            leading: CircleAvatar(
                              backgroundColor: AppColors.goldMuted,
                              child: Text(
                                '${s.number}',
                                style: const TextStyle(
                                  color: AppColors.gold,
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              s.nameArabic,
                              style: const TextStyle(
                                color: AppColors.textOnDark,
                                fontFamily: 'Amiri',
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${s.ayahs} آية${best > 0 ? ' • أفضل دقة: ${best.toStringAsFixed(0)}%' : ''}${mistakes > 0 ? ' • أخطاء: $mistakes' : ''}',
                              style: const TextStyle(
                                color: AppColors.textOnDarkMuted,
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
    final surahsAsync = ref.watch(surahListProvider);
    final ayahsAsync = ref.watch(surahContentProvider(_selectedSurahNumber));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.navy,
        appBar: AppBar(
          title: const Text(
            'تسميع القرآن بالذكاء الاصطناعي',
            style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
          ),
          backgroundColor: AppColors.navy,
          elevation: 0,
          actions: [
            IconButton(
              icon: Icon(
                _showTextFallback ? Icons.keyboard_hide : Icons.keyboard,
                color: AppColors.gold,
              ),
              tooltip: 'التسميع النصي',
              onPressed: () =>
                  setState(() => _showTextFallback = !_showTextFallback),
            ),
          ],
        ),
        body: surahsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.gold),
          ),
          error: (e, _) => Center(
            child: Text(
              'تعذّر تحميل قائمة السور: $e',
              style: const TextStyle(color: AppColors.textOnDark),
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
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
              error: (e, _) => Center(
                child: Text(
                  'تعذّر تحميل آيات السورة: $e',
                  style: const TextStyle(color: AppColors.textOnDark),
                ),
              ),
              data: (allAyahs) {
                final selectedAyahs = _selectedAyahs(allAyahs);
                final expectedText = _expectedTextFrom(selectedAyahs);
                final expectedWords =
                    RecitationDiffService.extractWords(expectedText);

                return ListView(
                  padding: const EdgeInsets.all(AppDimensions.lg),
                  children: [
                    _buildSurahAndRangeCard(surahs, currentSurah, totalAyahs),
                    const SizedBox(height: AppDimensions.md),
                    _buildStatsRow(currentSurah.number),
                    const SizedBox(height: AppDimensions.md),
                    _buildAyahPreviewCard(expectedWords, expectedText),
                    const SizedBox(height: AppDimensions.lg),
                    _buildRecorderSection(currentSurah, selectedAyahs),
                    if (_showTextFallback) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildTextFallbackCard(currentSurah, selectedAyahs),
                    ],
                    if (_statusMessage != null) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildStatusBanner(_statusMessage!),
                    ],
                    if (_diffResult != null) ...[
                      const SizedBox(height: AppDimensions.lg),
                      _buildDiffResultCard(_diffResult!),
                    ],
                    if (_tajweedFeedback != null) ...[
                      const SizedBox(height: AppDimensions.md),
                      _buildTajweedCard(_tajweedFeedback!),
                    ],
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
    List<SurahMeta> surahs,
    SurahMeta currentSurah,
    int totalAyahs,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.goldMuted),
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
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.menu_book, color: AppColors.gold, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سورة ${currentSurah.nameArabic}',
                          style: const TextStyle(
                            color: AppColors.textOnDark,
                            fontFamily: 'Amiri',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'عدد الآيات: $totalAyahs • اضغط لتغيير السورة',
                          style: const TextStyle(
                            color: AppColors.textOnDarkMuted,
                            fontFamily: 'Inter',
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down, color: AppColors.gold),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          Row(
            children: [
              Expanded(
                child: _buildAyahStepper(
                  label: 'من الآية',
                  value: _fromAyah,
                  min: 1,
                  max: totalAyahs,
                  onChanged: (v) {
                    setState(() {
                      _fromAyah = v;
                      if (_toAyah < _fromAyah) _toAyah = _fromAyah;
                      _revealedHintCount = 0;
                      _diffResult = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: _buildAyahStepper(
                  label: 'إلى الآية',
                  value: _toAyah,
                  min: _fromAyah,
                  max: totalAyahs,
                  onChanged: (v) {
                    setState(() {
                      _toAyah = v;
                      _revealedHintCount = 0;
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
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textOnDarkMuted,
              fontFamily: 'Amiri',
              fontSize: 14,
            ),
          ),
          Row(
            children: [
              IconButton(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.remove_circle_outline,
                    color: AppColors.gold, size: 20),
                onPressed: value > min ? () => onChanged(value - 1) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$value',
                  style: const TextStyle(
                    color: AppColors.textOnDark,
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.add_circle_outline,
                    color: AppColors.gold, size: 20),
                onPressed: value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(int surahNumber) {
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
            color: AppColors.gold,
          ),
        ),
      ],
    );
  }

  Widget _buildAyahPreviewCard(List<String> expectedWords, String expectedText) {
    final revealedWords = expectedWords.take(_revealedHintCount).join(' ');

    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.visibility_off_outlined,
                  color: AppColors.gold, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'إخفاء النص للتسميع',
                  style: TextStyle(
                    color: AppColors.textOnDark,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Switch(
                value: _hideText,
                activeThumbColor: AppColors.gold,
                onChanged: (val) => setState(() {
                  _hideText = val;
                  if (!val) _revealedHintCount = 0;
                }),
              ),
            ],
          ),
          const Divider(color: AppColors.goldMuted, height: 16),
          if (!_hideText)
            Text(
              expectedText,
              textAlign: TextAlign.justify,
              style: const TextStyle(
                color: AppColors.textOnDark,
                fontFamily: 'Amiri',
                fontSize: 22,
                height: 1.9,
              ),
            )
          else ...[
            if (_revealedHintCount == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'النص مخفي للتسميع (${expectedWords.length} كلمة).\nابدأ التلاوة أو اضغط على "تلميح الكلمة التالية" عند الحاجة.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textOnDarkMuted,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    height: 1.6,
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$revealedWords ...',
                  style: const TextStyle(
                    color: AppColors.goldLight,
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    height: 1.8,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _revealedHintCount < expectedWords.length
                        ? () => setState(() => _revealedHintCount++)
                        : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.gold,
                      side: const BorderSide(color: AppColors.gold),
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
                ),
                if (_revealedHintCount > 0) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => setState(() => _revealedHintCount = 0),
                    child: const Text(
                      'إعادة الإخفاء',
                      style: TextStyle(
                        color: AppColors.textOnDarkMuted,
                        fontFamily: 'Amiri',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecorderSection(
    SurahMeta currentSurah,
    List<AyahModel> selectedAyahs,
  ) {
    return Column(
      children: [
        GestureDetector(
          onTap: _isAnalyzing
              ? null
              : () => _toggleRecording(currentSurah, selectedAyahs),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isAnalyzing
                  ? AppColors.navyLight
                  : (_isRecording ? Colors.redAccent : AppColors.gold),
              boxShadow: [
                BoxShadow(
                  color: (_isRecording ? Colors.redAccent : AppColors.gold)
                      .withValues(alpha: 0.35),
                  blurRadius: _isRecording ? 28 : 16,
                  spreadRadius: _isRecording ? 6 : 2,
                ),
              ],
            ),
            child: _isAnalyzing
                ? const Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(
                      color: AppColors.gold,
                      strokeWidth: 3,
                    ),
                  )
                : Icon(
                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                    color: AppColors.navy,
                    size: 50,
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
            color: _isRecording ? Colors.redAccent : AppColors.textOnDark,
            fontFamily: 'Amiri',
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: () =>
              setState(() => _showTextFallback = !_showTextFallback),
          icon: const Icon(Icons.edit_note, color: AppColors.gold, size: 18),
          label: Text(
            _showTextFallback
                ? 'إخفاء الإدخال النصي'
                : 'أو اختبر التسميع بالكتابة / الإملاء الصوتي',
            style: const TextStyle(
              color: AppColors.goldLight,
              fontFamily: 'Amiri',
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextFallbackCard(
    SurahMeta currentSurah,
    List<AyahModel> selectedAyahs,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'التسميع النصي (أو الإملاء الصوتي)',
            style: TextStyle(
              color: AppColors.gold,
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
            style: const TextStyle(
              color: AppColors.textOnDark,
              fontFamily: 'Amiri',
              fontSize: 18,
            ),
            decoration: InputDecoration(
              hintText: 'اكتب أو الصق ما حفظته من الآيات هنا...',
              hintStyle: const TextStyle(
                color: AppColors.textOnDarkMuted,
                fontFamily: 'Amiri',
              ),
              filled: true,
              fillColor: AppColors.navy,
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
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.navy,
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

  Widget _buildStatusBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.goldMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textOnDark,
                fontFamily: 'Amiri',
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiffResultCard(RecitationDiffResult result) {
    final badgeColor = result.accuracy >= 90
        ? AppColors.success
        : (result.accuracy >= 70 ? AppColors.warning : AppColors.error);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: badgeColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor),
                ),
                child: Text(
                  'الدقة ${result.accuracy.toStringAsFixed(0)}%',
                  style: TextStyle(
                    color: badgeColor,
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'صحيح: ${result.correctCount} • خطأ: ${result.wrongCount} • ناقص: ${result.missingCount}',
                  style: const TextStyle(
                    color: AppColors.textOnDarkMuted,
                    fontFamily: 'Amiri',
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: AppColors.goldMuted, height: 20),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            textDirection: TextDirection.rtl,
            children: result.words.map(_buildDiffWordChip).toList(),
          ),
          if (_transcriptText != null && _transcriptText!.isNotEmpty) ...[
            const Divider(color: AppColors.goldMuted, height: 22),
            Text(
              'النص المستخرج: $_transcriptText',
              style: const TextStyle(
                color: AppColors.textOnDarkMuted,
                fontFamily: 'Amiri',
                fontSize: 14,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDiffWordChip(RecitationDiffWord word) {
    switch (word.status) {
      case RecitationWordStatus.correct:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            word.expected,
            style: const TextStyle(
              color: Color(0xFF81C784),
              fontFamily: 'Amiri',
              fontSize: 20,
            ),
          ),
        );
      case RecitationWordStatus.wrong:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.error.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                word.expected,
                style: const TextStyle(
                  color: AppColors.textOnDark,
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '(${word.recited})',
                style: const TextStyle(
                  color: Color(0xFFFF8A80),
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ],
          ),
        );
      case RecitationWordStatus.missing:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.6)),
          ),
          child: Text(
            word.expected,
            style: const TextStyle(
              color: Colors.orangeAccent,
              fontFamily: 'Amiri',
              fontSize: 20,
              decoration: TextDecoration.underline,
            ),
          ),
        );
      case RecitationWordStatus.extra:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.grey.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            word.recited,
            style: const TextStyle(
              color: AppColors.textOnDarkMuted,
              fontFamily: 'Amiri',
              fontSize: 17,
              decoration: TextDecoration.lineThrough,
            ),
          ),
        );
    }
  }

  Widget _buildTajweedCard(String feedback) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.gold, size: 20),
              SizedBox(width: 8),
              Text(
                'ملاحظات التجويد والحفظ',
                style: TextStyle(
                  color: AppColors.gold,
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
            style: const TextStyle(
              color: AppColors.textOnDark,
              fontFamily: 'Amiri',
              fontSize: 16,
              height: 1.7,
            ),
          ),
        ],
      ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.goldMuted),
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
            style: const TextStyle(
              color: AppColors.textOnDarkMuted,
              fontFamily: 'Amiri',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
