/// Centralized configuration file for the APEPS Flutter App.
/// Switch between local development and production easily.
class AppConfig {
  /// Toggle this to:
  /// - `true` to load the local development server (http://localhost:5177)
  /// - `false` to load production (https://hiralal.anugatai.com)
  static const bool useLocalUrl = false;

  // ─────────────────────────────────────────────────────────────────────────────
  // URLs Configuration
  // ─────────────────────────────────────────────────────────────────────────────

  /// Local Vite Dev Server URL (PWA runs on port 5173)
  ///
  /// IMPORTANT FOR PHYSICAL ANDROID DEVICES (Connected via USB):
  /// Run this one-time command in your terminal so "localhost" on your phone
  /// routes to your computer's Vite and API servers:
  ///
  ///   adb reverse tcp:5173 tcp:5173
  ///   adb reverse tcp:3000 tcp:3000
  ///
  /// If you are using the Android Emulator (without adb reverse), you can use:
  ///   "http://10.0.2.2:5173"
  static const String devWebUrl = "http://localhost:5173";

  /// Production Web URL
  static const String prodWebUrl = "https://hiralal.anugatai.com";

  // ─────────────────────────────────────────────────────────────────────────────
  // Getters & Helpers
  // ─────────────────────────────────────────────────────────────────────────────

  /// Active web app URL loaded inside the app
  static String get webUrl => useLocalUrl ? devWebUrl : prodWebUrl;

  /// Returns whether a given URL belongs to our app domains (local or production).
  /// Used to distinguish in-app routes from external links (including bare anugatai.com).
  static bool isAppDomain(String? url) {
    if (url == null || url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase() ?? '';
    final activeHost = Uri.tryParse(webUrl)?.host.toLowerCase();
    return host == activeHost ||
        host == 'hiralal.anugatai.com' ||
        host == 'localhost' ||
        host == '10.0.2.2' ||
        host == '127.0.0.1';
  }
}
