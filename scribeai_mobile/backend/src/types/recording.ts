import type {
  RecordingSource,
  RecordingStatus,
} from "@/generated/prisma";

export type LiveRecorderState =
  | "idle"
  | "initializing"
  | "recording"
  | "paused"
  | "processing"
  | "completed"
  | "error";

export type TranscriptLine = {
  id: string;
  text: string;
  speaker?: string;
  timestamp: number;
};

export type StartSessionPayload = {
  title: string;
  source: RecordingSource;
  userId: string;
  sampleRate?: number;
};

export type SessionStateEvent = {
  sessionId: string;
  status: RecordingStatus;
  summary?: string | null;
};

export type TranscriptEvent = {
  sessionId: string;
  text: string;
  chunkIndex: number;
  startedAtMs?: number;
};

export type ChunkUploadPayload = {
  sessionId: string;
  base64: string;
  mimeType: string;
  chunkIndex: number;
  startedAtMs?: number;
};
