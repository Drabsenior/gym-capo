import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/realtime/live.dart';
import '../../../core/state/loadable.dart';
import '../data/trainer.dart';
import '../data/trainer_repository.dart';

/// A trainer's clients, newest conversation first. Their own live channel
/// moves a client to the top when they write, and adds new clients as they
/// connect.
class ClientsCubit extends Cubit<Loadable<Clients>> {
  ClientsCubit(this._repository, this._live, {required this.meId})
    : super(const Loadable(loading: true));

  final TrainerRepository _repository;
  final Live _live;
  final int meId;
  StreamSubscription<LiveEvent>? _inbox;

  /// The chat on screen right now; its messages don't count as unread.
  int? openLinkId;

  Future<void> load() async {
    _inbox ??= _live.channel('users.$meId').listen(_onEvent);
    emit(state.reloading());
    try {
      final c = await _repository.clients();
      if (!isClosed) emit(state.loaded(c));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  void _onEvent(LiveEvent e) {
    final now = state.data;
    if (now == null) return;
    switch (e.name) {
      case 'message.sent':
        final linkId = e.data['link_id'] as int;
        final m = ChatMessage.fromJson(
          e.data['message'] as Map<String, dynamic>,
        );
        final clients = [
          for (final c in now.clients)
            c.linkId == linkId
                ? c.copyWith(
                    unread: linkId == openLinkId ? 0 : c.unread + 1,
                    last: LastMessage(m.body, fromMe: false, sentAt: m.sentAt),
                  )
                : c,
        ]..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
        emit(state.loaded(now.copyWith(clients: clients)));
      case 'coaching.updated':
        load(); // someone joined, left or changed what they share
    }
  }

  /// Opened a chat: its unread count goes to zero.
  void opened(int linkId) {
    openLinkId = linkId;
    final now = state.data;
    if (now == null) return;
    emit(
      state.loaded(
        now.copyWith(
          clients: [
            for (final c in now.clients)
              c.linkId == linkId ? c.copyWith(unread: 0) : c,
          ],
        ),
      ),
    );
  }

  void closed() => openLinkId = null;

  /// I wrote in a chat: it moves to the top with my message as the preview.
  void sentIn(int linkId, String body) {
    final now = state.data;
    if (now == null) return;
    final clients = [
      for (final c in now.clients)
        c.linkId == linkId
            ? c.copyWith(
                last: LastMessage(body, fromMe: true, sentAt: DateTime.now()),
              )
            : c,
    ]..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
    emit(state.loaded(now.copyWith(clients: clients)));
  }

  Future<void> resetCode() async {
    final now = state.data;
    if (now == null) return;
    try {
      emit(state.loaded(now.copyWith(code: await _repository.resetCode())));
    } on ApiException catch (e) {
      emit(Loadable(data: now, error: e));
    }
  }

  @override
  Future<void> close() async {
    await _inbox?.cancel();
    return super.close();
  }
}
