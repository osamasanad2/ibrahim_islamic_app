import 'dart:async';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'offline_asr_model.dart';

/// جلسة تفريغ لحظية على الجهاز: تستقبل PCM16 ‏16kHz من الميكروفون،
/// وتفكّ ترميز النافذة الصوتية المتراكمة دوريًا بـ sherpa-onnx
/// (Whisper ليس متدفقًا أصيلًا؛ اللحظية من نوافذ منزلقة).
///
/// النص المتوقع لا يصل إلى النموذج أبدًا: لا prompt ولا hotwords.
/// عند امتلاء النافذة (~26 ثانية) يُثبَّت نصها ويبدأ مقطع جديد،
/// فتطول الجلسة بلا حد عملي.
class OfflineAsrSession {
  final OfflineAsrModel _model;
  sherpa.OfflineRecognizer? _recognizer;
  final List<int> _pcm = [];
  String _lockedTranscript = '';
  Timer? _decodeTimer;
  bool _decoding = false;
  bool _stopped = false;

  final StreamController<String> _partials =
      StreamController<String>.broadcast();

  /// التفريغ الكامل حتى الآن (ليس دلتا).
  Stream<String> get partials => _partials.stream;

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
          ),
          tokens: '$dir/tokens.txt',
          modelType: 'whisper',
          numThreads: 2,
        ),
      ),
    );
    pcm16Stream.listen((chunk) {
      if (!_stopped) _pcm.addAll(chunk);
    });
    _decodeTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      _decodeWindow();
    });
  }

  Float32List _samples() {
    final bytes = Uint8List.fromList(_pcm);
    final data = ByteData.sublistView(bytes);
    final count = bytes.length ~/ 2;
    final samples = Float32List(count);
    for (var i = 0; i < count; i++) {
      samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return samples;
  }

  String _decodeCurrent() {
    final recognizer = _recognizer;
    if (recognizer == null || _pcm.length < 16000) return '';
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(samples: _samples(), sampleRate: 16000);
      recognizer.decode(stream);
      return recognizer.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  void _decodeWindow() {
    if (_decoding || _stopped) return;
    _decoding = true;
    try {
      final text = _decodeCurrent();
      final full =
          [_lockedTranscript, text].where((t) => t.isNotEmpty).join(' ');
      if (full.isNotEmpty && !_partials.isClosed) _partials.add(full);

      // تثبيت المقطع عند ~26 ثانية وبدء نافذة جديدة.
      if (_pcm.length >= 16000 * 2 * 26) {
        _lockedTranscript = full;
        _pcm.clear();
      }
    } catch (_) {
      // فشل نافذة واحدة لا يقتل الجلسة.
    } finally {
      _decoding = false;
    }
  }

  /// إنهاء وإرجاع التفريغ النهائي الكامل.
  Future<String> stop() async {
    _stopped = true;
    _decodeTimer?.cancel();
    var text = '';
    try {
      text = _decodeCurrent();
    } catch (_) {}
    final full = [_lockedTranscript, text].where((t) => t.isNotEmpty).join(' ');
    _recognizer?.free();
    _recognizer = null;
    await _partials.close();
    return full;
  }
}
