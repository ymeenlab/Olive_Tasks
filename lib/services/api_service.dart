import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/task_model.dart';

/// The server answered with an error status.
class ApiException implements Exception {
  const ApiException(this.status, this.message);
  final int status;
  final String message;
}

/// The server could not be reached, so callers should fall back to SQLite.
class ApiOffline implements Exception {
  const ApiOffline();
}

class AuthResult {
  const AuthResult(this.token, this.name);
  final String token;
  final String name;
}

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String baseUrl = defaultBaseUrl;

  static String get defaultBaseUrl {
    const fromBuild = String.fromEnvironment('API_BASE_URL');
    if (fromBuild.isNotEmpty) return fromBuild;
    // Web: the API serves the page itself. Android emulator: 10.0.2.2 is the host PC.
    return kIsWeb ? Uri.base.origin : 'http://10.0.2.2:8000';
  }

  Future<AuthResult> signup(String name, String email, String password) =>
      _auth('/auth/signup', {'name': name, 'email': email, 'password': password});

  Future<AuthResult> login(String email, String password) =>
      _auth('/auth/login', {'email': email, 'password': password});

  Future<AuthResult> _auth(String path, Map<String, Object?> body) async {
    final data = await _send('POST', path, body: body) as Map<String, dynamic>;
    final user = data['user'] as Map<String, dynamic>;
    return AuthResult(data['access_token'] as String, user['name'] as String);
  }

  Future<List<Task>> fetchTasks(String token, int userId, {String? query}) async {
    final suffix = query == null || query.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(query)}';
    final data = await _send('GET', '/tasks$suffix', token: token) as List<dynamic>;
    return data.map((item) => Task.fromJson(item as Map<String, dynamic>, userId)).toList();
  }

  Future<int> createTask(String token, Task task) async {
    final data = await _send('POST', '/tasks', token: token, body: task.toJson());
    return (data as Map<String, dynamic>)['id'] as int;
  }

  Future<void> updateTask(String token, Task task) =>
      _send('PUT', '/tasks/${task.serverId}', token: token, body: task.toJson());

  Future<void> deleteTask(String token, int serverId) =>
      _send('DELETE', '/tasks/$serverId', token: token);

  Future<dynamic> _send(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final http.Response response;
    try {
      final request = http.Request(method, Uri.parse('$baseUrl$path'));
      request.headers['Content-Type'] = 'application/json';
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client.send(request).timeout(const Duration(seconds: 6));
      response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 6));
    } catch (_) {
      throw const ApiOffline();
    }

    // Gateway errors mean a proxy answered but the API behind it did not.
    if (response.statusCode >= 502 && response.statusCode <= 504) throw const ApiOffline();

    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        // A login page or HTML error instead of JSON: this is not our API.
        throw const ApiOffline();
      }
    }
    if (response.statusCode >= 400) {
      final detail = data is Map ? data['detail'] : null;
      throw ApiException(
        response.statusCode,
        detail is String ? detail : 'The server rejected the request (${response.statusCode})',
      );
    }
    return data;
  }
}
