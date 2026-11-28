import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../../food/data/food.dart';
import '../../food/data/food_repository.dart';
import '../data/scan.dart';
import '../data/scan_repository.dart';

/// One found food as the user is adjusting it.
class MealDraft extends Equatable {
  const MealDraft(this.item, {required this.servings, this.included = true});

  final MealItem item;
  final double servings;
  final bool included;

  Nutrition get nutrition => item.perServing.times(servings);

  MealDraft copyWith({double? servings, bool? included}) => MealDraft(
    item,
    servings: servings ?? this.servings,
    included: included ?? this.included,
  );

  /// What the food log is sent: catalog foods by id and portion (the
  /// server works out the numbers), others by name and the estimate.
  FoodChoice toChoice(Meal meal) => item.foodId != null
      ? FoodChoice(meal: meal, foodId: item.foodId, servings: servings)
      : FoodChoice(
          meal: meal,
          name: item.name,
          servings: servings,
          kcal: nutrition.kcal,
          proteinG: double.parse(nutrition.proteinG.toStringAsFixed(1)),
        );

  @override
  List<Object?> get props => [item, servings, included];
}

class MealScanState extends Equatable {
  const MealScanState({
    required this.scan,
    required this.meal,
    this.drafts = const [],
    this.saving = false,
  });

  final Loadable<MealScan> scan;
  final Meal meal;
  final List<MealDraft> drafts;
  final bool saving;

  List<MealDraft> get chosen => drafts.where((d) => d.included).toList();
  int get kcal => chosen.fold(0, (sum, d) => sum + d.nutrition.kcal);
  double get proteinG =>
      chosen.fold(0.0, (sum, d) => sum + d.nutrition.proteinG);

  MealScanState copyWith({
    Loadable<MealScan>? scan,
    Meal? meal,
    List<MealDraft>? drafts,
    bool? saving,
  }) => MealScanState(
    scan: scan ?? this.scan,
    meal: meal ?? this.meal,
    drafts: drafts ?? this.drafts,
    saving: saving ?? this.saving,
  );

  @override
  List<Object?> get props => [scan, meal, drafts, saving];
}

/// "What's on my plate?" Nothing is logged until [save].
class MealScanCubit extends Cubit<MealScanState> {
  MealScanCubit(
    this._scans,
    this._food, {
    required this.photoPath,
    required this.date,
    required Meal meal,
  }) : super(MealScanState(scan: const Loadable(), meal: meal));

  final ScanRepository _scans;
  final FoodRepository _food;
  final String photoPath;
  final DateTime date;

  Future<void> scan() async {
    emit(state.copyWith(scan: state.scan.reloading()));
    try {
      final result = await _scans.scanMeal(photoPath);
      if (isClosed) return;
      emit(
        state.copyWith(
          scan: state.scan.loaded(result),
          drafts: [
            for (final item in result.items)
              MealDraft(item, servings: item.servings),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (!isClosed) emit(state.copyWith(scan: state.scan.failed(e)));
    }
  }

  void setMeal(Meal meal) => emit(state.copyWith(meal: meal));

  void setServings(int index, double servings) => _change(
    index,
    (d) => d.copyWith(servings: servings.clamp(0.25, 5).toDouble()),
  );

  void toggle(int index) =>
      _change(index, (d) => d.copyWith(included: !d.included));

  void _change(int index, MealDraft Function(MealDraft) edit) {
    final drafts = [...state.drafts];
    drafts[index] = edit(drafts[index]);
    emit(state.copyWith(drafts: drafts));
  }

  /// Logs the checked foods; null when done, else what went wrong.
  Future<String?> save() async {
    final chosen = state.chosen;
    if (chosen.isEmpty) return 'Tick at least one food.';
    emit(state.copyWith(saving: true));
    try {
      await _food.logMany(date, state.meal, [
        for (final d in chosen) d.toChoice(state.meal),
      ]);
      return null;
    } on ApiException catch (e) {
      return e.fieldErrors.values.firstOrNull ?? e.message;
    } finally {
      if (!isClosed) emit(state.copyWith(saving: false));
    }
  }
}
