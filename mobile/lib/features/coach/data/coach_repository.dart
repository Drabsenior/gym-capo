import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/sse.dart';
import 'coach.dart';

class CoachRepository {
  CoachRepository(this._dio);

  final Dio _dio;

  /// The most recent conversation's id, or null if there are none yet.
  Future<int?> latestConversationId() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/coach/conversations');
    final list = (r.data!['data'] as List).cast<Map<String, dynamic>>();
    return list.isEmpty ? null : list.first['id'] as int;
  });

  Future<Conversation> conversation(int id) => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/coach/conversations/$id');
    return Conversation.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<Conversation> startConversation() => guardApi(() async {
    final r = await _dio.post<Map<String, dynamic>>('/coach/conversations');
    return Conversation.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  Future<TodayPlan> todaysPlan() => guardApi(() async {
    final r = await _dio.get<Map<String, dynamic>>('/coach/plan/today');
    return TodayPlan.fromJson(r.data!['data'] as Map<String, dynamic>);
  });

  /// Sends a message and streams the reply as it's written.
  ///
  /// Errors before the stream starts (validation, too many messages) are
  /// thrown as [ApiException]; trouble mid-reply arrives as [CoachFailed].
  Stream<CoachEvent> send(int conversationId, String text) async* {
    final Response<ResponseBody> response;
    try {
      response = await _dio.post<ResponseBody>(
        '/coach/conversations/$conversationId/messages',
        data: {'text': text},
        options: Options(
          responseType: ResponseType.stream,
          // Tools and a real model can pause for a while between words.
          receiveTimeout: const Duration(seconds: 90),
        ),
      );
    } on DioException catch (e) {
      throw await _readError(e);
    }

    try {
      await for (final e in decodeSse(response.data!.stream)) {
        final data = e.data.isEmpty
            ? const <String, dynamic>{}
            : jsonDecode(e.data) as Map<String, dynamic>;
        yield switch (e.event) {
          'tool' => CoachLookup(data['label'] as String),
          'delta' => CoachText(data['text'] as String),
          'done' => CoachDone(
            messageId: data['message_id'] as int?,
            safety: data['safety'] as String?,
          ),
          _ => CoachFailed(
            data['message'] as String? ??
                'The coach lost its train of thought.',
          ),
        };
      }
    } on DioException {
      yield const CoachFailed(
        'The connection dropped mid-sentence. Try again?',
      );
    }
  }

  /// With a streamed response type even error bodies arrive as a stream;
  /// read it so the usual error messages (422, 429) still come through.
  Future<ApiException> _readError(DioException e) async {
    final body = e.response?.data;
    if (body is ResponseBody) {
      try {
        final text = await utf8.decodeStream(body.stream);
        return ApiException.fromDio(
          DioException(
            requestOptions: e.requestOptions,
            response: Response(
              requestOptions: e.requestOptions,
              statusCode: e.response?.statusCode,
              data: jsonDecode(text),
            ),
          ),
        );
      } catch (_) {
        // Not JSON: fall through to the generic message.
      }
    }
    return ApiException.fromDio(e);
  }
}
