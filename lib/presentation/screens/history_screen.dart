import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local/app_database.dart';
import '../providers/app_providers.dart';
import '../widgets/common.dart';
import '../widgets/demo_data.dart';

/// History tab: finished workouts, newest first.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: history.when(
        loading: () => loadingIndicator,
        error: (_, _) =>
            ErrorMessage(onRetry: () => ref.invalidate(historyProvider)),
        data: (sessions) {
          if (sessions.isEmpty) {
            return StateMessage(
              icon: Icons.history,
              title: 'No workouts yet',
              message: 'Finished workouts show up here.',
              actionLabel: 'Load demo data',
              onAction: () => loadDemoData(context, ref),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sessions.length,
            itemBuilder: (context, i) => _SessionCard(summary: sessions[i]),
          );
        },
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.summary});
  final SessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final session = summary.session;
    final theme = Theme.of(context);
    final duration = session.endedAt?.difference(session.startedAt);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SessionDetailScreen(summary: summary),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dayFormat.format(session.startedAt),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                [
                  timeFormat.format(session.startedAt),
                  if (duration != null) formatDuration(duration),
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Stat(label: 'Sets', value: '${summary.setCount}'),
                  const SizedBox(width: 24),
                  _Stat(
                    label: 'Volume',
                    value: '${formatVolume(summary.volumeKg)} kg',
                  ),
                ],
              ),
              if (session.note != null) ...[
                const SizedBox(height: 12),
                Text(
                  session.note!,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontStyle: FontStyle.italic),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        Text(value, style: theme.textTheme.titleLarge),
      ],
    );
  }
}

/// All sets of one finished workout.
class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.summary});
  final SessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(sessionSetsProvider(summary.session.id));
    return Scaffold(
      appBar: AppBar(title: Text(dayFormat.format(summary.session.startedAt))),
      body: sets.when(
        loading: () => loadingIndicator,
        error: (_, _) => ErrorMessage(
          onRetry: () => ref.invalidate(sessionSetsProvider(summary.session.id)),
        ),
        data: (sets) {
          if (sets.isEmpty) {
            return const StateMessage(
              icon: Icons.inbox_outlined,
              title: 'No sets in this workout',
            );
          }
          return ListView.separated(
            itemCount: sets.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final s = sets[i];
              return ListTile(
                title: Text(s.exercise.name),
                subtitle: Text('Set ${s.set.setIndex}'),
                trailing: Text(
                  '${s.set.reps} × ${formatKg(s.set.weightKg)} kg',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
