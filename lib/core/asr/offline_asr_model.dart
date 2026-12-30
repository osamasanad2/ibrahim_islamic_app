import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

/// نموذج التسميع دون إنترنت: tarteel-ai/whisper-base-ar-quran
/// (Apache-2.0، ضبط دقيق على تلاوة قرآنية من فريق ترتيل) مُصدَّرًا
/// إلى sherpa-onnx int8 (مستودع rifartboy/mutqin-asr، نفس الترخيص).
///
/// القرار: تنزيل مرة واحدة (~153MB) ثم يعمل دون إنترنت نهائيًا،
/// بدل تضمينه في APK فيكبر حجم التطبيق على الجميع. يُتحقق من حجم
/// وبصمة SHA-256 كل ملف قبل القبول، ويُحذف من داخل التطبيق.
/// الصوت لا يغادر الجهاز أبدًا في هذا المسار.
///
/// ملاحظة تنفيذ: جُرّب whisper.cpp ggml (~57MB) أولًا عبر
/// whisper_ggml لكن بناء أندرويد في CI فشل مع تجميعه الأصلي؛
/// sherpa-onnx الرسمي يأتي بمكتبات جاهزة فيبني بثبات، مقابل
/// تنزيل أكبر مرة واحدة.
class OfflineAsrModel {
  static const String _baseUrl =
      'https://huggingface.co/rifartboy/mutqin-asr/resolve/main/models/quran-base';

  static const List<({String name, int bytes, String sha256})> files = [
    (
      name: 'encoder.int8.onnx',
      bytes: 29104812,
      sha256:
          '1720b8f229f6838c62c09668380d2c97e23daa37a526ff5ebfd49245eac366bd',
    ),
    (
      name: 'decoder.int8.onnx',
      bytes: 130659024,
      sha256:
          '1b19292bee6eb2bd1514aa80793b580303b2868f8596ccf1bce79c46f3128c2b',
    ),
    (
      name: 'tokens.txt',
      bytes: 866987,
      sha256:
          'febeed8e568f92d9ca984580bc2e6b605b867dc5ba4486f9646de381b44a8226',
    ),
  ];

  static int get totalBytes => files.fold(0, (sum, f) => sum + f.bytes);

  static const String attribution =
      'نموذج tarteel-ai/whisper-base-ar-quran من Tarteel AI بترخيص '
      'Apache-2.0، مُصدَّر إلى sherpa-onnx؛ يعمل على جهازك دون إنترنت '
      'ودون إرسال صوتك لأي خادم.';

  Future<Directory> modelDir() async {
    final dir = await getApplicationSupportDirectory();
    return Directory('${dir.path}/asr/quran-base');
  }

  Future<File> file(String name) async =>
      File('${(await modelDir()).path}/$name');

  Future<bool> isDownloaded() async {
    for (final f in files) {
      final file = await this.file(f.name);
      if (!file.existsSync() || file.lengthSync() != f.bytes) return false;
    }
    return true;
  }

  /// تنزيل مرة واحدة مع تقدم 0..1 وتحقق بصمة كل ملف. عند الفشل
  /// لا يبقى ملف ناقص يُظن أنه النموذج.
  Future<void> download({
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final dir = await modelDir();
    await dir.create(recursive: true);
    var doneBytes = 0;

    for (final f in files) {
      final target = File('${dir.path}/${f.name}');
      if (target.existsSync() && target.lengthSync() == f.bytes) {
        doneBytes += f.bytes;
        onProgress?.call(doneBytes / totalBytes);
        continue;
      }
      final tmp = File('${target.path}.part');
      if (tmp.existsSync()) tmp.deleteSync();
      await Dio().download(
        '$_baseUrl/${f.name}',
        tmp.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          onProgress?.call((doneBytes + received) / totalBytes);
        },
      );
      if (tmp.lengthSync() != f.bytes) {
        tmp.deleteSync();
        throw Exception('حجم ملف النموذج ${f.name} غير متوقع، أعد المحاولة.');
      }
      final digest = await sha256.bind(tmp.openRead()).first;
      if (digest.toString() != f.sha256) {
        tmp.deleteSync();
        throw Exception('بصمة ملف النموذج ${f.name} لا تطابق المتوقع.');
      }
      if (target.existsSync()) target.deleteSync();
      await tmp.rename(target.path);
      doneBytes += f.bytes;
      onProgress?.call(doneBytes / totalBytes);
    }
  }

  Future<void> delete() async {
    final dir = await modelDir();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}
