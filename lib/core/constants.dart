/// App-wide constants. No secrets live here (the wger API is public).
abstract final class AppConstants {
  // Network
  static const String wgerBaseUrl = 'https://wger.de/api/v2/';
  static const String wgerHost = 'wger.de';
  static const int wgerEnglishLanguageId = 2;
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);
  static const Duration retryDelay = Duration(seconds: 1);
  static const int maxRetries = 1;
  static const int pageSize = 500;

  /// Hard cap so a broken `next` link can never loop forever.
  static const int maxPages = 10;

  // Validation
  static const int minReps = 1;
  static const int maxReps = 100;
  static const double minWeightKg = 0;
  static const double maxWeightKg = 1000;
  static const int maxNoteLength = 200;
}
