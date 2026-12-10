import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// "62.5", "60", "102.25" — no trailing zeros.
String formatKg(double kg) {
  if (kg == kg.roundToDouble()) return kg.toInt().toString();
  return kg.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
}

/// "12,345" for volume totals.
String formatVolume(double kg) => NumberFormat.decimalPattern().format(kg.round());

final DateFormat dayFormat = DateFormat('EEE, d MMM yyyy');
final DateFormat timeFormat = DateFormat('HH:mm');
final DateFormat shortDateFormat = DateFormat('d MMM');

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  return h > 0 ? '${h}h ${m}m' : '${m}m';
}

/// Centered icon + message (+ optional button) for empty and error states.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 24),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Generic error state used by `AsyncValue.when(error: ...)`.
class ErrorMessage extends StatelessWidget {
  const ErrorMessage({super.key, this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => StateMessage(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Your data is safe. Please try again.',
        actionLabel: onRetry == null ? null : 'Retry',
        onAction: onRetry,
      );
}

const Widget loadingIndicator = Center(child: CircularProgressIndicator());

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
