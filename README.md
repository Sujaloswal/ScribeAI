# ScribeAI - Voice Recording & AI Transcription

AI-powered mobile app for real-time voice recording, transcription, and intelligent summarization using Google Gemini.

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

## 🚀 Getting Started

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

4. **Setup database**
```bash
npx prisma generate
npx prisma db push
```

5. **Start backend**
```bash
npm start
# Server runs on http://localhost:4000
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

## 📈 Scalability Considerations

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

- Your Name - Initial work

## 🙏 Acknowledgments

- Google Gemini for AI transcription
- Better Auth for authentication
- Supabase for database hosting
- Flutter team for amazing framework

## 📞 Support

For issues and questions:
- Open an issue on GitHub
- Email: support@scribeai.com

---

**Built with ❤️ using Flutter and Node.js**
