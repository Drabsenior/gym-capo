import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'trainer.dart';

/// Trainer chat over the API. Live updates arrive separately (Live); the
/// API is the source of truth, so a missed event is fixed by a refresh.
class TrainerRepository {
  TrainerRepository(this._dio);

  final Dio _dio;

  // ---- Member side ----

  Future<Coaching?> current() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/trainer');
    final c = r.data!['coaching'] as Map<String, dynamic>?;
    return c == null ? null : Coaching.fromJson(c);
  });

  /// The trainer's name for a code, before connecting.
  Future<String> lookup(String code) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/trainer/lookup',
      data: {'code': code},
    );
    return (r.data!['trainer'] as Map<String, dynamic>)['name'] as String;
  });

  Future<Coaching> connect(String code, Sharing sharing) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/trainer',
      data: {'code': code, 'sharing': sharing.toJson()},
    );
    return Coaching.fromJson(r.data!['coaching'] as Map<String, dynamic>);
  });

  Future<Coaching> updateSharing(Sharing sharing) => guardApi(() async {
    final r = await _dio.patch<Map<String, dynamic>>(
      '/trainer/sharing',
      data: sharing.toJson(),
    );
    return Coaching.fromJson(r.data!['coaching'] as Map<String, dynamic>);
  });

  Future<void> end() => guardApi(() => _dio.delete<void>('/trainer'));

  // ---- Trainer side ----

  Future<Clients> clients() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/clients');
    return Clients(
      code: r.data!['code'] as String,
      clients: [
        for (final c
            in (r.data!['clients'] as List).cast<Map<String, dynamic>>())
          ClientCard.fromJson(c),
      ],
    );
  });

  Future<ClientProgress> progress(int linkId) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/clients/$linkId/progress');
    return ClientProgress.fromJson(r.data!);
  });

  Future<String> resetCode() => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>('/trainer-code/reset');
    return r.data!['code'] as String;
  });

  // ---- Both ----

  Future<ChatPage> messages(int linkId, {int? before}) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>(
      '/coaching/$linkId/messages',
      queryParameters: {'before': ?before},
    );
    final d = r.data!;
    return ChatPage(
      messages: [
        for (final m in (d['messages'] as List).cast<Map<String, dynamic>>())
          ChatMessage.fromJson(m),
      ],
      hasMore: d['has_more'] as bool,
      ended: d['ended'] as bool,
    );
  });

  Future<ChatMessage> send(int linkId, String body) => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/coaching/$linkId/messages',
      data: {'body': body},
    );
    return ChatMessage.fromJson(r.data!['message'] as Map<String, dynamic>);
  });

  Future<void> markRead(int linkId, int upToId) => guardApi(
    () => _dio.post<void>('/coaching/$linkId/read', data: {'up_to_id': upToId}),
  );
}
