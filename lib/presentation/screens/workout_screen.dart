import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/result.dart';
import '../../data/local/app_database.dart';
import '../../domain/one_rep_max.dart';
import '../providers/app_providers.dart';
import '../providers/core_providers.dart';
import '../widgets/add_set_sheet.dart';
import '../widgets/common.dart';
import '../widgets/exercise_image.dart';
import '../widgets/demo_data.dart';

/// Workout tab: start a session, log sets, finish.
class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionId = ref.watch(activeSessionProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout'),
        actions: [
          if (sessionId != null) ...[
            TextButton(
              onPressed: () => _finish(context, ref),
              child: const Text('Finish'),
            ),
            PopupMenuButton<void>(
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: () => _discard(context, ref),
                  child: const Text('Discard workout'),
                ),
              ],
            ),
          ] else
            PopupMenuButton<void>(
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: () => loadDemoData(context, ref),
                  child: const Text('Load demo data'),
                ),
              ],
            ),
        ],
      ),
      body: sessionId == null
          ? const _StartView()
          : _SessionView(sessionId: sessionId),
      floatingActionButton: sessionId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showAddSetSheet(context, sessionId: sessionId),
              icon: const Icon(Icons.add),
              label: const Text('Add set'),
            ),
    );
  }

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finish workout?'),
        content: TextField(
          controller: noteController,
          maxLength: AppConstants.maxNoteLength,
          decoration: const InputDecoration(
            labelText: 'Note (optional)',
            hintText: 'How did it feel?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
    final note = noteController.text;
    noteController.dispose();
    if (confirmed != true || !context.mounted) return;

    final result =
        await ref.read(activeSessionProvider.notifier).finish(note: note);
    if (!context.mounted) return;
    showSnack(
      context,
      result.failureOrNull?.message ?? 'Workout saved. Nice work!',
    );
  }

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text('All sets of this workout will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await ref.read(activeSessionProvider.notifier).discard();
    if (!context.mounted) return;
    showSnack(context, result.failureOrNull?.message ?? 'Workout discarded');
  }
}

class _StartView extends ConsumerStatefulWidget {
  const _StartView();

  @override
  ConsumerState<_StartView> createState() => _StartViewState();
}

class _StartViewState extends ConsumerState<_StartView> {
  bool _starting = false;

  Future<void> _start() async {
    setState(() => _starting = true);
    final result = await ref.read(activeSessionProvider.notifier).start();
    if (!mounted) return;
    setState(() => _starting = false);
    if (result case Err(:final failure)) showSnack(context, failure.message);
  }

  @override
  Widget build(BuildContext context) {
    return StateMessage(
      icon: Icons.fitness_center,
      title: 'Ready to lift?',
      message: 'Log every set in 3 taps. See your strength grow.',
      actionLabel: _starting ? 'Starting…' : 'Start workout',
      onAction: _starting ? null : _start,
    );
  }
}

class _SessionView extends ConsumerWidget {
  const _SessionView({required this.sessionId});
  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(sessionSetsProvider(sessionId));
    final plan = ref.watch(workoutPlanProvider);
    return sets.when(
      loading: () => loadingIndicator,
      error: (_, _) => ErrorMessage(
        onRetry: () => ref.invalidate(sessionSetsProvider(sessionId)),
      ),
      data: (sets) {
        if (sets.isEmpty && plan == null) {
          return const StateMessage(
            icon: Icons.timer_outlined,
            title: 'Workout started',
            message: 'Tap "Add set" to log your first set, '
                'or start a program from the Programs tab.',
          );
        }
        // Planned exercises first (program order), then anything else
        // logged, in the order it was first logged.
        final setsByExercise = <int, List<SetWithExercise>>{};
        for (final s in sets) {
          setsByExercise.putIfAbsent(s.exercise.id, () => []).add(s);
        }
        final groups = <_ExerciseGroup>[
          for (final item in plan?.items ?? const <PlannedExercise>[])
            _ExerciseGroup(
              item.exercise,
              setsByExercise.remove(item.exercise.id) ?? const [],
              item,
            ),
          for (final logged in setsByExercise.values)
            _ExerciseGroup(logged.first.exercise, logged, null),
        ];
        final volume = sets.fold<double>(
          0,
          (sum, s) => sum + s.set.reps * s.set.weightKg,
        );
        final theme = Theme.of(context);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: groups.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (plan != null)
                      Text(plan.title, style: theme.textTheme.titleLarge),
                    Text(
                      '${sets.length} sets · ${formatVolume(volume)} kg volume',
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              );
            }
            return _ExerciseGroupCard(
              sessionId: sessionId,
              group: groups[i - 1],
            );
          },
        );
      },
    );
  }
}

/// One exercise card: its logged sets and, if planned, its target.
class _ExerciseGroup {
  const _ExerciseGroup(this.exercise, this.sets, this.planned);
  final Exercise exercise;
  final List<SetWithExercise> sets;
  final PlannedExercise? planned;
}

class _ExerciseGroupCard extends ConsumerWidget {
  const _ExerciseGroupCard({required this.sessionId, required this.group});
  final int sessionId;
  final _ExerciseGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = group.exercise;
    final sets = group.sets;
    final planned = group.planned;
    final theme = Theme.of(context);
    final done = planned != null && sets.length >= planned.sets;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: ExerciseImage(exercise: exercise, size: 44),
              title: Text(exercise.name, style: theme.textTheme.titleMedium),
              subtitle: planned == null
                  ? null
                  : Row(
                      children: [
                        if (done) ...[
                          Icon(
                            Icons.check_circle,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          'Target ${planned.sets} × ${planned.reps} · '
                          '${sets.length}/${planned.sets} sets',
                        ),
                      ],
                    ),
              trailing: IconButton.filledTonal(
                tooltip: 'Add set',
                icon: const Icon(Icons.add),
                onPressed: () => showAddSetSheet(
                  context,
                  sessionId: sessionId,
                  exercise: exercise,
                  previous: sets.isEmpty ? null : sets.last.set,
                  initialReps: planned?.reps,
                ),
              ),
            ),
            if (sets.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'No sets yet. Tap + to log the first one.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            for (final s in sets)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 14,
                  child: Text('${s.set.setIndex}'),
                ),
                title: Text(
                  '${s.set.reps} × ${formatKg(s.set.weightKg)} kg',
                  style: theme.textTheme.bodyLarge,
                ),
                subtitle: Text(
                  'Est. 1RM ${formatKg(estimateOneRepMax(s.set.weightKg, s.set.reps).roundToDouble())} kg',
                ),
                trailing: IconButton(
                  tooltip: 'Delete set',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final result = await ref
                        .read(workoutRepositoryProvider)
                        .deleteSet(s.set.id);
                    if (result case Err(:final failure)) {
                      if (context.mounted) showSnack(context, failure.message);
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
