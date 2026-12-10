import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../providers/core_providers.dart';
import '../widgets/common.dart';
import 'exercises_screen.dart';
import 'history_screen.dart';
import 'programs_screen.dart';
import 'progress_screen.dart';
import 'workout_screen.dart';

/// Root scaffold with bottom navigation between the four main screens.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onStartup());
  }

  Future<void> _onStartup() async {
    // Fire and forget: the exercises tab shows progress and errors.
    ref.read(catalogSyncProvider.notifier).syncIfNeeded();
    await _offerSessionRecovery();
  }

  /// If the app was killed mid-workout, ask whether to resume or discard.
  Future<void> _offerSessionRecovery() async {
    final repo = ref.read(workoutRepositoryProvider);
    final session = (await repo.findActiveSession()).valueOrNull;
    if (session == null || !mounted) return;

    final resume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.restore),
        title: const Text('Unfinished workout'),
        content: Text(
          'You started a workout on ${dayFormat.format(session.startedAt)} '
          'at ${timeFormat.format(session.startedAt)}. '
          'Resume it or discard it?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Resume'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (resume == true) {
      ref.read(activeSessionProvider.notifier).resume(session.id);
      ref.read(homeTabProvider.notifier).select(HomeTab.workout);
    } else {
      final result = await repo.discardSession(session.id);
      if (mounted) {
        showSnack(context, result.failureOrNull?.message ?? 'Workout discarded');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(catalogSyncProvider, (previous, next) {
      if (next is SyncDone && previous is SyncRunning) {
        showSnack(context, 'Exercise catalog ready: ${next.count} exercises');
      }
    });

    final index = ref.watch(homeTabProvider);
    return Scaffold(
      // Order must match the HomeTab constants.
      body: IndexedStack(
        index: index,
        children: const [
          WorkoutScreen(),
          ProgramsScreen(),
          ExercisesScreen(),
          HistoryScreen(),
          ProgressScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: ref.read(homeTabProvider.notifier).select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Workout',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Programs',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt),
            label: 'Exercises',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart),
            label: 'Progress',
          ),
        ],
      ),
    );
  }
}
