import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/routine.dart';
import '../data/routine_repository.dart';

class RoutinesCubit extends Cubit<Loadable<List<Routine>>> {
  RoutinesCubit(this._repo) : super(const Loadable());

  final RoutineRepository _repo;

  Future<void> load() async {
    emit(state.reloading());
    try {
      final list = await _repo.list();
      if (!isClosed) emit(state.loaded(list));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  Future<String?> delete(int id) async {
    try {
      await _repo.delete(id);
      await load();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Starts a workout from the routine; null when it worked.
  Future<String?> start(int id) async {
    try {
      await _repo.start(id);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}
