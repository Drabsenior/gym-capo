import 'dart:async';

import 'package:dio/dio.dart';

import 'progress.dart';

/// Milestones the server says were just reached, from whichever request
/// reached them: a weigh-in, a step sync, a finished workout.
///
/// Screens don't have to know about milestones at all. The interceptor below
/// spots them in any response and the app's celebration layer listens here.
class MilestoneFeed {
  final _controller = StreamController<Milestone>.broadcast();

  Stream<Milestone> get stream => _controller.stream;

  void add(Milestone milestone) => _controller.add(milestone);

  Future<void> close() => _controller.close();
}

/// Looks at every API response for a "milestones_achieved" list.
class MilestoneInterceptor extends Interceptor {
  MilestoneInterceptor(this._feed);

  final MilestoneFeed _feed;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final body = response.data;
    if (body is Map<String, dynamic> && body['milestones_achieved'] is List) {
      for (final m
          in (body['milestones_achieved'] as List)
              .cast<Map<String, dynamic>>()) {
        _feed.add(Milestone.fromJson(m));
      }
    }
    handler.next(response);
  }
}
