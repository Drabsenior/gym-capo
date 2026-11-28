import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/coach/data/coach.dart';
import 'package:gym_capo/features/coach/logic/coach_cubit.dart';

import '../../helpers/coach_fakes.dart';

void main() {
  test('opens the latest conversation, or starts one', () async {
    final fresh = FakeCoachRepository();
    final cubit = CoachCubit(fresh);
    await cubit.open();
    expect(cubit.state.conversationId, 101);
    expect(cubit.state.practice, isTrue);

    final returning = CoachCubit(
      FakeCoachRepository(
        existing: const [ChatItem(role: ChatRole.user, text: 'hi')],
      ),
    );
    await returning.open();
    expect(returning.state.conversationId, 1);
    expect(returning.state.items, hasLength(1));
  });

  test('a reply streams into one coach bubble', () async {
    final repo = FakeCoachRepository()..gate = Completer<void>();
    final cubit = CoachCubit(repo);
    final sending = cubit.send("How's my bench?");
    await pumpEventQueue();

    // Looked something up, no words yet: the typing state.
    expect(cubit.state.replying, isTrue);
    expect(cubit.state.items.last.tools, ['Looking at your Bench Press']);
    expect(cubit.state.items.last.text, isEmpty);

    // Can't talk over the coach.
    await cubit.send('another question');
    expect(repo.sent, ["How's my bench?"]);

    repo.gate!.complete();
    await sending;
    final reply = cubit.state.items.last;
    expect(
      reply.text,
      'Bench Press: going up 📈. 60 kg × 8 to 65 kg × 6, up 5 kg.',
    );
    expect(reply.streaming, isFalse);
    expect(reply.id, 7);
    expect(cubit.state.items.map((i) => i.role), [
      ChatRole.user,
      ChatRole.coach,
    ]);
  });

  test('safety replies are marked', () async {
    final cubit = CoachCubit(FakeCoachRepository());
    await cubit.send('I get chest pain on squats');
    expect(cubit.state.items.last.safety, 'medical');
  });

  test('a refused send turns the bubble into the error', () async {
    final repo = FakeCoachRepository()
      ..sendError = const ApiException(
        'Too many attempts. Wait a minute and try again.',
        statusCode: 429,
      );
    final cubit = CoachCubit(repo);
    await cubit.send("How's my bench?");

    expect(cubit.state.items.last.failed, isTrue);
    expect(cubit.state.items.last.text, contains('Wait a minute'));
    expect(cubit.state.replying, isFalse);
  });

  test('sign-out forgets the chat', () async {
    final cubit = CoachCubit(FakeCoachRepository());
    await cubit.send("How's my bench?");
    cubit.reset();
    expect(cubit.state, const CoachState());
  });
}
