import 'package:equatable/equatable.dart';

import '../../../core/format/format.dart';

enum Pose {
  front('front', '🧍', 'Front'),
  side('side', '🚶', 'Side'),
  back('back', '🔙', 'Back');

  const Pose(this.apiValue, this.emoji, this.label);
  final String apiValue;
  final String emoji;
  final String label;

  static Pose parse(String v) => values.firstWhere((p) => p.apiValue == v);
}

class BodyPhoto extends Equatable {
  const BodyPhoto({
    required this.id,
    required this.takenOn,
    required this.pose,
    required this.width,
    required this.height,
    this.weightKg,
  });

  final int id;
  final DateTime takenOn;
  final Pose pose;
  final int width;
  final int height;

  /// The weigh-in from that day, or the closest one before it.
  final double? weightKg;

  double get aspectRatio => width / height;

  factory BodyPhoto.fromJson(Map<String, dynamic> j) => BodyPhoto(
    id: j['id'] as int,
    takenOn: parseDate(j['taken_on'] as String),
    pose: Pose.parse(j['pose'] as String),
    width: j['width'] as int,
    height: j['height'] as int,
    weightKg: (j['weight_kg'] as num?)?.toDouble(),
  );

  @override
  List<Object?> get props => [id, takenOn, pose, weightKg];
}

enum ChangeKind {
  supplement('supplement', '💊', 'Supplement', 'Creatine, whey, vitamins…'),
  diet('diet', '🥗', 'Diet change', 'Fasting, cutting sugar, more protein…');

  const ChangeKind(this.apiValue, this.emoji, this.label, this.blurb);
  final String apiValue;
  final String emoji;
  final String label;
  final String blurb;

  static ChangeKind parse(String v) =>
      values.firstWhere((k) => k.apiValue == v);
}

class LifestyleChange extends Equatable {
  const LifestyleChange({
    required this.id,
    required this.kind,
    required this.name,
    required this.startedOn,
    this.dose,
    this.stoppedOn,
  });

  final int id;
  final ChangeKind kind;
  final String name;
  final String? dose;
  final DateTime startedOn;
  final DateTime? stoppedOn;

  bool get active => stoppedOn == null;

  factory LifestyleChange.fromJson(Map<String, dynamic> j) => LifestyleChange(
    id: j['id'] as int,
    kind: ChangeKind.parse(j['kind'] as String),
    name: j['name'] as String,
    dose: j['dose'] as String?,
    startedOn: parseDate(j['started_on'] as String),
    stoppedOn: j['stopped_on'] == null
        ? null
        : parseDate(j['stopped_on'] as String),
  );

  @override
  List<Object?> get props => [id, kind, name, dose, startedOn, stoppedOn];
}
