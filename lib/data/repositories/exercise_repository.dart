import 'package:drift/drift.dart';

import '../../core/log.dart';
import '../../core/result.dart';
import '../local/app_database.dart';
import '../remote/wger_api_client.dart';
import '../remote/wger_dtos.dart';

/// Exercise catalog. The local DB is the single source of truth; the API is
/// only used to fill it.
class ExerciseRepository {
  ExerciseRepository(this._db, this._api, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final WgerApiClient _api;
  final DateTime Function() _clock;

  /// Lists only exercises with a photo, so every row has a picture.
  /// If no photos were ever downloaded (e.g. the image request failed),
  /// falls back to the full catalog instead of showing an empty list.
  Stream<List<Exercise>> watchExercises({String query = ''}) async* {
    final hasImages = await _db.exerciseDao.countWithImage() > 0;
    yield* _db.exerciseDao.watchAll(query: query, onlyWithImages: hasImages);
  }

  Stream<List<Exercise>> watchExercisesWithHistory() =>
      _db.exerciseDao.watchWithHistory();

  Future<int> countExercises() => _db.exerciseDao.countAll();

  /// True when the catalog is missing or was stored before photos existed
  /// (schema v1), so a one-time refresh is worthwhile.
  Future<bool> needsSync() async =>
      await _db.exerciseDao.countAll() == 0 ||
      await _db.exerciseDao.countWithImage() == 0;

  /// Downloads the catalog and upserts it. Returns how many were stored.
  /// On failure the existing cached catalog stays untouched.
  Future<Result<int>> syncCatalog() async {
    final List<CatalogExercise> catalog;
    try {
      catalog = await _api.fetchCatalog();
    } on WgerApiException catch (e) {
      logDebug('Catalog sync failed: $e');
      return Err(switch (e.kind) {
        WgerErrorKind.network => const NetworkFailure(),
        WgerErrorKind.server => const ServerFailure(),
        WgerErrorKind.badResponse => const ParseFailure(),
      });
    } catch (e) {
      logDebug('Catalog sync failed unexpectedly: $e');
      return const Err(ParseFailure());
    }

    if (catalog.isEmpty) return const Err(ParseFailure());

    try {
      final now = _clock();
      await _db.exerciseDao.upsertAll([
        for (final e in catalog)
          ExercisesCompanion.insert(
            remoteId: e.remoteId,
            name: e.name,
            description: Value(e.description),
            categoryName: Value(e.categoryName),
            musclesText: Value(e.musclesText),
            imageUrl: Value(e.imageUrl),
            updatedAt: now,
          ),
      ]);
      return Success(catalog.length);
    } catch (e) {
      logDebug('Catalog save failed: $e');
      return const Err(DatabaseFailure());
    }
  }
}
