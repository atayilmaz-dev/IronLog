import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local/app_database.dart';
import '../providers/app_providers.dart';
import '../widgets/common.dart';
import '../widgets/exercise_image.dart';

/// Catalog tab: browse and search exercises.
class ExercisesScreen extends ConsumerWidget {
  const ExercisesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncing = ref.watch(catalogSyncProvider) is SyncRunning;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        actions: [
          IconButton(
            tooltip: 'Refresh catalog',
            onPressed: syncing
                ? null
                : () => ref.read(catalogSyncProvider.notifier).sync(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ExerciseList(onTap: (e) => _showDetails(context, e)),
    );
  }

  void _showDetails(BuildContext context, Exercise exercise) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        maxChildSize: 0.9,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          children: [
            if (exercise.imageUrl != null) ...[
              Center(child: ExerciseImage(exercise: exercise, size: 220)),
              const SizedBox(height: 16),
            ],
            Text(exercise.name, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (exercise.categoryName.isNotEmpty)
                  Chip(label: Text(exercise.categoryName)),
                if (exercise.musclesText.isNotEmpty)
                  Chip(label: Text(exercise.musclesText)),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              exercise.description.isEmpty
                  ? 'No description available.'
                  : exercise.description,
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the catalog as a picker and returns the chosen exercise.
Future<Exercise?> pickExercise(BuildContext context) =>
    Navigator.of(context).push<Exercise>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Choose exercise')),
          body: ExerciseList(onTap: (e) => Navigator.pop(context, e)),
        ),
      ),
    );

/// Searchable list with sync status. Shared by the tab and the picker.
class ExerciseList extends ConsumerStatefulWidget {
  const ExerciseList({super.key, required this.onTap});
  final ValueChanged<Exercise> onTap;

  @override
  ConsumerState<ExerciseList> createState() => _ExerciseListState();
}

class _ExerciseListState extends ConsumerState<ExerciseList> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(catalogSyncProvider);
    final exercises = ref.watch(exerciseListProvider(_query));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SearchBar(
            controller: _searchController,
            hintText: 'Search exercises',
            leading: const Icon(Icons.search),
            trailing: [
              if (_query.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
            ],
            onChanged: (value) => setState(() => _query = value.trim()),
          ),
        ),
        if (sync is SyncRunning) const LinearProgressIndicator(),
        if (sync is SyncFailed)
          _SyncErrorBanner(
            message: sync.failure.message,
            onRetry: () => ref.read(catalogSyncProvider.notifier).sync(),
          ),
        Expanded(
          child: exercises.when(
            loading: () => loadingIndicator,
            error: (_, _) => ErrorMessage(
              onRetry: () => ref.invalidate(exerciseListProvider(_query)),
            ),
            data: (items) {
              if (items.isEmpty) return _emptyState(sync);
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final e = items[i];
                  return ListTile(
                    leading: ExerciseImage(exercise: e),
                    title: Text(e.name),
                    subtitle: Text(
                      [e.categoryName, e.musclesText]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => widget.onTap(e),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _emptyState(SyncState sync) {
    if (_query.isNotEmpty) {
      return StateMessage(
        icon: Icons.search_off,
        title: 'No match for "$_query"',
      );
    }
    if (sync is SyncRunning) {
      return const StateMessage(
        icon: Icons.cloud_download_outlined,
        title: 'Downloading exercises…',
        message: 'This only happens once. After that IronLog works offline.',
      );
    }
    return StateMessage(
      icon: Icons.fitness_center,
      title: 'No exercises yet',
      message: 'Download the free wger exercise catalog to get started.',
      actionLabel: 'Download catalog',
      onAction: () => ref.read(catalogSyncProvider.notifier).sync(),
    );
  }
}

class _SyncErrorBanner extends StatelessWidget {
  const _SyncErrorBanner({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            Icon(Icons.wifi_off, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
