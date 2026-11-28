import 'package:equatable/equatable.dart';

enum ChatRole { user, coach }

/// One bubble in the chat.
class ChatItem extends Equatable {
  const ChatItem({
    required this.role,
    required this.text,
    this.id,
    this.tools = const [],
    this.safety,
    this.streaming = false,
    this.failed = false,
  });

  final int? id;
  final ChatRole role;
  final String text;

  /// What the coach looked up for this answer: "Looking at your Bench Press".
  final List<String> tools;

  /// Set when the safety guard answered: medical, medication, disordered_eating.
  final String? safety;

  /// Still arriving.
  final bool streaming;
  final bool failed;

  ChatItem copyWith({
    String? text,
    List<String>? tools,
    String? safety,
    bool? streaming,
    bool? failed,
    int? id,
  }) => ChatItem(
    id: id ?? this.id,
    role: role,
    text: text ?? this.text,
    tools: tools ?? this.tools,
    safety: safety ?? this.safety,
    streaming: streaming ?? this.streaming,
    failed: failed ?? this.failed,
  );

  factory ChatItem.fromJson(Map<String, dynamic> j) => ChatItem(
    id: j['id'] as int?,
    role: j['role'] == 'user' ? ChatRole.user : ChatRole.coach,
    text: j['text'] as String,
    tools: ((j['tools'] as List?) ?? const []).cast<String>(),
    safety: j['safety'] as String?,
  );

  @override
  List<Object?> get props => [id, role, text, tools, safety, streaming, failed];
}

class Conversation extends Equatable {
  const Conversation({
    required this.id,
    required this.model,
    this.title,
    this.messages = const [],
  });

  final int id;
  final String? title;

  /// Which model answers. "fake" is the practice coach.
  final String model;
  final List<ChatItem> messages;

  bool get isPractice => model == 'fake';

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
    id: j['id'] as int,
    title: j['title'] as String?,
    model: j['model'] as String? ?? 'fake',
    messages: ((j['messages'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(ChatItem.fromJson)
        .toList(),
  );

  @override
  List<Object?> get props => [id, title, model, messages];
}

/// What arrives while the coach replies.
sealed class CoachEvent {
  const CoachEvent();
}

/// The coach is looking something up.
final class CoachLookup extends CoachEvent {
  const CoachLookup(this.label);
  final String label;
}

/// More of the answer.
final class CoachText extends CoachEvent {
  const CoachText(this.text);
  final String text;
}

final class CoachDone extends CoachEvent {
  const CoachDone({this.messageId, this.safety});
  final int? messageId;
  final String? safety;
}

final class CoachFailed extends CoachEvent {
  const CoachFailed(this.message);
  final String message;
}

// ── Today's plan ─────────────────────────────────────────────────────────

enum PlanType { training, rest, done, noProfile }

class PlanExercise extends Equatable {
  const PlanExercise({
    required this.name,
    required this.sets,
    required this.reps,
    this.weightKg,
  });

  final String name;
  final int sets;
  final int reps;
  final double? weightKg;

  factory PlanExercise.fromJson(Map<String, dynamic> j) => PlanExercise(
    name: j['name'] as String,
    sets: j['sets'] as int,
    reps: j['reps'] as int,
    weightKg: (j['weight_kg'] as num?)?.toDouble(),
  );

  @override
  List<Object?> get props => [name, sets, reps, weightKg];
}

class TodayPlan extends Equatable {
  const TodayPlan({
    required this.type,
    this.headline = '',
    this.focus,
    this.exercises = const [],
    this.stepsToday = 0,
    this.stepGoal = 0,
    this.notes = const [],
  });

  final PlanType type;
  final String headline;
  final String? focus;
  final List<PlanExercise> exercises;
  final int stepsToday;
  final int stepGoal;
  final List<String> notes;

  factory TodayPlan.fromJson(Map<String, dynamic> j) {
    final steps = j['steps'] as Map<String, dynamic>?;
    return TodayPlan(
      type: switch (j['type']) {
        'training' => PlanType.training,
        'rest' => PlanType.rest,
        'done' => PlanType.done,
        _ => PlanType.noProfile,
      },
      headline: j['headline'] as String? ?? '',
      focus: j['focus'] as String?,
      exercises: ((j['exercises'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map(PlanExercise.fromJson)
          .toList(),
      stepsToday: steps?['today'] as int? ?? 0,
      stepGoal: steps?['goal'] as int? ?? 0,
      notes: ((j['notes'] as List?) ?? const []).cast<String>(),
    );
  }

  @override
  List<Object?> get props => [
    type,
    headline,
    focus,
    exercises,
    stepsToday,
    stepGoal,
    notes,
  ];
}
