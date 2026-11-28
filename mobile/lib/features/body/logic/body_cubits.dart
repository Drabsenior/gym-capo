import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/body.dart';
import '../data/body_repository.dart';

Future<String?> _attempt(Future<void> Function() action) async {
  try {
    await action();
    return null;
  } on ApiException catch (e) {
    return e.fieldErrors.values.firstOrNull ?? e.message;
  }
}

class BodyPhotosCubit extends Cubit<Loadable<List<BodyPhoto>>> {
  BodyPhotosCubit(this._repo) : super(const Loadable());

  final BodyRepository _repo;

  Future<void> load() async {
    emit(state.reloading());
    try {
      final photos = await _repo.photos();
      if (!isClosed) emit(state.loaded(photos));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  Future<String?> upload(String path, Pose pose, DateTime takenOn) async {
    final error = await _attempt(() => _repo.upload(path, pose, takenOn));
    if (error == null) await load();
    return error;
  }

  Future<String?> delete(int id) async {
    final error = await _attempt(() => _repo.deletePhoto(id));
    if (error == null) await load();
    return error;
  }
}

class LifestyleCubit extends Cubit<Loadable<List<LifestyleChange>>> {
  LifestyleCubit(this._repo) : super(const Loadable());

  final BodyRepository _repo;

  Future<void> load() async {
    emit(state.reloading());
    try {
      final changes = await _repo.changes();
      if (!isClosed) emit(state.loaded(changes));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  Future<String?> add(
    ChangeKind kind,
    String name,
    DateTime startedOn, {
    String? dose,
  }) => _then(() => _repo.addChange(kind, name, startedOn, dose: dose));

  Future<String?> stop(int id, DateTime on) =>
      _then(() => _repo.stopChange(id, on));

  Future<String?> delete(int id) => _then(() => _repo.deleteChange(id));

  Future<String?> _then(Future<void> Function() action) async {
    final error = await _attempt(action);
    if (error == null) await load();
    return error;
  }
}
