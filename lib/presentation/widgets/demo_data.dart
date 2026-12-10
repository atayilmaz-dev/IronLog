import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/result.dart';
import '../providers/core_providers.dart';
import 'common.dart';

/// Asks for confirmation, then generates 4 weeks of demo history.
Future<void> loadDemoData(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Load demo data?'),
      content: const Text(
        'Adds about 4 weeks of sample workouts so you can explore '
        'history and progress charts.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Load'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final result = await ref.read(workoutRepositoryProvider).seedDemoData();
  if (!context.mounted) return;
  showSnack(
    context,
    switch (result) {
      Success(:final value) => 'Added $value demo workouts',
      Err(:final failure) => failure.message,
    },
  );
}
