import 'package:equatable/equatable.dart';

import '../../../core/format/format.dart';

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

enum Meal {
  breakfast('breakfast', '🍳', 'Breakfast'),
  lunch('lunch', '🍛', 'Lunch'),
  dinner('dinner', '🍲', 'Dinner'),
  snack('snack', '🍪', 'Snack');

  const Meal(this.apiValue, this.emoji, this.label);
  final String apiValue;
  final String emoji;
  final String label;

  static Meal parse(String v) => values.firstWhere((m) => m.apiValue == v);

  /// A sensible default for "add food" right now.
  static Meal forHour(int hour) => switch (hour) {
    < 11 => breakfast,
    < 16 => lunch,
    < 21 => dinner,
    _ => snack,
  };
}

/// A food from the built-in list. Numbers are per serving and approximate.
class FoodItem extends Equatable {
  const FoodItem({
    required this.id,
    required this.name,
    required this.emoji,
    required this.category,
    required this.serving,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final int id;
  final String name;
  final String emoji;
  final String category;
  final String serving;
  final int kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory FoodItem.fromJson(Map<String, dynamic> j) => FoodItem(
    id: j['id'] as int,
    name: j['name'] as String,
    emoji: j['emoji'] as String,
    category: j['category'] as String,
    serving: j['serving'] as String,
    kcal: j['kcal'] as int,
    proteinG: _d(j['protein_g']),
    carbsG: _d(j['carbs_g']),
    fatG: _d(j['fat_g']),
  );

  @override
  List<Object?> get props => [id, name];
}

class Catalog extends Equatable {
  const Catalog(this.foods, this.recentIds);
  final List<FoodItem> foods;
  final List<int> recentIds;

  List<FoodItem> get recent => [
    for (final id in recentIds) ...foods.where((f) => f.id == id),
  ];

  @override
  List<Object?> get props => [foods, recentIds];
}

class FoodEntry extends Equatable {
  const FoodEntry({
    required this.id,
    required this.meal,
    required this.name,
    required this.servings,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.foodId,
  });

  final int id;
  final Meal meal;
  final int? foodId;
  final String name;
  final double servings;
  final int kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory FoodEntry.fromJson(Map<String, dynamic> j) => FoodEntry(
    id: j['id'] as int,
    meal: Meal.parse(j['meal'] as String),
    foodId: j['food_id'] as int?,
    name: j['name'] as String,
    servings: _d(j['servings']),
    kcal: j['kcal'] as int,
    proteinG: _d(j['protein_g']),
    carbsG: _d(j['carbs_g']),
    fatG: _d(j['fat_g']),
  );

  @override
  List<Object?> get props => [
    id,
    meal,
    name,
    servings,
    kcal,
    proteinG,
    carbsG,
    fatG,
  ];
}

class NutritionTargets extends Equatable {
  const NutritionTargets({
    required this.kcal,
    required this.proteinG,
    required this.floored,
  });

  final int kcal;
  final int proteinG;

  /// The target sits at the safe minimum rather than lower.
  final bool floored;

  @override
  List<Object?> get props => [kcal, proteinG, floored];
}

class FoodDayLog extends Equatable {
  const FoodDayLog({
    required this.date,
    required this.entries,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.targets,
  });

  final DateTime date;
  final List<FoodEntry> entries;
  final int kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final NutritionTargets? targets;

  List<FoodEntry> inMeal(Meal meal) =>
      entries.where((e) => e.meal == meal).toList();

  factory FoodDayLog.fromJson(Map<String, dynamic> j) {
    final totals = j['totals'] as Map<String, dynamic>;
    final t = j['targets'] as Map<String, dynamic>?;
    return FoodDayLog(
      date: parseDate(j['date'] as String),
      entries: (j['entries'] as List)
          .cast<Map<String, dynamic>>()
          .map(FoodEntry.fromJson)
          .toList(),
      kcal: totals['kcal'] as int,
      proteinG: _d(totals['protein_g']),
      carbsG: _d(totals['carbs_g']),
      fatG: _d(totals['fat_g']),
      targets: t == null
          ? null
          : NutritionTargets(
              kcal: t['kcal'] as int,
              proteinG: t['protein_g'] as int,
              floored: t['floored'] as bool,
            ),
    );
  }

  @override
  List<Object?> get props => [
    date,
    entries,
    kcal,
    proteinG,
    carbsG,
    fatG,
    targets,
  ];
}

/// What the add and edit sheets hand back.
class FoodChoice {
  const FoodChoice({
    required this.meal,
    this.foodId,
    this.name,
    this.servings,
    this.kcal,
    this.proteinG,
  });

  final Meal meal;
  final int? foodId;
  final String? name;
  final double? servings;
  final int? kcal;
  final double? proteinG;

  Map<String, Object> toJson() => {
    'meal': meal.apiValue,
    'food_id': ?foodId,
    'name': ?name,
    'servings': ?servings,
    'kcal': ?kcal,
    'protein_g': ?proteinG,
  };
}
