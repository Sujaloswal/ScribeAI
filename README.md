# ScribeAI - Voice Recording & AI Transcription

AI-powered mobile app for real-time voice recording, transcription, and intelligent summarization using Google Gemini.

## 🎥 Demo Video

Watch the full demonstration of ScribeAI in action:

[![ScribeAI Demo](https://img.shields.io/badge/Watch-Demo%20Video-red?style=for-the-badge&logo=youtube)](https://youtu.be/6ERZ_AhoKvc?si=7QAfrMvsP0tYj4nr)

**What's covered in the demo:**
- 🎙️ Real-time voice recording with live transcription
- 🤖 AI-powered summarization using Google Gemini
- 📱 Mobile app UI walkthrough (authentication, recording, history)
- 🏥 Clinical SOAP note generation for medical use cases
- 🔄 Pause/Resume functionality with transcript persistence
- 📊 Recording history and session management

## 🎯 Features

- 🎙️ **Real-time Voice Recording** - High-quality audio capture with pause/resume
- 🤖 **AI-Powered Transcription** - Live transcription using Google Gemini 2.0 Flash
- 📝 **Automatic Summarization** - AI-generated summaries of recordings
- 📊 **Recording History** - View and manage all past recordings
- ⏸️ **Pause/Resume Support** - Seamless recording control with transcript persistence
- 🔐 **User Authentication** - Secure sign-up/sign-in with Better Auth
- 🌐 **Real-time Sync** - WebSocket-based live updates

## 🏗️ Architecture

### System Overview

```
┌─────────────────┐
│  Flutter App    │
│  (Mobile)       │
└────────┬────────┘
         │
         ├─── HTTP/REST ────┐
         │                  │
         └─── WebSocket ────┤
                            │
                    ┌───────▼────────┐
                    │  Node.js       │
                    │  Backend       │
                    │  (Express +    │
                    │   Socket.io)   │
                    └───────┬────────┘
                            │
                ┌───────────┼───────────┐
                │           │           │
         ┌──────▼─────┐ ┌──▼────┐ ┌───▼──────┐
         │ PostgreSQL │ │Gemini │ │Better    │
         │ (Supabase) │ │  API  │ │Auth      │
         └────────────┘ └───────┘ └──────────┘
```

### Streaming Pipeline Flow

```mermaid
sequenceDiagram
    participant Mobile as Flutter App
    participant WS as WebSocket Server
    participant DB as PostgreSQL
    participant AI as Gemini API

    Mobile->>WS: session:start {title, userId}
    WS->>DB: Create RecordingSession
    DB-->>WS: sessionId
    WS-->>Mobile: session:state {sessionId, status: RECORDING}
    
    loop Every 30 seconds
        Mobile->>Mobile: Record audio chunk
        Mobile->>WS: session:chunk {sessionId, base64Audio, chunkIndex}
        WS->>AI: transcribeChunk(audio)
        AI-->>WS: {text, model}
        WS->>DB: Save TranscriptChunk
        WS-->>Mobile: session:transcript {text, chunkIndex}
        Mobile->>Mobile: Display live transcript
    end
    
    Mobile->>WS: session:stop {sessionId}
    WS->>DB: Get full transcript
    WS->>AI: summarizeTranscript(fullText)
    AI-->>WS: summary
    WS->>DB: Update session {status: COMPLETED, summary}
    WS-->>Mobile: session:completed {summary}
    Mobile->>Mobile: Show final summary
```

### Architecture Comparison: Streaming vs Upload

| Aspect | **Streaming (Current)** | Upload After Recording |
|--------|------------------------|------------------------|
| **Latency** | ⚡ Low (2-3s per chunk) | 🐌 High (wait until end) |
| **User Experience** | ✅ Live transcription visible | ❌ No feedback during recording |
| **Reliability** | ✅ Partial results if interrupted | ❌ Lost if app crashes |
| **Network Usage** | 📊 Distributed over time | 📈 Spike at end |
| **Error Recovery** | ✅ Retry individual chunks | ❌ Retry entire file |
| **Memory Usage** | ✅ Low (30s chunks) | ❌ High (entire recording) |
| **Implementation** | 🔧 Complex (WebSocket) | 🔧 Simple (HTTP POST) |
| **Scalability** | ✅ Better (load distributed) | ⚠️ Server spikes |
| **Cost** | 💰 Optimized (small chunks) | 💰 Higher (large files) |

**Decision: Streaming Architecture** ✅

We chose streaming because:
1. **Better UX** - Users see transcription in real-time
2. **Reliability** - No data loss if app crashes mid-recording
3. **Scalability** - Distributed load on backend/API
4. **Network Efficiency** - Smaller chunks = better mobile network handling

### Key Technical Decisions

#### 1. **Chunk-Based Processing**
- **Chunk Size**: 30 seconds (configurable)
- **Format**: WebM with Opus codec
- **Rationale**: Balance between latency and API efficiency

#### 2. **WebSocket for Real-time Updates**
- **Library**: Socket.io
- **Events**: `session:start`, `session:chunk`, `session:transcript`, `session:completed`
- **Rationale**: Bidirectional communication for live updates

#### 3. **State Management**
- **Library**: Riverpod
- **Pattern**: StateNotifier for recorder, FutureProvider for async data
- **Rationale**: Type-safe, testable, reactive state management

#### 4. **API Optimization**
- **Rate Limiting**: 5 calls/minute (conservative)
- **Retry Logic**: Exponential backoff with jitter
- **Key Rotation**: Support for multiple API keys
- **Token Limits**: 200 tokens (transcription), 100 tokens (summary)

#### 5. **Database Design**
```sql
User (id, name, email, password_hash)
  ↓
Session (id, token, user_id, expires_at)
  ↓
RecordingSession (id, title, status, transcript, summary, user_id)
  ↓
TranscriptChunk (id, text, starts_at_ms, recording_session_id)
```

## 🛠️ Tech Stack

### Frontend (Mobile)
- **Framework**: Flutter 3.x
- **Language**: Dart
- **State Management**: Riverpod
- **Audio Recording**: `record` package
- **WebSocket**: `socket_io_client`
- **HTTP Client**: `http` package

### Backend
- **Runtime**: Node.js 18+
- **Framework**: Express.js
- **Real-time**: Socket.io
- **Language**: TypeScript
- **Database ORM**: Prisma
- **Authentication**: Better Auth

### Database & Services
- **Database**: PostgreSQL (Supabase)
- **AI/ML**: Google Gemini 2.0 Flash
- **Auth**: Better Auth (email/password)

## 📊 Performance Metrics

| Metric | Value | Notes |
|--------|-------|-------|
| **Transcription Latency** | 2-3s | Per 30s chunk |
| **Summary Generation** | 3-5s | After recording stops |
| **Chunk Upload Time** | 500-800ms | Depends on network |
| **API Token Usage** | ~300 tokens | Per minute of audio |
| **Memory Usage** | <100MB | Mobile app |
| **Database Queries** | <50ms | Average response time |

## � Codte Documentation

### Inline JSDoc Examples

Our codebase uses comprehensive JSDoc comments for better IDE support and maintainability:

```typescript
/**
 * Transcribes an audio chunk using Google Gemini API with retry logic
 * @param {AudioChunkPayload} payload - Audio data with metadata
 * @param {string} payload.sessionId - Unique session identifier
 * @param {string} payload.base64 - Base64-encoded audio data
 * @param {string} payload.mimeType - Audio MIME type (e.g., 'audio/webm')
 * @param {number} payload.chunkIndex - Sequential chunk number
 * @param {number} [payload.startedAtMs] - Recording start timestamp
 * @returns {Promise<GeminiTranscript>} Transcribed text and model info
 * @throws {Error} If transcription fails after retries
 * @example
 * const result = await transcribeChunk({
 *   sessionId: 'abc123',
 *   base64: 'SGVsbG8gV29ybGQ=',
 *   mimeType: 'audio/webm',
 *   chunkIndex: 0
 * });
 * console.log(result.text); // "Hello World"
 */
export async function transcribeChunk(payload: AudioChunkPayload): Promise<GeminiTranscript>

/**
 * Generates a clinical SOAP note from transcript using AI
 * @param {string} transcript - Full session transcript
 * @param {Object} meta - Additional metadata
 * @param {string} [meta.patientInfo] - Patient demographics
 * @param {string} [meta.sessionTitle] - Session title/description
 * @returns {Promise<string>} Formatted SOAP note (plain text)
 * @description
 * Generates structured clinical documentation following SOAP format:
 * - S (Subjective): Patient complaints and symptoms
 * - O (Objective): Observable findings and vitals
 * - A (Assessment): Clinical impression and diagnosis
 * - P (Plan): Treatment plan and follow-up
 */
export async function generateSOAPNote(
  transcript: string,
  meta?: { patientInfo?: string; sessionTitle?: string }
): Promise<string>
```

## 🚀 Getting Started

### Quick Start (Development)

```bash
# Clone repository
git clone https://github.com/yourusername/scribeai.git
cd scribeai

# Setup and start backend
cd scribeai_mobile/backend
npm install
cp .env.example .env
# Edit .env with your credentials
npx prisma generate && npx prisma db push
npm start

# In new terminal: Setup mobile app
cd scribeai_mobile
flutter pub get
# Update lib/core/app_config.dart with your IP
flutter run --release
```

### Prerequisites
- Flutter SDK 3.x
- Node.js 18+
- PostgreSQL database (or Supabase account)
- Google Gemini API key

### Backend Setup

1. **Navigate to backend directory**
```bash
cd scribeai_mobile/backend
```

2. **Install dependencies**
```bash
npm install
```

3. **Configure environment variables**
```bash
cp .env.example .env
# Edit .env with your credentials:
# - DATABASE_URL (PostgreSQL connection string)
# - GEMINI_API_KEY (Google AI Studio)
# - BETTER_AUTH_SECRET (generate with: openssl rand -hex 32)
```

4. **Setup database and start server**
```bash
# Option 1: One-command setup
npm run setup
npm start

# Option 2: Manual setup
npx prisma generate
npx prisma db push
npm start

# Server runs on http://localhost:4000
# API: http://localhost:4000/api/*
# WebSocket: ws://localhost:4000
```

### Mobile App Setup

1. **Navigate to mobile directory**
```bash
cd scribeai_mobile
```

2. **Install dependencies**
```bash
flutter pub get
```

3. **Update API configuration**
```dart
// lib/core/app_config.dart
static const apiBaseUrl = 'http://YOUR_IP:4000';
static const socketUrl = 'http://YOUR_IP:4000';
```

4. **Run the app**
```bash
# For Android
flutter run --release -d <device-id>

# For iOS
flutter run --release -d <device-id>
```

## 📱 App Screens

### 1. Authentication
- Sign up with name, email, password
- Sign in for existing users
- Session persistence (14 days)

### 2. Recording Screen
- Start/Pause/Resume/Stop controls
- Live transcript display
- Recording status indicator
- Session title input

### 3. Recording History
- List of all recordings
- Status badges (recording, completed, processing)
- Tap to view full details
- Summary and transcript preview

### 4. Recording Details
- Full transcript view
- AI-generated summary
- Session metadata (duration, date)
- Status information

## 🔧 Configuration

### Audio Settings
```dart
// lib/core/app_config.dart
static const chunkDurationSeconds = 30; // Chunk size
```

### Recording Format
```dart
RecordConfig(
  encoder: AudioEncoder.opus,
  bitRate: 128000,
  sampleRate: 48000,
)
```

### API Rate Limits
```typescript
// backend/src/lib/gemini.ts
const MAX_CALLS_PER_MINUTE = 5;
const CHUNK_MAX_KB = 300;
```

## 🔐 Security

- ✅ Password hashing with Better Auth
- ✅ Session-based authentication
- ✅ CORS enabled for mobile app
- ✅ Environment variables for secrets
- ✅ API key rotation support
- ⚠️ **Important**: Never commit `.env` files to Git

## 🧪 Testing

### Backend
```bash
cd scribeai_mobile/backend
npm test
```

### Mobile
```bash
cd scribeai_mobile
flutter test
```

## 📈 Long-Session Scalability

### Challenge: Handling Extended Recording Sessions

Long recording sessions (>1 hour) present unique scalability challenges that our architecture addresses through several key strategies:

**Memory Management**: Our 30-second chunking approach ensures constant memory usage regardless of session length. Each chunk is processed and discarded immediately, preventing memory accumulation that would occur with monolithic file uploads. A 2-hour recording generates ~240 chunks but never exceeds 300KB in memory at any time.

**Network Resilience**: Streaming architecture provides fault tolerance for long sessions. If network connectivity drops during a 90-minute recording, only the current 30-second chunk needs retransmission, not the entire session. This is critical for mobile environments with unstable connections.

**API Rate Limiting**: We implement intelligent rate limiting (5 calls/minute) with exponential backoff and API key rotation. For extended sessions, this prevents quota exhaustion while maintaining real-time transcription. Our retry logic with jitter ensures failed chunks don't cascade into system-wide failures.

**Database Optimization**: Transcript chunks are indexed by session ID and timestamp, enabling efficient retrieval even for sessions with thousands of chunks. Pagination and lazy loading prevent memory issues when displaying long transcripts in the UI.

**User Experience**: Real-time feedback is crucial for long sessions. Users see transcription progress incrementally, providing confidence the system is working. If a 3-hour medical consultation crashes at minute 179, we've already saved 178 minutes of transcribed content—nothing is lost.

**Cost Efficiency**: Streaming distributes API costs over time rather than creating expensive spikes. A 2-hour session costs the same whether processed in real-time or batch, but streaming provides better UX and reliability.

### Current Architecture (Single Server)
- ✅ Good for: 10-100 concurrent users
- ✅ Handles: ~50 recordings/hour
- ⚠️ Bottleneck: Single Node.js instance

### Scaling Strategy
1. **Horizontal Scaling**: Multiple backend instances with load balancer
2. **Database**: Connection pooling, read replicas
3. **WebSocket**: Redis adapter for Socket.io clustering
4. **Storage**: Move audio files to S3/Cloud Storage
5. **CDN**: Serve static assets via CDN

## 🐛 Troubleshooting

### Common Issues

**1. "Unable to fetch sessions" error**
- Check backend is running on correct IP
- Verify mobile device and PC are on same WiFi
- Check firewall settings

**2. Transcription not appearing**
- Verify Gemini API key is valid
- Check API quota limits
- Review backend logs for errors

**3. Sign up/Sign in not working**
- Ensure database is properly migrated
- Check BETTER_AUTH_SECRET is set
- Verify network connectivity

**4. Audio recording fails**
- Grant microphone permissions in device settings
- Check audio format is supported
- Verify storage permissions

## 📝 API Endpoints

### REST API
```
POST   /api/auth/sign-up/email    - Create new user
POST   /api/auth/sign-in/email    - Sign in user
GET    /api/auth/session          - Get current session
POST   /api/auth/sign-out         - Sign out user
GET    /api/sessions              - Get user's recordings
```

### WebSocket Events
```
Client → Server:
  session:start    - Start new recording
  session:chunk    - Send audio chunk
  session:pause    - Pause recording
  session:resume   - Resume recording
  session:stop     - Stop and finalize

Server → Client:
  session:transcript  - New transcript line
  session:state      - Status update
  session:completed  - Recording finished
  session:error      - Error occurred
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License.

## 👥 Authors

- Your Name - Sujal Oswal

## 🙏 Acknowledgments

- Google Gemini for AI transcription
- Better Auth for authentication
- Supabase for database hosting
- Flutter team for amazing framework

## 📞 Support

For issues and questions:
- Email: sujaloswal190@gmail.com

---

**Built with ❤️ using Flutter and Node.js**
