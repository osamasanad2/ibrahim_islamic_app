import 'chat_message.dart';
import 'ai_provider.dart';
import 'offline_assistant.dart';

/// Default provider: grounded retrieval over the verified corpus bundled
/// with the app. Works fully offline, free, no API key, and never fabricates
/// a verse, hadith or fatwa. Online BYOK providers remain an explicit
/// user choice in settings only.
class LocalProvider extends AIProvider {
  @override
  String get id => 'local';
  @override
  String get displayName => 'إبراهيم دون إنترنت (مجاني)';
  @override
  String get defaultModel => 'offline-grounded';
  @override
  String get apiKeyLabel => '';
  @override
  bool get needsApiKey => false;
  @override
  List<String> get availableModels => ['offline-grounded'];

  @override
  Future<String> generateResponse({
    required List<ChatMessage> messages,
    required String systemPrompt,
    required String model,
    required String apiKey,
  }) async {
    final lastUser = messages.lastWhere((m) => m.isUser,
        orElse: () => ChatMessage(
            content: '', isUser: true, timestamp: DateTime.now()));
    // Optional user-approved context is appended by the screen after a
    // marker; it is only echoed for orientation and never leaves the device.
    String? context;
    const marker = '[[سياق-محلي]]';
    final idx = systemPrompt.indexOf(marker);
    if (idx >= 0) context = systemPrompt.substring(idx + marker.length).trim();
    final assistant = await OfflineAssistant.load();
    return assistant.answer(lastUser.content, context: context);
  }
}
