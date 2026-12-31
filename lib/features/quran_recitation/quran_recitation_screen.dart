import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:quran_mushaf/quran_mushaf.dart';
import 'package:record/record.dart';

import '../../core/asr/offline_asr_model.dart';
import '../../core/asr/offline_asr_session.dart';
import '../../core/providers/mushaf_style_provider.dart';
import '../../core/storage/local_storage.dart';
import '../../core/utils/audio_focus.dart';
import '../../core/widgets/printed_mushaf_page.dart';
import 'alignment/recitation_alignment_engine.dart';
import 'recitation_ai_service.dart';
import 'recitation_diff_service.dart';

enum _WordRevealState {
  hidden,
  hint,
  correct,
  wrong,
  missing,

  /// خطأ/نقص مؤقت بانتظار تأكيد مرساتين: كهرماني بلا تنبيه،
  /// والكلمة المخفية تبقى مخفية تحته.
  provisionalWrong,
  provisionalMissing,

  /// معاينة صحيحة من ذيل التفريغ غير المستقر: خضراء شفافة.
  provisionalCorrect,
}

class _PageWord {
  final int index;
  final String text;
  final int surahNumber;
  final int ayahNumber;

  /// ترتيب الكلمة داخل آيتها (يبدأ من 1) كما في بيانات الطبعة
  /// المطبوعة، وهو عنوانها الدقيق للتظليل وغطاء الإخفاء على الصفحة.
  final int wordInAyah;
  final bool isLastInAyah;

  const _PageWord({
    required this.index,
    required this.text,
    required this.surahNumber,
    required this.ayahNumber,
    required this.wordInAyah,
    required this.isLastInAyah,
  });
}

/// لافتة تفعيل التسميع كلمة بكلمة دون إنترنت، تظهر عند فتح شاشة
/// التسميع قبل تنزيل النموذج مرة واحدة (~153 ميجا). هي المسار
/// الافتراضي الوحيد للتسميع الصوتي؛ لا مفتاح ولا خدمة سحابية.
class RecitationActivationBanner extends StatelessWidget {
  final VoidCallback onActivate;

  const RecitationActivationBanner({super.key, required this.onActivate});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF22C55E).withValues(alpha: 0.55),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'فعّل التسميع كلمة بكلمة دون إنترنت: تنزيل النموذج '
                'مرة واحدة (نحو 153 ميجا) ثم يعمل على جهازك نهائيًا، '
                'وصوتك لا يغادر الجهاز.',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 14,
                  color: onSurface.withValues(alpha: 0.92),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
              ),
              onPressed: onActivate,
              child: const Text('تنزيل وتفعيل'),
            ),
          ],
        ),
      ),
    );
  }
}

class QuranRecitationScreen extends ConsumerStatefulWidget {
  final int initialSurahNumber;

  const QuranRecitationScreen({super.key, this.initialSurahNumber = 0});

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

  /// كلمات كل صفحة كما هي في طبعة المدينة المطبوعة نفسها (15 سطرًا):
  /// محرك التسميع والتظليل وأغطية الإخفاء كلها على الكلمات ذاتها
  /// المعروضة، فلا انحراف بين النص المتوقع والصفحة المرسومة.
  final Map<int, List<_PageWord>> _printedWordsCache = {};

  /// تخطيط كل صفحة مطبوعة بعد رسمها (صناديق الكلمات الحقيقية).
  final Map<int, MushafKhattPageController> _pageControllers = {};

  /// عرض التخطيط الجاهز لكل صفحة، حتى لا نعيد البناء بلا تغيّر.
  final Map<int, double> _layoutReadyWidth = {};

  /// Per-page cumulative word reveal states.
  final Map<int, Map<int, _WordRevealState>> _pageWordStates = {};

  /// Per-page wrong recited word text map.
  final Map<int, Map<int, String>> _pageWrongRecited = {};

  /// Per-page most recently revealed word index (highlighted in cyan).
  final Map<int, int?> _pageLastRevealed = {};

  bool _isRecording = false;
  bool _isAnalyzing = false;
  bool _isPaused = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _timer;

  // ── Offline Tarteel-like recitation (on-device ASR) ────────
  final _asrModel = OfflineAsrModel();
  OfflineAsrSession? _liveSession;
  StreamSubscription<String>? _partialsSub;
  RecitationAlignmentEngine? _engine;
  int _enginePage = 0;
  bool? _modelReady;
  double? _downloadProgress;
  bool _alertVibration = true;
  bool _alertSound = false;
  bool _strictMode = false;
  DateTime? _lastPartialAt;
  DateTime? _lastAlertAt;

  /// التنبيه مرة واحدة لكل مجموعة أخطاء متصلة، ويُعاد تسليحه
  /// بعد كلمة صحيحة، مع تهدئة 2.5 ثانية بين تنبيهين.
  bool _alertArmed = true;
  int _longPauses = 0;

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
    _alertVibration =
        _storage.getString('tarteel_alert_vibration', defaultValue: '1') == '1';
    _alertSound =
        _storage.getString('tarteel_alert_sound', defaultValue: '0') == '1';
    _strictMode =
        _storage.getString('tarteel_strict', defaultValue: '0') == '1';
    _asrModel.isDownloaded().then((ready) {
      if (mounted) setState(() => _modelReady = ready);
    });
    _loadPage(_currentPage);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _partialsSub?.cancel();
    _liveSession?.stop();
    AudioFocus().releaseExclusive('recitation');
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
    if (cached != null && _printedWordsCache.containsKey(page)) {
      return cached;
    }
    final ayahs = cached ?? await Quran.page(page);
    _pageCache[page] = ayahs;
    if (!_printedWordsCache.containsKey(page)) {
      try {
        final data = await MadinaPageData.instance();
        final printed = data.page(page.clamp(1, 604));
        final flat = <(MadinaLine, MadinaWordSpan)>[
          for (final line in printed.lines)
            for (final span in line.words) (line, span),
        ];
        final words = <_PageWord>[
          for (var i = 0; i < flat.length; i++)
            _PageWord(
              index: i,
              text: flat[i].$1.text.substring(flat[i].$2.start, flat[i].$2.end),
              surahNumber: flat[i].$2.surah,
              ayahNumber: flat[i].$2.ayah,
              wordInAyah: flat[i].$2.word,
              isLastInAyah: i + 1 >= flat.length ||
                  flat[i + 1].$2.surah != flat[i].$2.surah ||
                  flat[i + 1].$2.ayah != flat[i].$2.ayah,
            ),
        ];
        if (words.isNotEmpty) _printedWordsCache[page] = words;
      } catch (_) {
        // بيانات الطبعة غير متاحة: نعود لكلمات نص الصفحة المعتادة.
      }
    }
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

  int _juzForPage(int page) => juzHizbForPage(page).juz;

  /// اسم سورة ترويسة الصفحة المطبوعة نفسها حتى لا تختلف الشاشة
  /// عن الإطار المرسوم.
  String _surahNameForPage(int page) =>
      PrintedMushafPage.surahNameForPage(page);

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

  /// كلمات الصفحة بترتيب القراءة: من بيانات الطبعة المطبوعة إن
  /// حُمّلت (وهي المعروضة فعلًا)، وإلا من نص آيات الصفحة احتياطًا.
  List<_PageWord> _buildPageWords(int page, List<Ayah> ayahs) {
    final printed = _printedWordsCache[page];
    if (printed != null && printed.isNotEmpty) return printed;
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
            wordInAyah: i + 1,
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
    final words = _buildPageWords(_currentPage, ayahs);
    if (words.isEmpty) return;
    final states = _wordStatesFor(_currentPage);
    for (final w in words) {
      final st = states[w.index] ?? _WordRevealState.hidden;
      if (st == _WordRevealState.hidden) {
        if (_isRecording && _enginePage == _currentPage) {
          _engine?.markHint(w.index);
        }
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
    final words = _buildPageWords(_currentPage, ayahs);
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
      await _stopOfflineRecitation();
    } else {
      await _startOfflineRecitation();
    }
  }

  /// بدء تسميع لحظي دون إنترنت: ميكروفون PCM ← نموذج ترتيل على
  /// الجهاز ← محاذاة محلية. النص المتوقع لا يصل إلى النموذج أبدًا
  /// (لا initialPrompt ولا سياق) حتى يكون القياس صادقًا.
  Future<void> _startOfflineRecitation() async {
    try {
      // التفعيل أولًا: إن لم يُنزَّل النموذج بعد يظهر حوار التنزيل
      // مرة واحدة، وبعد نجاحه يبدأ التسميع المحلي مباشرة دون أن
      // يحتاج المستخدم ضغطة ثانية. لا مسار سحابي هنا إطلاقًا.
      if (!await _asrModel.isDownloaded()) {
        if (!mounted) return;
        final downloaded = await _showModelDownloadDialog();
        if (!downloaded || !mounted) return;
      }
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        setState(() {
          _statusMessage = 'يرجى السماح بصلاحية الميكروفون للتسميع الصوتي.';
        });
        return;
      }

      final page = _currentPage;
      final ayahs = await _loadPage(page);
      final words = _buildPageWords(page, ayahs);
      final ayahStarts = <int>{
        for (var i = 0; i < words.length; i++)
          if (i == 0 ||
              words[i].surahNumber != words[i - 1].surahNumber ||
              words[i].ayahNumber != words[i - 1].ayahNumber)
            i,
      };
      final engine = RecitationAlignmentEngine(
        words.map((w) => w.text).toList(),
        tolerant: !_strictMode,
        ayahStarts: ayahStarts,
      );
      // استئناف من حالات الصفحة الحالية إن وجدت.
      final states = _wordStatesFor(page);
      final wrongMap = _wrongRecitedFor(page);
      var firstPending = words.length;
      for (final w in words) {
        var st = states[w.index];
        // المؤقت من جلسة سابقة لا يُورَّث: يعود مخفيًا معلّقًا.
        if (st == _WordRevealState.provisionalWrong ||
            st == _WordRevealState.provisionalMissing ||
            st == _WordRevealState.provisionalCorrect) {
          states.remove(w.index);
          st = null;
        }
        if (st == _WordRevealState.correct) {
          engine.states[w.index] = AlignmentWordState.correct;
        } else if (st == _WordRevealState.wrong) {
          engine.states[w.index] = AlignmentWordState.wrong;
          engine.wrongRecited[w.index] = wrongMap[w.index] ?? '';
        } else if (st == _WordRevealState.missing) {
          engine.states[w.index] = AlignmentWordState.missing;
        } else if (st == _WordRevealState.hint) {
          engine.states[w.index] = AlignmentWordState.hint;
        } else if (firstPending == words.length) {
          firstPending = w.index;
        }
      }
      engine.cursor = firstPending;
      _engine = engine;
      _enginePage = page;

      // قفل حصري قبل فتح الميكروفون: يوقف كل المشغلات المسجلة
      // ويرفض أي تشغيل جديد (حتى من إشعار الوسائط) حتى الإنهاء.
      // يبقى أثناء الإيقاف المؤقت، ويُحرَّر عند الإنهاء/الخطأ/الإغلاق.
      final locked = await AudioFocus().claimExclusive('recitation', () async {
        if (_isRecording) await _togglePause();
      });
      if (!locked) {
        setState(() {
          _statusMessage = 'التسميع يعمل بالفعل في مكان آخر.';
        });
        return;
      }
      final pcmStream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          // مصدر التعرف على الصوت أنظف للتفريغ من مصدر الميكروفون
          // الخام على أغلب الأجهزة (يُتحقق A/B على الجهاز)، إلغاء
          // الصدى مفعّل، وكتم الضجيج والكسب التلقائي مطفآن صراحة
          // حتى لا يشوّها حروف التلاوة الهادئة.
          echoCancel: true,
          noiseSuppress: false,
          autoGain: false,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceRecognition,
          ),
        ),
      );
      final session = OfflineAsrSession(_asrModel);
      await session.start(pcmStream);
      _liveSession = session;
      _lastPartialAt = DateTime.now();
      _longPauses = 0;
      _partialsSub = session.partials.listen((text) {
        if (!mounted || _engine == null) return;
        final now = DateTime.now();
        if (!_isPaused &&
            _lastPartialAt != null &&
            now.difference(_lastPartialAt!) > const Duration(seconds: 4)) {
          _longPauses++;
        }
        _lastPartialAt = now;
        final spoken = text
            .trim()
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList();
        final events = _engine!.feedPartialTranscript(spoken);
        final changed = _applyAlignmentEvents(page, events);
        final trimmed = text.trim();
        if (!changed && trimmed == _transcriptText) return;
        setState(() => _transcriptText = trimmed);
      });

      _timer?.cancel();
      setState(() {
        _isRecording = true;
        _isPaused = false;
        _recordingDuration = Duration.zero;
        _statusMessage = 'سمّع الآن… المتابعة على جهازك دون إنترنت';
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _isPaused) return;
        setState(() {
          _recordingDuration += const Duration(seconds: 1);
        });
      });
    } catch (e) {
      AudioFocus().releaseExclusive('recitation');
      try {
        await _recorder.stop();
      } catch (_) {}
      await _partialsSub?.cancel();
      _partialsSub = null;
      await _liveSession?.stop();
      _liveSession = null;
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _statusMessage = 'تعذر بدء التسميع دون إنترنت: $e';
      });
    }
  }

  /// تطبيق أحداث المحاذاة على حالات الصفحة. يعيد هل تغيّر شيء
  /// فعلًا حتى يتخطى المستمع setState عند جزئيات مكررة.
  ///
  /// التنبيه للخطأ/النقص المؤكد فقط، مرة واحدة لكل مجموعة متصلة،
  /// بتهدئة 2.5 ثانية ويُعاد تسليحه بعد كلمة صحيحة. الزائدة صامتة.
  bool _applyAlignmentEvents(int page, List<AlignmentEvent> events) {
    final states = _wordStatesFor(page);
    final wrongMap = _wrongRecitedFor(page);
    var changed = false;
    var confirmedMistake = false;
    var sawCorrect = false;

    void setStateAt(int index, _WordRevealState next) {
      if (states[index] != next) {
        states[index] = next;
        changed = true;
      }
    }

    for (final ev in events) {
      switch (ev.type) {
        case AlignmentEventType.correct:
          setStateAt(ev.index!, _WordRevealState.correct);
          if (wrongMap.remove(ev.index) != null) changed = true;
          if (_pageLastRevealed[page] != ev.index) {
            _pageLastRevealed[page] = ev.index;
            changed = true;
          }
          sawCorrect = true;
          break;
        case AlignmentEventType.wrong:
          if (ev.confirmed) {
            setStateAt(ev.index!, _WordRevealState.wrong);
            wrongMap[ev.index!] = ev.recited;
            _pageLastRevealed[page] = ev.index;
            confirmedMistake = true;
          } else {
            setStateAt(ev.index!, _WordRevealState.provisionalWrong);
          }
          break;
        case AlignmentEventType.missing:
          if (ev.confirmed) {
            setStateAt(ev.index!, _WordRevealState.missing);
            confirmedMistake = true;
          } else {
            setStateAt(ev.index!, _WordRevealState.provisionalMissing);
          }
          break;
        case AlignmentEventType.retracted:
          if (states.remove(ev.index) != null) changed = true;
          if (wrongMap.remove(ev.index) != null) changed = true;
          break;
        case AlignmentEventType.extra:
        case AlignmentEventType.repeated:
        case AlignmentEventType.ignored:
          // صامتة أثناء القراءة: تخفض الدقة (الزائدة) ولا تُزعج.
          break;
      }
    }

    // معاينة صحيحة شفافة من ذيل التفريغ غير المستقر؛ أي معاينة
    // سابقة لم تعد قائمة تُمسح حتى لا تبقى خضراء بلا أساس.
    final preview = _engine?.provisionalCorrectIndex;
    for (final entry in states.entries.toList()) {
      if (entry.value == _WordRevealState.provisionalCorrect &&
          entry.key != preview) {
        states.remove(entry.key);
        changed = true;
      }
    }
    if (preview != null &&
        states[preview] != _WordRevealState.correct &&
        states[preview] != _WordRevealState.provisionalCorrect) {
      states[preview] = _WordRevealState.provisionalCorrect;
      changed = true;
    }

    if (sawCorrect) _alertArmed = true;
    if (confirmedMistake) _gentleMistakeAlert();
    return changed;
  }

  /// تنبيه لطيف مرة واحدة لمجموعة الأخطاء المتصلة: تهدئة 2.5
  /// ثانية، وإعادة تسليح بعد كلمة صحيحة. أثناء التسجيل اهتزاز
  /// فقط حتى لا يدخل صوت التنبيه إلى الميكروفون ويفسد التفريغ.
  void _gentleMistakeAlert() {
    if (!_alertArmed) return;
    _alertArmed = false;
    final now = DateTime.now();
    if (_lastAlertAt != null &&
        now.difference(_lastAlertAt!) < const Duration(milliseconds: 2500)) {
      return;
    }
    _lastAlertAt = now;
    if (_alertVibration) HapticFeedback.lightImpact();
    if (_alertSound && !_isRecording) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> _togglePause() async {
    if (!_isRecording) return;
    try {
      if (_isPaused) {
        await _recorder.resume();
        _liveSession?.resume();
      } else {
        await _recorder.pause();
        // إيقاف مؤقت واعٍ: مؤقت الفك يتوقف ولا تُولَّد ناقصات من
        // الصمت، والقفل الحصري يبقى محتجزًا طوال الإيقاف.
        _liveSession?.pause();
        _engine?.onPause();
      }
      setState(() => _isPaused = !_isPaused);
    } catch (_) {}
  }

  /// إعادة الآية الحالية من أولها دون مسح ما قبلها.
  Future<void> _restartCurrentAyah() async {
    final engine = _engine;
    if (engine == null) return;
    final ayahs = await _loadPage(_enginePage);
    final words = _buildPageWords(_enginePage, ayahs);
    if (words.isEmpty) return;
    final cursor = engine.cursor.clamp(0, words.length - 1);
    final ayah = words[cursor];
    var start = cursor;
    while (start > 0 &&
        words[start - 1].surahNumber == ayah.surahNumber &&
        words[start - 1].ayahNumber == ayah.ayahNumber) {
      start--;
    }
    engine.resetTo(start);
    setState(() {
      final states = _wordStatesFor(_enginePage);
      final wrongMap = _wrongRecitedFor(_enginePage);
      for (var i = start; i < words.length; i++) {
        states.remove(i);
        wrongMap.remove(i);
      }
      _pageLastRevealed[_enginePage] = start > 0 ? start - 1 : null;
    });
  }

  Future<void> _stopOfflineRecitation() async {
    _timer?.cancel();
    final page = _enginePage == 0 ? _currentPage : _enginePage;
    setState(() {
      _isRecording = false;
      _isPaused = false;
      _isAnalyzing = true;
      _statusMessage = 'جاري إنهاء التسميع…';
    });
    try {
      await _recorder.stop();
      final session = _liveSession;
      _liveSession = null;
      String finalText = _transcriptText ?? '';
      if (session != null) {
        finalText = await session.stop().timeout(
              const Duration(seconds: 20),
              onTimeout: () => finalText,
            );
      }
      await _partialsSub?.cancel();
      _partialsSub = null;
      AudioFocus().releaseExclusive('recitation');

      final engine = _engine;
      if (engine != null && finalText.trim().isNotEmpty) {
        final spoken = finalText
            .trim()
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList();
        _applyAlignmentEvents(
          page,
          engine.feedPartialTranscript(spoken, isFinal: true),
        );
      }

      if (!mounted) return;
      final accuracy = engine?.accuracy ?? 0;
      final feedback =
          await ref.read(recitationAiServiceProvider).getTextTajweedFeedback(
                providerId: 'local',
                model: '',
                apiKey: '',
                expectedText: '',
                recitedText: finalText,
                surahName: _surahNameForPage(page),
                accuracy: accuracy,
              );
      if (!mounted) return;
      setState(() {
        _transcriptText = finalText.trim();
        _tajweedFeedback = feedback;
        _isAnalyzing = false;
        _statusMessage = engine == null
            ? null
            : 'انتهى التسميع: دقة ${accuracy.toStringAsFixed(0)}% • '
                'صحيح ${engine.correctCount} • خاطئ ${engine.wrongCount} • '
                'ناقص ${engine.missingCount} • زائد ${engine.extraCount}';
      });
    } catch (e) {
      AudioFocus().releaseExclusive('recitation');
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusMessage = 'تعذر إنهاء التسميع: $e';
      });
    }
  }

  /// تنزيل النموذج مرة واحدة (~153MB) ثم تسميع دون إنترنت نهائيًا.
  /// يعيد true إن أصبح النموذج جاهزًا على الجهاز.
  Future<bool> _showModelDownloadDialog() async {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    var downloaded = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final ready = _modelReady ?? false;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text(
                'التسميع دون إنترنت',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ready
                        ? 'النموذج جاهز على جهازك. التسميع يعمل دون إنترنت، وصوتك لا يغادر الجهاز.'
                        : 'نزّل نموذج التسميع مرة واحدة (نحو 153 ميجا) ثم يعمل التسميع دون إنترنت نهائيًا، وصوتك لا يغادر الجهاز أبدًا.',
                    style: TextStyle(fontFamily: 'Amiri', color: onSurface),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    OfflineAsrModel.attribution,
                    style: TextStyle(
                      fontSize: 12,
                      color: onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  if (_downloadProgress != null) ...[
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                      value: _downloadProgress,
                      color: _tarteelGreen,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'جاري التنزيل ${((_downloadProgress ?? 0) * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('لاحقًا'),
                ),
                if (ready)
                  TextButton(
                    onPressed: () async {
                      await _asrModel.delete();
                      if (!mounted) return;
                      setState(() => _modelReady = false);
                      setDialogState(() {});
                    },
                    child: const Text('حذف النموذج'),
                  )
                else
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _tarteelGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _downloadProgress != null
                        ? null
                        : () async {
                            setDialogState(() => _downloadProgress = 0);
                            try {
                              await _asrModel.download(
                                onProgress: (p) {
                                  if (mounted) {
                                    setState(() => _downloadProgress = p);
                                    setDialogState(() {});
                                  }
                                },
                              );
                              if (!mounted) return;
                              downloaded = true;
                              setState(() {
                                _modelReady = true;
                                _downloadProgress = null;
                                _statusMessage =
                                    'النموذج جاهز، سمّع الآن دون إنترنت';
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              if (!mounted) return;
                              setState(() => _downloadProgress = null);
                              setDialogState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('تعذر التنزيل: $e')),
                              );
                            }
                          },
                    child: const Text('تنزيل مرة واحدة'),
                  ),
              ],
            ),
          );
        },
      ),
    );
    return downloaded || (_modelReady ?? false);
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

      // ملاحظات محلية دون إنترنت؛ القياس نفسه محلي دائمًا.
      final feedback =
          await ref.read(recitationAiServiceProvider).getTextTajweedFeedback(
                providerId: 'local',
                model: '',
                apiKey: '',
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
                                selectedTileColor: _tarteelGreen.withValues(
                                  alpha: 0.12,
                                ),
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
    final words = _buildPageWords(_currentPage, ayahs);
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
        mistakes.add((expected: w.text, recited: null, isMissing: true));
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
                  if (_engine != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      'نتيجة التسميع دون إنترنت',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الدقة ${_engine!.accuracy.toStringAsFixed(0)}% • '
                      'صحيح ${_engine!.correctCount} • '
                      'خاطئ ${_engine!.wrongCount} • '
                      'ناقص ${_engine!.missingCount} • '
                      'زائد ${_engine!.extraCount} • '
                      'مكرر ${_engine!.repeatedCount} • '
                      'تلميحات ${_engine!.hintsUsed}',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        height: 1.7,
                        color: onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                    Text(
                      'الطلاقة: ${_recordingDuration.inSeconds > 0 ? (_engine!.correctCount * 60 / _recordingDuration.inSeconds).toStringAsFixed(0) : '—'} كلمة صحيحة/دقيقة • '
                      'توقفات طويلة $_longPauses • '
                      'الزمن ${_formatDuration(_recordingDuration)}',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        height: 1.7,
                        color: onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('اهتزاز عند الخطأ'),
                        selected: _alertVibration,
                        onSelected: (v) {
                          setState(() => _alertVibration = v);
                          _storage.saveString(
                            'tarteel_alert_vibration',
                            v ? '1' : '0',
                          );
                          Navigator.pop(ctx);
                        },
                      ),
                      FilterChip(
                        label: const Text('صوت عند الخطأ'),
                        selected: _alertSound,
                        onSelected: (v) {
                          setState(() => _alertSound = v);
                          _storage.saveString(
                            'tarteel_alert_sound',
                            v ? '1' : '0',
                          );
                          Navigator.pop(ctx);
                        },
                      ),
                      FilterChip(
                        label: const Text('وضع صارم'),
                        selected: _strictMode,
                        onSelected: (v) {
                          setState(() => _strictMode = v);
                          _storage.saveString('tarteel_strict', v ? '1' : '0');
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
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
              // تفعيل التسميع دون إنترنت يظهر فور فتح الشاشة إن لم
              // يُنزَّل النموذج بعد، فلا يبحث المستخدم عنه ولا يرى
              // أي مطالبة بمفتاح سحابي.
              if (_modelReady == false && !_isRecording)
                RecitationActivationBanner(
                  onActivate: () async {
                    final downloaded = await _showModelDownloadDialog();
                    if (downloaded && mounted && !_isRecording) {
                      await _startOfflineRecitation();
                    }
                  },
                ),
              if (_statusMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: onSurface.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _tarteelGreen.withValues(alpha: 0.45),
                        ),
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
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                // تقليب المصحف العربي من اليمين إلى اليسار دائمًا:
                // الصفحة التالية على اليسار والسحب نحو اليمين يأتي
                // بها. reverse: true فوق واجهة RTL كانت تعكسها خطأً.
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: 604,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, index) {
                      final pageNumber = index + 1;
                      return _buildMushafPage(pageNumber, onSurface);
                    },
                  ),
                ),
              ),
              _buildBottomDock(onSurface),
            ],
          ),
        ),
      ),
    );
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
          Expanded(
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _showSurahPageIndexSheet,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: onSurface.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: onSurface.withValues(alpha: 0.1)),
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
            ),
          ),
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

  /// صفحة التسميع هي صفحة مصحف المدينة المطبوعة نفسها (15 سطرًا،
  /// إطار وترويسة سورة/جزء ورقم صفحة أسفلها) كما في ترتيل، لا نصًا
  /// معاد ترتيبه. حالة كل كلمة تُرسم على صندوق كلمتها الحقيقي في
  /// الطبعة: تظليل للصحيحة/الخاطئة/الحالية، وغطاء بلون الورق فوق
  /// المخفية في وضع الحفظ حتى تُكشف بالتسميع أو اللمس أو التلميح.
  Widget _buildPageCanvas(int pageNumber, List<Ayah> ayahs, Color onSurface) {
    final isNightMode = Theme.of(context).brightness == Brightness.dark;
    final words = _buildPageWords(pageNumber, ayahs);
    final states = _pageWordStates[pageNumber] ?? const {};
    final lastRevealedIdx = _pageLastRevealed[pageNumber];
    final currentIdx =
        (_isRecording && _enginePage == pageNumber) ? _engine?.cursor : null;
    const amber = Color(0xFFF59E0B);

    bool isHiddenWord(_PageWord w) {
      final st = states[w.index] ?? _WordRevealState.hidden;
      return _hideMode &&
          (st == _WordRevealState.hidden ||
              st == _WordRevealState.provisionalWrong ||
              st == _WordRevealState.provisionalMissing);
    }

    // تظليلات الكلمات الظاهرة على صناديقها الحقيقية في الطبعة.
    final highlights = <KhattWordHighlight>[];
    for (final w in words) {
      if (isHiddenWord(w)) continue;
      final st = states[w.index] ?? _WordRevealState.hidden;
      KhattWordHighlight mark(Color color,
              {bool underline = false, bool outlined = false}) =>
          KhattWordHighlight(
            page: pageNumber,
            surah: w.surahNumber,
            ayah: w.ayahNumber,
            word: w.wordInAyah,
            color: color,
            underline: underline,
            outlined: outlined,
          );
      switch (st) {
        case _WordRevealState.correct:
          highlights.add(mark(_tarteelGreen));
        case _WordRevealState.provisionalCorrect:
          highlights.add(mark(_tarteelGreen.withValues(alpha: 0.55)));
        case _WordRevealState.wrong:
        case _WordRevealState.missing:
          highlights.add(mark(_tarteelRed, underline: true));
        case _WordRevealState.provisionalWrong:
        case _WordRevealState.provisionalMissing:
          highlights.add(mark(amber, underline: true));
        case _WordRevealState.hint:
          highlights.add(mark(_tarteelCyan));
        case _WordRevealState.hidden:
          if (lastRevealedIdx == w.index) {
            highlights.add(mark(_tarteelCyan));
          }
      }
      if (currentIdx == w.index) {
        highlights.add(mark(_tarteelCyan, outlined: true));
      }
    }

    final controller =
        _pageControllers.putIfAbsent(pageNumber, MushafKhattPageController.new);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth - 16;
        final maxHeight = constraints.maxHeight - 12;
        final width = PrintedMushafPage.fitWidth(
          maxWidth: maxWidth,
          maxHeight: maxHeight,
          pageNumber: pageNumber,
          showPageNumber: true,
        );
        final textWidth = width - 2 * PrintedMushafPage.frameInset;
        final textHeight = MushafKhattPage.heightFor(textWidth, pageNumber);
        final layout = controller.layout;
        // التخطيط يُبنى على عرض مقرب؛ نعيد قياس صناديقه لعرضنا تمامًا.
        final scale = (layout != null && layout.pageWidth > 0)
            ? textWidth / layout.pageWidth
            : 1.0;
        final paper = PrintedMushafPage.paperColorFor(isNightMode);
        final hiddenWords = words.where(isHiddenWord).toList();
        // قبل جاهزية التخطيط لا نعرف صناديق الكلمات: غطاء واحد على
        // متن الصفحة كله حتى لا تومض كلمة مخفية لحظة واحدة.
        final layoutReady = layout != null && layout.pageNumber == pageNumber;

        // الغطاء بارتفاع خانة السطر كاملة لا صندوق الحروف فقط،
        // حتى لا تتسرب علامات التشكيل فوق الكلمة المخفية وتحتها.
        Rect coverRect(Rect r) {
          final slot = (layout?.slotHeight ?? r.height) * scale;
          final centerY = PrintedMushafPage.headerHeight + r.center.dy * scale;
          return Rect.fromLTRB(
            PrintedMushafPage.frameInset + r.left * scale - 7,
            centerY - slot * 0.46,
            PrintedMushafPage.frameInset + r.right * scale + 7,
            centerY + slot * 0.46,
          );
        }

        return Center(
          child: SizedBox(
            width: width,
            height: textHeight + PrintedMushafPage.frameExtraHeight,
            child: Stack(
              children: [
                Positioned.fill(
                  child: PrintedMushafPage(
                    pageNumber: pageNumber,
                    isNightMode: isNightMode,
                    showPageNumber: true,
                    wordHighlights: highlights,
                    controller: controller,
                    onLayoutReady: (readyLayout) {
                      if (!mounted) return;
                      if (_layoutReadyWidth[pageNumber] ==
                          readyLayout.pageWidth) {
                        return;
                      }
                      _layoutReadyWidth[pageNumber] = readyLayout.pageWidth;
                      setState(() {});
                    },
                  ),
                ),
                if (_hideMode && hiddenWords.isNotEmpty && !layoutReady)
                  Positioned(
                    left: PrintedMushafPage.frameInset,
                    top: PrintedMushafPage.headerHeight,
                    width: textWidth,
                    height: textHeight,
                    child: ColoredBox(color: paper),
                  ),
                if (layoutReady)
                  for (final w in hiddenWords)
                    if (layout.rectForWord(
                      w.surahNumber,
                      w.ayahNumber,
                      w.wordInAyah,
                    )
                        case final rect?)
                      Positioned.fromRect(
                        rect: coverRect(rect),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            // لمس الكلمة المخفية تلميح يكشفها، ويُسجَّل
                            // في المحرك مساعدةً لا خطأ أثناء التسجيل.
                            if (_isRecording && _enginePage == pageNumber) {
                              _engine?.markHint(w.index);
                            }
                            setState(() {
                              _wordStatesFor(pageNumber)[w.index] =
                                  _WordRevealState.hint;
                              _pageLastRevealed[pageNumber] = w.index;
                            });
                          },
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: paper,
                              border: Border(
                                bottom: BorderSide(
                                  color: currentIdx == w.index
                                      ? _tarteelCyan
                                      : (states[w.index] ==
                                                  _WordRevealState
                                                      .provisionalWrong ||
                                              states[w.index] ==
                                                  _WordRevealState
                                                      .provisionalMissing
                                          ? amber
                                          : onSurface.withValues(alpha: 0.18)),
                                  width: currentIdx == w.index ||
                                          states[w.index] ==
                                              _WordRevealState
                                                  .provisionalWrong ||
                                          states[w.index] ==
                                              _WordRevealState
                                                  .provisionalMissing
                                      ? 2.2
                                      : 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        );
      },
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
                color: (_isRecording ? _tarteelRed : _tarteelCyan).withValues(
                  alpha: 0.14,
                ),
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
                        ? (_isPaused
                            ? 'متوقف مؤقتًا ${_formatDuration(_recordingDuration)}'
                            : _formatDuration(_recordingDuration))
                        : 'جاري الإنهاء...',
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildDockPill(
                onSurface: onSurface,
                label: (_modelReady ?? false)
                    ? 'دون إنترنت: جاهز'
                    : 'نزّل نموذج التسميع',
                icon: Icons.offline_bolt_rounded,
                accent: (_modelReady ?? false) ? _tarteelGreen : _tarteelCyan,
                onTap: _showModelDownloadDialog,
              ),
              if (_isRecording) ...[
                const SizedBox(width: 8),
                _buildDockPill(
                  onSurface: onSurface,
                  label: _isPaused ? 'استئناف' : 'إيقاف مؤقت',
                  icon: _isPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  onTap: _togglePause,
                ),
                const SizedBox(width: 8),
                _buildDockPill(
                  onSurface: onSurface,
                  label: 'إعادة الآية',
                  icon: Icons.replay_rounded,
                  onTap: _restartCurrentAyah,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Mistakes & feedback pill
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
