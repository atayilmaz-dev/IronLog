import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local/app_database.dart';

/// Exercise photo with an on-disk cache (works offline once seen).
/// Falls back to an icon when there is no photo or it fails to load.
class ExerciseImage extends StatelessWidget {
  const ExerciseImage({super.key, required this.exercise, this.size = 48});

  final Exercise exercise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(size / 6);
    final url = exercise.imageUrl;

    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: radius,
          ),
          child: Icon(
            Icons.fitness_center,
            size: size * 0.45,
            color: scheme.onSecondaryContainer,
          ),
        );

    if (url == null) return fallback();

    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: size,
        height: size,
        // wger photos are drawn on white; keep them readable in dark mode.
        color: Colors.white,
        child: CachedNetworkImage(
          imageUrl: url,
          width: size,
          height: size,
          fit: BoxFit.contain,
          // Decode at display size to keep memory low in long lists.
          memCacheWidth:
              (size * MediaQuery.devicePixelRatioOf(context)).round(),
          placeholder: (_, _) => const Center(
            child: SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          errorWidget: (_, _, _) => fallback(),
        ),
      ),
    );
  }
}
