import 'dart:convert';

import '../app_config.dart';
import '../models/recording_models.dart';
import '../network/scribe_http_client.dart';

class SessionService {
  SessionService({ScribeHttpClient? client})
      : _client = client ??
            ScribeHttpClient(
              baseUrl: AppConfig.socketUrl, // Use socket URL since API is on same server
            );

  final ScribeHttpClient _client;

  Future<List<RecordingSession>> fetchRecentSessions({int limit = 6}) async {
    final response = await _client.get(
      '/api/sessions',
      query: {'limit': '$limit'},
    );

    if (response.statusCode >= 400) {
      throw Exception('Unable to fetch sessions');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final sessions = body['sessions'] as List<dynamic>? ?? [];
    return sessions
        .map((session) => RecordingSession.fromJson(session as Map<String, dynamic>))
        .toList();
  }
}

