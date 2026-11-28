import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../data/coach.dart';
import '../data/coach_repository.dart';

class CoachState extends Equatable {
  const CoachState({
    this.conversationId,
    this.practice = false,
    this.items = const [],
    this.loading = false,
    this.error,
  });

  final int? conversationId;

  /// The scripted practice coach is answering, not a real AI.
  final bool practice;
  final List<ChatItem> items;
  final bool loading;
  final ApiException? error;

  /// A reply is still arriving.
  bool get replying => items.isNotEmpty && items.last.streaming;

  CoachState copyWith({
    int? conversationId,
    bool? practice,
    List<ChatItem>? items,
    bool? loading,
    ApiException? Function()? error,
  }) => CoachState(
    conversationId: conversationId ?? this.conversationId,
    practice: practice ?? this.practice,
    items: items ?? this.items,
    loading: loading ?? this.loading,
    error: error != null ? error() : this.error,
  );

  @override
  List<Object?> get props => [conversationId, practice, items, loading, error];
}

/// The chat with the coach. Lives as long as the app, so a question asked
/// from the Home screen lands in the same conversation.
class CoachCubit extends Cubit<CoachState> {
  CoachCubit(this._repo) : super(const CoachState());

  final CoachRepository _repo;

  /// Opens the latest conversation, or starts the first one.
  Future<void> open() async {
    if (state.conversationId != null || state.loading) return;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final id = await _repo.latestConversationId();
      _show(
        id == null
            ? await _repo.startConversation()
            : await _repo.conversation(id),
      );
    } on ApiException catch (e) {
      emit(state.copyWith(loading: false, error: () => e));
    }
  }

  Future<void> newChat() async {
    if (state.replying) return;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      _show(await _repo.startConversation());
    } on ApiException catch (e) {
      emit(state.copyWith(loading: false, error: () => e));
    }
  }

  void _show(Conversation c) => emit(
    CoachState(conversationId: c.id, practice: c.isPractice, items: c.messages),
  );

  /// Forgets everything, for sign-out.
  void reset() => emit(const CoachState());

  Future<void> send(String text) async {
    final question = text.trim();
    if (question.isEmpty || state.replying) return;
    if (state.conversationId == null) await open();
    final id = state.conversationId;
    if (id == null) return; // couldn't open one; the error is on screen

    emit(
      state.copyWith(
        error: () => null,
        items: [
          ...state.items,
          ChatItem(role: ChatRole.user, text: question),
          const ChatItem(role: ChatRole.coach, text: '', streaming: true),
        ],
      ),
    );

    try {
      await for (final event in _repo.send(id, question)) {
        if (isClosed) return;
        final reply = state.items.last;
        _replaceLast(switch (event) {
          CoachLookup(:final label) => reply.copyWith(
            tools: [...reply.tools, label],
          ),
          CoachText(:final text) => reply.copyWith(text: reply.text + text),
          CoachDone(:final messageId, :final safety) => reply.copyWith(
            streaming: false,
            id: messageId,
            safety: safety,
          ),
          CoachFailed(:final message) => reply.copyWith(
            streaming: false,
            failed: true,
            text: reply.text.isEmpty ? message : reply.text,
          ),
        });
      }
      // The stream ended without "done" (the server went away).
      if (!isClosed && state.items.last.streaming) {
        _replaceLast(state.items.last.copyWith(streaming: false));
      }
    } on ApiException catch (e) {
      if (isClosed) return;
      _replaceLast(
        state.items.last.copyWith(
          streaming: false,
          failed: true,
          text: e.message,
        ),
      );
    }
  }

  void _replaceLast(ChatItem item) => emit(
    state.copyWith(items: [...state.items.take(state.items.length - 1), item]),
  );
}
