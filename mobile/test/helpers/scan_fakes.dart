import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/scan/data/scan.dart';
import 'package:gym_capo/features/scan/data/scan_repository.dart';

const legPress = EquipmentBrief(
  key: 'leg_press',
  name: 'Leg press',
  emoji: '🦵',
);
const hackSquat = EquipmentBrief(
  key: 'hack_squat',
  name: 'Hack squat machine',
  emoji: '🦵',
);

EquipmentDetail detailFor(EquipmentBrief b) => EquipmentDetail(
  brief: b,
  muscles: const ['Quads', 'Glutes'],
  steps: const ['Sit with your back flat.', 'Push the platform up.'],
  tips: const ["Don't lock your knees."],
  exercises: const [
    EquipmentExercise(id: 101, name: 'Leg Press', category: 'Legs'),
  ],
);

final legPressScan = EquipmentScan(
  recognized: true,
  confidence: Confidence.high,
  seen: 'A plate-loaded sled at 45°.',
  equipment: detailFor(legPress),
  maybe: const [hackSquat],
  model: 'gemini-3.5-flash-lite',
);

const unsureScan = EquipmentScan(
  recognized: false,
  confidence: Confidence.low,
  seen: 'A machine with a sled.',
  maybe: [legPress, hackSquat],
  model: 'fake',
);

const injeraItem = MealItem(
  foodId: 1,
  name: 'Injera',
  emoji: '🫓',
  serving: '1 piece (150 g)',
  servings: 2,
  perServing: Nutrition(kcal: 180, proteinG: 6, carbsG: 37, fatG: 1),
  fromCatalog: true,
);
const juiceItem = MealItem(
  name: 'Avocado juice',
  emoji: '🍽️',
  serving: 'the portion in the photo',
  servings: 1,
  perServing: Nutrition(kcal: 320, proteinG: 4, carbsG: 0, fatG: 0),
  fromCatalog: false,
);

const plateScan = MealScan(
  isFood: true,
  confidence: Confidence.medium,
  items: [injeraItem, juiceItem],
  model: 'gemini-3.5-flash-lite',
);

class FakeScanRepository implements ScanRepository {
  FakeScanRepository({
    EquipmentScan? equipmentResult,
    this.mealResult = plateScan,
    this.error,
  }) : equipmentResult = equipmentResult ?? legPressScan;

  EquipmentScan equipmentResult;
  MealScan mealResult;

  /// Thrown by the next scan, then cleared (so "Try again" works).
  ApiException? error;
  final scanned = <String>[];

  ApiException? _takeError() {
    final e = error;
    error = null;
    return e;
  }

  @override
  Future<EquipmentScan> scanEquipment(String path) async {
    scanned.add(path);
    final e = _takeError();
    if (e != null) throw e;
    return equipmentResult;
  }

  @override
  Future<MealScan> scanMeal(String path) async {
    scanned.add(path);
    final e = _takeError();
    if (e != null) throw e;
    return mealResult;
  }

  @override
  Future<List<EquipmentBrief>> equipmentList() async => [legPress, hackSquat];

  @override
  Future<EquipmentDetail> equipment(String key) async =>
      detailFor([legPress, hackSquat].firstWhere((b) => b.key == key));
}
