import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException({
    required this.statusCode,
    required this.message,
  });

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    String? baseUrl,
    this.timeout = const Duration(seconds: 12),
  }) : baseUrl = baseUrl ??
      const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://127.0.0.1:8000',
      );

  final String baseUrl;
  final Duration timeout;
  bool get isOffline => false;
  bool get usesLocalSession => false;
  String get sessionPrefix => '';
  Future<void> refreshConnection() async {}
  Future<bool> validateLocalSession(String token) async => false;
  Future<void> revokeLocalSession(String token) async {}
  String? _token;

  void setToken(String? token) {
    _token = token;
  }

  Uri _uri(String path) {
    final normalizedBaseUrl = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;

    return Uri.parse('$normalizedBaseUrl$path');
  }

  Future<Map<String, dynamic>> get(
      String path, {
        bool authorized = false,
      }) async {
    final response = await http.get(
      _uri(path),
      headers: _headers(authorized: authorized),
    ).timeout(timeout);

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> post(
      String path, {
        required Map<String, dynamic> body,
        bool authorized = false,
      }) async {
    final response = await http.post(
      _uri(path),
      headers: _headers(authorized: authorized),
      body: jsonEncode(body),
    ).timeout(timeout);

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> put(
      String path, {
        required Map<String, dynamic> body,
        bool authorized = false,
      }) async {
    final response = await http.put(
      _uri(path),
      headers: _headers(authorized: authorized),
      body: jsonEncode(body),
    ).timeout(timeout);

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> delete(
      String path, {
        bool authorized = false,
      }) async {
    final response = await http.delete(
      _uri(path),
      headers: _headers(authorized: authorized),
    ).timeout(timeout);

    return _handleResponse(response);
  }

  Map<String, String> _headers({required bool authorized}) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (authorized && _token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }

    return headers;
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    dynamic decodedBody;
    try {
      decodedBody = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException(statusCode: response.statusCode >= 400 ? response.statusCode : 502,
        message: 'Некорректный ответ сервера');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decodedBody is Map<String, dynamic>) {
        return decodedBody;
      }

      return {
        'data': decodedBody,
      };
    }

    String message = 'Ошибка сервера';

    if (decodedBody is Map<String, dynamic>) {
      final detail = decodedBody['detail'];

      if (detail is String) {
        message = detail;
      } else if (detail is List && detail.isNotEmpty) {
        final firstError = detail.first;

        if (firstError is Map<String, dynamic>) {
          final location = firstError['loc'];

          final field = location is List
              ? location.join('.')
              : 'Неизвестное поле';

          message = '$field: ${firstError['msg'] ?? message}';
        }
      }
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: message,
    );
  }
}