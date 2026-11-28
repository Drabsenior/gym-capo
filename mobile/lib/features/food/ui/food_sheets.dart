import 'package:flutter/material.dart';

import '../../../core/format/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ruler_picker.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../data/food.dart';

const categoryLabels = {
  'ethiopian': '🇪🇹 Ethiopian',
  'protein': '💪 Protein',
  'carbs': '🍚 Carbs',
  'fruit': '🍎 Fruit',
  'snack': '🍫 Snacks',
  'drink': '🥤 Drinks',
  'meal': '🍔 Eating out',
};

/// 0.25 → "¼", 1.5 → "1½", 2 → "2".
String servingsLabel(double v) {
  final whole = v.floor();
  final part = switch (((v - whole) * 4).round()) {
    1 => '¼',
    2 => '½',
    3 => '¾',
    _ => '',
  };
  return whole == 0 && part.isNotEmpty ? part : '$whole$part';
}

class MealChips extends StatelessWidget {
  const MealChips({super.key, required this.value, required this.onChanged});

  final Meal value;
  final ValueChanged<Meal> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    alignment: WrapAlignment.center,
    children: [
      for (final m in Meal.values)
        ChoiceChip(
          label: Text('${m.emoji} ${m.label}'),
          selected: value == m,
          onSelected: (_) => onChanged(m),
        ),
    ],
  );
}

/// Browse or search the list, tap a food, drag the portion. Or add
/// something that isn't in the list.
class AddFoodSheet extends StatefulWidget {
  const AddFoodSheet({
    super.key,
    required this.catalog,
    required this.meal,
    required this.onSave,
    this.onScan,
  });

  final Future<Catalog> catalog;
  final Meal meal;
  final Future<String?> Function(FoodChoice choice) onSave;

  /// Closes the sheet and scans a plate for this meal instead.
  final ValueChanged<Meal>? onScan;

  @override
  State<AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends State<AddFoodSheet> {
  late Meal _meal = widget.meal;
  String _search = '';
  String? _category;
  FoodItem? _food;
  bool _custom = false;

  @override
  Widget build(BuildContext context) {
    final food = _food;
    if (food != null) {
      return _PortionStep(
        food: food,
        meal: _meal,
        onMeal: (m) => setState(() => _meal = m),
        onBack: () => setState(() => _food = null),
        onSave: widget.onSave,
      );
    }
    if (_custom) {
      return _CustomStep(
        meal: _meal,
        onMeal: (m) => setState(() => _meal = m),
        onBack: () => setState(() => _custom = false),
        onSave: widget.onSave,
      );
    }

    final theme = Theme.of(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: FutureBuilder<Catalog>(
        future: widget.catalog,
        builder: (context, snapshot) {
          final catalog = snapshot.data;
          final foods = (catalog?.foods ?? const <FoodItem>[]).where((f) {
            final matches =
                _search.isEmpty ||
                f.name.toLowerCase().contains(_search.toLowerCase());
            return matches && (_category == null || f.category == _category);
          }).toList();
          final recent = _search.isEmpty && _category == null
              ? catalog?.recent ?? const <FoodItem>[]
              : const <FoodItem>[];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'What did you eat? 🍽️',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              MealChips(
                value: _meal,
                onChanged: (m) => setState(() => _meal = m),
              ),
              if (widget.onScan != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: _SnapCard(
                    onTap: () {
                      Navigator.pop(context);
                      widget.onScan!(_meal);
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: TextField(
                  key: const Key('food_search'),
                  onChanged: (v) => setState(() => _search = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search: injera, eggs, tibs…',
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
                    for (final entry in categoryLabels.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: _category == entry.key,
                          onSelected: (on) =>
                              setState(() => _category = on ? entry.key : null),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: catalog == null
                    ? Center(
                        child: snapshot.hasError
                            ? const Text("Couldn't load the food list.")
                            : const CircularProgressIndicator(),
                      )
                    : CustomScrollView(
                        slivers: [
                          if (recent.isNotEmpty) ...[
                            _header(theme, '🔁 Again?'),
                            _grid(recent),
                          ],
                          if (recent.isNotEmpty) _header(theme, 'Everything'),
                          _grid(foods),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                              child: OutlinedButton.icon(
                                onPressed: () => setState(() => _custom = true),
                                icon: const Icon(Icons.edit_note_rounded),
                                label: const Text(
                                  'Not in the list? Add your own',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _header(ThemeData theme, String text) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
    sliver: SliverToBoxAdapter(
      child: Text(text, style: theme.textTheme.titleSmall),
    ),
  );

  Widget _grid(List<FoodItem> foods) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    sliver: SliverGrid(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 118,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, i) => _FoodCard(
          food: foods[i],
          onTap: () => setState(() => _food = foods[i]),
        ),
        childCount: foods.length,
      ),
    ),
  );
}

/// The camera shortcut at the top of "add food".
class _SnapCard extends StatelessWidget {
  const _SnapCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: Brand.heroGradient),
        child: InkWell(
          key: const Key('snap_plate'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Text('📷', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Snap your plate',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        "We'll list what's on it. You check before it's logged.",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({required this.food, required this.onTap});

  final FoodItem food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: Key('food_${food.name}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(food.emoji, style: const TextStyle(fontSize: 32)),
              const SizedBox(height: 4),
              Text(
                food.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge,
              ),
              Text('${food.kcal} kcal', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _PortionStep extends StatefulWidget {
  const _PortionStep({
    required this.food,
    required this.meal,
    required this.onMeal,
    required this.onBack,
    required this.onSave,
  });

  final FoodItem food;
  final Meal meal;
  final ValueChanged<Meal> onMeal;
  final VoidCallback onBack;
  final Future<String?> Function(FoodChoice choice) onSave;

  @override
  State<_PortionStep> createState() => _PortionStepState();
}

class _PortionStepState extends State<_PortionStep> {
  double _servings = 1;

  @override
  Widget build(BuildContext context) {
    final f = widget.food;
    final theme = Theme.of(context);
    return SheetFrame(
      title: '${f.emoji} ${f.name}',
      subtitle: '1 serving = ${f.serving}',
      buttonLabel: 'Add to ${widget.meal.label.toLowerCase()} 🍽️',
      onSubmit: () => widget.onSave(
        FoodChoice(meal: widget.meal, foodId: f.id, servings: _servings),
      ),
      children: [
        MealChips(value: widget.meal, onChanged: widget.onMeal),
        const SizedBox(height: 16),
        RulerPicker(
          key: const Key('servings_ruler'),
          min: 0.25,
          max: 5,
          step: 0.25,
          unit: _servings == 1 ? 'serving' : 'servings',
          majorEvery: 4,
          value: _servings,
          format: servingsLabel,
          onChanged: (v) => setState(() => _servings = v),
        ),
        const SizedBox(height: 12),
        Text(
          '≈ ${thousands(f.kcal * _servings)} kcal · '
          '${(f.proteinG * _servings).toStringAsFixed(0)} g protein',
          key: const Key('portion_estimate'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        Text(
          'An estimate. Plate bigger than ours? Change it after.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        TextButton(
          onPressed: widget.onBack,
          child: const Text('← Pick something else'),
        ),
      ],
    );
  }
}

class _CustomStep extends StatefulWidget {
  const _CustomStep({
    required this.meal,
    required this.onMeal,
    required this.onBack,
    required this.onSave,
  });

  final Meal meal;
  final ValueChanged<Meal> onMeal;
  final VoidCallback onBack;
  final Future<String?> Function(FoodChoice choice) onSave;

  @override
  State<_CustomStep> createState() => _CustomStepState();
}

class _CustomStepState extends State<_CustomStep> {
  final _name = TextEditingController();
  double _kcal = 300;
  double _protein = 10;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      title: 'Your own food ✍️',
      subtitle: 'A rough guess is fine. Roughly right beats not logged.',
      buttonLabel: 'Add it',
      onSubmit: () => widget.onSave(
        FoodChoice(
          meal: widget.meal,
          name: _name.text.trim(),
          kcal: _kcal.round(),
          proteinG: _protein,
        ),
      ),
      children: [
        MealChips(value: widget.meal, onChanged: widget.onMeal),
        const SizedBox(height: 16),
        TextField(
          key: const Key('custom_food_name'),
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: "What was it? e.g. Mum's cake",
          ),
        ),
        const SizedBox(height: 16),
        RulerPicker(
          key: const Key('custom_kcal_ruler'),
          min: 0,
          max: 2000,
          step: 10,
          unit: 'kcal',
          value: _kcal,
          format: thousands,
          onChanged: (v) => _kcal = v,
        ),
        const SizedBox(height: 12),
        RulerPicker(
          key: const Key('custom_protein_ruler'),
          min: 0,
          max: 150,
          step: 1,
          unit: 'g protein',
          value: _protein,
          onChanged: (v) => _protein = v,
        ),
        TextButton(
          onPressed: widget.onBack,
          child: const Text('← Back to the list'),
        ),
      ],
    );
  }
}

/// Fix an entry: the portion, or the numbers themselves.
class EditFoodSheet extends StatefulWidget {
  const EditFoodSheet({
    super.key,
    required this.entry,
    required this.onSave,
    required this.onDelete,
  });

  final FoodEntry entry;
  final Future<String?> Function(FoodChoice choice) onSave;
  final Future<String?> Function() onDelete;

  @override
  State<EditFoodSheet> createState() => _EditFoodSheetState();
}

class _EditFoodSheetState extends State<EditFoodSheet> {
  late Meal _meal = widget.entry.meal;
  late double _servings = widget.entry.servings;
  late double _kcal = widget.entry.kcal.toDouble();
  late double _protein = widget.entry.proteinG.roundToDouble();
  bool _numbersTouched = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final fromList = e.foodId != null;
    return SheetFrame(
      title: e.name,
      subtitle: fromList
          ? 'Change the portion, or the numbers if you know better.'
          : 'Adjust what you logged.',
      buttonLabel: 'Save',
      onSubmit: () => widget.onSave(
        FoodChoice(
          meal: _meal,
          servings: fromList ? _servings : null,
          // Only send numbers the user actually changed: otherwise a new
          // portion rescales them on the server.
          kcal: _numbersTouched || !fromList ? _kcal.round() : null,
          proteinG: _numbersTouched || !fromList ? _protein : null,
        ),
      ),
      children: [
        MealChips(value: _meal, onChanged: (m) => setState(() => _meal = m)),
        if (fromList) ...[
          const SizedBox(height: 16),
          RulerPicker(
            key: const Key('edit_servings_ruler'),
            min: 0.25,
            max: 5,
            step: 0.25,
            unit: 'servings',
            majorEvery: 4,
            value: _servings,
            format: servingsLabel,
            onChanged: (v) => _servings = v,
          ),
        ],
        const SizedBox(height: 16),
        RulerPicker(
          key: const Key('edit_kcal_ruler'),
          min: 0,
          max: 3000,
          step: 10,
          unit: 'kcal',
          value: _kcal,
          format: thousands,
          onChanged: (v) {
            _kcal = v;
            _numbersTouched = true;
          },
        ),
        const SizedBox(height: 12),
        RulerPicker(
          key: const Key('edit_protein_ruler'),
          min: 0,
          max: 200,
          step: 1,
          unit: 'g protein',
          value: _protein,
          onChanged: (v) {
            _protein = v;
            _numbersTouched = true;
          },
        ),
        TextButton.icon(
          onPressed: () async {
            final error = await widget.onDelete();
            if (error == null && context.mounted) Navigator.pop(context, true);
          },
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Remove it'),
        ),
      ],
    );
  }
}
