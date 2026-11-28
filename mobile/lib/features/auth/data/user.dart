import 'package:equatable/equatable.dart';

import '../../profile/data/profile.dart';

class User extends Equatable {
  const User({required this.id, required this.name, this.phone, this.profile});

  final int id;
  final String name;

  /// E.164, e.g. +251912345678. Nullable because future sign-in options
  /// (Google, Apple) may not come with one.
  final String? phone;

  /// null until onboarding is finished.
  final Profile? profile;

  bool get hasProfile => profile != null;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  User copyWith({Profile? profile}) =>
      User(id: id, name: name, phone: phone, profile: profile ?? this.profile);

  factory User.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] as Map<String, dynamic>?;
    return User(
      id: json['id'] as int,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      profile: profile == null ? null : Profile.fromJson(profile),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'profile': profile?.toJson(),
  };

  @override
  List<Object?> get props => [id, name, phone, profile];
}
