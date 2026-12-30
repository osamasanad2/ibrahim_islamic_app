import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/ai/ai_config_providers.dart';
import '../../core/providers/mushaf_style_provider.dart';
import '../../core/storage/local_storage.dart';
import 'recitation_ai_service.dart';
import 'recitation_diff_service.dart';

enum _WordRevealState {
  hidden,
  hint,
  correct,
  wrong,
  missing,
}

class _PageWord {
  final int index;
  final String text;
  final int surahNumber;
  final int ayahNumber;
  final bool isLastInAyah;

  const _PageWord({
    required this.index,
    required this.text,
    required this.surahNumber,
    required this.ayahNumber,
    required this.isLastInAyah,
  });
}

class QuranRecitationScreen extends ConsumerStatefulWidget {
  final int initialSurahNumber;

  const QuranRecitationScreen({
    super.key,
    this.initialSurahNumber = 0,
  });

  @override
  ConsumerState<QuranRecitationScreen> createState() =>
      _QuranRecitationScreenState();
}

class _QuranRecitationScreenState extends ConsumerState<QuranRecitationScreen> {
  static const String _lastPageStorageKey = 'tarteel_last_page';
  static const Color _tarteelGreen = Color(0xFF22C55E);
  static const Color _tarteelCyan = Color(0xFF38BDF8);
  static const Color _tarteelRed = Color(0xFFEF4444);

  final _storage = LocalStorage();
  final _recorder = AudioRecorder();
  final _textController = TextEditingController();

  late final PageController _pageController;
  int _currentPage = 1;

  /// Tarteel-style hide mode: hidden by default.
  bool _hideMode = true;

  /// Cached ayahs per Mushaf page (1..604).
  final Map<int, List<Ayah>> _pageCache = {};

  /// Per-page cumulative word reveal states.
  final Map<int, Map<int, _WordRevealState>> _pageWordStates = {};

  /// Per-page wrong recited word text map.
  final Map<int, Map<int, String>> _pageWrongRecited = {};

  /// Per-page most recently revealed word index (highlighted in cyan).
  final Map<int, int?> _pageLastRevealed = {};

  bool _isRecording = false;
  bool _isAnalyzing = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _timer;
  String? _activeRecordingPath;

  String? _tajweedFeedback;
  String? _transcriptText;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final savedPage = int.tryParse(
          _storage.getString(_lastPageStorageKey, defaultValue: '1'),
        ) ??
        1;
    if (widget.initialSurahNumber >= 1 && widget.initialSurahNumber <= 114) {
      _currentPage = Quran.surah(widget.initialSurahNumber).startPage;
    } else {
      _currentPage = savedPage.clamp(1, 604);
    }
    _pageController = PageController(initialPage: _currentPage - 1);
    _loadPage(_currentPage);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _pageController.dispose();
    _textController.dispose();
    super.dispose();
  }

  Map<int, _WordRevealState> _wordStatesFor(int page) =>
      _pageWordStates.putIfAbsent(page, () => {});

  Map<int, String> _wrongRecitedFor(int page) =>
      _pageWrongRecited.putIfAbsent(page, () => {});

  Future<List<Ayah>> _loadPage(int page) async {
    final cached = _pageCache[page];
    if (cached != null) return cached;
    final ayahs = await Quran.page(page);
    _pageCache[page] = ayahs;
    if (mounted) setState(() {});
    return ayahs;
  }

  void _onPageChanged(int index) {
    final page = (index + 1).clamp(1, 604);
    setState(() {
      _currentPage = page;
      _statusMessage = null;
    });
    _storage.saveString(_lastPageStorageKey, '$page');
    _loadPage(page);
  }

  void _jumpToPage(int page) {
    final target = page.clamp(1, 604);
    _pageController.jumpToPage(target - 1);
    _onPageChanged(target - 1);
  }

  void _resetCurrentPage() {
    setState(() {
      _pageWordStates.remove(_currentPage);
      _pageWrongRecited.remove(_currentPage);
      _pageLastRevealed.remove(_currentPage);
      _tajweedFeedback = null;
      _transcriptText = null;
      _statusMessage = null;
      _hideMode = true;
    });
  }

  int _juzForPage(int page) => ((page - 1) ~/ 20 + 1).clamp(1, 30);

  String _surahNameForPage(int page) {
    final ayahs = _pageCache[page];
    if (ayahs != null && ayahs.isNotEmpty) {
      return Quran.surah(ayahs.first.surah).nameArabic;
    }
    Surah current = Quran.surahs.first;
    for (final s in Quran.surahs) {
      if (s.startPage <= page) {
        current = s;
      } else {
        break;
      }
    }
    return current.nameArabic;
  }

  String _toArabicDigits(int number) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((ch) => digits[int.parse(ch)])
        .join();
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  List<_PageWord> _buildPageWords(List<Ayah> ayahs) {
    final result = <_PageWord>[];
    var idx = 0;
    for (final ayah in ayahs) {
      final words = RecitationDiffService.extractWords(ayah.text);
      for (var i = 0; i < words.length; i++) {
        result.add(
          _PageWord(
            index: idx++,
            text: words[i],
            surahNumber: ayah.surah,
            ayahNumber: ayah.number,
            isLastInAyah: i == words.length - 1,
          ),
        );
      }
    }
    return result;
  }

  int _currentMistakeCount() {
    final states = _pageWordStates[_currentPage];
    if (states == null) return 0;
    return states.values
        .where(
          (s) => s == _WordRevealState.wrong || s == _WordRevealState.missing,
        )
        .length;
  }

  void _revealNextWord() async {
    final ayahs = await _loadPage(_currentPage);
    final words = _buildPageWords(ayahs);
    if (words.isEmpty) return;
    final states = _wordStatesFor(_currentPage);
    for (final w in words) {
      final st = states[w.index] ?? _WordRevealState.hidden;
      if (st == _WordRevealState.hidden) {
        setState(() {
          states[w.index] = _WordRevealState.hint;
          _pageLastRevealed[_currentPage] = w.index;
        });
        return;
      }
    }
  }

  void _revealNextAyah() async {
    final ayahs = await _loadPage(_currentPage);
    final words = _buildPageWords(ayahs);
    if (words.isEmpty) return;
    final states = _wordStatesFor(_currentPage);

    int? targetSurah;
    int? targetAyah;
    for (final w in words) {
      final st = states[w.index] ?? _WordRevealState.hidden;
      if (st == _WordRevealState.hidden) {
        targetSurah = w.surahNumber;
        targetAyah = w.ayahNumber;
        break;
      }
    }
    if (targetSurah == null || targetAyah == null) return;

    int? lastIdx;
    setState(() {
      for (final w in words) {
        if (w.surahNumber == targetSurah && w.ayahNumber == targetAyah) {
          final st = states[w.index] ?? _WordRevealState.hidden;
          if (st == _WordRevealState.hidden) {
            states[w.index] = _WordRevealState.hint;
            lastIdx = w.index;
          }
        }
      }
      if (lastIdx != null) {
        _pageLastRevealed[_currentPage] = lastIdx;
      }
    });
  }

  void _applyDiffCumulatively(int page, RecitationDiffResult diff) {
    final states = _wordStatesFor(page);
    final wrongMap = _wrongRecitedFor(page);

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

    int? latestCorrectOrTouched;
    for (final (idx, w) in indexed) {
      if (idx < firstTouched || idx > lastTouched) continue;
      final existing = states[idx];
      switch (w.status) {
        case RecitationWordStatus.correct:
          states[idx] = _WordRevealState.correct;
          wrongMap.remove(idx);
          latestCorrectOrTouched = idx;
          break;
        case RecitationWordStatus.wrong:
          if (existing != _WordRevealState.correct) {
            states[idx] = _WordRevealState.wrong;
            wrongMap[idx] = w.recited;
            latestCorrectOrTouched = idx;
          }
          break;
        case RecitationWordStatus.missing:
          if (existing == null || existing == _WordRevealState.hidden) {
            states[idx] = _WordRevealState.missing;
          }
          break;
        case RecitationWordStatus.extra:
          break;
      }
    }

    if (latestCorrectOrTouched != null) {
      _pageLastRevealed[page] = latestCorrectOrTouched;
    }
  }

  // ── Audio Recording & AI Evaluation ────────────────────────
  Future<void> _toggleRecording() async {
    if (_isAnalyzing) return;
    if (_isRecording) {
      await _stopAndEvaluateRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        setState(() {
          _statusMessage = 'يرجى السماح بصلاحية الميكروفون للتسميع الصوتي.';
        });
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final path =
          '${tempDir.path}/tarteel_p${_currentPage}_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );

      _timer?.cancel();
      setState(() {
        _isRecording = true;
        _activeRecordingPath = path;
        _recordingDuration = Duration.zero;
        _statusMessage = null;
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          _recordingDuration += const Duration(seconds: 1);
        });
      });
    } catch (e) {
      setState(() {
        _isRecording = false;
        _statusMessage = 'تعذر بدء التسجيل: $e';
      });
    }
  }

  Future<void> _stopAndEvaluateRecording() async {
    _timer?.cancel();
    final page = _currentPage;

    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {
      path = _activeRecordingPath;
    }

    setState(() {
      _isRecording = false;
      _isAnalyzing = true;
      _statusMessage = 'جاري تحليل التلاوة...';
    });

    try {
      if (path == null || !File(path).existsSync()) {
        throw Exception('لم يتم العثور على ملف التسجيل الصوتي.');
      }

      final audioBytes = await File(path).readAsBytes();
      if (audioBytes.length < 256) {
        throw Exception('التسجيل الصوتي قصير جداً.');
      }

      final geminiKey = RecitationAiService.resolveGeminiApiKey();
      if (geminiKey.isEmpty) {
        throw Exception(
          'مفتاح Gemini غير مهيأ. يمكنك استخدام التسميع النصي من نافذة الأخطاء.',
        );
      }

      final ayahs = await _loadPage(page);
      final expectedText = ayahs.map((a) => a.text.trim()).join(' ');
      final surahName = _surahNameForPage(page);

      final aiService = ref.read(recitationAiServiceProvider);
      final evaluation = await aiService.evaluateAudio(
        audioBytes: audioBytes,
        mimeType: 'audio/mp4',
        expectedText: expectedText,
        surahName: surahName,
        geminiApiKey: geminiKey,
      );

      final diff = RecitationDiffService.compare(
        expectedText,
        evaluation.transcript,
      );

      if (!mounted) return;
      setState(() {
        _applyDiffCumulatively(page, diff);
        _transcriptText = evaluation.transcript;
        _tajweedFeedback = evaluation.tajweedFeedback;
        _isAnalyzing = false;
        _statusMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (path != null) {
        try {
          final f = File(path);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
    }
  }

  Future<void> _evaluateTextRecitation(String recitedText) async {
    final trimmed = recitedText.trim();
    if (trimmed.isEmpty) return;

    final page = _currentPage;
    setState(() {
      _isAnalyzing = true;
      _statusMessage = 'جاري مقارنة النص...';
    });

    try {
      final ayahs = await _loadPage(page);
      final expectedText = ayahs.map((a) => a.text.trim()).join(' ');
      final diff = RecitationDiffService.compare(expectedText, trimmed);

      final providerId = ref.read(selectedAiProviderId);
      final model = ref.read(selectedAiModel);
      final apiKey = ref.read(effectiveApiKeyProvider);

      final feedback =
          await ref.read(recitationAiServiceProvider).getTextTajweedFeedback(
                providerId: providerId,
                model: model,
                apiKey: apiKey,
                expectedText: expectedText,
                recitedText: trimmed,
                surahName: _surahNameForPage(page),
                accuracy: diff.accuracy,
              );

      if (!mounted) return;
      setState(() {
        _applyDiffCumulatively(page, diff);
        _transcriptText = trimmed;
        _tajweedFeedback = feedback;
        _isAnalyzing = false;
        _statusMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusMessage = 'تعذر تحليل النص: $e';
      });
    }
  }

  // ── Bottom Sheets ──────────────────────────────────────────
  void _showSurahPageIndexSheet() {
    final searchCtrl = TextEditingController();
    final pageCtrl = TextEditingController(text: '$_currentPage');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final query = searchCtrl.text.trim();
            final filtered = Quran.surahs.where((s) {
              if (query.isEmpty) return true;
              return s.nameArabic.contains(query) ||
                  s.nameEnglish.toLowerCase().contains(query.toLowerCase()) ||
                  '${s.number}' == query;
            }).toList();

            final theme = Theme.of(ctx);
            final onSurface = theme.colorScheme.onSurface;

            return Directionality(
              textDirection: TextDirection.rtl,
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.78,
                minChildSize: 0.45,
                maxChildSize: 0.92,
                builder: (_, scrollCtrl) {
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      MediaQuery.of(ctx).viewInsets.bottom + 16,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: onSurface.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'فهرس السور والصفحات',
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: onSurface,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: pageCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: onSurface,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  hintText: '1-604',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onSubmitted: (v) {
                                  final p = int.tryParse(v.trim());
                                  if (p != null && p >= 1 && p <= 604) {
                                    Navigator.pop(ctx);
                                    _jumpToPage(p);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _tarteelGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () {
                                final p = int.tryParse(pageCtrl.text.trim());
                                if (p != null && p >= 1 && p <= 604) {
                                  Navigator.pop(ctx);
                                  _jumpToPage(p);
                                }
                              },
                              child: const Text('انتقال'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: searchCtrl,
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            hintText: 'ابحث عن سورة...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            isDense: true,
                            filled: true,
                            fillColor: onSurface.withValues(alpha: 0.06),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView.separated(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              color: onSurface.withValues(alpha: 0.08),
                            ),
                            itemBuilder: (_, i) {
                              final s = filtered[i];
                              final isCurrent = _currentPage >= s.startPage &&
                                  _currentPage <= s.endPage;
                              return ListTile(
                                dense: true,
                                selected: isCurrent,
                                selectedTileColor:
                                    _tarteelGreen.withValues(alpha: 0.12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                leading: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: isCurrent
                                      ? _tarteelGreen
                                      : onSurface.withValues(alpha: 0.1),
                                  child: Text(
                                    '${s.number}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          isCurrent ? Colors.white : onSurface,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  'سورة ${s.nameArabic}',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: onSurface,
                                  ),
                                ),
                                subtitle: Text(
                                  '${s.ayahCount} آية • صفحة ${s.startPage}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: onSurface.withValues(alpha: 0.65),
                                  ),
                                ),
                                trailing: Text(
                                  'ص ${_toArabicDigits(s.startPage)}',
                                  style: const TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 15,
                                    color: _tarteelGreen,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _jumpToPage(s.startPage);
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  void _showMistakesAndFeedbackSheet() {
    final ayahs = _pageCache[_currentPage] ?? const <Ayah>[];
    final words = _buildPageWords(ayahs);
    final states = _wordStatesFor(_currentPage);
    final wrongMap = _wrongRecitedFor(_currentPage);

    final mistakes = <({String expected, String? recited, bool isMissing})>[];
    for (final w in words) {
      final st = states[w.index];
      if (st == _WordRevealState.wrong) {
        mistakes.add((
          expected: w.text,
          recited: wrongMap[w.index],
          isMissing: false,
        ));
      } else if (st == _WordRevealState.missing) {
        mistakes.add((
          expected: w.text,
          recited: null,
          isMissing: true,
        ));
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final onSurface = theme.colorScheme.onSurface;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: onSurface.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.fact_check_rounded, color: _tarteelRed),
                      const SizedBox(width: 8),
                      Text(
                        'الأخطاء والملاحظات (${mistakes.length})',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (mistakes.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _tarteelGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'لا توجد أخطاء مسجلة في هذه الصفحة حتى الآن.',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 16,
                          color: onSurface,
                        ),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: mistakes.map((m) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _tarteelRed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _tarteelRed.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            m.isMissing
                                ? 'ناقصة: ${m.expected}'
                                : '${m.expected} ← (${m.recited ?? ""})',
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 16,
                              color: _tarteelRed,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  if (_tajweedFeedback != null &&
                      _tajweedFeedback!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'ملاحظات التجويد والحفظ:',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _tarteelCyan,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: onSurface.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _tajweedFeedback!,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 16,
                          height: 1.7,
                          color: onSurface,
                        ),
                      ),
                    ),
                  ],
                  if (_transcriptText != null &&
                      _transcriptText!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'النص المسموع:',
                      style: TextStyle(
                        fontSize: 13,
                        color: onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _transcriptText!,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        color: onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Divider(color: onSurface.withValues(alpha: 0.12)),
                  const SizedBox(height: 8),
                  Text(
                    'تسميع نصي سريع (للاختبار أو بدون ميكروفون):',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: onSurface.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          maxLines: 2,
                          minLines: 1,
                          decoration: InputDecoration(
                            hintText: 'اكتب ما تحفظه من هذه الصفحة...',
                            filled: true,
                            fillColor: onSurface.withValues(alpha: 0.06),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _tarteelGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          final txt = _textController.text;
                          if (txt.trim().isEmpty) return;
                          Navigator.pop(ctx);
                          _textController.clear();
                          _evaluateTextRecitation(txt);
                        },
                        child: const Text('تحقق'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ── UI Build ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = theme.scaffoldBackgroundColor;
    final onSurface = theme.colorScheme.onSurface;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopHeader(onSurface),
              if (_statusMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _statusMessage!.contains('Gemini')
                        ? _showFreeGeminiKeyDialog
                        : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: onSurface.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: _statusMessage!.contains('Gemini')
                            ? Border.all(
                                color: _tarteelGreen.withValues(alpha: 0.45),
                              )
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 14,
                                color: onSurface.withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                          if (_statusMessage!.contains('Gemini')) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _tarteelGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'تفعيل مجاني',
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: 604,
                  reverse: true,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    final pageNumber = index + 1;
                    return _buildMushafPage(pageNumber, onSurface);
                  },
                ),
              ),
              _buildBottomDock(onSurface),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFreeGeminiKeyDialog() async {
    final ctrl = TextEditingController(
      text: RecitationAiService.resolveGeminiApiKey(),
    );
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'تفعيل Gemini المجاني للتسميع الصوتي',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: onSurface,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'يمكنك استخدام Gemini مجاناً 100% بدون بطاقة بنكية:\n'
                '1. افتح Google AI Studio وسجل بحسابك.\n'
                '2. اضغط "Create API key" وانسخ المفتاح.\n'
                '3. الصقه هنا لتفعيل التسميع الصوتي فوراً.',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  height: 1.5,
                  color: onSurface.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final uri = Uri.parse('https://aistudio.google.com/apikey');
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text(
                  'الحصول على مفتاح مجاني من Google AI Studio',
                  style: TextStyle(fontFamily: 'Amiri', fontSize: 14),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                obscureText: true,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  hintText: 'AIzaSy...',
                  labelText: 'مفتاح Gemini API',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _tarteelGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final key = ctrl.text.trim();
                if (key.isEmpty) return;
                await _storage.saveString('ai_key_gemini', key);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                setState(() {
                  _statusMessage = 'تم حفظ مفتاح Gemini بنجاح! اضغط الميكروفون للبدء.';
                });
              },
              child: const Text('حفظ وتفعيل'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  String _toArabicIndic(int number) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((c) => digits[int.tryParse(c) ?? 0])
        .join();
  }

  Widget _buildTopHeader(Color onSurface) {
    final surahName = _surahNameForPage(_currentPage);
    final juz = _juzForPage(_currentPage);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: 'رجوع',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(
              Icons.arrow_forward_ios_rounded,
              size: 20,
              color: onSurface.withValues(alpha: 0.85),
            ),
          ),
          IconButton(
            tooltip: 'فهرس السور والصفحات',
            onPressed: _showSurahPageIndexSheet,
            icon: Icon(
              Icons.menu_rounded,
              color: onSurface.withValues(alpha: 0.85),
            ),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _showSurahPageIndexSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: onSurface.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: onSurface.withValues(alpha: 0.1),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'سُورَةُ $surahName',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: onSurface,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    'صفحة $_currentPage • الجزء $juz',
                    style: TextStyle(
                      fontSize: 11,
                      color: onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'إعادة ضبط الصفحة',
            onPressed: _resetCurrentPage,
            icon: Icon(
              Icons.refresh_rounded,
              color: onSurface.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMushafPage(int pageNumber, Color onSurface) {
    final cached = _pageCache[pageNumber];
    if (cached == null) {
      return FutureBuilder<List<Ayah>>(
        future: _loadPage(pageNumber),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _tarteelGreen),
            );
          }
          return _buildPageCanvas(pageNumber, snapshot.data!, onSurface);
        },
      );
    }
    return _buildPageCanvas(pageNumber, cached, onSurface);
  }

  Widget _buildPageCanvas(int pageNumber, List<Ayah> ayahs, Color onSurface) {
    final cs = Theme.of(context).colorScheme;
    final states = _pageWordStates[pageNumber] ?? const {};
    final lastRevealedIdx = _pageLastRevealed[pageNumber];
    final isOpeningPage = pageNumber == 1 || pageNumber == 2;
    final frameColor = cs.primary.withValues(alpha: 0.42);

    // Group consecutive ayahs into sections split whenever ayah.number == 1.
    final sections = <({int surahNumber, bool startsSurah, List<Ayah> ayahs})>[];
    for (final ayah in ayahs) {
      if (sections.isEmpty || ayah.number == 1) {
        sections.add((
          surahNumber: ayah.surah,
          startsSurah: ayah.number == 1,
          ayahs: [ayah],
        ));
      } else {
        sections.last.ayahs.add(ayah);
      }
    }

    var globalWordIdx = 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
      child: Container(
        // Outer Madinah Mushaf ornamental border
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: frameColor, width: 1.8),
        ),
        child: Container(
          // Inner Madinah Mushaf fine border
          padding: EdgeInsets.symmetric(
            horizontal: isOpeningPage ? 16 : 12,
            vertical: isOpeningPage ? 22 : 14,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: cs.primary.withValues(alpha: 0.22),
              width: 1,
            ),
            color: cs.surface.withValues(alpha: 0.35),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final section in sections) ...[
                if (section.startsSurah)
                  _buildSurahHeader(section.surahNumber, onSurface),
                Wrap(
                  alignment: isOpeningPage
                      ? WrapAlignment.center
                      : WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: isOpeningPage ? 10 : 6,
                  spacing: isOpeningPage ? 8 : 5,
                  children: [
                    for (final ayah in section.ayahs) ...[
                      ...() {
                        final words =
                            RecitationDiffService.extractWords(ayah.text);
                        final widgets = <Widget>[];
                        for (final word in words) {
                          final idx = globalWordIdx++;
                          final st = states[idx] ?? _WordRevealState.hidden;
                          widgets.add(
                            _buildWordChip(
                              pageNumber: pageNumber,
                              wordIndex: idx,
                              text: word,
                              state: st,
                              isLastRevealed: lastRevealedIdx == idx,
                              onSurface: onSurface,
                            ),
                          );
                        }
                        widgets.add(
                          _buildAyahRosette(ayah.number, onSurface),
                        );
                        return widgets;
                      }(),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
              ],
              // Classic Madinah Mushaf page number footer
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _toArabicIndic(pageNumber),
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurahHeader(int surahNumber, Color onSurface) {
    final cs = Theme.of(context).colorScheme;
    final surah = Quran.surah(surahNumber);
    final showBismillah = surahNumber != 1 && surahNumber != 9;

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  cs.primary.withValues(alpha: 0.08),
                  cs.primary.withValues(alpha: 0.22),
                  cs.primary.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: cs.primary.withValues(alpha: 0.45),
                width: 1.4,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'آياتها ${_toArabicIndic(surah.ayahCount)}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 12,
                    color: onSurface.withValues(alpha: 0.75),
                  ),
                ),
                Text(
                  'سُورَةُ ${surah.nameArabic}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: onSurface,
                  ),
                ),
                Text(
                  'ترتيبها ${_toArabicIndic(surah.number)}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 12,
                    color: onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          if (showBismillah) ...[
            const SizedBox(height: 10),
            Text(
              'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: ref.watch(mushafStyleProvider).fontFamily,
                fontSize: 22,
                height: 1.85,
                color: onSurface.withValues(alpha: 0.92),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWordChip({
    required int pageNumber,
    required int wordIndex,
    required String text,
    required _WordRevealState state,
    required bool isLastRevealed,
    required Color onSurface,
  }) {
    final mushafEdition = ref.watch(mushafStyleProvider);
    final isHidden = _hideMode && state == _WordRevealState.hidden;
    final isWrongOrMissing =
        state == _WordRevealState.wrong || state == _WordRevealState.missing;

    Color textColor;
    BoxDecoration? decoration;

    if (isHidden) {
      textColor = Colors.transparent;
      decoration = BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: onSurface.withValues(alpha: 0.14),
            width: 1,
          ),
        ),
      );
    } else if (isWrongOrMissing) {
      textColor = _tarteelRed;
      decoration = BoxDecoration(
        color: _tarteelRed.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      );
    } else if (state == _WordRevealState.correct) {
      textColor = _tarteelGreen;
      decoration = BoxDecoration(
        color: _tarteelGreen.withValues(alpha: isLastRevealed ? 0.20 : 0.08),
        borderRadius: BorderRadius.circular(6),
      );
    } else if (isLastRevealed) {
      textColor = _tarteelCyan;
      decoration = BoxDecoration(
        color: _tarteelCyan.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      );
    } else {
      textColor = onSurface;
    }

    return GestureDetector(
      onTap: isHidden
          ? () {
              setState(() {
                _wordStatesFor(pageNumber)[wordIndex] = _WordRevealState.hint;
                _pageLastRevealed[pageNumber] = wordIndex;
              });
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        decoration: decoration,
        child: Text(
          text,
          style: TextStyle(
            fontFamily: mushafEdition.fontFamily,
            fontSize: 23 + mushafEdition.fontSizeDelta,
            height: mushafEdition.lineHeight,
            color: textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildAyahRosette(int ayahNumber, Color onSurface) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        '﴿${_toArabicDigits(ayahNumber)}﴾',
        style: TextStyle(
          fontFamily: 'Amiri',
          fontSize: 19,
          height: 2.1,
          color: _tarteelGreen.withValues(alpha: 0.9),
        ),
      ),
    );
  }

  Widget _buildBottomDock(Color onSurface) {
    final mistakes = _currentMistakeCount();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92),
        border: Border(
          top: BorderSide(color: onSurface.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isRecording || _isAnalyzing) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: (_isRecording ? _tarteelRed : _tarteelCyan)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _isRecording ? _tarteelRed : _tarteelCyan,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isRecording
                        ? _formatDuration(_recordingDuration)
                        : 'جاري التحليل...',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: _isRecording ? _tarteelRed : _tarteelCyan,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Mistakes & AI feedback pill
              _buildDockPill(
                onSurface: onSurface,
                label: 'الأخطاء ($mistakes)',
                icon: Icons.error_outline_rounded,
                accent: mistakes > 0 ? _tarteelRed : null,
                onTap: _showMistakesAndFeedbackSheet,
              ),
              // Hide/Show Eye toggle
              _buildDockIconPill(
                onSurface: onSurface,
                tooltip: _hideMode ? 'إظهار الآيات' : 'إخفاء الآيات',
                icon: _hideMode
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                active: !_hideMode,
                onTap: () => setState(() => _hideMode = !_hideMode),
              ),
              // Big glowing Emerald Green Mic / Stop button
              GestureDetector(
                onTap: _toggleRecording,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isRecording ? _tarteelRed : _tarteelGreen,
                    boxShadow: [
                      BoxShadow(
                        color: (_isRecording ? _tarteelRed : _tarteelGreen)
                            .withValues(alpha: 0.45),
                        blurRadius: _isRecording ? 22 : 16,
                        spreadRadius: _isRecording ? 3 : 1,
                      ),
                    ],
                  ),
                  child: _isAnalyzing
                      ? const Padding(
                          padding: EdgeInsets.all(18),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                ),
              ),
              // Reveal next word (<)
              _buildDockTextPill(
                onSurface: onSurface,
                tooltip: 'كشف كلمة',
                text: '<',
                onTap: _revealNextWord,
              ),
              // Reveal next ayah (<<)
              _buildDockTextPill(
                onSurface: onSurface,
                tooltip: 'كشف آية',
                text: '<<',
                onTap: _revealNextAyah,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDockPill({
    required Color onSurface,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    Color? accent,
  }) {
    final fg = accent ?? onSurface.withValues(alpha: 0.85);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: (accent ?? onSurface).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDockIconPill({
    required Color onSurface,
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: active
                ? _tarteelGreen.withValues(alpha: 0.16)
                : onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            icon,
            size: 20,
            color: active ? _tarteelGreen : onSurface.withValues(alpha: 0.85),
          ),
        ),
      ),
    );
  }

  Widget _buildDockTextPill({
    required Color onSurface,
    required String tooltip,
    required String text,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: onSurface.withValues(alpha: 0.9),
            ),
          ),
        ),
      ),
    );
  }
}
