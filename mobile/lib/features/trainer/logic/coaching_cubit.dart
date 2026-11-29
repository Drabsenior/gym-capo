import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/realtime/live.dart';
import '../../../core/state/loadable.dart';
import '../data/trainer.dart';
import '../data/trainer_repository.dart';

/// The member's coaching (or none), for the card on the Coach tab. New
/// messages from the trainer bump the unread count live.
class CoachingCubit extends Cubit<Loadable<Coaching?>> {
  CoachingCubit(this._repository, this._live, {required this.meId})
    : super(const Loadable(loading: true));

  final TrainerRepository _repository;
  final Live _live;
  final int meId;
  StreamSubscription<LiveEvent>? _inbox;

  /// The chat screen is open: its messages are being read as they come.
  bool chatOpen = false;

  Future<void> load() async {
    emit(state.reloading());
    try {
      final c = await _repository.current();
      if (isClosed) return;
      emit(state.loaded(c));
      _listen(c);
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  void _listen(Coaching? c) {
    if (c == null) {
      _inbox?.cancel();
      _inbox = null;
      return;
    }
    _inbox ??= _live.channel('users.$meId').listen((e) {
      final now = state.data;
      if (e.name == 'message.sent' && now != null && !chatOpen) {
        emit(state.loaded(now.copyWith(unread: now.unread + 1)));
      }
    });
  }

  void connected(Coaching c) {
    emit(state.loaded(c));
    _listen(c);
  }

  void seen() {
    final c = state.data;
    if (c != null && c.unread > 0) emit(state.loaded(c.copyWith(unread: 0)));
  }

  Future<void> share(Sharing sharing) async {
    final before = state.data;
    if (before == null) return;
    emit(
      state.loaded(before.copyWith(sharing: sharing)),
    ); // switches move at once
    try {
      emit(state.loaded(await _repository.updateSharing(sharing)));
    } on ApiException catch (e) {
      emit(Loadable(data: before, error: e));
    }
  }

  Future<void> end() async {
    try {
      await _repository.end();
      emit(state.loaded(null));
      _listen(null);
    } on ApiException catch (e) {
      emit(state.failed(e));
    }
  }

  @override
  Future<void> close() async {
    await _inbox?.cancel();
    return super.close();
  }
}
