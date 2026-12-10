import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/result.dart';
import '../../data/local/app_database.dart';
import '../../domain/programs.dart';
import '../providers/app_providers.dart';
import '../widgets/common.dart';
import '../widgets/exercise_image.dart';

/// Programs tab: one ready-made workout per body region.
class ProgramsScreen extends StatelessWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Programs')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: builtInPrograms.length,
        itemBuilder: (context, i) => _ProgramCard(program: builtInPrograms[i]),
      ),
    );
  }
}

class _ProgramCard extends ConsumerWidget {
  const _ProgramCard({required this.program});
  final WorkoutProgram program;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exercises =
        ref.watch(programExercisesProvider(program.id)).value ?? const {};
    final cover = exercises[program.exercises.first.name];
    final totalSets = program.exercises.fold<int>(0, (sum, e) => sum + e.sets);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProgramDetailScreen(program: program),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _Thumb(exercise: cover, size: 72),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(program.title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      '${program.region} · ${program.exercises.length} '
                      'exercises · $totalSets sets',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Photo when the exercise is in the catalog, icon otherwise.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.exercise, required this.size});
  final Exercise? exercise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    if (e != null) return ExerciseImage(exercise: e, size: size);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(size / 6),
      ),
      child: Icon(
        Icons.fitness_center,
        size: size * 0.45,
        color: scheme.onSecondaryContainer,
      ),
    );
  }
}

/// Exercises of one program with their targets, and a start button.
class ProgramDetailScreen extends ConsumerStatefulWidget {
  const ProgramDetailScreen({super.key, required this.program});
  final WorkoutProgram program;

  @override
  ConsumerState<ProgramDetailScreen> createState() =>
      _ProgramDetailScreenState();
}

class _ProgramDetailScreenState extends ConsumerState<ProgramDetailScreen> {
  bool _starting = false;

  Future<void> _start() async {
    setState(() => _starting = true);
    final result = await ref
        .read(activeSessionProvider.notifier)
        .startProgram(widget.program);
    if (!mounted) return;
    setState(() => _starting = false);
    switch (result) {
      case Success():
        ref.read(homeTabProvider.notifier).select(HomeTab.workout);
        Navigator.of(context).pop();
        showSnack(context, '${widget.program.title} started. Let\'s go!');
      case Err(:final failure):
        showSnack(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final program = widget.program;
    final theme = Theme.of(context);
    final exercises =
        ref.watch(programExercisesProvider(program.id)).value ?? const {};
    final workoutRunning = ref.watch(activeSessionProvider) != null;

    return Scaffold(
      appBar: AppBar(title: Text(program.title)),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        itemCount: program.exercises.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final item = program.exercises[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _Thumb(exercise: exercises[item.name], size: 64),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(item.name, style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  Chip(label: Text(item.target)),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _starting ? null : _start,
        icon: _starting
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.play_arrow),
        label: Text(workoutRunning ? 'Add to current workout' : 'Start program'),
      ),
    );
  }
}
