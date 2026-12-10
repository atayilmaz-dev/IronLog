import 'dart:math';

import '../../core/constants.dart';
import '../../core/log.dart';
import '../../core/result.dart';
import '../../core/validators.dart';
import '../../domain/one_rep_max.dart';
import '../local/app_database.dart';

/// Workout sessions and sets. Every write is validated and wrapped in a
/// [Result] so the UI never sees a raw exception.
class WorkoutRepository {
  WorkoutRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  WorkoutDao get _dao => _db.workoutDao;

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } catch (e) {
      logDebug('Database error: ${e.runtimeType}');
      return const Err(DatabaseFailure());
    }
  }

  // ---- Session lifecycle ----

  Future<Result<WorkoutSession?>> findActiveSession() =>
      _guard(_dao.findActiveSession);

  Future<Result<int>> startSession() =>
      _guard(() => _dao.startSession(_clock()));

  Future<Result<void>> finishSession(int sessionId, {String? note}) =>
      _guard(() => _dao.finishSession(
            sessionId,
            _clock(),
            Validators.normalizeNote(note),
          ));

  Future<Result<void>> discardSession(int sessionId) =>
      _guard(() => _dao.deleteSession(sessionId));

  // ---- Sets ----

  /// Validates raw text input and stores the set.
  Future<Result<int>> addSet({
    required int sessionId,
    required int exerciseId,
    required String repsText,
    required String weightText,
  }) async {
    final error = Validators.validateReps(repsText) ??
        Validators.validateWeight(weightText);
    if (error != null) return Err(ValidationFailure(error));

    return _guard(() => _dao.addSet(
          sessionId: sessionId,
          exerciseId: exerciseId,
          reps: Validators.parseReps(repsText),
          weightKg: Validators.parseWeight(weightText),
          createdAt: _clock(),
        ));
  }

  Future<Result<void>> deleteSet(int setId) =>
      _guard(() => _dao.deleteSet(setId));

  Stream<List<SetWithExercise>> watchSessionSets(int sessionId) =>
      _dao.watchSetsForSession(sessionId);

  // ---- History & progress ----

  Stream<List<SessionSummary>> watchHistory() => _dao.watchFinishedSessions();

  Stream<List<OneRmPoint>> watchOneRmSeries(int exerciseId) =>
      _dao.watchSetsForExercise(exerciseId).map(buildOneRmSeries);

  // ---- Exercises by name (programs, demo data) ----

  /// Finds an exercise by its exact name, or creates a local one (negative
  /// remoteId) so programs still work before the catalog is downloaded.
  Future<Exercise> _ensureExercise(String name) async {
    final existing = await _db.exerciseDao.findByName(name);
    if (existing != null) return existing;
    final localRemoteId = min(-1, await _db.exerciseDao.minRemoteId() - 1);
    final id = await _db.into(_db.exercises).insert(
          ExercisesCompanion.insert(
            remoteId: localRemoteId,
            name: name,
            updatedAt: _clock(),
          ),
        );
    return (_db.select(_db.exercises)..where((e) => e.id.equals(id)))
        .getSingle();
  }

  /// Resolves exercise names to rows, in order, creating missing ones.
  Future<Result<List<Exercise>>> resolveExercises(List<String> names) =>
      _guard(() => _db.transaction(() async => [
            for (final name in names) await _ensureExercise(name),
          ]));

  // ---- Demo data ----

  // Exact wger names of exercises that have photos, so demo workouts show
  // pictures. If the catalog is not downloaded they are created locally.
  static const _demoLifts = <String, double>{
    'Bench Press': 60,
    'Barbell Full Squat': 80,
    'Deadlifts': 100,
    'Shoulder Press, Barbell': 35,
    'Bent Over Rowing': 50,
  };

  /// Creates ~4 weeks of realistic, slowly progressing history so the demo
  /// never starts empty. Missing exercises are created locally.
  Future<Result<int>> seedDemoData() => _guard(() async {
        final random = Random(42);
        final now = _clock();
        return _db.transaction(() async {
          final exerciseIds = <String, int>{
            for (final name in _demoLifts.keys)
              name: (await _ensureExercise(name)).id,
          };

          var sessions = 0;
          // 3 sessions per week (Mon/Wed/Fri) for the past 4 weeks.
          for (var week = 4; week >= 1; week--) {
            for (final dayOffset in const [0, 2, 4]) {
              final day = DateTime(now.year, now.month, now.day)
                  .subtract(Duration(days: week * 7 - dayOffset));
              if (!day.isBefore(now)) continue;
              final start = day.add(const Duration(hours: 18));
              final sessionId = await _dao.startSession(start);
              final progress = (4 - week) * 2.5 + dayOffset * 0.5;

              final lifts = _demoLifts.entries.toList()..shuffle(random);
              for (final lift in lifts.take(3)) {
                final base = lift.value + progress;
                for (var set = 0; set < 3; set++) {
                  final reps = 8 - set + random.nextInt(3) - 1;
                  final weight = (base / 2.5).round() * 2.5;
                  await _dao.addSet(
                    sessionId: sessionId,
                    exerciseId: exerciseIds[lift.key]!,
                    reps: reps.clamp(AppConstants.minReps, 12),
                    weightKg: weight.toDouble(),
                    createdAt: start.add(Duration(minutes: set * 4)),
                  );
                }
              }
              await _dao.finishSession(
                sessionId,
                start.add(Duration(minutes: 45 + random.nextInt(30))),
                null,
              );
              sessions++;
            }
          }
          return sessions;
        });
      });
}
