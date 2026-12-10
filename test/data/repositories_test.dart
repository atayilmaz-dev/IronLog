import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/result.dart';
import 'package:ironlog/data/local/app_database.dart';
import 'package:ironlog/data/remote/wger_api_client.dart';
import 'package:ironlog/data/remote/wger_dtos.dart';
import 'package:ironlog/data/repositories/exercise_repository.dart';
import 'package:ironlog/data/repositories/workout_repository.dart';

class FakeApi extends WgerApiClient {
  FakeApi(this.onFetch);
  final Future<List<CatalogExercise>> Function() onFetch;

  @override
  Future<List<CatalogExercise>> fetchCatalog() => onFetch();
}

const bench = CatalogExercise(
  remoteId: 73,
  name: 'Bench Press',
  description: 'Press it',
  categoryName: 'Chest',
  musclesText: 'Chest',
);

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  group('ExerciseRepository.syncCatalog', () {
    test('stores the catalog and is idempotent', () async {
      final repo = ExerciseRepository(db, FakeApi(() async => [bench]));
      expect((await repo.syncCatalog()).valueOrNull, 1);
      expect((await repo.syncCatalog()).valueOrNull, 1);
      expect(await repo.countExercises(), 1);
    });

    test('offline: returns NetworkFailure and keeps the cached catalog',
        () async {
      await ExerciseRepository(db, FakeApi(() async => [bench])).syncCatalog();
      final offline = ExerciseRepository(
        db,
        FakeApi(() async => throw const WgerApiException(
              WgerErrorKind.network,
              'connectionError',
            )),
      );
      final result = await offline.syncCatalog();
      expect(result.failureOrNull, isA<NetworkFailure>());
      expect(await offline.countExercises(), 1);
    });

    test('lists only exercises with photos once photos exist', () async {
      const noPhoto = CatalogExercise(
        remoteId: 1,
        name: 'Air Squat',
        description: '',
        categoryName: 'Legs',
        musclesText: '',
      );
      final repo = ExerciseRepository(db, FakeApi(() async => [noPhoto]));
      await repo.syncCatalog();
      // No photos anywhere: fall back to the full list instead of empty.
      expect((await repo.watchExercises().first).single.name, 'Air Squat');

      final withPhoto = ExerciseRepository(
        db,
        FakeApi(() async => [
              noPhoto,
              const CatalogExercise(
                remoteId: 73,
                name: 'Bench Press',
                description: '',
                categoryName: 'Chest',
                musclesText: 'Chest',
                imageUrl: 'https://wger.de/bench.png',
              ),
            ]),
      );
      await withPhoto.syncCatalog();
      expect((await withPhoto.watchExercises().first).single.name, 'Bench Press');
      expect(await withPhoto.countExercises(), 2); // hidden, not deleted
    });

    test('server error and malformed data map to typed failures', () async {
      Future<Failure?> failureFor(WgerErrorKind kind) async =>
          (await ExerciseRepository(
            db,
            FakeApi(() async => throw WgerApiException(kind, 'x')),
          ).syncCatalog())
              .failureOrNull;
      expect(await failureFor(WgerErrorKind.server), isA<ServerFailure>());
      expect(await failureFor(WgerErrorKind.badResponse), isA<ParseFailure>());
    });
  });

  group('WorkoutRepository', () {
    test('rejects invalid input without touching the database', () async {
      final repo = WorkoutRepository(db);
      final sessionId = (await repo.startSession()).valueOrNull!;
      for (final (reps, weight) in [
        ('0', '50'),
        ('10', '-5'),
        ('10', '99999'),
        ('', ''),
      ]) {
        final result = await repo.addSet(
          sessionId: sessionId,
          exerciseId: 1,
          repsText: reps,
          weightText: weight,
        );
        expect(result.failureOrNull, isA<ValidationFailure>(),
            reason: '$reps / $weight');
      }
      expect(await db.select(db.workoutSets).get(), isEmpty);
    });

    test('a database error becomes a DatabaseFailure', () async {
      final repo = WorkoutRepository(db);
      final sessionId = (await repo.startSession()).valueOrNull!;
      final result = await repo.addSet(
        sessionId: sessionId,
        exerciseId: 999, // no such exercise -> foreign key violation
        repsText: '5',
        weightText: '80',
      );
      expect(result.failureOrNull, isA<DatabaseFailure>());
    });

    test('demo data creates finished, progressing history', () async {
      final repo = WorkoutRepository(db, clock: () => DateTime(2026, 12, 1, 12));
      final seeded = (await repo.seedDemoData()).valueOrNull!;
      expect(seeded, 12);

      final history = await repo.watchHistory().first;
      expect(history, hasLength(12));
      expect(history.every((s) => s.setCount == 9), isTrue);
      expect((await repo.findActiveSession()).valueOrNull, isNull);

      final benchId = (await db.exerciseDao.findByName('Bench Press'))!.id;
      final series = await repo.watchOneRmSeries(benchId).first;
      expect(series, isNotEmpty);
      expect(series.last.oneRepMaxKg, greaterThan(series.first.oneRepMaxKg));
    });

    test('resolveExercises reuses catalog rows and creates missing ones',
        () async {
      await ExerciseRepository(db, FakeApi(() async => [bench])).syncCatalog();
      final repo = WorkoutRepository(db);

      final first = (await repo.resolveExercises(
        ['Bench Press', 'Dips', 'Fly With Dumbbells'],
      ))
          .valueOrNull!;
      expect(first.map((e) => e.name),
          ['Bench Press', 'Dips', 'Fly With Dumbbells']);
      expect(first[0].remoteId, 73); // from the catalog
      expect(first[1].remoteId, lessThan(0)); // created locally
      expect(first[2].remoteId, lessThan(first[1].remoteId)); // unique

      // Resolving again does not create duplicates.
      await repo.resolveExercises(['Dips', 'Fly With Dumbbells']);
      expect(await db.exerciseDao.countAll(), 3);
    });

    test('finish trims the note and ends the session', () async {
      final repo = WorkoutRepository(db);
      final id = (await repo.startSession()).valueOrNull!;
      await repo.finishSession(id, note: '  great day  ');
      final session = await (db.select(db.workoutSessions)
            ..where((s) => s.id.equals(id)))
          .getSingle();
      expect(session.note, 'great day');
      expect(session.endedAt, isNotNull);
    });
  });
}
