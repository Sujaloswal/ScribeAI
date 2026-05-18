import 'dart:async';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;

import '../app_config.dart';
import '../models/recording_models.dart';

typedef TranscriptCallback = void Function(TranscriptLine line);
typedef StatusCallback = void Function(RecordingStatus status);
typedef CompletionCallback = void Function(String? summary);

class DeepgramLiveService {
  WebSocketChannel? _channel;
  bool _isConnected = false;
  
  TranscriptCallback? _onTranscript;
  void Function(String message)? _onError;

  void initialize({
    TranscriptCallback? onTranscript,
    StatusCallback? onStatus,
    CompletionCallback? onCompleted,
    void Function(String message)? onError,
  }) {
    _onTranscript = onTranscript;
    _onError = onError;
  }

  Future<void> connect() async {
    if (_isConnected) return;
    
    final params = [
      'model=nova-2-medical',
      'language=en-US',
      'smart_format=true',
      'interim_results=true',
      'diarize=true',
      'filler_words=true',
      'endpointing=500',
      'utterance_end_ms=1500',
      'no_delay=true',
    ].join('&');

    final uri = Uri.parse('wss://api.deepgram.com/v1/listen?$params');

    try {
      _channel = WebSocketChannel.connect(uri, protocols: ['token', AppConfig.deepgramApiKey]);
      _isConnected = true;

      _channel!.stream.listen(
        (dynamic message) {
          try {
            final data = jsonDecode(message as String) as Map<String, dynamic>;
            if (data['type'] == 'Results' && data['is_final'] == true) {
              final channel = data['channel'] as Map<String, dynamic>?;
              final alternatives = channel?['alternatives'] as List<dynamic>?;
              if (alternatives != null && alternatives.isNotEmpty) {
                final transcript = alternatives[0]['transcript'] as String?;
                if (transcript != null && transcript.trim().isNotEmpty) {
                  _onTranscript?.call(
                    TranscriptLine(
                      id: const Uuid().v4(),
                      text: transcript.trim(),
                      timestamp: DateTime.now(),
                    ),
                  );
                }
              }
            }
          } catch (e) {
            // Ignore non-JSON or other frames
          }
        },
        onError: (dynamic error) {
          _isConnected = false;
          _onError?.call('WebSocket Error: $error');
        },
        onDone: () {
          _isConnected = false;
        },
      );
    } catch (e) {
      _isConnected = false;
      _onError?.call('Failed to connect to Deepgram: $e');
    }
  }

  void sendAudioBuffer(List<int> bytes) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(bytes);
    }
  }

  void pause() {
    // Deepgram live stream doesn't have a pause, we just stop sending audio chunks from the recorder.
  }

  void resume() {
    // Nothing needed on socket side.
  }

  void stop() {
    if (_isConnected && _channel != null) {
      try {
        _channel!.sink.add(jsonEncode({'type': 'CloseStream'}));
        _channel!.sink.close(status.goingAway);
      } catch (_) {}
      _isConnected = false;
      _channel = null;
    }
  }

  void dispose() {
    stop();
  }
}
