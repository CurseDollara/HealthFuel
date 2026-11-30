import '../models/diary_entry.dart';

abstract class DiaryState {
  const DiaryState();
}

class DiaryInitial extends DiaryState {
  const DiaryInitial();
}

class DiaryLoading extends DiaryState {
  const DiaryLoading();
}

class DiaryLoaded extends DiaryState {
  final String date;
  final List<DiaryEntry> entries;

  final double totalCalories;
  final double totalProtein;
  final double totalFat;
  final double totalCarbs;

  const DiaryLoaded({
    required this.date,
    required this.entries,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalFat,
    required this.totalCarbs,
  });
}

class DiaryFailure extends DiaryState {
  final String message;

  const DiaryFailure(this.message);
}