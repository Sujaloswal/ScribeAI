import { GoogleGenerativeAI } from "@google/generative-ai";

// ----- Configuration -----
const rawKeys = (process.env.GEMINI_KEYS || process.env.GEMINI_API_KEY || "");
const GEMINI_KEYS = rawKeys.split(",").map(k => k.trim()).filter(Boolean);
let currentKeyIndex = 0;

// Rate limiting (improved)
let windowStart = Date.now();
let callCount = 0;
const RATE_LIMIT_WINDOW_MS = 60_000; // 1 minute
const MAX_CALLS_PER_MINUTE = 5; // conservative

// Chunk size recommendation (KB)
const CHUNK_MAX_KB = 300; // recommended maximum inlineData size

function checkRateLimit(): boolean {
  const now = Date.now();
  if (now - windowStart > RATE_LIMIT_WINDOW_MS) {
    windowStart = now;
    callCount = 0;
  }
  if (callCount >= MAX_CALLS_PER_MINUTE) {
    const waitTime = Math.ceil((RATE_LIMIT_WINDOW_MS - (now - windowStart)) / 1000);
    console.log(`[Gemini] Rate limit reached. Wait ${waitTime}s before next call.`);
    return false;
  }
  callCount++;
  return true;
}

function getNextApiKey(): string | null {
  if (GEMINI_KEYS.length === 0) return null;
  const key = GEMINI_KEYS[currentKeyIndex];
  currentKeyIndex = (currentKeyIndex + 1) % GEMINI_KEYS.length;
  return key;
}

function makeGeminiClientWithKey(key?: string) {
  try {
    if (!key) return null;
    return new GoogleGenerativeAI(key);
  } catch (e) {
    console.warn("[Gemini] makeGeminiClientWithKey failed:", (e as any)?.message ?? e);
    return null;
  }
}

// ---- types ----
export type AudioChunkPayload = {
  sessionId: string;
  base64: string;
  mimeType: string;
  chunkIndex: number;
  startedAtMs?: number;
};

export type GeminiTranscript = {
  text: string;
  model: string;
};

// ---- Helper: list available models once and pick the best free one ----
let cachedModelName: string = "gemini-2.0-flash";

async function chooseBestModel(client: any): Promise<string> {
  if (cachedModelName !== "gemini-2.0-flash") return cachedModelName;

  // preferred order (free / stable first)
  const preferred = [
    "gemini-2.0-flash",
    "gemini-2.0-flash-lite",
    "gemini-2.5-flash",
  ];

  if (!client) {
    cachedModelName = "gemini-2.0-flash";
    return cachedModelName;
  }

  try {
    const models = await client.models.list();
    const availableModelIds = (models.models || [])
      .map((m: any) => m.name || m.model || m.modelId || m.id)
      .filter(Boolean);

    for (const p of preferred) {
      if (availableModelIds.some((id: string) => id.includes(p))) {
        cachedModelName = p;
        console.log(`[Gemini] Selected model: ${cachedModelName} (found in list)`);
        return cachedModelName;
      }
    }

    if ((models.models || []).length > 0) {
      const first = models.models[0];
      cachedModelName = first.name ?? first.model ?? first.modelId ?? first.id ?? "gemini-2.0-flash";
      console.log(`[Gemini] Fallback selected model: ${cachedModelName}`);
      return cachedModelName;
    }
  } catch (err: any) {
    console.warn(
      "[Gemini] Could not list models (permission/timeout). Falling back to default model names.",
      err?.message ?? err
    );
    cachedModelName = "gemini-2.0-flash";
    return cachedModelName;
  }

  cachedModelName = "gemini-2.0-flash";
  return cachedModelName;
}

// Utility: sanitize headers for logs
function scrubHeadersForLog(headers: Record<string, any>) {
  const out: Record<string, any> = {};
  for (const k of Object.keys(headers || {})) {
    if (/auth|authorization|api/i.test(k)) out[k] = "[REDACTED]";
    else out[k] = headers[k];
  }
  return out;
}

function isQuotaOrRateLimitError(err: any): {
  isRateLimit: boolean;
  isQuota: boolean;
  status?: number;
  retryAfterSec?: number;
  message?: string;
} {
  const status = err?.status || err?.response?.status || err?.statusCode || null;
  const msg = String(err?.message || err?.response?.body || err?.response?.data || "").toLowerCase();
  let isRateLimit = false;
  let isQuota = false;
  let retryAfterSec: number | undefined = undefined;

  if (status === 429) isRateLimit = true;
  if (msg.includes("quota") || msg.includes("exceed")) isQuota = true;
  if (msg.includes("too many requests")) isRateLimit = true;

  const headers = err?.response?.headers || err?.headers || {};
  const ra = headers["retry-after"] ?? headers["Retry-After"] ?? headers["retry_after"];
  if (ra) {
    const n = parseInt(String(ra), 10);
    if (!isNaN(n)) retryAfterSec = n;
  }

  const retryInfo = err?.details?.find?.((d: any) => String(d["@type"] || "").includes("RetryInfo"));
  if (retryInfo?.retryDelay) {
    const m = String(retryInfo.retryDelay).match(/(\d+)\s*s/);
    if (m) retryAfterSec = parseInt(m[1], 10);
  }

  return { isRateLimit, isQuota, status, retryAfterSec, message: msg };
}

// withRetries enhanced to also handle 5xx transient errors
async function withRetriesAndKeyRotation<T>(
  fnFactory: (client: any) => Promise<T>,
  maxRetries = 5
): Promise<T> {
  let attempt = 0;
  let lastErr: any = null;
  const keysToTry = GEMINI_KEYS.length > 0 ? GEMINI_KEYS.slice() : [process.env.GEMINI_API_KEY];

  while (attempt <= maxRetries) {
    const key = keysToTry.length > 0 ? keysToTry[attempt % Math.max(1, keysToTry.length)] : undefined;
    const client = makeGeminiClientWithKey(key);

    try {
      return await fnFactory(client);
    } catch (err: any) {
      lastErr = err;
      attempt++;
      const meta = isQuotaOrRateLimitError(err);

      try {
        const headers = scrubHeadersForLog(err?.response?.headers || err?.headers || {});
        console.warn(
          `[Gemini] attempt=${attempt} keyIndex=${keysToTry.indexOf(key)} status=${meta.status} isRateLimit=${meta.isRateLimit} isQuota=${meta.isQuota} retryAfter=${meta.retryAfterSec}`
        );
        console.warn(`[Gemini] error message (short):`, meta.message?.substring(0, 200));
        if (err?.response?.body || err?.response?.data) {
          console.warn(
            `[Gemini] response body snippet:`,
            String(err?.response?.body || err?.response?.data).substring(0, 500)
          );
        }
      } catch (logErr) {
        console.warn("[Gemini] error while logging error details:", logErr);
      }

      // If not a rate-limit/quota/5xx error, rethrow
      const status = meta.status;
      const is5xx = status && status >= 500 && status < 600;
      if (
        !meta.isRateLimit &&
        !meta.isQuota &&
        !is5xx &&
        !String(err?.message).toLowerCase().includes("quota") &&
        !String(err?.message).toLowerCase().includes("too many requests")
      ) {
        throw err;
      }

      // Honor Retry-After when given
      if (meta.retryAfterSec && meta.retryAfterSec > 0) {
        const wait = (meta.retryAfterSec + 1) * 1000;
        console.warn(`[Gemini] honoring Retry-After: waiting ${meta.retryAfterSec + 1}s before retry.`);
        await new Promise((r) => setTimeout(r, wait));
        continue;
      }

      // If multiple keys available, rotate keys before backing off
      if (GEMINI_KEYS.length > 1 && attempt <= maxRetries) {
        console.warn("[Gemini] rotating API key and retrying with next key (if available).");
        continue;
      }

      // exponential backoff + jitter
      const backoff = Math.min(1000 * 2 ** (attempt - 1), 30_000);
      const jitter = Math.random() * 500;
      console.warn(`[Gemini] backing off ${Math.round(backoff + jitter)}ms (attempt ${attempt}/${maxRetries})`);
      await new Promise((r) => setTimeout(r, backoff + jitter));
      continue;
    }
  }

  throw lastErr ?? new Error("Unknown error after retries");
}

// ---- Transcribe chunk (updated) ----
export async function transcribeChunk(payload: AudioChunkPayload): Promise<GeminiTranscript> {
  const sizeKB = Math.round(payload.base64.length / 1024);
  console.log(`[Gemini] Processing chunk #${payload.chunkIndex}, size: ${sizeKB}KB`);

  if (!GEMINI_KEYS.length && !process.env.GEMINI_API_KEY) {
    return {
      text: `[Chunk #${payload.chunkIndex} - API key not configured]`,
      model: "offline",
    };
  }

  if (sizeKB > CHUNK_MAX_KB) {
    console.warn(
      `[Gemini] Warning: chunk size ${sizeKB}KB exceeds recommended ${CHUNK_MAX_KB}KB. Consider re-chunking to avoid 500 errors.`
    );
  }

  if (!checkRateLimit()) {
    return {
      text: `[Chunk #${payload.chunkIndex} - rate limit reached, try later]`,
      model: "rate-limited",
    };
  }

  try {
    const out = await withRetriesAndKeyRotation(async (client: any) => {
      if (!client) throw new Error("gemini client could not be created");
      const modelName = await chooseBestModel(client);
      console.log(`[Gemini] Using model: ${modelName} for chunk #${payload.chunkIndex}`);
      const model = client.getGenerativeModel({ model: modelName });

      const response = await model.generateContent({
        contents: [
          {
            role: "user",
            parts: [
              {
                text: "Transcribe this audio in English only. Return only the spoken words in English. Do not translate, just transcribe what is said in English.",
              },
              {
                inlineData: {
                  mimeType: payload.mimeType ?? "audio/webm",
                  data: payload.base64,
                },
              },
            ],
          },
        ],
        generationConfig: {
          maxOutputTokens: 200,
          temperature: 0.1,
        },
      });

      const text = response.response.text()?.trim() || "";
      console.log(`[Gemini] ✓ Success with ${modelName}: ${text.substring(0, 50)}...`);
      return { text, model: modelName };
    }, 3);

    return out;
  } catch (error: any) {
    const meta = isQuotaOrRateLimitError(error);
    if (meta.isQuota || meta.isRateLimit) {
      console.log(
        `[Gemini] ✗ Transcription failed (quota/rate-limit) for chunk #${payload.chunkIndex}: ${meta.message}`
      );
      return {
        text: `[Chunk #${payload.chunkIndex} - rate-limited or quota exceeded]`,
        model: "rate-limited",
      };
    }
    console.log(`[Gemini] ✗ Transcription failed for chunk #${payload.chunkIndex}: ${error?.message ?? error}`);
    return {
      text: `[Chunk #${payload.chunkIndex} - transcription unavailable]`,
      model: "error",
    };
  }
}

// ---- Summarize transcript (uses same improvements) ----
export async function summarizeTranscript(
  transcript: string,
  meta: { durationSeconds?: number; sessionTitle: string }
) {
  console.log(`[Gemini] Generating summary for: ${meta.sessionTitle}`);

  if (!transcript || transcript.length < 10) {
    return `Recording Summary\n\nTitle: ${meta.sessionTitle}\nDuration: ${meta.durationSeconds || 0} seconds\n\nStatus: Recording completed.`;
  }

  if (!checkRateLimit()) {
    return `Recording Summary\n\nTitle: ${meta.sessionTitle}\nDuration: ${meta.durationSeconds || 0} seconds\n\nStatus: Recording completed.\nNote: Rate limit reached, summary unavailable.`;
  }

  try {
    const out = await withRetriesAndKeyRotation(async (client: any) => {
      if (!client) throw new Error("gemini client could not be created");
      const modelName = await chooseBestModel(client);
      console.log(`[Gemini] Using model for summary: ${modelName}`);
      const model = client.getGenerativeModel({ model: modelName });

      const response = await model.generateContent({
        contents: [
          {
            role: "user",
            parts: [
              {
                text: `Provide a brief 2-3 sentence summary of this recording. Be concise.\n\nTranscript:\n${transcript.substring(0, 2000)}`,
              },
            ],
          },
        ],
        generationConfig: {
          maxOutputTokens: 100,
          temperature: 0.3,
        },
      });

      return response.response.text()?.trim() || "";
    }, 3);

    console.log(`[Gemini] ✓ Summary generated`);
    return out;
  } catch (error: any) {
    const errorMeta = isQuotaOrRateLimitError(error);
    console.log(`[Gemini] ✗ Summary failed: ${errorMeta.message ?? error?.message ?? error}`);
    return `Recording Summary\n\nTitle: ${meta.sessionTitle}\nDuration: ${meta.durationSeconds || 0} seconds\n\nTranscript captured but AI summary unavailable.`;
  }
}

// ---- Generate SOAP/Clinical Note ----
export async function generateSOAPNote(
  transcript: string,
  meta: { patientInfo?: string; sessionTitle?: string } = {}
) {
  console.log(`[Gemini] Generating SOAP note for: ${meta.sessionTitle || "Clinical Session"}`);

  if (!transcript || transcript.trim().length === 0) {
    return `SOAP Note\n\nNo transcript available for clinical note generation.`;
  }

  if (!checkRateLimit()) {
    return `SOAP Note\n\nRate limit reached. Please try again later.`;
  }

  const cleaned = transcript.replace(/\s+\n/g, "\n").replace(/[ \t]+/g, " ").trim();

  const prompt = `You are a medical documentation assistant. Generate a professional SOAP note based on the following clinical conversation transcript.

SOAP Format:
- S (Subjective): Patient's complaints, symptoms, and history in their own words
- O (Objective): Observable findings, vital signs, examination results mentioned
- A (Assessment): Clinical impression, diagnosis, or differential diagnosis
- P (Plan): Treatment plan, medications, follow-up, patient education

Transcript:
${cleaned.substring(0, 10000)}

CRITICAL FORMATTING INSTRUCTIONS:
1. DO NOT use markdown formatting (no **, *, #, etc.)
2. Use plain text only with clear section headers
3. Use simple dashes (-) for bullet points if needed
4. Extract only information explicitly mentioned in the transcript
5. Use medical terminology appropriately
6. If information for a section is not available, write "(Not documented in transcript)"
7. Be concise and professional
8. Include relevant quotes from patient when appropriate

Example format:
SOAP NOTE

SUBJECTIVE:
Patient reports...

OBJECTIVE:
Vital signs...

ASSESSMENT:
Clinical impression...

PLAN:
Treatment plan...

Generate the SOAP note now in plain text format:`;

  try {
    const out = await withRetriesAndKeyRotation(async (client: any) => {
      if (!client) throw new Error("gemini client could not be created");
      const modelName = await chooseBestModel(client);
      console.log(`[Gemini] Using model for SOAP note: ${modelName}`);
      const model = client.getGenerativeModel({ model: modelName });

      const response = await model.generateContent({
        contents: [
          {
            role: "user",
            parts: [{ text: prompt }],
          },
        ],
        generationConfig: {
          maxOutputTokens: 600,
          temperature: 0.2,
        },
      });

      let text = response.response.text()?.trim() || "";
      
      // Clean up any markdown formatting that might slip through
      text = text
        .replace(/\*\*\*/g, '')  // Remove bold+italic
        .replace(/\*\*/g, '')    // Remove bold
        .replace(/\*/g, '')      // Remove italic/asterisks
        .replace(/#{1,6}\s/g, '') // Remove markdown headers
        .replace(/`{1,3}/g, '')  // Remove code blocks
        .replace(/^\s*[-*+]\s/gm, '- '); // Normalize bullet points
      
      return text;
    }, 3);

    console.log(`[Gemini] ✓ SOAP note generated`);
    return out;
  } catch (error: any) {
    const errorMeta = isQuotaOrRateLimitError(error);
    console.log(`[Gemini] ✗ SOAP note generation failed: ${errorMeta.message ?? error?.message ?? error}`);
    return `SOAP Note\n\nGeneration failed. Please try again later.`;
  }
}

// ---- Generate a detailed report from a transcript ----
export async function generateDetailedReport(
  transcript: string,
  meta: { sessionTitle: string; durationSeconds?: number; includeFullTranscript?: boolean } = {
    sessionTitle: "Untitled",
    includeFullTranscript: false,
  }
) {
  if (!transcript || transcript.trim().length === 0) {
    return `Detailed Report\n\nTitle: ${meta.sessionTitle}\nDuration: ${meta.durationSeconds || 0} seconds\n\nNo transcript text available.`;
  }

  // Lightweight cleanup
  const cleaned = transcript.replace(/\s+\n/g, "\n").replace(/[ \t]+/g, " ").trim();

  // Detect timestamps (simple patterns)
  const hasTimestamps = /\b\d{1,2}:\d{2}:\d{2}\b|\[\d{1,2}:\d{2}:\d{2}\]|\b\d{1,2}:\d{2}\b/.test(cleaned);

  const promptIntro = `You are a careful assistant that creates a factual, concise, well-structured meeting/report document based ONLY on the transcript provided.
Do NOT invent facts or assign actions to people unless their names appear in the transcript. If something is not present, explicitly mark it as "(not mentioned)". Keep the report professional and organized.`;

  const prompt = `${promptIntro}

Transcript (cleaned):
${cleaned.substring(0, 50_000)}

INSTRUCTIONS:
1) Title: use provided session title or infer a short one-line title.
2) Short summary: 2-3 factual sentences.
3) Key points: 5-8 bullet points with the most important statements or conclusions.
4) Action items: list items, include owner if mentioned, otherwise use "(owner not mentioned)". Format: - Action — owner — due date (if mentioned).
5) Entities: list people, organizations, products, or places mentioned.
6) Timeline/Timestamps: ${
    hasTimestamps
      ? "Transcript contains timestamps — split into ~1-3 minute buckets and give 1-2 bullets per bucket summarizing content."
      : "No timestamps detected — skip timeline section."
  }
7) Sentiment/Tone: one-line assessment (based only on transcript).
8) Word count and duration summary.
9) Append Full Transcript only if includeFullTranscript=true.

Return the report as plain text with clear headings. Do not add any content not present in the transcript.`;

  try {
    const out = await withRetriesAndKeyRotation(async (client: any) => {
      if (!client) throw new Error("gemini client could not be created");
      const modelName = await chooseBestModel(client);
      const model = client.getGenerativeModel({ model: modelName });

      const response = await model.generateContent({
        contents: [
          {
            role: "user",
            parts: [{ text: prompt }],
          },
        ],
        generationConfig: {
          maxOutputTokens: 800,
          temperature: 0.0,
        },
      });

      return response.response.text()?.trim() || "";
    }, 3);

    if (meta.includeFullTranscript) {
      return `${out}\n\n--- Full Transcript ---\n${cleaned}`;
    }
    return out;
  } catch (err: any) {
    console.error("[Gemini] generateDetailedReport failed:", err?.message ?? err);
    return `Detailed Report\n\nTitle: ${meta.sessionTitle}\nDuration: ${meta.durationSeconds || 0} seconds\n\nReport generation failed (AI unavailable).`;
  }
}
