import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result.dart';
import '../../data/local/app_database.dart';
import '../../domain/one_rep_max.dart';
import '../../domain/programs.dart';
import 'core_providers.dart';

// ---------------------------------------------------------------------------
// Exercise catalog
// ---------------------------------------------------------------------------

final exerciseListProvider =
    StreamProvider.autoDispose.family<List<Exercise>, String>(
  (ref, query) =>
      ref.watch(exerciseRepositoryProvider).watchExercises(query: query),
);

sealed class SyncState {
  const SyncState();
}

class SyncIdle extends SyncState {
  const SyncIdle();
}

class SyncRunning extends SyncState {
  const SyncRunning();
}

class SyncDone extends SyncState {
  const SyncDone(this.count);
  final int count;
}

class SyncFailed extends SyncState {
  const SyncFailed(this.failure);
  final Failure failure;
}

/// Downloads the wger catalog on demand. Guards against parallel syncs.
class CatalogSyncNotifier extends Notifier<SyncState> {
  @override
  SyncState build() => const SyncIdle();

  /// Syncs on first launch, or once after upgrading to photo support.
  Future<void> syncIfNeeded() async {
    if (await ref.read(exerciseRepositoryProvider).needsSync()) await sync();
  }

  Future<void> sync() async {
    if (state is SyncRunning) return;
    state = const SyncRunning();
    final result = await ref.read(exerciseRepositoryProvider).syncCatalog();
    state = switch (result) {
      Success(:final value) => SyncDone(value),
      Err(:final failure) => SyncFailed(failure),
    };
    // Photos may have just arrived: re-evaluate the photo-only filter.
    if (result.isSuccess) ref.invalidate(exerciseListProvider);
  }
}

final catalogSyncProvider =
    NotifierProvider<CatalogSyncNotifier, SyncState>(CatalogSyncNotifier.new);

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

abstract final class HomeTab {
  static const workout = 0;
  static const programs = 1;
  static const exercises = 2;
  static const history = 3;
  static const progress = 4;
  static const count = 5;
}

/// Selected bottom-navigation tab, so other screens can switch tabs.
class HomeTabNotifier extends Notifier<int> {
  // Debug aid: `--dart-define=INITIAL_TAB=2` opens a tab directly.
  @override
  int build() =>
      const int.fromEnvironment('INITIAL_TAB').clamp(0, HomeTab.count - 1);

  void select(int index) => state = index;
}

final homeTabProvider = NotifierProvider<HomeTabNotifier, int>(
  HomeTabNotifier.new,
);

// ---------------------------------------------------------------------------
// Programs
// ---------------------------------------------------------------------------

/// Catalog rows for a program's exercises (for photos). Missing names are
/// simply absent until the catalog is downloaded.
final programExercisesProvider =
    FutureProvider.autoDispose.family<Map<String, Exercise>, String>(
  (ref, programId) {
    ref.watch(catalogSyncProvider); // refresh after a sync
    final program = builtInPrograms.firstWhere((p) => p.id == programId);
    return ref
        .watch(databaseProvider)
        .exerciseDao
        .findByNames([for (final e in program.exercises) e.name]);
  },
);

/// An exercise planned for the current workout, with its target.
class PlannedExercise {
  const PlannedExercise({
    required this.exercise,
    required this.sets,
    required this.reps,
  });
  final Exercise exercise;
  final int sets;
  final int reps;
}

/// The program loaded into the running workout (kept in memory only).
class WorkoutPlan {
  const WorkoutPlan({required this.title, required this.items});
  final String title;
  final List<PlannedExercise> items;

  PlannedExercise? forExercise(int exerciseId) {
    for (final item in items) {
      if (item.exercise.id == exerciseId) return item;
    }
    return null;
  }
}

class WorkoutPlanNotifier extends Notifier<WorkoutPlan?> {
  @override
  WorkoutPlan? build() => null;

  /// Adds a program's exercises, skipping ones already planned.
  void add(String title, List<PlannedExercise> items) {
    final current = state;
    if (current == null) {
      state = WorkoutPlan(title: title, items: items);
      return;
    }
    final known = {for (final i in current.items) i.exercise.id};
    state = WorkoutPlan(
      title: '${current.title} + $title',
      items: [
        ...current.items,
        ...items.where((i) => !known.contains(i.exercise.id)),
      ],
    );
  }

  void clear() => state = null;
}

final workoutPlanProvider =
    NotifierProvider<WorkoutPlanNotifier, WorkoutPlan?>(WorkoutPlanNotifier.new);

// ---------------------------------------------------------------------------
// Active workout session
// ---------------------------------------------------------------------------

/// Id of the session in progress, or null when no workout is running.
class ActiveSessionNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void resume(int sessionId) => state = sessionId;

  /// Starts a workout (or reuses the running one) with a program's
  /// exercises planned in order.
  Future<Result<void>> startProgram(WorkoutProgram program) async {
    final repo = ref.read(workoutRepositoryProvider);
    final resolved = await repo
        .resolveExercises([for (final e in program.exercises) e.name]);
    if (resolved case Err(:final failure)) return Err(failure);
    final exercises = resolved.valueOrNull!;

    if (state == null) {
      final started = await start();
      if (started case Err(:final failure)) return Err(failure);
    }
    ref.read(workoutPlanProvider.notifier).add(program.title, [
      for (var i = 0; i < exercises.length; i++)
        PlannedExercise(
          exercise: exercises[i],
          sets: program.exercises[i].sets,
          reps: program.exercises[i].reps,
        ),
    ]);
    return const Success(null);
  }

  Future<Result<int>> start() async {
    final result = await ref.read(workoutRepositoryProvider).startSession();
    if (result case Success(:final value)) state = value;
    return result;
  }

  Future<Result<void>> finish({String? note}) async {
    final id = state;
    if (id == null) return const Success(null);
    final result =
        await ref.read(workoutRepositoryProvider).finishSession(id, note: note);
    if (result.isSuccess) {
      state = null;
      ref.read(workoutPlanProvider.notifier).clear();
    }
    return result;
  }

  Future<Result<void>> discard() async {
    final id = state;
    if (id == null) return const Success(null);
    final result = await ref.read(workoutRepositoryProvider).discardSession(id);
    if (result.isSuccess) {
      state = null;
      ref.read(workoutPlanProvider.notifier).clear();
    }
    return result;
  }
}

final activeSessionProvider =
    NotifierProvider<ActiveSessionNotifier, int?>(ActiveSessionNotifier.new);

final sessionSetsProvider =
    StreamProvider.autoDispose.family<List<SetWithExercise>, int>(
  (ref, sessionId) =>
      ref.watch(workoutRepositoryProvider).watchSessionSets(sessionId),
);

// ---------------------------------------------------------------------------
// History & progress
// ---------------------------------------------------------------------------

final historyProvider = StreamProvider.autoDispose<List<SessionSummary>>(
  (ref) => ref.watch(workoutRepositoryProvider).watchHistory(),
);

final exercisesWithHistoryProvider = StreamProvider.autoDispose<List<Exercise>>(
  (ref) => ref.watch(exerciseRepositoryProvider).watchExercisesWithHistory(),
);

final oneRmSeriesProvider =
    StreamProvider.autoDispose.family<List<OneRmPoint>, int>(
  (ref, exerciseId) =>
      ref.watch(workoutRepositoryProvider).watchOneRmSeries(exerciseId),
);
