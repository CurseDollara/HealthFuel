import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/food_product.dart';
import '../repositories/diary_repository.dart';
import 'diary_state.dart';

class DiaryCubit extends Cubit<DiaryState> {
  final DiaryRepository diaryRepository;

  DiaryCubit({
    required this.diaryRepository,
  }) : super(const DiaryInitial());

  String _currentDate = _today();
  int _loadGeneration = 0;

  String get currentDate => _currentDate;

  Future<void> loadDiary({
    String? date,
  }) async {
    final generation = ++_loadGeneration;
    emit(const DiaryLoading());

    try {
      _currentDate = date ?? _currentDate;

      final result = await diaryRepository.getDiary(
        date: _currentDate,
      );

      if (isClosed || generation != _loadGeneration) return;
      emit(
        DiaryLoaded(
          date: result.date,
          entries: result.entries,
          totalCalories: result.totalCalories,
          totalProtein: result.totalProtein,
          totalFat: result.totalFat,
          totalCarbs: result.totalCarbs,
        ),
      );
    } catch (error) {
      if (!isClosed && generation == _loadGeneration) emit(DiaryFailure(error.toString()));
    }
  }

  Future<List<FoodProduct>> searchProducts(String query) async {
    return diaryRepository.searchProducts(query);
  }

  Future<FoodProduct> createProduct({
    required String name,
    required double calories,
    required double protein,
    required double fat,
    required double carbs,
  }) {
    return diaryRepository.createProduct(
      name: name,
      calories: calories,
      protein: protein,
      fat: fat,
      carbs: carbs,
    );
  }

  Future<bool> addEntry({
    required FoodProduct product,
    required double amount,
    required String mealType,
    String? recipeId,
  }) async {
    try {
      await diaryRepository.addEntry(
        date: _currentDate,
        product: product,
        amount: amount,
        mealType: mealType,
        recipeId: recipeId,
      );

      await loadDiary(date: _currentDate);

      return true;
    } catch (error) {
      emit(DiaryFailure(error.toString()));

      return false;
    }
  }

  Future<void> updateEntry({
    required String entryId,
    required String mealType,
    double? amount,
  }) async {
    try {
      await diaryRepository.updateEntry(
        entryId: entryId, mealType: mealType, amount: amount);
      await loadDiary(date: _currentDate);
    } catch (error) {
      emit(DiaryFailure(error.toString()));
    }
  }

  Future<void> deleteEntry(String entryId) async {
    try {
      await diaryRepository.deleteEntry(entryId);

      await loadDiary(date: _currentDate);
    } catch (error) {
      emit(DiaryFailure(error.toString()));
    }
  }

  Future<void> clearDiary() async {
    final currentState = state;

    if (currentState is! DiaryLoaded) {
      return;
    }

    try {
      final entries = List.of(currentState.entries);

      for (final entry in entries) {
        await diaryRepository.deleteEntry(entry.id);
      }

      await loadDiary(date: _currentDate);
    } catch (error) {
      emit(DiaryFailure(error.toString()));
    }
  }

  static String _today() {
    final now = DateTime.now();

    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');

    return '${now.year}-$month-$day';
  }
}
