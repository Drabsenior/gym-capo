import 'dart:async';

import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/coach/data/coach.dart';
import 'package:gym_capo/features/coach/data/coach_repository.dart';

const trainingPlan = TodayPlan(
  type: PlanType.training,
  headline: 'Push day 💪',
  focus: 'Push',
  exercises: [
    PlanExercise(name: 'Bench Press', sets: 3, reps: 8, weightKg: 62.5),
    PlanExercise(name: 'Dips', sets: 3, reps: 10),
  ],
  stepsToday: 3200,
  stepGoal: 8000,
);

/// Replies with scripted events. "bench" questions get a lookup and a
/// three-part answer; anything with "chest pain" gets the safety reply.
class FakeCoachRepository implements CoachRepository {
  FakeCoachRepository({this.plan = trainingPlan, this.existing = const []});

  TodayPlan plan;
  final List<ChatItem> existing;
  final sent = <String>[];
  int conversationsStarted = 0;

  /// Set to make the next send fail before streaming.
  ApiException? sendError;

  /// Holds the reply mid-stream until completed, to see the typing state.
  Completer<void>? gate;

  @override
  Future<int?> latestConversationId() async => existing.isEmpty ? null : 1;

  @override
  Future<Conversation> conversation(int id) async =>
      Conversation(id: id, model: 'fake', messages: existing);

  @override
  Future<Conversation> startConversation() async {
    conversationsStarted++;
    return Conversation(id: 100 + conversationsStarted, model: 'fake');
  }

  @override
  Future<TodayPlan> todaysPlan() async => plan;

  @override
  Stream<CoachEvent> send(int conversationId, String text) async* {
    final error = sendError;
    if (error != null) {
      sendError = null;
      throw error;
    }
    sent.add(text);
    if (text.toLowerCase().contains('chest pain')) {
      yield const CoachText("That's one for a doctor. Please get it checked.");
      yield const CoachDone(messageId: 9, safety: 'medical');
      return;
    }
    if (text.toLowerCase().contains('bench')) {
      yield const CoachLookup('Looking at your Bench Press');
      final gate = this.gate;
      if (gate != null) await gate.future;
      yield const CoachText('Bench Press: going up 📈. ');
      yield const CoachText('60 kg × 8 to 65 kg × 6, ');
      yield const CoachText('up 5 kg.');
      yield const CoachDone(messageId: 7);
      return;
    }
    if (text.toLowerCase().contains('today')) {
      yield const CoachLookup("Putting together today's plan");
      yield const CoachText('Today is Push day 💪');
      yield const CoachDone(messageId: 8);
      return;
    }
    yield const CoachFailed('The coach tripped over a dumbbell.');
  }
}
