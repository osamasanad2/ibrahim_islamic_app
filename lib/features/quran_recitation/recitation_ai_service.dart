import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/ai/ai_config_providers.dart';
import '../../core/ai/ai_service.dart';
import '../../core/ai/chat_message.dart';
import '../../core/constants/api_keys.dart';
import '../../core/di/providers.dart';
import '../../core/storage/local_storage.dart';

class RecitationEvaluation {
  final String transcript;
  final String tajweedFeedback;
  final bool usedAudio;

  const RecitationEvaluation({
    required this.transcript,
    required this.tajweedFeedback,
    required this.usedAudio,
  });
}

class RecitationAiService {
  final Dio _dio;
  final AIService _aiService;

  RecitationAiService(this._dio, this._aiService);

  /// Resolves the user's own saved Gemini API key (BYOK only).
  /// No shared/embedded key is distributed with the app.
  static String resolveGeminiApiKey() {
    return AppApiKeys.sanitize(
      LocalStorage().getString('ai_key_gemini', defaultValue: ''),
    );
  }

  /// Optional cloud fallback (BYOK): transcription ONLY.
  ///
  /// Honest measurement rule: the expected Quran text is NEVER sent to
  /// any model — no prompt, no context — so the model cannot silently
  /// correct memorization mistakes. Alignment happens locally after
  /// transcription. The default recitation path is fully offline
  /// on-device ASR (see lib/core/asr); this exists only as an explicit
  /// user-chosen alternative.
  Future<RecitationEvaluation> evaluateAudio({
    required Uint8List audioBytes,
    required String mimeType,
    required String geminiApiKey,
  }) async {
    final base64Audio = base64Encode(audioBytes);

    const systemPrompt = '''
مهمتك التفريغ الصوتي فقط: اكتب النص العربي الذي نطقه القارئ حرفيًا كما سمعته، دون تصحيح أو إكمال أو تخمين ما كان ينبغي أن يقوله. إن أخطأ أو نسي أو زاد كلمة فاكتب ما قاله فعلًا.

أجب بصيغة JSON صالحة فقط بدون أي نص إضافي أو علامات ``` بالشكل التالي:
{"transcript": "النص الذي نطقه القارئ هنا"}
''';

    const userPrompt =
        'فرّغ التسجيل الصوتي المرفق حرفيًا كما نُطق، وأعد JSON فيه transcript فقط.';

    const fallbackModels = [
      'gemini-2.5-flash',
      'gemini-2.0-flash',
      'gemini-flash-latest',
      'gemini-1.5-flash-latest',
    ];

    Response<dynamic>? response;
    DioException? lastDioError;

    for (final model in fallbackModels) {
      try {
        response = await _dio.post(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
          options: Options(
            headers: {
              'x-goog-api-key': geminiApiKey,
              'Content-Type': 'application/json',
            },
            receiveTimeout: const Duration(seconds: 60),
            sendTimeout: const Duration(seconds: 60),
          ),
          data: {
            'system_instruction': {
              'parts': [
                {'text': systemPrompt},
              ],
            },
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {
                    'inline_data': {
                      'mime_type': mimeType,
                      'data': base64Audio,
                    },
                  },
                  {'text': userPrompt},
                ],
              },
            ],
            'generationConfig': {
              'maxOutputTokens': 2048,
              'temperature': 0.2,
              'responseMimeType': 'application/json',
            },
          },
        );
        break;
      } on DioException catch (e) {
        lastDioError = e;
        final status = e.response?.statusCode;
        if (status == 404 || status == 429 || status == 503) {
          continue;
        }
        rethrow;
      }
    }

    if (response == null) {
      final status = lastDioError?.response?.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        throw Exception(
            'مفتاح Gemini غير صالح أو منتهي. يرجى التحقق منه في الإعدادات.');
      }
      if (status == 429) {
        throw Exception(
            'تم تجاوز الحد المجاني المؤقت لـ Gemini، حاول بعد دقيقة.');
      }
      throw Exception(
          'تعذر الاتصال بخدمة Gemini ($status). تحقق من الإنترنت وحاول مجدداً.');
    }

    final candidates = response.data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('لم يتم استلام رد من Gemini لتحليل التلاوة.');
    }
    final parts = candidates[0]['content']['parts'] as List?;
    if (parts == null || parts.isEmpty) {
      throw Exception('رد فارغ من نموذج الذكاء الاصطناعي.');
    }

    final rawText = (parts[0]['text'] as String? ?? '').trim();
    return _parseAudioResponse(rawText);
  }

  RecitationEvaluation _parseAudioResponse(String rawText) {
    try {
      var cleaned = rawText;
      if (cleaned.startsWith('```')) {
        cleaned = cleaned
            .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
            .replaceFirst(RegExp(r'\s*```$'), '')
            .trim();
      }
      final decoded = jsonDecode(cleaned) as Map<String, dynamic>;
      final transcript = (decoded['transcript'] as String? ?? '').trim();
      final feedback = (decoded['feedback'] as String? ?? '').trim();
      return RecitationEvaluation(
        transcript: transcript,
        // ملاحظات أي نموذج سحابي تقريبية لا حكم تجويد موثّق.
        tajweedFeedback: feedback.isNotEmpty
            ? 'ملاحظة تقريبية: $feedback'
            : 'تم تفريغ تلاوتك ومقارنتها محليًا.',
        usedAudio: true,
      );
    } catch (_) {
      return RecitationEvaluation(
        transcript: rawText,
        tajweedFeedback: 'تم تحويل التلاوة إلى نص ومقارنتها بالآيات المتوقعة.',
        usedAudio: true,
      );
    }
  }

  /// Post-hoc encouragement feedback ONLY (never measurement): the
  /// accuracy was already computed locally before this is called, and
  /// the reply is labelled approximate in the UI. Offline local
  /// feedback is used whenever no provider/key is configured.
  Future<String> getTextTajweedFeedback({
    required String providerId,
    required String model,
    required String apiKey,
    required String expectedText,
    required String recitedText,
    required String surahName,
    required double accuracy,
  }) async {
    if (providerId == 'local' || apiKey.isEmpty) {
      return _buildOfflineFeedback(accuracy);
    }

    const systemPrompt = '''
أنت معلم قرآن كريم وتجويد لطيف ومختصر.
قدم تعليقاً مشجعاً وموجزاً (3 إلى 5 أسطر) باللغة العربية حول:
- دقة الحفظ ومواضع الأخطاء إن وجدت.
- أبرز أحكام التجويد التي ينبغي الانتباه لها في هذه الآيات (مثل المدود، الإدغام، الإخفاء، القلقلة).
''';

    final prompt = '''
السورة: $surahName
نسبة التطابق: ${accuracy.toStringAsFixed(0)}%
النص الأصلي:
$expectedText

ما كتبه/سمّعه المستخدم:
$recitedText
''';

    try {
      final provider = _aiService.getProvider(providerId);
      final effectiveModel = model.isNotEmpty ? model : provider.defaultModel;
      final response = await _aiService.generateResponse(
        providerId: providerId,
        model: effectiveModel,
        apiKey: apiKey,
        messages: [
          ChatMessage(
            content: prompt,
            isUser: true,
            timestamp: DateTime.now(),
          ),
        ],
        systemPrompt: systemPrompt,
      );
      return response.trim().isNotEmpty
          ? 'ملاحظة تقريبية: ${response.trim()}'
          : _buildOfflineFeedback(accuracy);
    } catch (_) {
      return _buildOfflineFeedback(accuracy);
    }
  }

  String _buildOfflineFeedback(double accuracy) {
    if (accuracy >= 95) {
      return 'ما شاء الله! حفظ متقن جداً. واصل المراجعة المنتظمة مع الانتباه لأحكام المد والغنة والقلقلة.';
    } else if (accuracy >= 80) {
      return 'أحسنت! حفظ جيد جداً. راجع الكلمات المظللة بالأحمر وكرّر الآيات ثلاث مرات لتثبيت الحفظ.';
    } else if (accuracy >= 60) {
      return 'بداية طيبة، بارك الله فيك. يُنصح بقراءة الآيات مع الاستماع لقارئ متقن ثم إعادة التسميع.';
    }
    return 'لا بأس، التكرار مفتاح الحفظ. جرّب تقسيم المقطع إلى آيتين أو ثلاث واستخدم زر التلميح عند الحاجة.';
  }
}

final recitationAiServiceProvider = Provider<RecitationAiService>((ref) {
  return RecitationAiService(
    ref.read(dioProvider),
    ref.read(aiServiceProvider),
  );
});
