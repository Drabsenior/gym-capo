import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../data/exercise.dart';
import '../logic/exercise_library_cubit.dart';
import 'exercise_thumb.dart';

/// Browse the library (Library tab) or pick an exercise for the workout
/// ([picker] mode, which returns the chosen exercise to the caller).
class ExerciseLibraryPage extends StatefulWidget {
  const ExerciseLibraryPage({super.key, this.picker = false});

  final bool picker;

  @override
  State<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends State<ExerciseLibraryPage> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Fetch the next page when the user nears the bottom.
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) {
        context.read<ExerciseLibraryCubit>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _categoryEmoji(String category) =>
      Exercise(id: 0, name: '', category: category).emoji;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: widget.picker
          ? AppBar(title: const Text('Add an exercise'))
          : null,
      body: SafeArea(
        child: BlocBuilder<ExerciseLibraryCubit, ExerciseLibraryState>(
          builder: (context, state) {
            final cubit = context.read<ExerciseLibraryCubit>();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.picker)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Text(
                      'Exercise library',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: TextField(
                    key: const Key('exercise_search'),
                    onChanged: cubit.queryChanged,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Search: bench, squat, curl…',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: state.category == null,
                        onSelected: (_) => cubit.categoryChanged(null),
                      ),
                      for (final c in state.categories) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text('${_categoryEmoji(c)} $c'),
                          selected: state.category == c,
                          onSelected: (on) =>
                              cubit.categoryChanged(on ? c : null),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(child: _results(context, state)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _results(BuildContext context, ExerciseLibraryState state) {
    final theme = Theme.of(context);
    if (state.loading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.items.isEmpty) {
      return Center(child: Text(state.error!, textAlign: TextAlign.center));
    }
    if (state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            "Nothing called “${state.query}”. Is that an exercise or a dance move? 🕺",
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: state.items.length + 1,
      itemBuilder: (context, i) {
        if (i == state.items.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: state.loadingMore
                ? const Center(child: CircularProgressIndicator())
                : Text(
                    'Exercise data from wger.de (CC-BY-SA 4)',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
          );
        }
        final exercise = state.items[i];
        final muscles = exercise.primaryMuscles.take(2).join(', ');
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: ExerciseThumb(exercise: exercise),
            title: Text(exercise.name, style: theme.textTheme.titleMedium),
            subtitle: Text(
              [exercise.category, if (muscles.isNotEmpty) muscles].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Icon(
              widget.picker
                  ? Icons.add_circle_rounded
                  : Icons.chevron_right_rounded,
              color: theme.colorScheme.primary,
            ),
            onTap: () => widget.picker
                ? context.pop(exercise)
                : context.push('${Routes.library}/${exercise.id}'),
          ),
        );
      },
    );
  }
}
