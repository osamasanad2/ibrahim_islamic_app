import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

/// نموذج التسميع دون إنترنت: tarteel-ai/whisper-base-ar-quran
/// (Apache-2.0، ضبط دقيق على تلاوة قرآنية من فريق ترتيل) محوّلًا
/// إلى ggml q5_1 ليعمل بـ whisper.cpp على الجهاز.
///
/// القرار: تنزيل مرة واحدة (~57MB) ثم يعمل دون إنترنت نهائيًا،
/// بدل تضمينه في APK فيكبر حجم التطبيق على الجميع. يُتحقق من
/// الحجم وبصمة SHA-256 قبل القبول، ويُحذف من داخل التطبيق.
/// الصوت لا يغادر الجهاز أبدًا في هذا المسار.
class OfflineAsrModel {
  static const String fileName = 'ggml-tarteel-base-ar-quran-q5_1.bin';
  static const String downloadUrl =
      'https://huggingface.co/ilynass01/rattil/resolve/main/$fileName';
  static const int expectedBytes = 59707625;
  static const String expectedSha256 =
      'acc1f03c8b1468b674b4fab50e0b2312cff982ba0001cd16fe36ca23862b6536';
  static const String attribution =
      'نموذج tarteel-ai/whisper-base-ar-quran من Tarteel AI بترخيص '
      'Apache-2.0، محوّل إلى ggml q5_1؛ يعمل على جهازك دون إنترنت '
      'ودون إرسال صوتك لأي خادم.';

  Future<File> modelFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/asr/$fileName');
  }

  Future<bool> isDownloaded() async {
    final f = await modelFile();
    return f.existsSync() && f.lengthSync() == expectedBytes;
  }

  /// تنزيل مرة واحدة مع تقدم 0..1 وتحقق بصمة. عند الفشل لا يبقى
  /// ملف ناقص يُظن أنه النموذج.
  Future<File> download({
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final target = await modelFile();
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.part');
    if (tmp.existsSync()) tmp.deleteSync();

    await Dio().download(
      downloadUrl,
      tmp.path,
      cancelToken: cancelToken,
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );

    if (tmp.lengthSync() != expectedBytes) {
      tmp.deleteSync();
      throw Exception('حجم النموذج المنزّل غير متوقع، أعد المحاولة.');
    }
    final digest = await sha256.bind(tmp.openRead()).first;
    if (digest.toString() != expectedSha256) {
      tmp.deleteSync();
      throw Exception('بصمة النموذج لا تطابق المتوقع، أعد التنزيل.');
    }
    if (target.existsSync()) target.deleteSync();
    return tmp.rename(target.path);
  }

  Future<void> delete() async {
    final f = await modelFile();
    if (f.existsSync()) f.deleteSync();
  }
}
