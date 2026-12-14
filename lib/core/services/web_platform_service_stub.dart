/// No-op stub for non-web targets (VM unit tests & Phase 2 Android builds).
abstract final class WebPlatformService {
  static void setDocumentTitle(String title) {}

  static void playCompletionChime() {}

  static void downloadJsonFile(String filename, String jsonContent) {}

  static Future<String?> pickJsonFileText() async => null;
}
