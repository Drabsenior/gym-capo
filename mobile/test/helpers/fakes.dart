import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';
import 'package:gym_capo/features/auth/data/auth_repository.dart';
import 'package:gym_capo/features/auth/data/user.dart';
import 'package:gym_capo/features/health_check/data/health_repository.dart';
import 'package:gym_capo/features/health_check/data/health_status.dart';
import 'package:gym_capo/features/profile/data/profile.dart';
import 'package:gym_capo/features/profile/data/profile_repository.dart';

final sampleProfile = Profile(
  sex: Sex.male,
  birthDate: DateTime(1998, 5, 20),
  age: 28,
  heightCm: 178,
  startWeightKg: 84.5,
  targetWeightKg: 78,
  goal: Goal.loseFat,
  experience: ExperienceLevel.beginner,
  trainingDays: const [1, 3, 5],
);

const newUser = User(id: 1, name: 'Abel Tesfaye', phone: '+251912345678');
final onboardedUser = newUser.copyWith(profile: sampleProfile);

/// `implements` (not `extends`): the fake owes nothing to the real class's
/// constructor, so no Dio or storage is needed.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.savedUser, this.loginResult, this.loginError});

  User? savedUser;
  User? loginResult;
  ApiException? loginError;
  int logoutCalls = 0;
  User? cached;
  String? lastPhone;
  String? lastPin;
  String? registeredName;
  bool registeredAsTrainer = false;

  final _expired = StreamController<void>.broadcast();

  @override
  String get deviceName => 'test';

  @override
  Stream<void> get sessionExpired => _expired.stream;

  void expireSession() => _expired.add(null);

  @override
  Future<User?> restoreSession() async => savedUser;

  @override
  Future<User> login({required String phone, required String pin}) async {
    lastPhone = phone;
    lastPin = pin;
    if (loginError != null) throw loginError!;
    return loginResult!;
  }

  @override
  Future<User> register({
    required String name,
    required String phone,
    required String pin,
    bool trainer = false,
  }) {
    registeredName = name;
    registeredAsTrainer = trainer;
    return login(phone: phone, pin: pin);
  }

  @override
  Future<void> logout() async => logoutCalls++;

  @override
  Future<void> handleUnauthorized() async => expireSession();

  int forgotten = 0;

  @override
  Future<void> forget() async => forgotten++;

  @override
  Future<void> cacheUser(User user) async => cached = user;
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.error});

  ApiException? error;
  ProfileInput? lastSaved;

  @override
  Future<Profile> save(ProfileInput input) async {
    lastSaved = input;
    if (error != null) throw error!;
    return Profile(
      sex: input.sex,
      birthDate: input.birthDate,
      age: 28,
      heightCm: input.heightCm,
      startWeightKg: input.startWeightKg,
      targetWeightKg: input.targetWeightKg,
      goal: input.goal,
      experience: input.experience,
      trainingDays: input.trainingDays,
    );
  }
}

class FakeHealthRepository extends HealthRepository {
  FakeHealthRepository(this.answer) : super(Dio());

  final Future<HealthStatus> Function() answer;

  @override
  Future<HealthStatus> fetch() => answer();
}

/// Taps digits on the on-screen NumberPad.
Future<void> typeOnPad(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(find.byKey(Key('pad_$d')));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Lets a card's auto-advance timer fire, then waits for the transition.
Future<void> waitForAutoAdvance(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}
