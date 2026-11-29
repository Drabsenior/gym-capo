import 'package:equatable/equatable.dart';

import '../../profile/data/profile.dart';

class User extends Equatable {
  const User({
    required this.id,
    required this.name,
    this.phone,
    this.profile,
    this.isTrainer = false,
    this.trainerCode,
  });

  final int id;
  final String name;

  /// E.164, e.g. +251912345678. Nullable because future sign-in options
  /// (Google, Apple) may not come with one.
  final String? phone;

  /// null until onboarding is finished.
  final Profile? profile;

  bool get hasProfile => profile != null;

  /// Chosen at sign-up. Trainers coach clients and skip the body profile.
  final bool isTrainer;

  /// What a trainer hands out ("CAPO-7K2Q9M"); null for members.
  final String? trainerCode;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  User copyWith({Profile? profile, String? trainerCode}) => User(
    id: id,
    name: name,
    phone: phone,
    profile: profile ?? this.profile,
    isTrainer: isTrainer,
    trainerCode: trainerCode ?? this.trainerCode,
  );

  factory User.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] as Map<String, dynamic>?;
    return User(
      id: json['id'] as int,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      profile: profile == null ? null : Profile.fromJson(profile),
      isTrainer: json['role'] == 'trainer',
      trainerCode: json['trainer_code'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'profile': profile?.toJson(),
    'role': isTrainer ? 'trainer' : 'member',
    'trainer_code': ?trainerCode,
  };

  @override
  List<Object?> get props => [id, name, phone, profile, isTrainer, trainerCode];
}
