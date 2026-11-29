import 'dart:async';

import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/core/realtime/live.dart';
import 'package:gym_capo/features/auth/data/user.dart';
import 'package:gym_capo/features/trainer/data/trainer.dart';
import 'package:gym_capo/features/trainer/data/trainer_repository.dart';

const trainerUser = User(
  id: 50,
  name: 'Coach Selam',
  phone: '+251911000001',
  isTrainer: true,
  trainerCode: 'CAPO-GYM2ET',
);

/// Live updates pushed by hand: `live.push('coaching.7', 'message.sent', …)`.
class FakeLive implements Live {
  final _status = StreamController<LiveStatus>.broadcast();
  final _channels = <String, StreamController<LiveEvent>>{};
  final whispers = <(String, String, Map<String, dynamic>)>[];
  int closed = 0;

  @override
  LiveStatus current = LiveStatus.live;

  @override
  Stream<LiveStatus> get status => _status.stream;

  void setStatus(LiveStatus s) {
    current = s;
    _status.add(s);
  }

  bool listening(String channel) => _channels[channel]?.hasListener ?? false;

  void push(String channel, String name, Map<String, dynamic> data) =>
      _channels[channel]?.add(LiveEvent(name, data));

  @override
  Stream<LiveEvent> channel(String name) =>
      (_channels[name] ??= StreamController<LiveEvent>.broadcast()).stream;

  @override
  void whisper(String channel, String event, Map<String, dynamic> data) =>
      whispers.add((channel, event, data));

  @override
  Future<void> close() async => closed++;
}

Map<String, dynamic> messageJson(
  int id,
  String body, {
  required int senderId,
  String? readAt,
}) => {
  'id': id,
  'body': body,
  'sender_id': senderId,
  'sent_at': '2026-11-29T09:${(id % 60).toString().padLeft(2, '0')}:00Z',
  'read_at': readAt,
};

ClientProgress progressJson({
  Sharing sharing = const Sharing(workouts: true, food: true),
}) => ClientProgress.fromJson({
  'client': {'id': 1, 'name': 'Abel Tesfaye'},
  'sharing': sharing.toJson(),
  'week': {
    'start': '2026-11-23',
    'end': '2026-11-29',
    'complete': false,
    'days_so_far': 7,
  },
  if (sharing.workouts) ...{
    'training': {
      'workouts': 2,
      'planned_per_week': 3,
      'previous_week_workouts': 3,
      'sets': 18,
      'volume_kg': 5400,
      'by_muscle': [
        {'muscle': 'Chest', 'sets': 10, 'volume_kg': 3200},
      ],
      'personal_records': [],
    },
    'steps': {'daily_average': 8100, 'goal': 8000, 'days_hit_goal': 4},
    'recent_workouts': [
      {
        'id': 9,
        'name': 'Push day',
        'date': '2026-11-27',
        'minutes': 52,
        'exercises': [
          {
            'name': 'Bench Press',
            'sets': 3,
            'top_set': {'weight_kg': 80, 'reps': 5},
            'difficulty': 'hard',
          },
        ],
      },
    ],
  },
  if (sharing.weight) ...{
    'goal': 'lose_fat',
    'weight': {
      'average_kg': 84.2,
      'change_from_previous_week': {'kg': 0.6, 'direction': 'down'},
      'target_kg': 78,
      'to_goal': {'kg': 6.2, 'direction': 'to lose'},
    },
    'weight_trend': {'latest_kg': 84.0, 'pace': 'on_track'},
  },
  if (sharing.food)
    'food': {
      'days_logged': 5,
      'average_kcal': 1350,
      'average_protein_g': 90,
      'target_kcal': 2100,
      'target_protein_g': 140,
      'average_below_safe_minimum': true,
    },
});

/// Both sides of trainer chat in memory. [meId] is who "sends".
class FakeTrainerRepository implements TrainerRepository {
  FakeTrainerRepository({
    this.meId = 1,
    this.coaching,
    List<ClientCard>? clients,
    Map<int, List<ChatMessage>>? chats,
    this.code = 'CAPO-GYM2ET',
    ClientProgress? progress,
  }) : clientList = clients ?? [],
       chats = chats ?? {},
       progressData = progress ?? progressJson();

  final int meId;
  Coaching? coaching;
  List<ClientCard> clientList;
  final Map<int, List<ChatMessage>> chats;
  String code;
  ClientProgress progressData;

  final codes = {'CAPO-GYM2ET': 'Coach Selam'};
  final lookups = <String>[];
  Sharing? connectedWith;
  final sharingUpdates = <Sharing>[];
  int ended = 0;
  final reads = <(int, int)>[];
  int progressLoads = 0;
  int messageLoads = 0;
  ApiException? sendError;
  int _nextId = 1000;

  // ---- member ----
  @override
  Future<Coaching?> current() async => coaching;

  @override
  Future<String> lookup(String code) async {
    lookups.add(code);
    final name = codes[code];
    if (name == null) {
      throw const ApiException(
        'Please fix the highlighted fields.',
        statusCode: 422,
        fieldErrors: {'code': 'No trainer has that code.'},
      );
    }
    return name;
  }

  @override
  Future<Coaching> connect(String code, Sharing sharing) async {
    connectedWith = sharing;
    return coaching = Coaching(
      id: 7,
      trainerName: codes[code]!,
      sharing: sharing,
      unread: 0,
    );
  }

  @override
  Future<Coaching> updateSharing(Sharing sharing) async {
    sharingUpdates.add(sharing);
    return coaching = coaching!.copyWith(sharing: sharing);
  }

  @override
  Future<void> end() async {
    ended++;
    coaching = null;
  }

  // ---- trainer ----
  @override
  Future<Clients> clients() async => Clients(code: code, clients: clientList);

  @override
  Future<ClientProgress> progress(int linkId) async {
    progressLoads++;
    return progressData;
  }

  @override
  Future<String> resetCode() async => code = 'CAPO-NEW234';

  // ---- both ----
  @override
  Future<ChatPage> messages(int linkId, {int? before}) async {
    messageLoads++;
    return ChatPage(
      messages: List.of(chats[linkId] ?? const []),
      hasMore: false,
      ended: false,
    );
  }

  @override
  Future<ChatMessage> send(int linkId, String body) async {
    if (sendError != null) throw sendError!;
    final m = ChatMessage(
      id: _nextId++,
      body: body,
      senderId: meId,
      sentAt: DateTime(2026, 11, 29, 10),
    );
    (chats[linkId] ??= []).add(m);
    return m;
  }

  @override
  Future<void> markRead(int linkId, int upToId) async =>
      reads.add((linkId, upToId));
}
