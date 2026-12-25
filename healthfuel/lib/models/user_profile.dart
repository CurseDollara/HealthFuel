class WeightMeasurement {
  final double weight;
  final DateTime measuredAt;

  const WeightMeasurement({required this.weight, required this.measuredAt});

  factory WeightMeasurement.fromJson(Map<String, dynamic> json) =>
      WeightMeasurement(
        weight: (json['weight'] as num).toDouble(),
        measuredAt: DateTime.parse(json['measured_at'] as String).toLocal(),
      );
}

class UserProfile {
  final String name;
  final String gender;
  final int age;
  final double height;
  final double weight;
  final double? targetWeight;
  final String activityLevel;
  final String goal;
  final List<String> allergens;
  final double? proteinReference;
  final double? fatReference;
  final double? carbsReference;
  final double? proteinEstimate;
  final double? fatEstimate;
  final double? carbsEstimate;

  double? get proteinEffectiveReference => proteinReference ?? proteinEstimate;
  double? get fatEffectiveReference => fatReference ?? fatEstimate;
  double? get carbsEffectiveReference => carbsReference ?? carbsEstimate;

  final double? bmr;
  final double? dailyCalories;
  final List<WeightMeasurement> weightHistory;

  const UserProfile({
    required this.name,
    required this.gender,
    required this.age,
    required this.height,
    required this.weight,
    required this.activityLevel,
    required this.goal,
    this.targetWeight,
    this.allergens = const [],
    this.proteinReference,
    this.fatReference,
    this.carbsReference,
    this.proteinEstimate,
    this.fatEstimate,
    this.carbsEstimate,
    this.bmr,
    this.dailyCalories,
    this.weightHistory = const [],
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name'] as String,
      gender: json['gender'] as String,
      age: json['age'] as int,
      height: (json['height'] as num).toDouble(),
      weight: (json['weight'] as num).toDouble(),
      targetWeight: (json['target_weight'] as num?)?.toDouble(),
      activityLevel: json['activity_level'] as String,
      goal: json['goal'] as String,
      allergens: List<String>.from(json['allergens'] ?? []),
      proteinReference: (json['protein_reference'] as num?)?.toDouble(),
      fatReference: (json['fat_reference'] as num?)?.toDouble(),
      carbsReference: (json['carbs_reference'] as num?)?.toDouble(),
      proteinEstimate: (json['protein_estimate'] as num?)?.toDouble(),
      fatEstimate: (json['fat_estimate'] as num?)?.toDouble(),
      carbsEstimate: (json['carbs_estimate'] as num?)?.toDouble(),
      bmr: (json['bmr'] as num?)?.toDouble(),
      dailyCalories: (json['daily_calories'] as num?)?.toDouble(),
      weightHistory: (json['weight_history'] as List<dynamic>? ?? [])
          .map((item) => WeightMeasurement.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'gender': gender,
    'age': age,
    'height': height,
    'weight': weight,
    'target_weight': targetWeight,
    'activity_level': activityLevel,
    'goal': goal,
    'allergens': allergens,
    'protein_reference': proteinReference,
    'fat_reference': fatReference,
    'carbs_reference': carbsReference,
  };
}
