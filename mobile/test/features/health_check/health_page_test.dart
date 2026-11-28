import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/features/health_check/data/health_status.dart';
import 'package:gym_capo/features/health_check/logic/health_cubit.dart';
import 'package:gym_capo/features/health_check/ui/health_page.dart';

import '../../helpers/fakes.dart';

Widget _page(Future<HealthStatus> Function() answer) => MaterialApp(
  home: BlocProvider(
    create: (_) => HealthCubit(FakeHealthRepository(answer))..load(),
    child: const HealthPage(),
  ),
);

void main() {
  testWidgets('shows healthy when every check passes', (tester) async {
    await tester.pumpWidget(
      _page(
        () async => const HealthStatus(
          status: 'ok',
          app: 'Gym Capo',
          checks: {'database': true, 'redis': true},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('API is healthy'), findsOneWidget);
    expect(find.text('database'), findsOneWidget);
    expect(find.text('redis'), findsOneWidget);
  });

  testWidgets('shows degraded when a dependency is down', (tester) async {
    await tester.pumpWidget(
      _page(
        () async => const HealthStatus(
          status: 'degraded',
          app: 'Gym Capo',
          checks: {'database': true, 'redis': false},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('API is degraded'), findsOneWidget);
  });

  testWidgets('explains when the API cannot be reached', (tester) async {
    await tester.pumpWidget(_page(() async => throw Exception('no network')));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the API"), findsOneWidget);
  });
}
