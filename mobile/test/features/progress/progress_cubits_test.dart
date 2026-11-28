import 'dart:convert';

import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/core/state/loadable.dart';
import 'package:gym_capo/features/progress/data/milestone_feed.dart';
import 'package:gym_capo/features/progress/data/progress.dart';
import 'package:gym_capo/features/progress/logic/progress_cubits.dart';

import '../../helpers/progress_fakes.dart';

void main() {
  const offline = ApiException("Can't reach the server.");

  group('WeightCubit', () {
    blocTest<WeightCubit, Loadable<WeightHistory>>(
      'loads: spinner first, then the chart',
      build: () => WeightCubit(FakeProgressRepository()),
      act: (cubit) => cubit.load(),
      expect: () => [
        isA<Loadable<WeightHistory>>().having(
          (s) => s.isFirstLoad,
          'first load',
          isTrue,
        ),
        isA<Loadable<WeightHistory>>().having(
          (s) => s.data!.points.last.weightKg,
          'latest',
          82,
        ),
      ],
    );

    test('a failed refresh keeps the data and shows the error', () async {
      final repo = FakeProgressRepository();
      final cubit = WeightCubit(repo);
      await cubit.load();
      repo.failWith = offline;
      await cubit.load();

      expect(cubit.state.data, isNotNull);
      expect(cubit.state.error, offline);
    });

    test('logging returns the field error for the sheet to show', () async {
      final repo = FakeProgressRepository();
      final cubit = WeightCubit(repo);
      repo.failWith = const ApiException(
        'Invalid',
        statusCode: 422,
        fieldErrors: {'date': "That day hasn't happened yet."},
      );

      expect(await cubit.log(today, 80), "That day hasn't happened yet.");
      expect(await cubit.log(today, 81.5), isNull);
      expect(cubit.state.data!.points.last.weightKg, 81.5);
    });
  });

  group('MilestonesCubit', () {
    test('reloads when a milestone is reached anywhere in the app', () async {
      final repo = FakeProgressRepository();
      final feed = MilestoneFeed();
      final cubit = MilestonesCubit(repo, feed);
      await cubit.load();
      expect(cubit.state.data!.where((m) => m.achieved), isEmpty);

      await repo.logWeight(today, 79.9); // reaches "Reach 80 kg" in the fake
      feed.add(weightMilestone);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.data!.firstWhere((m) => m.id == 2).achieved, isTrue);
      await cubit.close();
    });

    test('delete is instant, and undone if the server says no', () async {
      final repo = FakeProgressRepository();
      final cubit = MilestonesCubit(repo, MilestoneFeed());
      await cubit.load();

      repo.failWith = offline;
      final pending = cubit.delete(1);
      expect(cubit.state.data!.map((m) => m.id), [2]);
      await pending;

      expect(cubit.state.data!.map((m) => m.id), [1, 2]);
      expect(cubit.state.error, offline);
    });
  });

  group('HealthSyncCubit', () {
    blocTest<HealthSyncCubit, HealthSyncState>(
      'sends the last 30 days from the phone',
      build: () => HealthSyncCubit(
        FakePhoneHealth(stepsData: {today: 9000}, weightData: {today: 81.9}),
        _repo,
      ),
      setUp: () => _repo = FakeProgressRepository(),
      act: (cubit) => cubit.sync(now: today),
      expect: () => [
        isA<HealthSyncRunning>(),
        isA<HealthSyncDone>().having(
          (s) => s.message,
          'message',
          'Synced 1 days of steps and 1 weigh-ins ✅',
        ),
      ],
      verify: (_) {
        expect(_repo.synced['steps'], {today: 9000});
        expect(_repo.synced['weights'], {today: 81.9});
      },
    );

    test('asks from 29 days ago, so 30 days including today', () async {
      final health = FakePhoneHealth(stepsData: {today: 1});
      await HealthSyncCubit(health, FakeProgressRepository()).sync(now: today);
      expect(health.askedFrom, DateTime(2026, 10, 30));
    });

    blocTest<HealthSyncCubit, HealthSyncState>(
      'a "no" to the permission prompt is fine',
      build: () => HealthSyncCubit(
        FakePhoneHealth(allow: false),
        FakeProgressRepository(),
      ),
      act: (cubit) => cubit.sync(now: today),
      expect: () => [
        isA<HealthSyncRunning>(),
        isA<HealthSyncDone>().having(
          (s) => s.message,
          'message',
          contains('log by hand'),
        ),
      ],
    );

    blocTest<HealthSyncCubit, HealthSyncState>(
      'nothing in the health app means nothing to send',
      build: () => HealthSyncCubit(FakePhoneHealth(), _repo),
      setUp: () => _repo = FakeProgressRepository(),
      act: (cubit) => cubit.sync(now: today),
      expect: () => [
        isA<HealthSyncRunning>(),
        isA<HealthSyncDone>().having(
          (s) => s.message,
          'message',
          contains('nothing'),
        ),
      ],
      verify: (_) => expect(_repo.synced, isEmpty),
    );
  });

  group('MilestoneInterceptor', () {
    test(
      'turns "milestones_achieved" in any response into feed events',
      () async {
        final feed = MilestoneFeed();
        final dio = Dio()
          ..httpClientAdapter = _JsonAdapter({
            'data': {'date': '2026-11-28', 'weight_kg': 79.8},
            'milestones_achieved': [
              {
                'id': 2,
                'type': 'body_weight',
                'title': 'Reach 80 kg',
                'exercise': null,
                'target': 80,
                'baseline': 84,
                'current': 79.8,
                'percent': 100,
                'achieved_at': '2026-11-28T06:00:00Z',
              },
            ],
          })
          ..interceptors.add(MilestoneInterceptor(feed));

        final reached = feed.stream.first;
        await dio.put<dynamic>('https://api.test/weigh-ins/2026-11-28');

        final m = await reached;
        expect(m.title, 'Reach 80 kg');
        expect(m.achieved, isTrue);
        expect(m.type, MilestoneType.bodyWeight);
      },
    );
  });
}

late FakeProgressRepository _repo;

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.body);
  final Map<String, dynamic> body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(body),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
