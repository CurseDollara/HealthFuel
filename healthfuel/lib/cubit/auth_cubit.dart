import 'package:flutter_bloc/flutter_bloc.dart';

import '../repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository authRepository;

  AuthCubit({
    required this.authRepository,
  }) : super(const AuthInitial());

  Future<void> checkAuth() async {
    emit(const AuthLoading());

    final token = await authRepository.getSavedToken();

    if (token == null || token.isEmpty) {
      emit(const AuthUnauthenticated());
    } else {
      emit(const AuthAuthenticated());
    }
  }

  Future<void> register({
    required String email,
    required String password,
  }) async {
    emit(const AuthLoading());

    try {
      await authRepository.register(
        email: email,
        password: password,
      );

      emit(const AuthAuthenticated());
    } catch (error) {
      emit(AuthFailure(error.toString()));
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    emit(const AuthLoading());

    try {
      await authRepository.login(
        email: email,
        password: password,
      );

      emit(const AuthAuthenticated());
    } catch (error) {
      emit(AuthFailure(error.toString()));
    }
  }

  Future<void> logout() async {
    await authRepository.logout();
    emit(const AuthUnauthenticated());
  }

  Future<void> deleteAccount() async {
    emit(const AuthLoading());

    try {
      await authRepository.deleteAccount();
      emit(const AuthUnauthenticated());
    } catch (error) {
      emit(AuthFailure(error.toString()));
    }
  }
}