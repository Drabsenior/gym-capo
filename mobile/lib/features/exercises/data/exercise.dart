import 'package:equatable/equatable.dart';

class Exercise extends Equatable {
  const Exercise({
    required this.id,
    required this.name,
    required this.category,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
    this.equipment = const [],
    this.imageUrl,
    this.description,
    this.attribution,
  });

  final int id;
  final String name;
  final String category;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final List<String> equipment;
  final String? imageUrl;

  /// Only present when the exercise was fetched on its own.
  final String? description;

  /// "Bench Press by deusinvictus, wger.de, CC-BY-SA 4"
  final String? attribution;

  bool get isBodyweight =>
      equipment.isEmpty ||
      equipment.every((e) => e.toLowerCase().contains('none'));

  /// A face for exercises without a photo.
  String get emoji => switch (category) {
    'Abs' => '🍫',
    'Arms' => '💪',
    'Back' => '🐢',
    'Calves' => '🦒',
    'Cardio' => '🏃',
    'Chest' => '🦍',
    'Legs' => '🦵',
    'Shoulders' => '🥥',
    _ => '🏋️',
  };

  factory Exercise.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) =>
        (json[key] as List? ?? const []).cast<String>();
    final credit = json['attribution'] as Map<String, dynamic>?;
    return Exercise(
      id: json['id'] as int,
      name: json['name'] as String,
      category: json['category'] as String,
      primaryMuscles: strings('primary_muscles'),
      secondaryMuscles: strings('secondary_muscles'),
      equipment: strings('equipment'),
      imageUrl: json['image_url'] as String?,
      description: json['description'] as String?,
      attribution: credit == null
          ? null
          : [
              if (credit['author'] != null) 'by ${credit['author']}',
              credit['source'],
              credit['license'],
            ].whereType<String>().join(' · '),
    );
  }

  @override
  List<Object?> get props => [id, name, category, equipment, imageUrl];
}
