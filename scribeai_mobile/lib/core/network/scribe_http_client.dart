import 'dart:convert';

import 'package:http/http.dart' as http;

/// Simple cookie jar for Better Auth endpoints.
class CookieStore {
  final Map<String, String> _cookies = {};

  void ingestResponse(http.Response response) {
    final rawCookies = response.headers['set-cookie'];
    if (rawCookies == null) return;

    final parts = rawCookies.split(RegExp(r',(?=[^,]+=)'));
    for (final part in parts) {
      final segments = part.split(';');
      if (segments.isEmpty) continue;
      final kv = segments.first.split('=');
      if (kv.length != 2) continue;
      _cookies[kv.first.trim()] = kv.last.trim();
    }
  }

  String? asHeader() {
    if (_cookies.isEmpty) return null;
    return _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');
  }

  void clear() => _cookies.clear();
}

/// HTTP helper that injects cookies and JSON headers automatically.
class ScribeHttpClient {
  ScribeHttpClient({
    required this.baseUrl,
    CookieStore? cookieStore,
    http.Client? client,
  })  : _cookieStore = cookieStore ?? CookieStore(),
        _client = client ?? http.Client();

  final http.Client _client;
  final CookieStore _cookieStore;
  final String baseUrl;

  Future<http.Response> postJson(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _send(
      () => _client.post(
        Uri.parse('$baseUrl$path'),
        headers: _headers(),
        body: jsonEncode(body ?? {}),
      ),
    );
  }

  Future<http.Response> get(String path, {Map<String, String>? query}) {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    return _send(() => _client.get(uri, headers: _headers()));
  }

  Future<http.Response> _send(
    Future<http.Response> Function() request,
  ) async {
    final response = await request();
    _cookieStore.ingestResponse(response);
    return response;
  }

  Map<String, String> _headers() {
    final cookies = _cookieStore.asHeader();
    return {
      'Content-Type': 'application/json',
      if (cookies != null) 'Cookie': cookies,
    };
  }

  void dispose() => _client.close();
}

