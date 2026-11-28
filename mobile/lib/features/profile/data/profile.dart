import 'package:equatable/equatable.dart';

/// Each enum value carries the exact string the API uses, so renaming a Dart
/// identifier never changes what is sent to the server. The emoji and
/// tagline are what the choice cards show.
enum Sex {
  male('male', 'Male', '🙋‍♂️'),
  female('female', 'Female', '🙋‍♀️');

  const Sex(this.apiValue, this.label, this.emoji);
  final String apiValue;
  final String label;
  final String emoji;

  static Sex fromApi(String value) =>
      values.firstWhere((e) => e.apiValue == value);
}

enum Goal {
  loseFat('lose_fat', 'Lose fat', '🔥', 'Melt it like kibe on hot injera.'),
  buildMuscle(
    'build_muscle',
    'Build muscle',
    '💪',
    'Your sleeves are about to file a complaint.',
  ),
  getStronger(
    'get_stronger',
    'Get stronger',
    '🏋️',
    'Lift heavy things. Put them down. Repeat.',
  ),
  stayFit('stay_fit', 'Stay fit', '🧘', 'Feel good, move well, no drama.');

  const Goal(this.apiValue, this.label, this.emoji, this.tagline);
  final String apiValue;
  final String label;
  final String emoji;
  final String tagline;

  static Goal fromApi(String value) =>
      values.firstWhere((e) => e.apiValue == value);
}

enum ExperienceLevel {
  beginner(
    'beginner',
    'Beginner',
    '🐣',
    "What's a deadlift? (Don't worry, we'll show you.)",
  ),
  intermediate(
    'intermediate',
    'Intermediate',
    '🏃',
    'I know my way around the squat rack.',
  ),
  advanced('advanced', 'Advanced', '🦍', "I warm up with other people's max.");

  const ExperienceLevel(this.apiValue, this.label, this.emoji, this.tagline);
  final String apiValue;
  final String label;
  final String emoji;
  final String tagline;

  static ExperienceLevel fromApi(String value) =>
      values.firstWhere((e) => e.apiValue == value);
}

/// Lowest healthy BMI. Mirrors the server's rule so the target-weight ruler
/// can stop there; the server still has the final say.
const minTargetBmi = 18.5;

double minHealthyWeightKg(double heightCm) {
  final m = heightCm / 100;
  return (minTargetBmi * m * m).ceilToDouble();
}

String _isoDate(DateTime d) => d.toIso8601String().substring(0, 10);

/// What the user fills in. Sent as the body of `PUT /me/profile`.
class ProfileInput extends Equatable {
  const ProfileInput({
    required this.sex,
    required this.birthDate,
    required this.heightCm,
    required this.startWeightKg,
    required this.targetWeightKg,
    required this.goal,
    required this.experience,
    required this.trainingDays,
  });

  final Sex sex;
  final DateTime birthDate;
  final double heightCm;
  final double startWeightKg;
  final double? targetWeightKg;
  final Goal goal;
  final ExperienceLevel experience;

  /// ISO weekdays: 1 = Monday … 7 = Sunday, sorted.
  final List<int> trainingDays;

  int get trainingDaysPerWeek => trainingDays.length;

  Map<String, dynamic> toJson() => {
    'sex': sex.apiValue,
    'birth_date': _isoDate(birthDate),
    'height_cm': heightCm,
    'start_weight_kg': startWeightKg,
    'target_weight_kg': targetWeightKg,
    'goal': goal.apiValue,
    'experience': experience.apiValue,
    'training_days': trainingDays,
  };

  @override
  List<Object?> get props => [
    sex,
    birthDate,
    heightCm,
    startWeightKg,
    targetWeightKg,
    goal,
    experience,
    trainingDays,
  ];
}

/// What the server stores and returns. Adds what the server works out,
/// like [age].
class Profile extends ProfileInput {
  const Profile({
    required super.sex,
    required super.birthDate,
    required super.heightCm,
    required super.startWeightKg,
    required super.targetWeightKg,
    required super.goal,
    required super.experience,
    required super.trainingDays,
    required this.age,
  });

  final int age;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    sex: Sex.fromApi(json['sex'] as String),
    birthDate: DateTime.parse(json['birth_date'] as String),
    age: json['age'] as int,
    heightCm: (json['height_cm'] as num).toDouble(),
    startWeightKg: (json['start_weight_kg'] as num).toDouble(),
    targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble(),
    goal: Goal.fromApi(json['goal'] as String),
    experience: ExperienceLevel.fromApi(json['experience'] as String),
    trainingDays: (json['training_days'] as List).cast<int>(),
  );

  @override
  Map<String, dynamic> toJson() => {...super.toJson(), 'age': age};

  @override
  List<Object?> get props => [...super.props, age];
}
