import 'package:flutter/material.dart';

import '../data/exercise.dart';

/// The exercise's photo when wger has one, otherwise a category emoji.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({super.key, required this.exercise, this.size = 48});

  final Exercise exercise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Center(
      child: Text(exercise.emoji, style: TextStyle(fontSize: size * 0.5)),
    );

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: exercise.imageUrl == null
            ? scheme.surfaceContainerHigh
            : Colors.white,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: exercise.imageUrl == null
          ? fallback
          : Image.network(
              exercise.imageUrl!,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
