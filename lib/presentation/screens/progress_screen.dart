import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local/app_database.dart';
import '../../domain/one_rep_max.dart';
import '../providers/app_providers.dart';
import '../widgets/common.dart';
import '../widgets/demo_data.dart';

/// Progress tab: estimated 1RM over time for one exercise.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  int? _selectedId;

  @override
  Widget build(BuildContext context) {
    final exercises = ref.watch(exercisesWithHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: exercises.when(
        loading: () => loadingIndicator,
        error: (_, _) => ErrorMessage(
          onRetry: () => ref.invalidate(exercisesWithHistoryProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return StateMessage(
              icon: Icons.show_chart,
              title: 'No progress to show yet',
              message: 'Finish a few workouts and your strength curve '
                  'appears here.',
              actionLabel: 'Load demo data',
              onAction: () => loadDemoData(context, ref),
            );
          }
          final selected = items.firstWhere(
            (e) => e.id == _selectedId,
            orElse: () => items.first,
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownMenu<int>(
                key: ValueKey(items.length),
                expandedInsets: EdgeInsets.zero,
                label: const Text('Exercise'),
                initialSelection: selected.id,
                onSelected: (id) => setState(() => _selectedId = id),
                dropdownMenuEntries: [
                  for (final e in items)
                    DropdownMenuEntry(value: e.id, label: e.name),
                ],
              ),
              const SizedBox(height: 16),
              _ExerciseProgress(exercise: selected),
            ],
          );
        },
      ),
    );
  }
}

class _ExerciseProgress extends ConsumerWidget {
  const _ExerciseProgress({required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(oneRmSeriesProvider(exercise.id));
    return series.when(
      loading: () => const SizedBox(height: 280, child: loadingIndicator),
      error: (_, _) => ErrorMessage(
        onRetry: () => ref.invalidate(oneRmSeriesProvider(exercise.id)),
      ),
      data: (points) {
        if (points.isEmpty) {
          return const StateMessage(
            icon: Icons.show_chart,
            title: 'No finished workouts with this exercise',
          );
        }
        final first = points.first.oneRepMaxKg;
        final latest = points.last.oneRepMaxKg;
        final best = points.map((p) => p.oneRepMaxKg).reduce(max);
        final change = latest - first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _StatTile(label: 'Latest 1RM', value: '${latest.round()} kg'),
                _StatTile(label: 'Best', value: '${best.round()} kg'),
                _StatTile(
                  label: 'Change',
                  value: '${change >= 0 ? '+' : ''}${change.round()} kg',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 24, 24, 8),
                child: points.length < 2
                    ? const SizedBox(
                        height: 120,
                        child: Center(
                          child: Text(
                            'Log this exercise in one more workout\n'
                            'to see a trend line.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : SizedBox(height: 260, child: _OneRmChart(points: points)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Estimated 1RM (Epley): weight × (1 + reps / 30), '
              'best set per workout.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(label, style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.titleLarge),
        ],
      ),
    );
  }
}

class _OneRmChart extends StatelessWidget {
  const _OneRmChart({required this.points});
  final List<OneRmPoint> points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final origin = points.first.date;
    double dayOf(DateTime d) => d.difference(origin).inHours / 24;

    final spots = [
      for (final p in points) FlSpot(dayOf(p.date), p.oneRepMaxKg),
    ];
    final values = points.map((p) => p.oneRepMaxKg);
    final minY = (values.reduce(min) / 5).floor() * 5.0 - 5;
    final maxY = (values.reduce(max) / 5).ceil() * 5.0 + 5;
    final maxX = spots.last.x;
    final xInterval = max(1.0, (maxX / 4).ceilToDouble());

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: max(0, minY),
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: scheme.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  value.toInt().toString(),
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: xInterval,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  shortDateFormat.format(
                    origin.add(Duration(hours: (value * 24).round())),
                  ),
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${s.y.round()} kg\n'
                  '${shortDateFormat.format(points[s.spotIndex].date)}',
                  TextStyle(color: scheme.onInverseSurface),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: scheme.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: scheme.primary.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}
