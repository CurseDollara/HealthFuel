import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import '../api/api_client.dart';

class AuthRepository {
  final ApiClient apiClient;

  AuthRepository({
    required this.apiClient,
  });

  String get _tokenKey => '${apiClient.sessionPrefix}access_token';
  String get _userIdKey => '${apiClient.sessionPrefix}user_id';

  
Future<String?> getSavedToken() async {
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString(_tokenKey);

  if (token == null || token.isEmpty) {
    await logout();
    return null;
  }

  if (apiClient.usesLocalSession) {
    try {
      if (await apiClient.validateLocalSession(token)) {
        apiClient.setToken(token);
        return token;
      }
    } catch (_) {
      // Login will report a catalogue/database error rather than hang at startup.
    }
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
    apiClient.setToken(null);
    return null;
  }

  try {
    final parts = token.split('.');

    final payload = jsonDecode(
      utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      ),
    );

    final exp = payload['exp'] as num;
    final now = DateTime.now().millisecondsSinceEpoch / 1000;

    if (exp <= now) {
      await logout();
      return null;
    }
  } catch (_) {
    await logout();
    return null;
  }

  apiClient.setToken(token);

  return token;
}


  Future<void> register({
    required String email,
    required String password,
  }) async {
    final response = await apiClient.post(
      '/auth/register',
      body: {
        'email': email,
        'password': password,
      },
    );

    await _saveAuthData(response);
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final response = await apiClient.post(
      '/auth/login',
      body: {
        'email': email,
        'password': password,
      },
    );

    await _saveAuthData(response);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    final token = prefs.getString(_tokenKey);
    if (apiClient.usesLocalSession && token != null) {
      await apiClient.revokeLocalSession(token);
    }
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);

    apiClient.setToken(null);
  }

  Future<void> deleteAccount() async {
    await apiClient.delete(
      '/auth/me',
      authorized: true,
    );

    await logout();
  }

  Future<void> _saveAuthData(Map<String, dynamic> response) async {
    final prefs = await SharedPreferences.getInstance();

    final token = response['access_token'] as String;
    final userId = response['user_id'] as String;

    await prefs.setString(_tokenKey, token);
    await prefs.setString(_userIdKey, userId);

    apiClient.setToken(token);
  }
}