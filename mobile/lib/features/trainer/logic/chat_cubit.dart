import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/realtime/live.dart';
import '../data/trainer.dart';
import '../data/trainer_repository.dart';

class ChatState extends Equatable {
  const ChatState({
    this.messages = const [],
    this.loading = true,
    this.hasMore = false,
    this.loadingOlder = false,
    this.ended = false,
    this.otherTyping = false,
    this.live = LiveStatus.offline,
    this.error,
  });

  /// Oldest first.
  final List<ChatMessage> messages;
  final bool loading;
  final bool hasMore;
  final bool loadingOlder;

  /// The client ended the coaching: history stays, sending stops.
  final bool ended;
  final bool otherTyping;
  final LiveStatus live;
  final ApiException? error;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? loading,
    bool? hasMore,
    bool? loadingOlder,
    bool? ended,
    bool? otherTyping,
    LiveStatus? live,
    ApiException? error,
    bool clearError = false,
  }) => ChatState(
    messages: messages ?? this.messages,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    ended: ended ?? this.ended,
    otherTyping: otherTyping ?? this.otherTyping,
    live: live ?? this.live,
    error: clearError ? null : (error ?? this.error),
  );

  @override
  List<Object?> get props => [
    messages,
    loading,
    hasMore,
    loadingOlder,
    ended,
    otherTyping,
    live,
    error,
  ];
}

/// One chat between a trainer and a client, the same for both sides.
///
/// Messages arrive over the live channel when it's up. When it isn't, the
/// chat refreshes every few seconds instead, so a dropped socket costs a
/// little delay, never a lost message.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit(
    this._repository,
    this._live, {
    required this.linkId,
    required this.meId,
    this.pollEvery = const Duration(seconds: 6),
    this.typingShownFor = const Duration(seconds: 4),
  }) : super(const ChatState());

  final TrainerRepository _repository;
  final Live _live;
  final int linkId;
  final int meId;
  final Duration pollEvery;
  final Duration typingShownFor;

  StreamSubscription<LiveEvent>? _events;
  StreamSubscription<LiveStatus>? _status;
  Timer? _poll;
  Timer? _typingOff;
  DateTime? _lastWhisper;
  int _nextTempId = -1;
  int _lastReadSent = 0;

  String get _channel => 'coaching.$linkId';

  Future<void> open() async {
    _events = _live.channel(_channel).listen(_onEvent);
    _status = _live.status.listen(_onStatus);
    await refresh();
    _onStatus(_live.current, initial: true);
  }

  Future<void> refresh() async {
    try {
      final page = await _repository.messages(linkId);
      if (isClosed) return;
      // Messages still on their way stay at the bottom.
      final pending = state.messages.where((m) => m.id < 0);
      emit(
        state.copyWith(
          messages: [...page.messages, ...pending],
          hasMore: page.hasMore,
          ended: page.ended,
          loading: false,
          clearError: true,
        ),
      );
      _markRead();
    } on ApiException catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e));
    }
  }

  Future<void> loadOlder() async {
    final oldest = state.messages.where((m) => m.id > 0).firstOrNull;
    if (!state.hasMore || state.loadingOlder || oldest == null) return;
    emit(state.copyWith(loadingOlder: true));
    try {
      final page = await _repository.messages(linkId, before: oldest.id);
      emit(
        state.copyWith(
          messages: [...page.messages, ...state.messages],
          hasMore: page.hasMore,
          loadingOlder: false,
        ),
      );
    } on ApiException catch (e) {
      emit(state.copyWith(loadingOlder: false, error: e));
    }
  }

  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty || state.ended) return;
    final temp = ChatMessage(
      id: _nextTempId--,
      body: body,
      senderId: meId,
      sentAt: DateTime.now(),
      sending: true,
    );
    emit(state.copyWith(messages: [...state.messages, temp]));
    await _deliver(temp);
  }

  Future<void> retry(ChatMessage failed) async {
    _replace(failed.id, failed.copyWith(sending: true, failed: false));
    await _deliver(failed);
  }

  Future<void> _deliver(ChatMessage temp) async {
    try {
      final saved = await _repository.send(linkId, temp.body);
      if (isClosed) return;
      // The live echo of this message may have arrived first.
      final list = state.messages.where((m) => m.id != temp.id).toList();
      if (!list.any((m) => m.id == saved.id)) list.add(saved);
      emit(state.copyWith(messages: list));
    } on ApiException catch (e) {
      if (isClosed) return;
      _replace(temp.id, temp.copyWith(sending: false, failed: true));
      if (e.statusCode == 409) emit(state.copyWith(ended: true));
    }
  }

  /// Tells the other side "typing…", at most every three seconds.
  void typing() {
    final now = DateTime.now();
    if (_lastWhisper != null &&
        now.difference(_lastWhisper!) < const Duration(seconds: 3)) {
      return;
    }
    _lastWhisper = now;
    _live.whisper(_channel, 'client-typing', {'user_id': meId});
  }

  void _onEvent(LiveEvent e) {
    switch (e.name) {
      case 'message.sent':
        final m = ChatMessage.fromJson(
          e.data['message'] as Map<String, dynamic>,
        );
        if (state.messages.any((x) => x.id == m.id)) return;
        // My own echo while the POST is still out: let _deliver place it.
        if (m.senderId == meId &&
            state.messages.any((x) => x.sending && x.body == m.body)) {
          return;
        }
        _typingOff?.cancel();
        emit(
          state.copyWith(
            messages: [...state.messages, m],
            otherTyping: m.senderId == meId ? null : false,
          ),
        );
        _markRead();
      case 'messages.read':
        if (e.data['reader_id'] == meId) return;
        final upTo = e.data['up_to_id'] as int;
        final now = DateTime.now();
        emit(
          state.copyWith(
            messages: [
              for (final m in state.messages)
                m.senderId == meId &&
                        m.id > 0 &&
                        m.id <= upTo &&
                        m.readAt == null
                    ? m.copyWith(readAt: now)
                    : m,
            ],
          ),
        );
      case 'coaching.updated':
        if (e.data['ended'] == true) emit(state.copyWith(ended: true));
      case 'client-typing':
        if (e.data['user_id'] == meId) return;
        emit(state.copyWith(otherTyping: true));
        _typingOff?.cancel();
        _typingOff = Timer(typingShownFor, () {
          if (!isClosed) emit(state.copyWith(otherTyping: false));
        });
    }
  }

  void _onStatus(LiveStatus s, {bool initial = false}) {
    if (isClosed) return;
    final wasLive = state.live == LiveStatus.live;
    emit(state.copyWith(live: s));
    if (s == LiveStatus.live) {
      _poll?.cancel();
      _poll = null;
      // Back after a drop: fetch whatever arrived meanwhile.
      if (!wasLive && !initial) refresh();
    } else {
      _poll ??= Timer.periodic(pollEvery, (_) => refresh());
    }
  }

  void _markRead() {
    final last = state.messages
        .where((m) => m.id > 0 && m.senderId != meId)
        .lastOrNull;
    if (last == null || last.id <= _lastReadSent || last.readAt != null) {
      return;
    }
    _lastReadSent = last.id;
    _repository.markRead(linkId, last.id).catchError((Object _) {});
  }

  void _replace(int id, ChatMessage m) => emit(
    state.copyWith(
      messages: [for (final x in state.messages) x.id == id ? m : x],
    ),
  );

  @override
  Future<void> close() async {
    await _events?.cancel();
    await _status?.cancel();
    _poll?.cancel();
    _typingOff?.cancel();
    return super.close();
  }
}
