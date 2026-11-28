import 'package:equatable/equatable.dart';

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

/// How sure the model was. Shown as a chip, never hidden.
enum Confidence {
  high('high', 'Pretty sure'),
  medium('medium', 'Fairly sure'),
  low('low', 'Just a guess');

  const Confidence(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static Confidence parse(Object? v) =>
      values.firstWhere((c) => c.apiValue == v, orElse: () => low);
}

class EquipmentBrief extends Equatable {
  const EquipmentBrief({
    required this.key,
    required this.name,
    required this.emoji,
  });

  final String key;
  final String name;
  final String emoji;

  factory EquipmentBrief.fromJson(Map<String, dynamic> j) => EquipmentBrief(
    key: j['key'] as String,
    name: j['name'] as String,
    emoji: j['emoji'] as String,
  );

  @override
  List<Object?> get props => [key];
}

class EquipmentExercise extends Equatable {
  const EquipmentExercise({
    required this.id,
    required this.name,
    required this.category,
  });

  final int id;
  final String name;
  final String category;

  @override
  List<Object?> get props => [id];
}

/// A machine as the app's own catalog describes it: the how-to and tips
/// were written by people, not generated.
class EquipmentDetail extends Equatable {
  const EquipmentDetail({
    required this.brief,
    required this.muscles,
    required this.steps,
    required this.tips,
    required this.exercises,
  });

  final EquipmentBrief brief;
  final List<String> muscles;
  final List<String> steps;
  final List<String> tips;
  final List<EquipmentExercise> exercises;

  factory EquipmentDetail.fromJson(Map<String, dynamic> j) => EquipmentDetail(
    brief: EquipmentBrief.fromJson(j),
    muscles: (j['muscles'] as List).cast<String>(),
    steps: (j['steps'] as List).cast<String>(),
    tips: (j['tips'] as List).cast<String>(),
    exercises: [
      for (final e in (j['exercises'] as List).cast<Map<String, dynamic>>())
        EquipmentExercise(
          id: e['id'] as int,
          name: e['name'] as String,
          category: e['category'] as String,
        ),
    ],
  );

  @override
  List<Object?> get props => [brief];
}

class EquipmentScan extends Equatable {
  const EquipmentScan({
    required this.recognized,
    required this.confidence,
    required this.seen,
    required this.maybe,
    required this.model,
    this.equipment,
    this.pickedByHand = false,
  });

  final bool recognized;
  final Confidence confidence;

  /// What the model says it saw, in a sentence.
  final String seen;
  final EquipmentDetail? equipment;

  /// "Is it one of these?" when the model wasn't sure.
  final List<EquipmentBrief> maybe;
  final String model;

  /// The user chose the machine after the model wasn't sure.
  final bool pickedByHand;

  /// The canned stand-in answered, not a model that looked at the photo.
  bool get isDemo => model == 'fake';

  factory EquipmentScan.fromJson(Map<String, dynamic> j) {
    final e = j['equipment'] as Map<String, dynamic>?;
    return EquipmentScan(
      recognized: j['recognized'] as bool,
      confidence: Confidence.parse(j['confidence']),
      seen: j['seen'] as String,
      equipment: e == null ? null : EquipmentDetail.fromJson(e),
      maybe: (j['maybe'] as List)
          .cast<Map<String, dynamic>>()
          .map(EquipmentBrief.fromJson)
          .toList(),
      model: j['model'] as String,
    );
  }

  EquipmentScan chose(EquipmentDetail detail) => EquipmentScan(
    recognized: true,
    confidence: confidence,
    seen: seen,
    equipment: detail,
    maybe: const [],
    model: model,
    pickedByHand: true,
  );

  @override
  List<Object?> get props => [recognized, equipment, maybe, pickedByHand];
}

class Nutrition extends Equatable {
  const Nutrition({
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final int kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory Nutrition.fromJson(Map<String, dynamic> j) => Nutrition(
    kcal: j['kcal'] as int,
    proteinG: _d(j['protein_g']),
    carbsG: _d(j['carbs_g']),
    fatG: _d(j['fat_g']),
  );

  Nutrition times(double servings) => Nutrition(
    kcal: (kcal * servings).round(),
    proteinG: proteinG * servings,
    carbsG: carbsG * servings,
    fatG: fatG * servings,
  );

  @override
  List<Object?> get props => [kcal, proteinG, carbsG, fatG];
}

/// One food the scan found. [perServing] lets the app rescale live while
/// the user drags the portion.
class MealItem extends Equatable {
  const MealItem({
    required this.name,
    required this.emoji,
    required this.serving,
    required this.servings,
    required this.perServing,
    required this.fromCatalog,
    this.foodId,
  });

  final int? foodId;
  final String name;
  final String emoji;
  final String serving;
  final double servings;
  final Nutrition perServing;

  /// Calories from the app's food list (true) or the AI's own rough guess.
  final bool fromCatalog;

  factory MealItem.fromJson(Map<String, dynamic> j) => MealItem(
    foodId: j['food_id'] as int?,
    name: j['name'] as String,
    emoji: j['emoji'] as String,
    serving: j['serving'] as String,
    servings: _d(j['servings']),
    perServing: Nutrition.fromJson(j['per_serving'] as Map<String, dynamic>),
    fromCatalog: j['source'] == 'catalog',
  );

  @override
  List<Object?> get props => [foodId, name, servings];
}

class MealScan extends Equatable {
  const MealScan({
    required this.isFood,
    required this.confidence,
    required this.items,
    required this.model,
  });

  final bool isFood;
  final Confidence confidence;
  final List<MealItem> items;
  final String model;

  bool get isDemo => model == 'fake';

  factory MealScan.fromJson(Map<String, dynamic> j) => MealScan(
    isFood: j['is_food'] as bool,
    confidence: Confidence.parse(j['confidence']),
    items: (j['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(MealItem.fromJson)
        .toList(),
    model: j['model'] as String,
  );

  @override
  List<Object?> get props => [isFood, items, model];
}
