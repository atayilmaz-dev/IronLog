import 'package:dio/dio.dart';

import '../../core/constants.dart';
import '../../core/log.dart';
import 'wger_dtos.dart';

enum WgerErrorKind { network, server, badResponse }

/// Thrown by [WgerApiClient]. Repositories convert it into a `Failure`.
class WgerApiException implements Exception {
  const WgerApiException(this.kind, this.detail);
  final WgerErrorKind kind;
  final String detail;

  bool get isRetryable =>
      kind == WgerErrorKind.network || kind == WgerErrorKind.server;

  @override
  String toString() => 'WgerApiException($kind, $detail)';
}

/// Read-only client for the public wger REST API.
class WgerApiClient {
  WgerApiClient({
    Dio? dio,
    this.retryDelay = AppConstants.retryDelay,
    this.pageSize = AppConstants.pageSize,
  }) : _dio = dio ?? createDio();

  final Dio _dio;
  final Duration retryDelay;
  final int pageSize;

  static Dio createDio() => Dio(
        BaseOptions(
          baseUrl: AppConstants.wgerBaseUrl,
          connectTimeout: AppConstants.connectTimeout,
          receiveTimeout: AppConstants.receiveTimeout,
          responseType: ResponseType.json,
          headers: {'Accept': 'application/json'},
        ),
      );

  Future<List<CategoryDto>> fetchCategories() =>
      _fetchAllPages('exercisecategory/', const {}, CategoryDto.tryParse);

  Future<List<MuscleDto>> fetchMuscles() =>
      _fetchAllPages('muscle/', const {}, MuscleDto.tryParse);

  Future<List<ExerciseBaseDto>> fetchExerciseBases() =>
      _fetchAllPages('exercise/', const {}, ExerciseBaseDto.tryParse);

  Future<List<TranslationDto>> fetchEnglishTranslations() => _fetchAllPages(
        'exercise-translation/',
        const {'language': AppConstants.wgerEnglishLanguageId},
        TranslationDto.tryParse,
      );

  Future<List<ExerciseImageDto>> fetchMainImages() => _fetchAllPages(
        'exerciseimage/',
        const {'is_main': 'True'},
        ExerciseImageDto.tryParse,
      );

  /// Downloads and joins the whole catalog (about 7 small requests).
  /// Photos are optional: if they fail, the catalog is still returned.
  Future<List<CatalogExercise>> fetchCatalog() async {
    final images = fetchMainImages().catchError((Object e) {
      logDebug('Images skipped: $e');
      return <ExerciseImageDto>[];
    }, test: (e) => e is WgerApiException);

    final results = await Future.wait([
      fetchCategories(),
      fetchMuscles(),
      fetchExerciseBases(),
      fetchEnglishTranslations(),
    ]);
    return buildCatalog(
      categories: results[0] as List<CategoryDto>,
      muscles: results[1] as List<MuscleDto>,
      bases: results[2] as List<ExerciseBaseDto>,
      translations: results[3] as List<TranslationDto>,
      images: await images,
    );
  }

  /// Follows `next` links until the last page or [AppConstants.maxPages].
  Future<List<T>> _fetchAllPages<T>(
    String path,
    Map<String, dynamic> query,
    T? Function(Map<String, dynamic>) parse,
  ) async {
    final items = <T>[];
    String? url = path;
    Map<String, dynamic>? params = {...query, 'limit': pageSize};

    for (var page = 0; url != null; page++) {
      if (page >= AppConstants.maxPages) {
        logDebug('Page cap reached for $path, stopping.');
        break;
      }
      final PagedResponse paged;
      try {
        paged = PagedResponse.fromJson(await _getWithRetry(url, params));
      } on FormatException catch (e) {
        throw WgerApiException(WgerErrorKind.badResponse, e.message);
      }
      items.addAll(paged.results.map(parse).whereType<T>());
      url = _safeNextUrl(paged.next);
      params = null; // `next` already contains the query string.
    }
    return items;
  }

  /// Only follow HTTPS links that stay on the wger host.
  static String? _safeNextUrl(String? next) {
    if (next == null) return null;
    final uri = Uri.tryParse(next);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != AppConstants.wgerHost) {
      logDebug('Ignoring unexpected next link.');
      return null;
    }
    return next;
  }

  Future<Object?> _getWithRetry(String url, Map<String, dynamic>? params) async {
    for (var attempt = 0;; attempt++) {
      try {
        final response = await _dio.get<Object?>(url, queryParameters: params);
        return response.data;
      } on DioException catch (e) {
        final error = _mapError(e);
        if (!error.isRetryable || attempt >= AppConstants.maxRetries) {
          throw error;
        }
        // Simple linear backoff: 1s, 2s, ...
        await Future<void>.delayed(retryDelay * (attempt + 1));
      }
    }
  }

  static WgerApiException _mapError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return WgerApiException(WgerErrorKind.network, e.type.name);
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode ?? 0;
        return WgerApiException(
          status >= 500 ? WgerErrorKind.server : WgerErrorKind.badResponse,
          'HTTP $status',
        );
      case DioExceptionType.badCertificate:
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        if (e.error is FormatException) {
          return const WgerApiException(
            WgerErrorKind.badResponse,
            'Malformed JSON',
          );
        }
        return WgerApiException(WgerErrorKind.network, e.type.name);
    }
  }
}
