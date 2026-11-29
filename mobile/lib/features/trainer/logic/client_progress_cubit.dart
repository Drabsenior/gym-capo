import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/realtime/live.dart';
import '../../../core/state/loadable.dart';
import '../data/trainer.dart';
import '../data/trainer_repository.dart';

/// One client's shared numbers. Reloads the moment the client changes what
/// they share, so switching something off hides it right away.
class ClientProgressCubit extends Cubit<Loadable<ClientProgress>> {
  ClientProgressCubit(this._repository, this._live, {required this.linkId})
    : super(const Loadable(loading: true));

  final TrainerRepository _repository;
  final Live _live;
  final int linkId;
  StreamSubscription<LiveEvent>? _events;

  Future<void> load() async {
    _events ??= _live.channel('coaching.$linkId').listen((e) {
      if (e.name == 'coaching.updated') load();
    });
    emit(state.reloading());
    try {
      final p = await _repository.progress(linkId);
      if (!isClosed) emit(state.loaded(p));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  @override
  Future<void> close() async {
    await _events?.cancel();
    return super.close();
  }
}
