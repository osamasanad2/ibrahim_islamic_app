import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'asr_session_helpers.dart';
import 'offline_asr_model.dart';

/// جلسة تفريغ لحظية على الجهاز: تستقبل PCM16 ‏16kHz من الميكروفون،
/// وتفكّ ترميز النافذة الصوتية المتراكمة دوريًا بـ sherpa-onnx
/// (Whisper ليس متدفقًا أصيلًا؛ اللحظية من نوافذ منزلقة).
///
/// النص المتوقع لا يصل إلى النموذج أبدًا: لا prompt ولا hotwords.
///
/// ضبط الأداء:
/// - أول تفريغ جزئي بعد ~1.2 ثانية، ثم فاصل تكيفي ~1 ثانية
///   (أو زمن الفك × 1.2 إن كان الجهاز بطيئًا) بلا تراكم عمل:
///   الفك متزامن، فكل دورة تفك أحدث صوت فقط (الأحدث يفوز).
/// - نافذة قصوى 10 ثوانٍ بتداخل 3 ثوانٍ عند التثبيت، مع حذف
///   تكرار كلمات التداخل وعدم تثبيت آخر كلمتين أبدًا.
/// - بوابة صمت: لا فك إن كان الكلام الجديد أقل من 300ms.
/// - العينات Float32 تُحوَّل مرة واحدة عند الوصول لا كل فك.
///
/// ملاحظة مؤجلة بوعي: نقل الفك إلى isolate عامل. مكتبات sherpa
/// الأصلية داخل isolate على أندرويد غير مُتحقق منها على جهاز
/// حقيقي بعد، وكسر التسميع كله أخطر من اهتزاز إطار أثناء الفك؛
/// الفاصل التكيفي يحدّ الضرر الآن، والعزل خطوة تالية بعد قياس
/// زمن الفك على الجهاز ([lastDecodeMs]).
class OfflineAsrSession {
  final OfflineAsrModel _model;
  sherpa.OfflineRecognizer? _recognizer;
  StreamSubscription<Uint8List>? _pcmSub;
  Timer? _decodeTimer;

  /// مخزن عينات Float32 بسعة مضاعفة؛ [_sampleCount] هو الطول الفعلي.
  Float32List _samples = Float32List(16000 * 4);
  int _sampleCount = 0;

  /// بايت فردي متبقٍّ من مقطع PCM16 غير مكتمل الزوج.
  int? _pendingByte;

  String _lockedTranscript = '';
  String _lastEmitted = '';
  bool _stopped = false;
  bool _paused = false;

  /// كلام جديد منذ آخر فك (ms) لبوابة الصمت، وعينات جديدة عمومًا.
  int _speechMsSinceDecode = 0;
  int _samplesSinceDecode = 0;

  /// زمن آخر فك بالملي ثانية: يُقاس على الجهاز لضبط الفاصل والحرارة.
  int lastDecodeMs = 0;

  static const int _sampleRate = 16000;
  static const int _windowSamples = _sampleRate * 10;
  static const int _overlapSamples = _sampleRate * 3;

  /// سقف صلب للمخزن حتى لو تأخر الفك: ما زاد يُحذف من الأقدم.
  static const int _maxSamples = _sampleRate * 13;

  final StreamController<String> _partials =
      StreamController<String>.broadcast();

  /// التفريغ الكامل حتى الآن (ليس دلتا)، بلا تكرار متماثل.
  Stream<String> get partials => _partials.stream;

  bool get isPaused => _paused;

  OfflineAsrSession(this._model);

  static bool _bindingsReady = false;

  Future<void> start(Stream<Uint8List> pcm16Stream) async {
    if (!_bindingsReady) {
      sherpa.initBindings();
      _bindingsReady = true;
    }
    final dir = (await _model.modelDir()).path;
    _recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          whisper: sherpa.OfflineWhisperModelConfig(
            encoder: '$dir/encoder.int8.onnx',
            decoder: '$dir/decoder.int8.onnx',
            language: 'ar',
            task: 'transcribe',
            // حشو ذيل أقصر من الافتراضي: فك أسرع للنافذة القصيرة،
            // ويُتحقق على الجهاز أنه لا يقطع آخر كلمة.
            tailPaddings: 300,
          ),
          tokens: '$dir/tokens.txt',
          modelType: 'whisper',
          numThreads: AsrSessionHelpers.numThreadsFor(
            Platform.numberOfProcessors,
          ),
          debug: false,
          provider: 'cpu',
        ),
      ),
    );
    _pcmSub = pcm16Stream.listen(_onPcmChunk);
    _scheduleDecode(const Duration(milliseconds: 1200));
  }

  void _onPcmChunk(Uint8List chunk) {
    if (_stopped || _paused || chunk.isEmpty) return;
    var bytes = chunk;
    final pending = _pendingByte;
    if (pending != null) {
      bytes = Uint8List.fromList([pending, ...chunk]);
      _pendingByte = null;
    }
    if (bytes.length.isOdd) {
      _pendingByte = bytes.last;
      bytes = Uint8List.sublistView(bytes, 0, bytes.length - 1);
    }
    final count = bytes.length ~/ 2;
    if (count == 0) return;
    _ensureCapacity(_sampleCount + count);
    final data = ByteData.sublistView(bytes);
    final start = _sampleCount;
    for (var i = 0; i < count; i++) {
      _samples[start + i] = data.getInt16(i * 2, Endian.little) / 32768.0;
    }
    _sampleCount += count;
    _samplesSinceDecode += count;
    if (AsrSessionHelpers.rms(_samples, start, _sampleCount) >=
        AsrSessionHelpers.speechRmsThreshold) {
      _speechMsSinceDecode += count * 1000 ~/ _sampleRate;
    }
    // مخزن محدود دائمًا حتى لو طال الفك أو توقف المؤقت.
    if (_sampleCount > _maxSamples) {
      _dropOldest(_sampleCount - _windowSamples);
    }
  }

  void _ensureCapacity(int needed) {
    if (needed <= _samples.length) return;
    var capacity = _samples.length;
    while (capacity < needed) {
      capacity *= 2;
    }
    final grown = Float32List(capacity);
    grown.setRange(0, _sampleCount, _samples);
    _samples = grown;
  }

  void _dropOldest(int count) {
    if (count <= 0) return;
    final keep = _sampleCount - count;
    _samples.setRange(0, keep, _samples, count);
    _sampleCount = keep;
  }

  void _scheduleDecode(Duration delay) {
    _decodeTimer?.cancel();
    if (_stopped || _paused) return;
    _decodeTimer = Timer(delay, _decodeWindow);
  }

  String _decodeCurrent() {
    final recognizer = _recognizer;
    if (recognizer == null || _sampleCount < _sampleRate ~/ 2) return '';
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(
        samples: Float32List.sublistView(_samples, 0, _sampleCount),
        sampleRate: _sampleRate,
      );
      recognizer.decode(stream);
      return recognizer.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  void _decodeWindow() {
    if (_stopped || _paused) return;
    // بوابة الصمت: لا كلام جديد يكفي، أعد الفحص قريبًا بلا فك.
    if (_speechMsSinceDecode < 300) {
      _scheduleDecode(const Duration(milliseconds: 500));
      return;
    }
    final watch = Stopwatch()..start();
    try {
      final windowText = _decodeCurrent();
      final full = AsrSessionHelpers.mergeTranscripts(
        _lockedTranscript,
        windowText,
      );
      _speechMsSinceDecode = 0;
      _samplesSinceDecode = 0;
      if (full.isNotEmpty && full != _lastEmitted && !_partials.isClosed) {
        _lastEmitted = full;
        _partials.add(full);
      }

      // تثبيت عند امتلاء النافذة: نص مثبت عدا آخر كلمتين، وصوت
      // تداخل 3 ثوانٍ للنافذة التالية تُحذف كلماته المكررة بالدمج.
      if (_sampleCount >= _windowSamples) {
        final lockable = AsrSessionHelpers.lockablePrefix(full);
        // إن لم يوجد نص قابل للتثبيت بعد (تلاوة بطيئة جدًا) لا
        // نقصّ الصوت حتى لا يتراجع التفريغ؛ السقف الصلب يحمي المخزن.
        if (lockable.isNotEmpty) {
          _lockedTranscript = lockable;
          _dropOldest(_sampleCount - _overlapSamples);
        }
      }
    } catch (_) {
      // فشل نافذة واحدة لا يقتل الجلسة.
    } finally {
      watch.stop();
      lastDecodeMs = watch.elapsedMilliseconds;
      _scheduleDecode(
        Duration(
          milliseconds: AsrSessionHelpers.adaptiveIntervalMs(lastDecodeMs),
        ),
      );
    }
  }

  /// إيقاف مؤقت: يتوقف مؤقت الفك وتُهمل المقاطع الواصلة، ويبقى
  /// النص المثبت والمخزن كما هما للاستئناف.
  void pause() {
    if (_stopped || _paused) return;
    _paused = true;
    _decodeTimer?.cancel();
    _decodeTimer = null;
  }

  void resume() {
    if (_stopped || !_paused) return;
    _paused = false;
    _scheduleDecode(const Duration(milliseconds: 1000));
  }

  /// إنهاء وإرجاع التفريغ النهائي الكامل. آمن للاستدعاء المتكرر،
  /// ويحرر الاشتراك والمؤقت والمعرّف في كل الأحوال.
  Future<String> stop() async {
    if (_stopped) return _lastEmitted;
    _stopped = true;
    _decodeTimer?.cancel();
    _decodeTimer = null;
    try {
      await _pcmSub?.cancel();
      _pcmSub = null;
      var full = _lastEmitted;
      // فك أخير إن وصل صوت جديد منذ آخر فك (حتى لو قصيرًا).
      if (_samplesSinceDecode > 0 || full.isEmpty) {
        try {
          final windowText = _decodeCurrent();
          full = AsrSessionHelpers.mergeTranscripts(
            _lockedTranscript,
            windowText,
          );
        } catch (_) {
          // يبقى آخر جزئي معروف.
        }
      }
      return full;
    } finally {
      _recognizer?.free();
      _recognizer = null;
      _sampleCount = 0;
      if (!_partials.isClosed) await _partials.close();
    }
  }
}
