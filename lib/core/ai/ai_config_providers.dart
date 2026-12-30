import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../di/providers.dart';
import '../storage/local_storage.dart';
import 'ai_service.dart';
import '../constants/api_keys.dart';

final aiServiceProvider = Provider<AIService>((ref) {
  return AIService(ref.read(dioProvider));
});

final selectedAiProviderId = StateProvider<String>((ref) {
  final savedProvider = LocalStorage().getString('ai_provider', defaultValue: '');
  if (savedProvider.isNotEmpty) return savedProvider;

  // BYOK only: auto-select a provider only when the user saved their own
  // usable key for it on this device. No embedded/shared key exists.
  for (final providerId in ['gemini', 'openai', 'openrouter', 'together']) {
    final ownKey = LocalStorage().getString('ai_key_$providerId', defaultValue: '');
    if (AppApiKeys.isUsable(ownKey)) return providerId;
  }

  return 'local';
});

final selectedAiModel = StateProvider<String>((ref) {
  final providerId = ref.watch(selectedAiProviderId);
  return LocalStorage().getString('ai_model_$providerId', defaultValue: '');
});

final aiApiKeyProvider = StateProvider<String>((ref) {
  final providerId = ref.watch(selectedAiProviderId);
  return AppApiKeys.sanitize(
    LocalStorage().getString('ai_key_$providerId', defaultValue: ''),
  );
});

/// The effective key is always the user's own saved key (or empty).
final effectiveApiKeyProvider = Provider<String>((ref) {
  return AppApiKeys.sanitize(ref.watch(aiApiKeyProvider));
});

final currentAiProvider = Provider((ref) {
  final service = ref.watch(aiServiceProvider);
  final providerId = ref.watch(selectedAiProviderId);
  return service.getProvider(providerId);
});
