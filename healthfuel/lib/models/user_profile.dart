class UserProfile {
  final String name;
  final String gender;
  final int age;

  final double height;
  final double weight;
  final double? targetWeight;

  final String activityLevel;
  final String goal;

  final String dietType;
  final List<String> allergens;

  final int mealsPerDay;
  final int waterGoalMl;

  final double bmr;
  final double dailyCalories;

  const UserProfile({
    required this.name,
    required this.gender,
    required this.age,
    required this.height,
    required this.weight,
    required this.activityLevel,
    required this.goal,
    this.targetWeight,
    this.dietType = 'Нет',
    this.allergens = const [],
    this.mealsPerDay = 4,
    this.waterGoalMl = 2000,
    this.bmr = 0,
    this.dailyCalories = 0,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name'] as String,
      gender: json['gender'] as String,
      age: json['age'] as int,
      height: (json['height'] as num).toDouble(),
      weight: (json['weight'] as num).toDouble(),
      targetWeight: json['target_weight'] == null
          ? null
          : (json['target_weight'] as num).toDouble(),
      activityLevel: json['activity_level'] as String,
      goal: json['goal'] as String,
      dietType: json['diet_type'] as String? ?? 'Нет',
      allergens: List<String>.from(json['allergens'] ?? []),
      mealsPerDay: json['meals_per_day'] as int? ?? 4,
      waterGoalMl: json['water_goal_ml'] as int? ?? 2000,
      bmr: (json['bmr'] as num?)?.toDouble() ?? 0,
      dailyCalories: (json['daily_calories'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'gender': gender,
      'age': age,
      'height': height,
      'weight': weight,
      'target_weight': targetWeight,
      'activity_level': activityLevel,
      'goal': goal,
      'diet_type': dietType,
      'allergens': allergens,
      'meals_per_day': mealsPerDay,
      'water_goal_ml': waterGoalMl,
    };
  }
}