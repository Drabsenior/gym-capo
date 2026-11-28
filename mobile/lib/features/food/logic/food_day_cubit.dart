import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/food.dart';
import '../data/food_repository.dart';

/// One day of the food log. Every change answers with the whole day, so the
/// totals on screen are always the server's.
class FoodDayCubit extends Cubit<Loadable<FoodDayLog>> {
  FoodDayCubit(this._repo, {DateTime? today})
    : today = dateOnly(today ?? DateTime.now()),
      date = dateOnly(today ?? DateTime.now()),
      super(const Loadable());

  final FoodRepository _repo;
  final DateTime today;
  DateTime date;

  bool get isToday => date == today;

  Future<void> load() async {
    final wanted = date;
    emit(state.reloading());
    try {
      final day = await _repo.day(wanted);
      if (!isClosed && wanted == date) emit(state.loaded(day));
    } on ApiException catch (e) {
      if (!isClosed && wanted == date) emit(state.failed(e));
    }
  }

  Future<void> previousDay() {
    date = date.subtract(const Duration(days: 1));
    return load();
  }

  Future<void> nextDay() async {
    if (isToday) return;
    date = DateTime(date.year, date.month, date.day + 1);
    return load();
  }

  Future<String?> add(FoodChoice choice) =>
      _change(() => _repo.log(date, choice));

  Future<String?> update(int id, FoodChoice choice) =>
      _change(() => _repo.update(id, choice));

  Future<String?> delete(int id) => _change(() => _repo.delete(id));

  Future<String?> _change(Future<FoodDayLog> Function() action) async {
    try {
      final day = await action();
      if (!isClosed) emit(state.loaded(day));
      return null;
    } on ApiException catch (e) {
      return e.fieldErrors.values.firstOrNull ?? e.message;
    }
  }
}
