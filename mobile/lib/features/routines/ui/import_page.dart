import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../exercises/data/exercise.dart';
import '../../form_check/data/form_check.dart';
import '../../scan/ui/scan_widgets.dart';
import '../../workout/logic/active_workout_cubit.dart';
import '../data/routine.dart';
import '../data/routine_repository.dart';
import '../logic/import_cubit.dart';

const _watchingLines = [
  'Watching the video so you don\'t have to… 🍿',
  'Counting reps like a strict judge…',
  'Ignoring the dramatic music…',
  'Writing it down before the trend ends…',
];

/// A shared workout video → a routine you can start. Pops true once saved.
class ImportPage extends StatefulWidget {
  const ImportPage({super.key, this.initialUrl});

  final String? initialUrl;

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  late final _url = TextEditingController(text: widget.initialUrl ?? '');
  final _caption = TextEditingController();
  bool _showCaption = false;

  @override
  void dispose() {
    _url.dispose();
    _caption.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) setState(() => _url.text = text);
  }

  void _go() {
    final caption = _caption.text.trim();
    context.read<ImportCubit>().fromLink(
      _url.text,
      caption: caption.isEmpty ? null : caption,
    );
  }

  Future<void> _pickVideo() async {
    final path = await context.read<VideoSource>().pick(camera: false);
    if (path != null && mounted) {
      await context.read<ImportCubit>().fromVideo(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ImportCubit, ImportState>(
      listenWhen: (a, b) => b.needsCaption && !a.needsCaption,
      listener: (context, state) => setState(() => _showCaption = true),
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Import a workout')),
        body: switch (state.stage) {
          ImportStage.input => _input(state),
          ImportStage.working => const Padding(
            padding: EdgeInsets.all(24),
            child: ScanLoading(lines: _watchingLines),
          ),
          ImportStage.draft =>
            state.draft!.isWorkout
                ? _DraftView(state: state)
                : _NotAWorkout(onBack: context.read<ImportCubit>().startOver),
          ImportStage.saved => _Saved(routine: state.saved!),
        },
      ),
    );
  }

  Widget _input(ImportState state) {
    final theme = Theme.of(context);
    final error = state.error;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text('Saw a good workout? 🎬', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Paste the TikTok, YouTube or Instagram link. We\'ll turn it into '
          'a routine you can check, then start.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('import_url'),
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: 'https://www.tiktok.com/@…',
            prefixIcon: const Icon(Icons.link_rounded),
            suffixIcon: IconButton(
              tooltip: 'Paste',
              onPressed: _paste,
              icon: const Icon(Icons.content_paste_rounded),
            ),
            errorText: error?.fieldErrors['url'],
          ),
        ),
        const SizedBox(height: 8),
        if (_showCaption)
          TextField(
            key: const Key('import_caption'),
            controller: _caption,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              hintText:
                  'The post\'s caption, e.g. "4 rounds: 12 goblet squats…"',
              errorText: error?.fieldErrors['caption'],
              errorMaxLines: 3,
            ),
          )
        else
          TextButton(
            onPressed: () => setState(() => _showCaption = true),
            child: const Text('+ Add the caption (helps a lot)'),
          ),
        if (error != null && error.fieldErrors.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error.message,
              key: const Key('import_error'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('import_go'),
          onPressed: _go,
          child: const Text('Make it a workout ✨'),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('or', style: theme.textTheme.bodySmall),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('import_video'),
          onPressed: _pickVideo,
          icon: const Icon(Icons.video_library_rounded),
          label: const Text('Pick a saved video'),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Saved it with TikTok\'s "Save video"? The AI watches it, then '
            'it\'s deleted. We never keep it.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _NotAWorkout extends StatelessWidget {
  const _NotAWorkout({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '💃',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 56),
        ),
        Text(
          "That doesn't look like a workout. Great moves though.",
          key: const Key('not_a_workout'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: onBack, child: const Text('Try another')),
      ],
    ),
  );
}

class _DraftView extends StatelessWidget {
  const _DraftView({required this.state});

  final ImportState state;

  Future<void> _change(BuildContext context, int i) async {
    final cubit = context.read<ImportCubit>();
    final exercise = await context.push<Exercise>(Routes.pickExercise);
    if (exercise != null) cubit.choose(i, exercise);
  }

  Future<void> _save(BuildContext context) async {
    final error = await context.read<ImportCubit>().save();
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = state.draft!;
    final cubit = context.read<ImportCubit>();
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [
              TextFormField(
                key: const Key('draft_title'),
                initialValue: draft.title,
                onChanged: cubit.rename,
                style: theme.textTheme.titleLarge,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 8),
              Text(
                '${draft.source.emoji} ${draft.source.label}'
                '${draft.author == null ? '' : ' · ${draft.author}'}',
                style: theme.textTheme.bodyMedium,
              ),
              if (draft.isDemo) ...[
                const SizedBox(height: 8),
                const DemoBadge(),
              ],
              const SizedBox(height: 8),
              Text(
                'Check each line: the AI read the post, and we matched its '
                'exercises to the library.',
                style: theme.textTheme.bodySmall,
              ),
              for (final (i, line) in draft.lines.indexed)
                _LineCard(
                  line: line,
                  onChange: () => _change(context, i),
                  onRemove: () => cubit.remove(i),
                  onSets: (n) => cubit.setSets(i, n),
                ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              key: const Key('save_routine'),
              onPressed: state.saving ? null : () => _save(context),
              child: Text(
                'Save routine (${draft.lines.length} '
                '${draft.lines.length == 1 ? 'exercise' : 'exercises'})',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.line,
    required this.onChange,
    required this.onRemove,
    required this.onSets,
  });

  final DraftLine line;
  final VoidCallback onChange;
  final VoidCallback onRemove;
  final ValueChanged<int> onSets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercise = line.exercise;
    return Card(
      key: Key('line_${line.name}'),
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '“${line.name}”',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            InkWell(
              onTap: onChange,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(
                      exercise?.emoji ?? '❓',
                      style: const TextStyle(fontSize: 24),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        exercise?.name ?? 'Pick an exercise',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: exercise == null
                              ? theme.colorScheme.error
                              : null,
                        ),
                      ),
                    ),
                    Text(
                      exercise == null
                          ? 'Pick'
                          : line.closeMatch
                          ? 'Check · Change'
                          : 'Change',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton.filledTonal(
                  key: Key('fewer_sets_${line.name}'),
                  visualDensity: VisualDensity.compact,
                  onPressed: line.sets > 1 ? () => onSets(line.sets - 1) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${line.sets} × ${line.reps == 'amrap' ? 'max' : line.reps}',
                    key: Key('dose_${line.name}'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton.filledTonal(
                  key: Key('more_sets_${line.name}'),
                  visualDensity: VisualDensity.compact,
                  onPressed: line.sets < 10
                      ? () => onSets(line.sets + 1)
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            if (!line.amountsGiven)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Brand.sun.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  "🤔 Our guess: the video didn't say how many",
                ),
              ),
            if (line.note != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '💡 ${line.note}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Saved extends StatelessWidget {
  const _Saved({required this.routine});

  final Routine routine;

  Future<void> _start(BuildContext context) async {
    final workout = context.read<ActiveWorkoutCubit>();
    try {
      await context.read<RoutineRepository>().start(routine.id);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    await workout.load();
    if (context.mounted) context.go(Routes.train);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '💪',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 64),
        ),
        Text(
          '"${routine.name}" is saved',
          key: const Key('routine_saved'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'It\'s on the Train tab whenever you want it.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('start_routine_now'),
          onPressed: () => _start(context),
          child: const Text('Start it now 🏁'),
        ),
        TextButton(
          onPressed: () => context.pop(true),
          child: const Text('Later'),
        ),
      ],
    ),
  );
}
