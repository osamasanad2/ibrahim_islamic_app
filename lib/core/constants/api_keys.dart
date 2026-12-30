/// API keys are bring-your-own-key (BYOK) only.
///
/// No developer/shared key is embedded in the app, shipped as an asset, or
/// distributed through Remote Config. The only usable key is the one the
/// user saved on their own device.
class AppApiKeys {
  /// Returns [key] trimmed, or '' when it is empty or looks like a
  /// placeholder/example value (so placeholders never select a provider).
  static String sanitize(String? key) {
    final value = (key ?? '').trim();
    if (value.isEmpty) return '';
    final lower = value.toLowerCase();
    const placeholderMarkers = [
      'your-key',
      'your_key',
      'your-api-key',
      'placeholder',
      'example',
      'changeme',
      'change-me',
      'insert-',
      '<',
      '>',
      'xxxx',
      'todo',
    ];
    for (final marker in placeholderMarkers) {
      if (lower.contains(marker)) return '';
    }
    return value;
  }

  static bool isUsable(String? key) => sanitize(key).isNotEmpty;
}
