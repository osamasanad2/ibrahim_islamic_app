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

  // Offline-first: the grounded on-device assistant is the default even if
  // the user saved a BYOK key. An online provider is used only when the
  // user explicitly chose it in settings (saved 'ai_provider' above).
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
