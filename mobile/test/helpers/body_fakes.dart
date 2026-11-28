import 'dart:typed_data';

import 'package:gym_capo/core/format/format.dart';
import 'package:gym_capo/features/body/data/body.dart';
import 'package:gym_capo/features/body/data/body_repository.dart';
import 'package:gym_capo/features/food/data/food.dart';
import 'package:gym_capo/features/food/data/food_repository.dart';

const injera = FoodItem(
  id: 1,
  name: 'Injera',
  emoji: '🫓',
  category: 'ethiopian',
  serving: '1 piece (150 g)',
  kcal: 180,
  proteinG: 6,
  carbsG: 37,
  fatG: 1,
);
const tibs = FoodItem(
  id: 2,
  name: 'Tibs',
  emoji: '🥩',
  category: 'ethiopian',
  serving: '1 plate (200 g)',
  kcal: 450,
  proteinG: 40,
  carbsG: 6,
  fatG: 30,
);
const egg = FoodItem(
  id: 3,
  name: 'Egg',
  emoji: '🥚',
  category: 'protein',
  serving: '1 large',
  kcal: 72,
  proteinG: 6.3,
  carbsG: 0.4,
  fatG: 4.8,
);

/// In memory, computing totals the way the server does.
class FakeFoodRepository implements FoodRepository {
  final entries = <FoodEntry>[];
  var _nextId = 1;
  final foods = const [injera, tibs, egg];
  static const targets = NutritionTargets(
    kcal: 2080,
    proteinG: 144,
    floored: false,
  );

  FoodDayLog _day(DateTime date) => FoodDayLog(
    date: dateOnly(date),
    entries: [...entries],
    kcal: entries.fold(0, (s, e) => s + e.kcal),
    proteinG: entries.fold(0.0, (s, e) => s + e.proteinG),
    carbsG: entries.fold(0.0, (s, e) => s + e.carbsG),
    fatG: entries.fold(0.0, (s, e) => s + e.fatG),
    targets: targets,
  );

  @override
  Future<Catalog> catalog() async => Catalog(foods, [tibs.id]);

  @override
  Future<FoodDayLog> day(DateTime date) async => _day(date);

  @override
  Future<FoodDayLog> log(DateTime date, FoodChoice c) async {
    final food = foods.where((f) => f.id == c.foodId).firstOrNull;
    final n = c.servings ?? 1;
    entries.add(
      FoodEntry(
        id: _nextId++,
        meal: c.meal,
        foodId: food?.id,
        name: c.name ?? food!.name,
        servings: n,
        kcal: c.kcal ?? (food!.kcal * n).round(),
        proteinG: c.proteinG ?? (food?.proteinG ?? 0) * n,
        carbsG: (food?.carbsG ?? 0) * n,
        fatG: (food?.fatG ?? 0) * n,
      ),
    );
    return _day(date);
  }

  /// Every batch logged, as sent.
  final batches = <List<FoodChoice>>[];

  @override
  Future<FoodDayLog> logMany(
    DateTime date,
    Meal meal,
    List<FoodChoice> items,
  ) async {
    batches.add(items);
    for (final c in items) {
      await log(date, c);
    }
    return _day(date);
  }

  @override
  Future<FoodDayLog> update(int id, FoodChoice c) async {
    final i = entries.indexWhere((e) => e.id == id);
    final e = entries[i];
    final scale = c.servings == null ? 1.0 : c.servings! / e.servings;
    entries[i] = FoodEntry(
      id: e.id,
      meal: c.meal,
      foodId: e.foodId,
      name: e.name,
      servings: c.servings ?? e.servings,
      kcal: c.kcal ?? (e.kcal * scale).round(),
      proteinG: c.proteinG ?? e.proteinG * scale,
      carbsG: e.carbsG * scale,
      fatG: e.fatG * scale,
    );
    return _day(DateTime.now());
  }

  @override
  Future<FoodDayLog> delete(int id) async {
    entries.removeWhere((e) => e.id == id);
    return _day(DateTime.now());
  }
}

class FakePhotoSource implements PhotoSource {
  FakePhotoSource({this.path = '/tmp/me.jpg'});
  final String? path;
  final asked = <bool>[];

  @override
  Future<String?> pick({required bool camera}) async {
    asked.add(camera);
    return path;
  }
}

/// A 1×1 transparent PNG, so Image.memory has something real to draw.
final pixel = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

class FakeBodyRepository implements BodyRepository {
  final photosList = <BodyPhoto>[
    BodyPhoto(
      id: 1,
      takenOn: DateTime(2026, 10, 1),
      pose: Pose.front,
      width: 900,
      height: 1600,
      weightKg: 84,
    ),
    BodyPhoto(
      id: 2,
      takenOn: DateTime(2026, 11, 26),
      pose: Pose.front,
      width: 900,
      height: 1600,
      weightKg: 81.5,
    ),
  ];
  final changesList = <LifestyleChange>[
    LifestyleChange(
      id: 1,
      kind: ChangeKind.supplement,
      name: 'Creatine',
      dose: '5 g a day',
      startedOn: DateTime(2026, 10, 19),
    ),
  ];
  final uploads = <(String, Pose, DateTime)>[];
  int cacheClears = 0;

  @override
  Future<List<BodyPhoto>> photos() async =>
      [...photosList]..sort((a, b) => b.takenOn.compareTo(a.takenOn));

  @override
  Future<BodyPhoto> upload(String path, Pose pose, DateTime takenOn) async {
    uploads.add((path, pose, takenOn));
    final p = BodyPhoto(
      id: photosList.length + 1,
      takenOn: takenOn,
      pose: pose,
      width: 900,
      height: 1600,
    );
    photosList.add(p);
    return p;
  }

  @override
  Future<Uint8List> image(int id) async => pixel;

  @override
  Future<void> deletePhoto(int id) async =>
      photosList.removeWhere((p) => p.id == id);

  @override
  void clearCache() => cacheClears++;

  @override
  Future<List<LifestyleChange>> changes() async => [...changesList];

  @override
  Future<void> addChange(
    ChangeKind kind,
    String name,
    DateTime startedOn, {
    String? dose,
  }) async => changesList.insert(
    0,
    LifestyleChange(
      id: changesList.length + 1,
      kind: kind,
      name: name,
      dose: dose,
      startedOn: startedOn,
    ),
  );

  @override
  Future<void> stopChange(int id, DateTime on) async {
    final i = changesList.indexWhere((c) => c.id == id);
    final c = changesList[i];
    changesList[i] = LifestyleChange(
      id: c.id,
      kind: c.kind,
      name: c.name,
      dose: c.dose,
      startedOn: c.startedOn,
      stoppedOn: on,
    );
  }

  @override
  Future<void> deleteChange(int id) async =>
      changesList.removeWhere((c) => c.id == id);
}
