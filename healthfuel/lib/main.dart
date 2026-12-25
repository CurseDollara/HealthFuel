import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'api/api_client.dart';
import 'api/offline_api_client.dart';
import 'app.dart';
import 'cubit/auth_cubit.dart';
import 'cubit/diary_cubit.dart';
import 'cubit/profile_cubit.dart';
import 'cubit/recipe_cubit.dart';
import 'repositories/auth_repository.dart';
import 'repositories/diary_repository.dart';
import 'repositories/profile_repository.dart';
import 'repositories/recipe_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Android uses a single hybrid account. Desktop retains the HTTP client.
  final ApiClient apiClient = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? HybridApiClient()
      : ApiClient();

  final authRepository = AuthRepository(
    apiClient: apiClient,
  );

  final profileRepository = ProfileRepository(
    apiClient: apiClient,
  );

  final diaryRepository = DiaryRepository(
    apiClient: apiClient,
  );

  final recipeRepository = RecipeRepository(
    apiClient: apiClient,
  );

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: authRepository),
        RepositoryProvider.value(value: profileRepository),
        RepositoryProvider.value(value: diaryRepository),
        RepositoryProvider.value(value: recipeRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => AuthCubit(
              authRepository: authRepository,
            )..checkAuth(),
          ),
          BlocProvider(
            create: (_) => ProfileCubit(
              profileRepository: profileRepository,
            ),
          ),
          BlocProvider(
            create: (_) => DiaryCubit(
              diaryRepository: diaryRepository,
            ),
          ),
          BlocProvider(
            create: (_) => RecipeCubit(
              recipeRepository: recipeRepository,
            ),
          ),
        ],
        child: const HealthFuelApp(),
      ),
    ),
  );
}