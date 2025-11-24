import 'dart:convert';

import '../app_config.dart';
import '../models/auth_models.dart';
import '../network/scribe_http_client.dart';

class AuthService {
  AuthService({ScribeHttpClient? client})
      : _client = client ??
            ScribeHttpClient(
              baseUrl: AppConfig.apiBaseUrl,
            );

  final ScribeHttpClient _client;

  Future<ScribeUser> signIn({
    required String email,
    required String password,
  }) async {
    print('[AuthService] Signing in: $email');
    final response = await _client.postJson(
      '/api/auth/sign-in/email',
      body: {
        'email': email,
        'password': password,
      },
    );

    print('[AuthService] Sign-in response: ${response.statusCode}');
    if (response.statusCode >= 400) {
      print('[AuthService] Sign-in error: ${response.body}');
      throw Exception('Sign-in failed: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    print('[AuthService] Sign-in successful');
    return ScribeUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<ScribeUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    print('[AuthService] Signing up: $email');
    final response = await _client.postJson(
      '/api/auth/sign-up/email',
      body: {
        'name': name,
        'email': email,
        'password': password,
      },
    );

    print('[AuthService] Sign-up response: ${response.statusCode}');
    if (response.statusCode >= 400) {
      print('[AuthService] Sign-up error: ${response.body}');
      throw Exception('Sign-up failed: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    print('[AuthService] Sign-up successful');
    return ScribeUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<ScribeUser?> getSession() async {
    final response = await _client.get('/api/auth/session');
    if (response.statusCode == 401) return null;
    if (response.statusCode >= 400) {
      throw Exception('Session lookup failed');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final session = data['user'] as Map<String, dynamic>?;
    if (session == null) return null;
    return ScribeUser.fromJson(session);
  }

  Future<void> signOut() async {
    await _client.postJson('/api/auth/sign-out');
  }
}

