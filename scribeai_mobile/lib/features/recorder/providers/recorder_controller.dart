import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../../core/app_config.dart';
import '../../../core/models/auth_models.dart';
import '../../../core/models/recording_models.dart';
import '../../../core/services/socket_service.dart';

final socketServiceProvider = Provider<SocketRecordingService>((ref) {
  final service = SocketRecordingService();
  ref.onDispose(service.dispose);
  return service;
});

final recorderControllerProvider =
    StateNotifierProvider<RecorderController, RecorderState>((ref) {
  return RecorderController(
    socketService: ref.watch(socketServiceProvider),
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
    required this.socketService,
    AudioRecorder? recorder,
  })  : _recorder = recorder ?? AudioRecorder(),
        super(const RecorderState(status: RecordingStatus.completed)) {
    _setupSocket();
  }

  final SocketRecordingService socketService;
  final AudioRecorder _recorder;

  bool _shouldStream = false;
  int _chunkIndex = 0;

  void _setupSocket() {
    socketService.initialize(
      onTranscript: (line) {
        final updated = [...state.transcripts, line];
        state = state.copyWith(transcripts: updated);
      },
      onStatus: (status) {
        state = state.copyWith(status: status);
      },
      onCompleted: (summary) {
        state = state.copyWith(status: RecordingStatus.completed, summary: summary);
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
      print('[Recorder] Checking microphone permission...');
      final hasPermission = await _recorder.hasPermission();
      print('[Recorder] Has permission: $hasPermission');
      
      if (!hasPermission) {
        state = state.copyWith(
          status: RecordingStatus.error,
          error: 'Microphone permission denied. Enable in Settings > Apps > ScribeAI > Permissions',
        );
        return;
      }

      print('[Recorder] Starting socket session...');
      final sessionId = await socketService.startSession({
        'title': title,
        'source': 'MICROPHONE',
        'userId': user.id,
      });
      print('[Recorder] Session started: $sessionId');

      state = RecorderState(
        sessionId: sessionId,
        status: RecordingStatus.recording,
        transcripts: const [],
        summary: null,
        error: null,
      );

      _chunkIndex = 0;
      _shouldStream = true;
      print('[Recorder] Starting audio recording loop...');
      unawaited(_segmentLoop());
    } catch (error) {
      print('[Recorder] Error: $error');
      state = state.copyWith(
        status: RecordingStatus.error,
        error: 'Failed to start: ${error.toString()}',
      );
    }
  }

  Future<void> pause() async {
    if (state.sessionId == null) return;
    _shouldStream = false;
    await _recorder.stop();
    socketService.pause(state.sessionId!);
    print('[Recorder] Paused. Current transcripts: ${state.transcripts.length}');
    state = state.copyWith(status: RecordingStatus.paused);
  }

  Future<void> resume() async {
    if (state.sessionId == null) return;
    print('[Recorder] Resuming. Current transcripts: ${state.transcripts.length}');
    _shouldStream = true;
    socketService.resume(state.sessionId!);
    state = state.copyWith(status: RecordingStatus.recording);
    unawaited(_segmentLoop());
  }

  Future<void> stop() async {
    _shouldStream = false;
    await _recorder.stop();
    final sessionId = state.sessionId;
    if (sessionId != null) {
      socketService.stop(sessionId);
      state = state.copyWith(status: RecordingStatus.processing);
    }
  }

  Future<void> _segmentLoop() async {
    if (!_shouldStream || state.sessionId == null) {
      print('[Recorder] Segment loop stopped: shouldStream=$_shouldStream, sessionId=${state.sessionId}');
      return;
    }

    final directory = await getTemporaryDirectory();
    final path = '${directory.path}/scribe_chunk_${const Uuid().v4()}.webm';
    print('[Recorder] Recording to: $path');

    try {
      print('[Recorder] Starting recorder...');
      await _recorder.start(
        RecordConfig(
          encoder: AudioEncoder.opus,
          bitRate: 128000,
          sampleRate: 48000,
        ),
        path: path,
      );
      print('[Recorder] Recorder started, waiting ${AppConfig.chunkDurationSeconds}s...');

      await Future.delayed(
        Duration(seconds: AppConfig.chunkDurationSeconds),
      );

      print('[Recorder] Stopping recorder...');
      final recordedPath = await _recorder.stop();
      print('[Recorder] Recorded path: $recordedPath');
      
      if (recordedPath != null && File(recordedPath).existsSync()) {
        final file = File(recordedPath);
        final bytes = await file.readAsBytes();
        print('[Recorder] Sending chunk ${_chunkIndex + 1}, size: ${bytes.length} bytes');
        socketService.sendChunk({
          'sessionId': state.sessionId,
          'base64': base64Encode(bytes),
          'mimeType': 'audio/webm;codecs=opus',
          'chunkIndex': ++_chunkIndex,
          'startedAtMs': DateTime.now().millisecondsSinceEpoch,
        });
        await file.delete();
      }
    } catch (error, stackTrace) {
      print('[Recorder] Error in segment loop: $error');
      print('[Recorder] Stack trace: $stackTrace');
      state = state.copyWith(
        status: RecordingStatus.error,
        error: 'Recording error: $error',
      );
      _shouldStream = false;
      await _recorder.stop();
    }

    if (_shouldStream) {
      print('[Recorder] Continuing to next segment...');
      unawaited(_segmentLoop());
    } else {
      print('[Recorder] Segment loop ended');
    }
  }
}
