import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../../exercises/data/exercise.dart';
import '../data/form_check.dart';

/// One form check. Nothing happens until the user has read where the video
/// goes and picked one (that's the consent).
class FormCheckCubit extends Cubit<Loadable<FormFeedback>> {
  FormCheckCubit(this._repo, this.exercise) : super(const Loadable());

  final FormCheckRepository _repo;
  final Exercise exercise;
  String? _lastPath;

  Future<void> check(String path) async {
    _lastPath = path;
    emit(const Loadable(loading: true));
    try {
      final feedback = await _repo.check(path, exercise.id, consent: true);
      if (!isClosed) emit(Loadable(data: feedback));
    } on ApiException catch (e) {
      if (!isClosed) emit(Loadable(error: e));
    }
  }

  Future<void> retry() async {
    final p = _lastPath;
    if (p != null) await check(p);
  }

  void reset() => emit(const Loadable());
}
