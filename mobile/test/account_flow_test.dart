import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/account_fakes.dart';
import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';

void main() {
  Future<void> openYourData(
    WidgetTester tester, {
    required FakeAuthRepository auth,
    required FakeAccountRepository account,
    FakeFileSharer? sharer,
  }) async {
    await pumpGymCapo(tester, auth: auth, account: account, sharer: sharer);
    await tester.tap(find.byKey(const Key('your_data')));
    await tester.pumpAndSettle();
  }

  testWidgets('export hands the zip to the share sheet', (tester) async {
    final account = FakeAccountRepository();
    final sharer = FakeFileSharer();
    await openYourData(
      tester,
      auth: FakeAuthRepository(savedUser: onboardedUser),
      account: account,
      sharer: sharer,
    );

    await tester.tap(find.byKey(const Key('export_data')));
    await tester.pumpAndSettle();

    expect(account.exports, 1);
    expect(sharer.shared, ['/tmp/gym-capo-export.zip']);
  });

  testWidgets('delete needs the right PIN, then signs out for good', (
    tester,
  ) async {
    final auth = FakeAuthRepository(savedUser: onboardedUser);
    final account = FakeAccountRepository();
    await openYourData(tester, auth: auth, account: account);

    await tester.tap(find.byKey(const Key('delete_account')));
    await tester.pumpAndSettle();
    await typeOnPad(tester, '111111');
    expect(
      find.text("That PIN isn't right, so nothing was deleted."),
      findsOneWidget,
    );
    expect(auth.forgotten, 0);

    await typeOnPad(tester, '258036');
    await tester.pumpAndSettle();

    expect(account.deletes, ['111111', '258036']);
    expect(auth.forgotten, 1);
    expect(auth.logoutCalls, 0); // no server call with a token that's gone
    expect(find.text("Let's get started"), findsOneWidget); // back to welcome
  });
}
