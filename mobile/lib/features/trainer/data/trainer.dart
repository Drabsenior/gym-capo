import 'package:equatable/equatable.dart';

import '../../review/data/review.dart';

/// What a client lets their trainer see. Body photos and supplements are
/// never on the list.
class Sharing extends Equatable {
  const Sharing({
    this.workouts = false,
    this.weight = false,
    this.food = false,
  });

  final bool workouts;
  final bool weight;
  final bool food;

  bool get any => workouts || weight || food;

  Sharing copyWith({bool? workouts, bool? weight, bool? food}) => Sharing(
    workouts: workouts ?? this.workouts,
    weight: weight ?? this.weight,
    food: food ?? this.food,
  );

  factory Sharing.fromJson(Map<String, dynamic> j) => Sharing(
    workouts: j['workouts'] as bool,
    weight: j['weight'] as bool,
    food: j['food'] as bool,
  );

  Map<String, bool> toJson() => {
    'workouts': workouts,
    'weight': weight,
    'food': food,
  };

  @override
  List<Object?> get props => [workouts, weight, food];
}

/// The member's view of their coaching: who, and what they share.
class Coaching extends Equatable {
  const Coaching({
    required this.id,
    required this.trainerName,
    required this.sharing,
    required this.unread,
  });

  final int id;
  final String trainerName;
  final Sharing sharing;
  final int unread;

  Coaching copyWith({Sharing? sharing, int? unread}) => Coaching(
    id: id,
    trainerName: trainerName,
    sharing: sharing ?? this.sharing,
    unread: unread ?? this.unread,
  );

  factory Coaching.fromJson(Map<String, dynamic> j) => Coaching(
    id: j['id'] as int,
    trainerName: (j['trainer'] as Map<String, dynamic>)['name'] as String,
    sharing: Sharing.fromJson(j['sharing'] as Map<String, dynamic>),
    unread: j['unread'] as int,
  );

  @override
  List<Object?> get props => [id, trainerName, sharing, unread];
}

class LastMessage extends Equatable {
  const LastMessage(this.body, {required this.fromMe, required this.sentAt});

  final String body;
  final bool fromMe;
  final DateTime sentAt;

  @override
  List<Object?> get props => [body, fromMe, sentAt];
}

/// One row in a trainer's client list.
class ClientCard extends Equatable {
  const ClientCard({
    required this.linkId,
    required this.name,
    required this.sharing,
    required this.unread,
    required this.connectedAt,
    this.last,
  });

  final int linkId;
  final String name;
  final Sharing sharing;
  final int unread;
  final DateTime connectedAt;
  final LastMessage? last;

  ClientCard copyWith({Sharing? sharing, int? unread, LastMessage? last}) =>
      ClientCard(
        linkId: linkId,
        name: name,
        sharing: sharing ?? this.sharing,
        unread: unread ?? this.unread,
        connectedAt: connectedAt,
        last: last ?? this.last,
      );

  DateTime get lastActivity => last?.sentAt ?? connectedAt;

  factory ClientCard.fromJson(Map<String, dynamic> j) {
    final m = j['last_message'] as Map<String, dynamic>?;
    return ClientCard(
      linkId: j['id'] as int,
      name: (j['client'] as Map<String, dynamic>)['name'] as String,
      sharing: Sharing.fromJson(j['sharing'] as Map<String, dynamic>),
      unread: j['unread'] as int,
      connectedAt: DateTime.parse(j['connected_at'] as String).toLocal(),
      last: m == null
          ? null
          : LastMessage(
              m['body'] as String,
              fromMe: m['from_me'] as bool,
              sentAt: DateTime.parse(m['sent_at'] as String).toLocal(),
            ),
    );
  }

  @override
  List<Object?> get props => [linkId, name, sharing, unread, connectedAt, last];
}

class Clients extends Equatable {
  const Clients({required this.code, required this.clients});

  /// The trainer's own invite code.
  final String code;
  final List<ClientCard> clients;

  Clients copyWith({String? code, List<ClientCard>? clients}) =>
      Clients(code: code ?? this.code, clients: clients ?? this.clients);

  @override
  List<Object?> get props => [code, clients];
}

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.senderId,
    required this.sentAt,
    this.readAt,
    this.sending = false,
    this.failed = false,
  });

  /// Negative while it's still on its way (no server id yet).
  final int id;
  final String body;
  final int senderId;
  final DateTime sentAt;
  final DateTime? readAt;
  final bool sending;
  final bool failed;

  ChatMessage copyWith({DateTime? readAt, bool? sending, bool? failed}) =>
      ChatMessage(
        id: id,
        body: body,
        senderId: senderId,
        sentAt: sentAt,
        readAt: readAt ?? this.readAt,
        sending: sending ?? this.sending,
        failed: failed ?? this.failed,
      );

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as int,
    body: j['body'] as String,
    senderId: j['sender_id'] as int,
    sentAt: DateTime.parse(j['sent_at'] as String).toLocal(),
    readAt: j['read_at'] == null
        ? null
        : DateTime.parse(j['read_at'] as String).toLocal(),
  );

  @override
  List<Object?> get props => [
    id,
    body,
    senderId,
    sentAt,
    readAt,
    sending,
    failed,
  ];
}

class ChatPage {
  const ChatPage({
    required this.messages,
    required this.hasMore,
    required this.ended,
  });

  final List<ChatMessage> messages;
  final bool hasMore;
  final bool ended;
}

class RecentWorkout {
  const RecentWorkout({
    required this.name,
    required this.date,
    required this.minutes,
    required this.lines,
  });

  final String name;
  final DateTime date;
  final int minutes;

  /// "Bench Press · 3 sets · top 80 kg × 5"
  final List<String> lines;
}

/// What a trainer sees of one client: only the switched-on parts, laid out
/// with the same cards as the client's own weekly review.
class ClientProgress {
  const ClientProgress({
    required this.name,
    required this.sharing,
    required this.week,
    required this.recentWorkouts,
    this.goal,
    this.latestKg,
    this.pace,
  });

  final String name;
  final Sharing sharing;

  /// This week's numbers. Sections the client doesn't share are empty and
  /// not shown.
  final WeeklyReview week;
  final List<RecentWorkout> recentWorkouts;
  final String? goal;
  final double? latestKg;

  /// "on_track", "too_fast", "stalled", "off_track", "reached".
  final String? pace;

  factory ClientProgress.fromJson(Map<String, dynamic> j) {
    final week = j['week'] as Map<String, dynamic>;
    const emptyTraining = {
      'workouts': 0,
      'planned_per_week': 0,
      'previous_week_workouts': 0,
      'sets': 0,
      'volume_kg': 0,
      'by_muscle': <Object>[],
      'personal_records': <Object>[],
    };
    const emptyWeight = {'average_kg': null};
    const emptySteps = {'daily_average': null, 'goal': 0, 'days_hit_goal': 0};
    const emptyFood = {'days_logged': 0, 'average_below_safe_minimum': false};
    final trend = j['weight_trend'] as Map<String, dynamic>?;

    return ClientProgress(
      name: (j['client'] as Map<String, dynamic>)['name'] as String,
      sharing: Sharing.fromJson(j['sharing'] as Map<String, dynamic>),
      week: WeeklyReview.fromJson({
        'week_start': week['start'],
        'previous_week': week['start'],
        'next_week': null,
        'summary': '',
        'summary_source': 'none',
        'numbers': {
          'week': week,
          'training': j['training'] ?? emptyTraining,
          'weight': j['weight'] ?? emptyWeight,
          'steps': j['steps'] ?? emptySteps,
          'food': j['food'] ?? emptyFood,
          // Supplements and diet changes are never shared.
          'changes': {'started': [], 'stopped': [], 'alongside': []},
        },
      }),
      recentWorkouts: [
        for (final w
            in ((j['recent_workouts'] as List?) ?? const [])
                .cast<Map<String, dynamic>>())
          RecentWorkout(
            name: w['name'] as String? ?? 'Workout',
            date: DateTime.parse(w['date'] as String),
            minutes: w['minutes'] as int,
            lines: [
              for (final e
                  in (w['exercises'] as List).cast<Map<String, dynamic>>())
                _line(e),
            ],
          ),
      ],
      goal: j['goal'] as String?,
      latestKg: (trend?['latest_kg'] as num?)?.toDouble(),
      pace: trend?['pace'] as String?,
    );
  }

  static String _line(Map<String, dynamic> e) {
    final top = e['top_set'] as Map<String, dynamic>?;
    final sets = e['sets'] as int;
    final base = '${e['name']} · $sets ${sets == 1 ? 'set' : 'sets'}';
    if (top == null) return base;
    final w = (top['weight_kg'] as num).toDouble();
    final weight = w == w.roundToDouble() ? w.toInt().toString() : '$w';
    return w > 0
        ? '$base · top $weight kg × ${top['reps']}'
        : '$base · ${top['reps']} reps';
  }
}
