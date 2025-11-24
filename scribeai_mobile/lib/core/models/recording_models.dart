import 'dart:convert';

enum RecordingStatus {
  recording,
  paused,
  processing,
  completed,
  error,
}

RecordingStatus statusFromString(String value) {
  return RecordingStatus.values.firstWhere(
    (status) => status.name.toLowerCase() == value.toLowerCase(),
    orElse: () => RecordingStatus.recording,
  );
}

class RecordingSession {
  RecordingSession({
    required this.id,
    required this.title,
    required this.status,
    required this.createdAt,
    this.summary,
    this.transcript,
  });

  final String id;
  final String title;
  final RecordingStatus status;
  final DateTime createdAt;
  final String? summary;
  final String? transcript;

  factory RecordingSession.fromJson(Map<String, dynamic> json) {
    return RecordingSession(
      id: json['id'] as String,
      title: json['title'] as String,
      status: statusFromString(json['status'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      summary: json['summary'] as String?,
      transcript: json['transcript'] as String?,
    );
  }
}

class TranscriptLine {
  TranscriptLine({
    required this.id,
    required this.text,
    required this.timestamp,
  });

  final String id;
  final String text;
  final DateTime timestamp;
}

String base64FromBytes(List<int> bytes) => base64Encode(bytes);

