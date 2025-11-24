import "dotenv/config";
import express from "express";
import cors from "cors";
import { createServer } from "http";
import { Server } from "socket.io";
import type {
  RecordingSource,
  RecordingStatus,
} from "../src/generated/prisma";
import { prisma } from "../src/lib/prisma";
import { auth } from "../src/lib/auth";
import {
  summarizeTranscript,
  transcribeChunk,
  generateSOAPNote,
} from "../src/lib/gemini";
import type {
  ChunkUploadPayload,
  SessionStateEvent,
  StartSessionPayload,
  TranscriptEvent,
} from "../src/types/recording";

type InFlightSession = {
  id: string;
  userId: string;
  source: RecordingSource;
  title: string;
  status: RecordingStatus;
  transcriptPieces: string[];
  startedAt: number;
};

const app = express();
app.use(cors({ origin: "*", credentials: true }));
app.use(express.json());

// Better Auth routes
app.all("/api/auth/*", async (req, res) => {
  console.log(`[auth] ${req.method} ${req.url}`);
  try {
    const response = await auth.handler(
      new Request(`http://localhost:4000${req.url}`, {
        method: req.method,
        headers: req.headers as any,
        body: req.method !== "GET" && req.method !== "HEAD" 
          ? JSON.stringify(req.body) 
          : undefined,
      })
    );
    
    console.log(`[auth] Response status: ${response.status}`);
    res.status(response.status);
    response.headers.forEach((value, key) => {
      res.setHeader(key, value);
    });
    
    const data = await response.text();
    res.send(data);
  } catch (error) {
    console.error("[auth] Error:", error);
    res.status(500).json({ error: "Authentication failed" });
  }
});

// Sessions API
app.get("/api/sessions", async (req, res) => {
  try {
    const limit = parseInt(req.query.limit as string) || 6;
    
    // Get user from session
    const session = await auth.api.getSession({
      headers: req.headers as any,
    });
    
    if (!session?.user?.id) {
      console.log("[sessions] No authenticated user, returning empty array");
      return res.json({ sessions: [] });
    }
    
    console.log(`[sessions] Fetching sessions for user: ${session.user.id}`);
    
    const sessions = await prisma.recordingSession.findMany({
      where: { userId: session.user.id },
      take: limit,
      orderBy: { createdAt: "desc" },
      include: {
        chunks: {
          take: 1,
          orderBy: { createdAt: "desc" },
        },
      },
    });
    
    console.log(`[sessions] Found ${sessions.length} sessions`);
    
    // Convert BigInt to Number for JSON serialization
    const serializedSessions = sessions.map(session => ({
      ...session,
      chunks: session.chunks.map(chunk => ({
        ...chunk,
        startsAtMs: chunk.startsAtMs ? Number(chunk.startsAtMs) : null,
        endsAtMs: chunk.endsAtMs ? Number(chunk.endsAtMs) : null,
      })),
    }));
    
    res.json({ sessions: serializedSessions });
  } catch (error) {
    console.error("[sessions] Error fetching sessions:", error);
    res.status(500).json({ error: "Failed to fetch sessions" });
  }
});

// SOAP Note Generation API
app.post("/api/sessions/:sessionId/soap", async (req, res) => {
  try {
    const { sessionId } = req.params;
    
    // Get user from session
    const session = await auth.api.getSession({
      headers: req.headers as any,
    });
    
    if (!session?.user?.id) {
      return res.status(401).json({ error: "Unauthorized" });
    }
    
    console.log(`[soap] Generating SOAP note for session: ${sessionId}`);
    
    // Fetch the recording session
    const recordingSession = await prisma.recordingSession.findUnique({
      where: { 
        id: sessionId,
        userId: session.user.id, // Ensure user owns this session
      },
    });
    
    if (!recordingSession) {
      return res.status(404).json({ error: "Session not found" });
    }
    
    if (!recordingSession.transcript || recordingSession.transcript.length < 10) {
      return res.status(400).json({ error: "No transcript available for SOAP note generation" });
    }
    
    // Generate SOAP note
    const soapNote = await generateSOAPNote(recordingSession.transcript, {
      sessionTitle: recordingSession.title,
    });
    
    console.log(`[soap] SOAP note generated for session: ${sessionId}`);
    res.json({ soapNote, sessionId });
  } catch (error) {
    console.error("[soap] Error generating SOAP note:", error);
    res.status(500).json({ error: "Failed to generate SOAP note" });
  }
});

const httpServer = createServer(app);
const io = new Server(httpServer, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"],
  },
  maxHttpBufferSize: 1e7, // ~10MB
});

const liveSessions = new Map<string, InFlightSession>();

io.on("connection", (socket) => {
  console.log(`[socket] Client connected: ${socket.id}`);

  socket.on(
    "session:start",
    async (
      payload: StartSessionPayload,
      callback?: (err: Error | null, res?: { sessionId: string }) => void,
    ) => {
      try {
        const sessionRecord = await prisma.recordingSession.create({
          data: {
            title: payload.title,
            source: payload.source,
            status: "RECORDING",
            userId: payload.userId,
            totalDurationSeconds: 0,
          },
        });

        liveSessions.set(sessionRecord.id, {
          id: sessionRecord.id,
          userId: payload.userId,
          title: payload.title,
          source: payload.source,
          status: "RECORDING",
          transcriptPieces: [],
          startedAt: Date.now(),
        });

        socket.join(sessionRecord.id);

        emitState({
          sessionId: sessionRecord.id,
          status: "RECORDING",
        });

        console.log(`[socket] Session started: ${sessionRecord.id}`);
        if (callback) {
          callback({ sessionId: sessionRecord.id });
        }
      } catch (error) {
        console.error("session:start failed", error);
        if (callback) {
          callback({ error: error instanceof Error ? error.message : "Failed to start session" });
        }
      }
    },
  );

  socket.on("session:chunk", async (payload: ChunkUploadPayload) => {
    const live = liveSessions.get(payload.sessionId);
    if (!live) return;

    try {
      const transcript = await transcribeChunk({
        sessionId: payload.sessionId,
        base64: payload.base64,
        mimeType: payload.mimeType,
        chunkIndex: payload.chunkIndex,
        startedAtMs: payload.startedAtMs,
      });

      live.transcriptPieces.push(transcript.text);

      await prisma.transcriptChunk.create({
        data: {
          recordingSessionId: payload.sessionId,
          text: transcript.text,
          speakerLabel: null,
          startsAtMs: payload.startedAtMs ? Math.round(payload.startedAtMs) : null,
          endsAtMs: null,
          confidence: null,
        },
      });

      io.to(payload.sessionId).emit("session:transcript", {
        sessionId: payload.sessionId,
        text: transcript.text,
        chunkIndex: payload.chunkIndex,
        startedAtMs: payload.startedAtMs,
      } satisfies TranscriptEvent);
    } catch (error) {
      console.error("session:chunk failed", error);
      console.error("Error details:", JSON.stringify(error, null, 2));
      socket.emit("session:error", {
        message: `Transcription error: ${error instanceof Error ? error.message : 'Unknown error'}`,
      });
    }
  });

  socket.on("session:pause", ({ sessionId }: { sessionId: string }) => {
    updateStatus(sessionId, "PAUSED");
  });

  socket.on("session:resume", ({ sessionId }: { sessionId: string }) => {
    updateStatus(sessionId, "RECORDING");
  });

  socket.on("session:stop", async ({ sessionId }: { sessionId: string }) => {
    await updateStatus(sessionId, "PROCESSING");
    await finalizeSession(sessionId);
  });

  socket.on("disconnect", () => {
    console.log(`[socket] Client disconnected: ${socket.id}`);
  });
});

async function updateStatus(
  sessionId: string,
  status: RecordingStatus,
) {
  const live = liveSessions.get(sessionId);
  if (!live) return;
  live.status = status;

  await prisma.recordingSession.update({
    where: { id: sessionId },
    data: { status },
  });

  emitState({ sessionId, status });
}

async function finalizeSession(sessionId: string) {
  const live = liveSessions.get(sessionId);
  if (!live) return;

  const transcript = live.transcriptPieces.join(" ").trim();
  const durationSeconds = Math.round(
    (Date.now() - live.startedAt) / 1000,
  );

  let summary = "";
  if (transcript.length > 0) {
    summary = await summarizeTranscript(transcript, {
      durationSeconds,
      sessionTitle: live.title,
    });
  }

  await prisma.recordingSession.update({
    where: { id: sessionId },
    data: {
      status: "COMPLETED",
      transcript,
      summary,
      endedAt: new Date(),
      totalDurationSeconds: durationSeconds,
      geminiSummaryModel: summary ? "gemini" : null,
    },
  });

  emitState({ sessionId, status: "COMPLETED", summary });
  io.to(sessionId).emit("session:completed", {
    sessionId,
    summary,
  });

  liveSessions.delete(sessionId);
}

function emitState(event: SessionStateEvent) {
  io.to(event.sessionId).emit("session:state", event);
}

const port = Number(process.env.SCRIBEAi_SOCKET_PORT ?? "4000");
httpServer.listen(port, '0.0.0.0', () => {
  console.log(`[server] API + Socket.io listening on 0.0.0.0:${port}`);
  console.log(`[server] Auth endpoints: http://localhost:${port}/api/auth/*`);
  console.log(`[server] Sessions API: http://localhost:${port}/api/sessions`);
  console.log(`[server] Network access: http://10.122.35.209:${port}`);
});
