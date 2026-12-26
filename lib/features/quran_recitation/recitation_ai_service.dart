import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/ai/ai_config_providers.dart';
import '../../core/ai/ai_service.dart';
import '../../core/ai/chat_message.dart';
import '../../core/ai/remote_config_service.dart';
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

  /// Resolves the best available Gemini API key from local settings,
  /// Firebase Remote Config, or `.env`.
  static String resolveGeminiApiKey() {
    final stored = LocalStorage().getString('ai_key_gemini', defaultValue: '');
    if (stored.isNotEmpty) return stored;

    final remote = RemoteConfigService.geminiApiKey;
    if (remote != null && remote.isNotEmpty) return remote;

    if (AppApiKeys.geminiApiKey.isNotEmpty) {
      return AppApiKeys.geminiApiKey;
    }

    return '';
  }

  /// Sends recorded audio bytes directly as inline base64 audio to Gemini 2.5 Flash
  /// for exact Arabic Quran transcription and brief Tajweed feedback.
  Future<RecitationEvaluation> evaluateAudio({
    required Uint8List audioBytes,
    required String mimeType,
    required String expectedText,
    required String surahName,
    required String geminiApiKey,
  }) async {
    final base64Audio = base64Encode(audioBytes);

    const systemPrompt = '''
أنت معلم قرآن كريم وتجويد خبير ولطيف.
مهمتك:
1. استمع للتسجيل الصوتي واكتب النص العربي الذي قرأه القارئ حرفياً كما نطقه دون تصحيح أخطاء الحفظ (حتى نتمكن من مقارنة الحفظ بدقة).
2. قدم ملاحظات تجويدية وحفظية موجزة ومشجعة باللغة العربية (المدود، الغنة، مخارج الحروف، مواضع الخطأ أو النسيان إن وجدت).

أجب بصيغة JSON صالحة فقط بدون أي نص إضافي أو علامات ``` بالشكل التالي:
{"transcript": "النص الذي قرأه القارئ هنا", "feedback": "ملاحظات التجويد والحفظ الموجزة هنا"}
''';

    final userPrompt = '''
السورة: $surahName
النص المتوقع للتسميع:
$expectedText

استمع للتسجيل الصوتي المرفق، ثم أعد JSON يحتوي على transcript (ما نطقه القارئ حرفياً) و feedback (ملاحظات التجويد والحفظ).
''';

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
        throw Exception('مفتاح Gemini غير صالح أو منتهي. يرجى التحقق منه في الإعدادات.');
      }
      if (status == 429) {
        throw Exception('تم تجاوز الحد المجاني المؤقت لـ Gemini، حاول بعد دقيقة.');
      }
      throw Exception('تعذر الاتصال بخدمة Gemini ($status). تحقق من الإنترنت وحاول مجدداً.');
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
        tajweedFeedback: feedback.isNotEmpty
            ? feedback
            : 'بارك الله فيك، تم تحليل تلاوتك بنجاح.',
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

  /// Generates brief Arabic Tajweed & memorization feedback for text-based recitation
  /// using the currently configured AI provider via [AIService].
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
          ? response.trim()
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
