import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'workout_dao.g.dart';

/// A set together with the exercise it belongs to.
class SetWithExercise {
  const SetWithExercise(this.set, this.exercise);
  final WorkoutSet set;
  final Exercise exercise;
}

/// A finished session with its totals, for the history list.
class SessionSummary {
  const SessionSummary({
    required this.session,
    required this.setCount,
    required this.volumeKg,
  });
  final WorkoutSession session;
  final int setCount;

  /// Sum of reps * weight over all sets.
  final double volumeKg;
}

/// A set together with the start time of its (finished) session.
class SetInSession {
  const SetInSession({
    required this.sessionId,
    required this.sessionStartedAt,
    required this.reps,
    required this.weightKg,
  });
  final int sessionId;
  final DateTime sessionStartedAt;
  final int reps;
  final double weightKg;
}

@DriftAccessor(tables: [WorkoutSessions, WorkoutSets, Exercises])
class WorkoutDao extends DatabaseAccessor<AppDatabase> with _$WorkoutDaoMixin {
  WorkoutDao(super.attachedDatabase);

  // ---- Sessions ----

  /// The most recent unfinished session, if any (used for crash recovery).
  Future<WorkoutSession?> findActiveSession() => (select(workoutSessions)
        ..where((s) => s.endedAt.isNull())
        ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
        ..limit(1))
      .getSingleOrNull();

  Future<int> startSession(DateTime startedAt) => into(workoutSessions)
      .insert(WorkoutSessionsCompanion.insert(startedAt: startedAt));

  Future<void> finishSession(int sessionId, DateTime endedAt, String? note) =>
      (update(workoutSessions)..where((s) => s.id.equals(sessionId))).write(
        WorkoutSessionsCompanion(endedAt: Value(endedAt), note: Value(note)),
      );

  /// Deletes the session; its sets go with it (ON DELETE CASCADE).
  Future<void> deleteSession(int sessionId) =>
      (delete(workoutSessions)..where((s) => s.id.equals(sessionId))).go();

  // ---- Sets ----

  /// Adds a set, numbering it after the existing sets of the same exercise.
  Future<int> addSet({
    required int sessionId,
    required int exerciseId,
    required int reps,
    required double weightKg,
    required DateTime createdAt,
  }) {
    return transaction(() async {
      final count = workoutSets.id.count();
      final existing = await (selectOnly(workoutSets)
            ..addColumns([count])
            ..where(workoutSets.sessionId.equals(sessionId) &
                workoutSets.exerciseId.equals(exerciseId)))
          .map((row) => row.read(count) ?? 0)
          .getSingle();
      return into(workoutSets).insert(
        WorkoutSetsCompanion.insert(
          sessionId: sessionId,
          exerciseId: exerciseId,
          setIndex: existing + 1,
          reps: reps,
          weightKg: weightKg,
          createdAt: createdAt,
        ),
      );
    });
  }

  Future<void> deleteSet(int setId) =>
      (delete(workoutSets)..where((s) => s.id.equals(setId))).go();

  Stream<List<SetWithExercise>> watchSetsForSession(int sessionId) {
    final q = select(workoutSets).join([
      innerJoin(exercises, exercises.id.equalsExp(workoutSets.exerciseId)),
    ])
      ..where(workoutSets.sessionId.equals(sessionId))
      ..orderBy([
        OrderingTerm.asc(workoutSets.createdAt),
        OrderingTerm.asc(workoutSets.id),
      ]);
    return q
        .map((row) => SetWithExercise(
              row.readTable(workoutSets),
              row.readTable(exercises),
            ))
        .watch();
  }

  // ---- History & progress ----

  Stream<List<SessionSummary>> watchFinishedSessions() {
    final setCount = workoutSets.id.count();
    final volume = (workoutSets.reps.cast<double>() * workoutSets.weightKg).sum();
    final q = select(workoutSessions).join([
      leftOuterJoin(
        workoutSets,
        workoutSets.sessionId.equalsExp(workoutSessions.id),
        useColumns: false,
      ),
    ])
      ..addColumns([setCount, volume])
      ..where(workoutSessions.endedAt.isNotNull())
      ..groupBy([workoutSessions.id])
      ..orderBy([OrderingTerm.desc(workoutSessions.startedAt)]);
    return q
        .map((row) => SessionSummary(
              session: row.readTable(workoutSessions),
              setCount: row.read(setCount) ?? 0,
              volumeKg: row.read(volume) ?? 0,
            ))
        .watch();
  }

  /// All sets of one exercise from finished sessions, oldest first.
  Stream<List<SetInSession>> watchSetsForExercise(int exerciseId) {
    final q = select(workoutSets).join([
      innerJoin(
        workoutSessions,
        workoutSessions.id.equalsExp(workoutSets.sessionId),
      ),
    ])
      ..where(workoutSets.exerciseId.equals(exerciseId) &
          workoutSessions.endedAt.isNotNull())
      ..orderBy([OrderingTerm.asc(workoutSessions.startedAt)]);
    return q.map((row) {
      final set = row.readTable(workoutSets);
      final session = row.readTable(workoutSessions);
      return SetInSession(
        sessionId: session.id,
        sessionStartedAt: session.startedAt,
        reps: set.reps,
        weightKg: set.weightKg,
      );
    }).watch();
  }
}
