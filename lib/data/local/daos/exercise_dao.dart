import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'exercise_dao.g.dart';

@DriftAccessor(tables: [Exercises, WorkoutSets])
class ExerciseDao extends DatabaseAccessor<AppDatabase>
    with _$ExerciseDaoMixin {
  ExerciseDao(super.attachedDatabase);

  /// Inserts or updates exercises by `remoteId` in a single transaction.
  Future<void> upsertAll(List<ExercisesCompanion> rows) async {
    await batch((b) {
      for (final row in rows) {
        b.insert(
          exercises,
          row,
          onConflict: DoUpdate((_) => row, target: [exercises.remoteId]),
        );
      }
    });
  }

  /// Watches the catalog, optionally filtered by name (case-insensitive)
  /// and to exercises that have a photo.
  Stream<List<Exercise>> watchAll({
    String query = '',
    bool onlyWithImages = false,
  }) {
    final q = select(exercises)..orderBy([(e) => OrderingTerm.asc(e.name)]);
    if (onlyWithImages) q.where((e) => e.imageUrl.isNotNull());
    final trimmed = query.trim();
    if (trimmed.isNotEmpty) {
      q.where((e) => e.name.lower().contains(trimmed.toLowerCase()));
    }
    return q.watch();
  }

  Future<int> countAll() async {
    final count = exercises.id.count();
    final row = await (selectOnly(exercises)..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> countWithImage() async {
    final count = exercises.id.count();
    final row = await (selectOnly(exercises)
          ..addColumns([count])
          ..where(exercises.imageUrl.isNotNull()))
        .getSingle();
    return row.read(count) ?? 0;
  }

  /// Smallest remoteId in use (local exercises use negative ids), or 0.
  Future<int> minRemoteId() async {
    final minId = exercises.remoteId.min();
    final row = await (selectOnly(exercises)..addColumns([minId])).getSingle();
    return row.read(minId) ?? 0;
  }

  /// Looks up several exercises by exact name (missing names are skipped).
  Future<Map<String, Exercise>> findByNames(List<String> names) async {
    final rows =
        await (select(exercises)..where((e) => e.name.isIn(names))).get();
    return {for (final e in rows) e.name: e};
  }

  Future<Exercise?> findByName(String name) => (select(exercises)
        ..where((e) => e.name.equals(name))
        ..limit(1))
      .getSingleOrNull();

  /// Exercises that have at least one logged set, for the progress picker.
  Stream<List<Exercise>> watchWithHistory() {
    final q = select(exercises).join([
      innerJoin(workoutSets, workoutSets.exerciseId.equalsExp(exercises.id)),
    ])
      ..groupBy([exercises.id])
      ..orderBy([OrderingTerm.asc(exercises.name)]);
    return q.map((row) => row.readTable(exercises)).watch();
  }
}
