import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/local/app_database.dart';

ExercisesCompanion exercise(int remoteId, String name) =>
    ExercisesCompanion.insert(
      remoteId: remoteId,
      name: name,
      updatedAt: DateTime(2026, 11, 30),
    );

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('upsert by remoteId updates instead of duplicating', () async {
    await db.exerciseDao.upsertAll([exercise(10, 'Squat')]);
    await db.exerciseDao.upsertAll([exercise(10, 'Back Squat'), exercise(11, 'Deadlift')]);

    expect(await db.exerciseDao.countAll(), 2);
    final all = await db.exerciseDao.watchAll().first;
    expect(all.map((e) => e.name), ['Back Squat', 'Deadlift']);
    final filtered = await db.exerciseDao.watchAll(query: 'dead').first;
    expect(filtered.single.name, 'Deadlift');
  });

  test('sets are numbered per exercise and totals are summed', () async {
    await db.exerciseDao.upsertAll([exercise(1, 'Bench'), exercise(2, 'Row')]);
    final bench = (await db.exerciseDao.findByName('Bench'))!;
    final row = (await db.exerciseDao.findByName('Row'))!;
    final dao = db.workoutDao;
    final start = DateTime(2026, 11, 30, 18);

    final sessionId = await dao.startSession(start);
    expect((await dao.findActiveSession())!.id, sessionId);

    Future<void> add(Exercise e, int reps, double kg) => dao.addSet(
        sessionId: sessionId,
        exerciseId: e.id,
        reps: reps,
        weightKg: kg,
        createdAt: start);
    await add(bench, 10, 60);
    await add(bench, 8, 70);
    await add(row, 10, 50);

    final sets = await dao.watchSetsForSession(sessionId).first;
    expect(sets.map((s) => s.set.setIndex), [1, 2, 1]);

    await dao.finishSession(sessionId, start.add(const Duration(hours: 1)), 'ok');
    expect(await dao.findActiveSession(), isNull);

    final history = await dao.watchFinishedSessions().first;
    expect(history.single.setCount, 3);
    expect(history.single.volumeKg, 10 * 60 + 8 * 70 + 10 * 50);

    final withHistory = await db.exerciseDao.watchWithHistory().first;
    expect(withHistory.map((e) => e.name), ['Bench', 'Row']);
    expect(await dao.watchSetsForExercise(bench.id).first, hasLength(2));
  });

  test('unfinished sessions are excluded from history and progress', () async {
    await db.exerciseDao.upsertAll([exercise(1, 'Bench')]);
    final bench = (await db.exerciseDao.findByName('Bench'))!;
    final id = await db.workoutDao.startSession(DateTime(2026, 11, 30));
    await db.workoutDao.addSet(
        sessionId: id,
        exerciseId: bench.id,
        reps: 5,
        weightKg: 80,
        createdAt: DateTime(2026, 11, 30));

    expect(await db.workoutDao.watchFinishedSessions().first, isEmpty);
    expect(await db.workoutDao.watchSetsForExercise(bench.id).first, isEmpty);
  });

  test('deleting a session cascades to its sets', () async {
    await db.exerciseDao.upsertAll([exercise(1, 'Bench')]);
    final bench = (await db.exerciseDao.findByName('Bench'))!;
    final id = await db.workoutDao.startSession(DateTime(2026, 11, 30));
    await db.workoutDao.addSet(
        sessionId: id,
        exerciseId: bench.id,
        reps: 5,
        weightKg: 80,
        createdAt: DateTime(2026, 11, 30));

    await db.workoutDao.deleteSession(id);
    final remaining = await db.select(db.workoutSets).get();
    expect(remaining, isEmpty);
  });

  test('migration v1 -> v2 adds imageUrl and keeps existing data', () async {
    final executor = NativeDatabase.memory(setup: (raw) {
      // Exact v1 schema as shipped, with one exercise already stored.
      raw.execute('''
        CREATE TABLE exercises (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          remote_id INTEGER NOT NULL UNIQUE,
          name TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          category_name TEXT NOT NULL DEFAULT '',
          muscles_text TEXT NOT NULL DEFAULT '',
          updated_at INTEGER NOT NULL
        );
        CREATE TABLE workout_sessions (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          started_at INTEGER NOT NULL,
          ended_at INTEGER NULL,
          note TEXT NULL
        );
        CREATE TABLE workout_sets (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          session_id INTEGER NOT NULL REFERENCES workout_sessions (id) ON DELETE CASCADE,
          exercise_id INTEGER NOT NULL REFERENCES exercises (id),
          set_index INTEGER NOT NULL,
          reps INTEGER NOT NULL,
          weight_kg REAL NOT NULL,
          created_at INTEGER NOT NULL
        );
        INSERT INTO exercises (remote_id, name, updated_at) VALUES (7, 'Squat', 0);
        PRAGMA user_version = 1;
      ''');
    });
    final migrated = AppDatabase(executor);
    addTearDown(migrated.close);

    final squat = (await migrated.exerciseDao.findByName('Squat'))!;
    expect(squat.imageUrl, isNull);
    expect(await migrated.exerciseDao.countWithImage(), 0);

    await migrated.exerciseDao.upsertAll([
      ExercisesCompanion.insert(
        remoteId: 7,
        name: 'Squat',
        imageUrl: const Value('https://wger.de/squat.png'),
        updatedAt: DateTime(2026, 12, 1),
      ),
    ]);
    expect(await migrated.exerciseDao.countWithImage(), 1);
  });

  test('foreign keys are enforced', () async {
    final id = await db.workoutDao.startSession(DateTime(2026, 11, 30));
    expect(
      () => db.workoutDao.addSet(
          sessionId: id,
          exerciseId: 999,
          reps: 5,
          weightKg: 80,
          createdAt: DateTime(2026, 11, 30)),
      throwsA(anything),
    );
  });
}
