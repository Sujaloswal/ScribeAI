import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:http/http.dart' as http;

import '../../../core/app_config.dart';
import '../../../core/models/auth_models.dart';
import '../../../core/models/recording_models.dart';
import '../../../core/services/socket_service.dart';

final deepgramServiceProvider = Provider<DeepgramLiveService>((ref) {
  final service = DeepgramLiveService();
  ref.onDispose(service.dispose);
  return service;
});

final recorderControllerProvider =
    StateNotifierProvider<RecorderController, RecorderState>((ref) {
  return RecorderController(
    deepgramService: ref.watch(deepgramServiceProvider),
  );
});

class RecorderState {
  const RecorderState({
    this.sessionId,
    this.status = RecordingStatus.completed,
    this.summary,
    this.error,
    this.transcripts = const [],
  });

  final String? sessionId;
  final RecordingStatus status;
  final String? summary;
  final String? error;
  final List<TranscriptLine> transcripts;

  static const _sentinel = Object();

  RecorderState copyWith({
    String? sessionId,
    RecordingStatus? status,
    Object? summary = _sentinel,
    Object? error = _sentinel,
    List<TranscriptLine>? transcripts,
  }) {
    return RecorderState(
      sessionId: sessionId ?? this.sessionId,
      status: status ?? this.status,
      summary: identical(summary, _sentinel) ? this.summary : summary as String?,
      error: identical(error, _sentinel) ? this.error : error as String?,
      transcripts: transcripts ?? this.transcripts,
    );
  }
}

class RecorderController extends StateNotifier<RecorderState> {
  RecorderController({
    required this.deepgramService,
    AudioRecorder? recorder,
  })  : _recorder = recorder ?? AudioRecorder(),
        super(const RecorderState(status: RecordingStatus.completed)) {
    _setupDeepgram();
  }

  final DeepgramLiveService deepgramService;
  final AudioRecorder _recorder;

  StreamSubscription<Uint8List>? _recordSub;
  String? _currentTitle;
  ScribeUser? _currentUser;
  DateTime? _startedAt;

  void _setupDeepgram() {
    deepgramService.initialize(
      onTranscript: (line) {
        final updated = [...state.transcripts, line];
        state = state.copyWith(transcripts: updated);
      },
      onError: (message) {
        state = state.copyWith(
          status: RecordingStatus.error,
          error: message,
        );
      },
    );
  }

  Future<void> startRecording({
    required String title,
    required ScribeUser user,
  }) async {
    if (state.status == RecordingStatus.recording) return;

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        state = state.copyWith(
          status: RecordingStatus.error,
          error: 'Microphone permission denied.',
        );
        return;
      }

      _currentTitle = title;
      _currentUser = user;
      _startedAt = DateTime.now();

      await deepgramService.connect();

      // Start streaming audio
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );

      _recordSub = stream.listen((data) {
        deepgramService.sendAudioBuffer(data);
      });

      state = const RecorderState(
        status: RecordingStatus.recording,
        transcripts: [],
        summary: null,
        error: null,
      );

    } catch (error) {
      state = state.copyWith(
        status: RecordingStatus.error,
        error: 'Failed to start: $error',
      );
    }
  }

  Future<void> pause() async {
    await _recorder.pause();
    deepgramService.pause();
    state = state.copyWith(status: RecordingStatus.paused);
  }

  Future<void> resume() async {
    await _recorder.resume();
    deepgramService.resume();
    state = state.copyWith(status: RecordingStatus.recording);
  }

  Future<void> stop() async {
    try {
      await _recordSub?.cancel();
      _recordSub = null;
      await _recorder.stop();
      deepgramService.stop();

      state = state.copyWith(status: RecordingStatus.processing);

      final fullTranscript = state.transcripts.map((t) => t.text).join(' ');

      if (fullTranscript.isEmpty) {
        state = state.copyWith(
          status: RecordingStatus.completed,
          error: 'No speech detected.',
        );
        return;
      }

      // Save session to Vercel Backend
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/sessions');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'sessionTitle': _currentTitle,
          'patientId': null,
        }),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body);
        final sessionId = data['id'];

        final duration = DateTime.now().difference(_startedAt!).inSeconds;

        await http.patch(
          Uri.parse('${AppConfig.apiBaseUrl}/api/sessions/$sessionId'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'transcript': fullTranscript,
            'status': 'completed',
            'duration': _formatDuration(duration),
            'endTime': DateTime.now().toIso8601String(),
          }),
        );

        state = state.copyWith(
          status: RecordingStatus.completed,
          sessionId: sessionId,
          summary: 'Saved successfully',
        );
      } else {
        throw Exception('Failed to save session');
      }
    } catch (e) {
      state = state.copyWith(
        status: RecordingStatus.error,
        error: 'Error saving session: $e',
      );
    }
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
