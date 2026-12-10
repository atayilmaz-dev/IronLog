import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/exercise_dao.dart';
import 'daos/workout_dao.dart';
import 'tables.dart';

export 'daos/exercise_dao.dart';
export 'daos/workout_dao.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Exercises, WorkoutSessions, WorkoutSets],
  daos: [ExerciseDao, WorkoutDao],
)
class AppDatabase extends _$AppDatabase {
  /// Pass an executor in tests (e.g. `NativeDatabase.memory()`).
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'ironlog'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // Each step upgrades exactly one version, so any old install can
          // jump forward. Existing workouts are never touched.
          if (from < 2) {
            // v2: exercise photos.
            await m.addColumn(exercises, exercises.imageUrl);
          }
        },
        beforeOpen: (details) async {
          // SQLite ships with foreign keys off; cascade delete needs them on.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
