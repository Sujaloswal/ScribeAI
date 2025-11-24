import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:uuid/uuid.dart';

import '../app_config.dart';
import '../models/recording_models.dart';

typedef TranscriptCallback = void Function(TranscriptLine line);
typedef StatusCallback = void Function(RecordingStatus status);
typedef CompletionCallback = void Function(String? summary);

class SocketRecordingService {
  SocketRecordingService({
    io.Socket? socket,
  }) : _socket = socket ?? _createSocket();

  static io.Socket _createSocket() {
    return io.io(
      AppConfig.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );
  }

  final io.Socket _socket;

  void initialize({
    TranscriptCallback? onTranscript,
    StatusCallback? onStatus,
    CompletionCallback? onCompleted,
    void Function(String message)? onError,
  }) {
    _socket
      ..off('session:transcript')
      ..off('session:state')
      ..off('session:completed')
      ..off('session:error');

    if (onTranscript != null) {
      _socket.on('session:transcript', (payload) {
        if (payload is Map<String, dynamic>) {
          onTranscript(
            TranscriptLine(
              id: const Uuid().v4(),
              text: (payload['text'] ?? '') as String,
              timestamp: DateTime.now(),
            ),
          );
        }
      });
    }

    if (onStatus != null) {
      _socket.on('session:state', (payload) {
        if (payload is Map<String, dynamic>) {
          onStatus(statusFromString(payload['status'] as String? ?? 'recording'));
        }
      });
    }

    if (onCompleted != null) {
      _socket.on('session:completed', (payload) {
        if (payload is Map<String, dynamic>) {
          onCompleted(payload['summary'] as String?);
        }
      });
    }

    _socket.on('session:error', (payload) {
      onError?.call((payload['message'] ?? 'Unknown error') as String);
    });

    if (!_socket.connected) {
      _socket.connect();
    }
  }

  Future<String> startSession(Map<String, dynamic> payload) async {
    final completer = Completer<Map<String, dynamic>>();

    _socket.emitWithAck(
      'session:start',
      payload,
      ack: (data) {
        if (!completer.isCompleted) {
          if (data is Map<String, dynamic>) {
            completer.complete(data);
          } else {
            completer.completeError(
              Exception('Invalid ack payload from server'),
            );
          }
        }
      },
    );

    final response = await completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => throw Exception('Socket ack timed out'),
    );

    final sessionId = response['sessionId'];
    if (sessionId is String && sessionId.isNotEmpty) {
      return sessionId;
    }

    throw Exception('Unable to start session');
  }

  void sendChunk(Map<String, dynamic> payload) {
    _socket.emit('session:chunk', payload);
  }

  void pause(String sessionId) {
    _socket.emit('session:pause', {'sessionId': sessionId});
  }

  void resume(String sessionId) {
    _socket.emit('session:resume', {'sessionId': sessionId});
  }

  void stop(String sessionId) {
    _socket.emit('session:stop', {'sessionId': sessionId});
  }

  void dispose() {
    _socket.dispose();
  }
}

