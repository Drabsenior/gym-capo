import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/coach.dart';
import '../data/coach_repository.dart';

class PlanCubit extends Cubit<Loadable<TodayPlan>> {
  PlanCubit(this._repo) : super(const Loadable());

  final CoachRepository _repo;

  Future<void> load() async {
    emit(state.reloading());
    try {
      final plan = await _repo.todaysPlan();
      if (!isClosed) emit(state.loaded(plan));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }
}
