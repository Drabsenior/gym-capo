import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/format/format.dart' as format show days;
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/choice_card.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../data/body.dart';
import '../logic/body_cubits.dart';

const _quickPicks = {
  ChangeKind.supplement: [
    'Creatine',
    'Whey protein',
    'Vitamin D',
    'Omega-3',
    'Multivitamin',
    'Magnesium',
    'Caffeine',
  ],
  ChangeKind.diet: [
    'Tsom (fasting)',
    'High protein',
    'Low carb',
    'Intermittent fasting',
    'Vegetarian',
    'Cut sugary drinks',
    'More water',
  ],
};

const _doses = [
  '5 g a day',
  '1 scoop a day',
  '1 tablet a day',
  '2 tablets a day',
  '1,000 IU',
];

class LifestylePage extends StatelessWidget {
  const LifestylePage({super.key});

  Future<void> _add(BuildContext context) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddChangeSheet(onSave: context.read<LifestyleCubit>().add),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Supplements & diet')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_change'),
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: BlocBuilder<LifestyleCubit, Loadable<List<LifestyleChange>>>(
        builder: (context, state) {
          final all = state.data ?? const <LifestyleChange>[];
          final active = all.where((c) => c.active).toList();
          final past = all.where((c) => !c.active).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
            children: [
              Text(
                'Note what you start and stop. Later the weekly review lines them up '
                'with your weight and lifts (a hint, not proof).',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 16),
              if (state.isFirstLoad)
                const Center(child: CircularProgressIndicator())
              else if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Nothing yet. Creatine? Fasting season? Note it here 📝',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              if (active.isNotEmpty)
                Text('Now', style: theme.textTheme.titleMedium),
              for (final c in active) _ChangeCard(change: c),
              if (past.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Before', style: theme.textTheme.titleMedium),
                for (final c in past) _ChangeCard(change: c),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.change});

  final LifestyleChange change;

  @override
  Widget build(BuildContext context) {
    final c = change;
    final today = dateOnly(DateTime.now());
    final end = c.stoppedOn ?? today;
    final days = end.difference(c.startedOn).inDays;
    final when = c.active
        ? (days == 0
              ? 'Started today'
              : 'Since ${dayMonth(c.startedOn)} · ${format.days(days)}')
        : '${dayMonth(c.startedOn)} → ${dayMonth(end)} · ${format.days(days)}';

    return Opacity(
      opacity: c.active ? 1 : 0.6,
      child: Card(
        margin: const EdgeInsets.only(top: 8),
        child: ListTile(
          leading: Text(c.kind.emoji, style: const TextStyle(fontSize: 28)),
          title: Text(c.dose == null ? c.name : '${c.name} · ${c.dose}'),
          subtitle: Text(when),
          trailing: c.active
              ? TextButton(
                  key: Key('stop_${c.id}'),
                  onPressed: () =>
                      context.read<LifestyleCubit>().stop(c.id, today),
                  child: const Text('Stop'),
                )
              : IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => context.read<LifestyleCubit>().delete(c.id),
                ),
        ),
      ),
    );
  }
}

/// Kind → name (a quick pick or your own) → dose → when it started.
class AddChangeSheet extends StatefulWidget {
  const AddChangeSheet({super.key, required this.onSave});

  final Future<String?> Function(
    ChangeKind kind,
    String name,
    DateTime startedOn, {
    String? dose,
  })
  onSave;

  @override
  State<AddChangeSheet> createState() => _AddChangeSheetState();
}

class _AddChangeSheetState extends State<AddChangeSheet> {
  ChangeKind? _kind;
  String? _name;
  String? _dose;
  final _custom = TextEditingController();
  final _today = dateOnly(DateTime.now());
  late DateTime _start = _today;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  String get _chosenName => (_name ?? _custom.text).trim();

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    if (kind == null) {
      return SheetFrame(
        title: 'What changed? 📝',
        subtitle: 'Supplements and diet changes, with dates.',
        buttonLabel: 'Next',
        onSubmit: null,
        children: [
          for (final k in ChangeKind.values)
            ChoiceCard(
              emoji: k.emoji,
              title: k.label,
              subtitle: k.blurb,
              selected: false,
              onTap: () => setState(() => _kind = k),
            ),
        ],
      );
    }

    final theme = Theme.of(context);
    final starts = {
      'Today': _today,
      'Yesterday': _today.subtract(const Duration(days: 1)),
      'A week ago': _today.subtract(const Duration(days: 7)),
      'A month ago': DateTime(_today.year, _today.month - 1, _today.day),
    };

    return SheetFrame(
      title: '${kind.emoji} ${kind.label}',
      subtitle: kind == ChangeKind.supplement
          ? 'Taking medication? Check with your pharmacist before adding supplements.'
          : 'Eating differently? Noting it helps make sense of the scale later.',
      buttonLabel: 'Save',
      onSubmit: _chosenName.isEmpty
          ? null
          : () => widget.onSave(kind, _chosenName, _start, dose: _dose),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final pick in _quickPicks[kind]!)
              ChoiceChip(
                label: Text(pick),
                selected: _name == pick,
                onSelected: (on) => setState(() {
                  _name = on ? pick : null;
                  _custom.clear();
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('change_name'),
          controller: _custom,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() => _name = null),
          decoration: const InputDecoration(hintText: 'Or type your own'),
        ),
        if (kind == ChangeKind.supplement) ...[
          const SizedBox(height: 16),
          Text('How much? (optional)', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in _doses)
                ChoiceChip(
                  label: Text(d),
                  selected: _dose == d,
                  onSelected: (on) => setState(() => _dose = on ? d : null),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text('Started', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in starts.entries)
              ChoiceChip(
                label: Text(entry.key),
                selected: _start == entry.value,
                selectedColor: Brand.lime,
                onSelected: (_) => setState(() => _start = entry.value),
              ),
          ],
        ),
        TextButton(
          onPressed: () => setState(() {
            _kind = null;
            _name = null;
            _dose = null;
          }),
          child: const Text('← Back'),
        ),
      ],
    );
  }
}
