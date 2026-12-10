import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/result.dart';
import '../../core/validators.dart';
import '../../data/local/app_database.dart';
import '../providers/core_providers.dart';
import '../screens/exercises_screen.dart';
import 'common.dart';

/// Opens the "add set" sheet. Prefills from the previous set when given.
Future<void> showAddSetSheet(
  BuildContext context, {
  required int sessionId,
  Exercise? exercise,
  WorkoutSet? previous,
  int? initialReps,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => AddSetSheet(
      sessionId: sessionId,
      initialExercise: exercise,
      previous: previous,
      initialReps: initialReps,
    ),
  );
}

class AddSetSheet extends ConsumerStatefulWidget {
  const AddSetSheet({
    super.key,
    required this.sessionId,
    this.initialExercise,
    this.previous,
    this.initialReps,
  });

  final int sessionId;
  final Exercise? initialExercise;
  final WorkoutSet? previous;

  /// Prefilled reps when there is no previous set (e.g. a program target).
  final int? initialReps;

  @override
  ConsumerState<AddSetSheet> createState() => _AddSetSheetState();
}

class _AddSetSheetState extends ConsumerState<AddSetSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _reps;
  late final TextEditingController _weight;
  Exercise? _exercise;
  bool _saving = false;
  String? _exerciseError;

  @override
  void initState() {
    super.initState();
    _exercise = widget.initialExercise;
    _reps = TextEditingController(
      text: (widget.previous?.reps ?? widget.initialReps)?.toString() ?? '',
    );
    _weight = TextEditingController(
      text: widget.previous == null ? '' : formatKg(widget.previous!.weightKg),
    );
  }

  @override
  void dispose() {
    _reps.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _chooseExercise() async {
    final picked = await pickExercise(context);
    if (picked != null && mounted) {
      setState(() {
        _exercise = picked;
        _exerciseError = null;
      });
    }
  }

  Future<void> _save() async {
    final exercise = _exercise;
    final formValid = _formKey.currentState!.validate();
    if (exercise == null) {
      setState(() => _exerciseError = 'Choose an exercise');
    }
    if (!formValid || exercise == null || _saving) return;

    setState(() => _saving = true);
    final result = await ref.read(workoutRepositoryProvider).addSet(
          sessionId: widget.sessionId,
          exerciseId: exercise.id,
          repsText: _reps.text,
          weightText: _weight.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);

    switch (result) {
      case Success():
        Navigator.pop(context);
      case Err(:final failure):
        showSnack(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add set', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: _exerciseError != null
                      ? theme.colorScheme.error
                      : theme.colorScheme.outline,
                ),
              ),
              leading: const Icon(Icons.fitness_center),
              title: Text(_exercise?.name ?? 'Choose exercise'),
              subtitle: _exerciseError != null
                  ? Text(
                      _exerciseError!,
                      style: TextStyle(color: theme.colorScheme.error),
                    )
                  : null,
              trailing: const Icon(Icons.chevron_right),
              onTap: _saving ? null : _chooseExercise,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _reps,
                    autofocus: widget.initialExercise != null,
                    decoration: const InputDecoration(
                      labelText: 'Reps',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    textInputAction: TextInputAction.next,
                    validator: Validators.validateReps,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _weight,
                    decoration: const InputDecoration(
                      labelText: 'Weight',
                      suffixText: 'kg',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      LengthLimitingTextInputFormatter(7),
                    ],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    validator: Validators.validateWeight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('Save set'),
            ),
          ],
        ),
      ),
    );
  }
}
