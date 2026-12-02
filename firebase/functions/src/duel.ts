// v0.3.6 दोस्तों के साथ लाइव मैच (duel/{a}_{b}) — शुद्ध फ़ैसले (टेस्ट योग्य; Firestore/FCM index.ts में)।
// • नया न्योता (state 'invite', नया seed) → b को data-only, high-priority push ("स्वीकार करें" बटन ऐप बनाता है)।
// • b ने स्वीकार किया (invite → accepted) → a अभी भी कमरे में ("मैं हूँ" 15 s के अंदर, इसी मैच का) हो तो
//   startAt = सर्वर-समय + 4 s, state 'live'; नहीं तो मैच वहीं बंद (state 'done', why 'left', gone = a) — कोई जीत/हार नहीं।
// ऐप का हिसाब (app/lib/cloud/live_logic.dart) इन्हीं संख्याओं पर चलता है।
export const INVITE_MS = 120_000;
export const START_LEAD_MS = 4_000;
export const GONE_MS = 15_000;

export interface Duel {
  a: string;
  b: string;
  an?: string;
  title?: string;
  n?: number;
  seed: number;
  state: string;
  /** सर्वर-समय (ms) */
  at?: number;
  startAt?: number;
}

export interface Presence {
  g?: number;
  /** सर्वर-समय (ms) */
  seen?: number;
}

/** इस लिखावट पर क्या करें */
export function duelAction(before: Duel | undefined, after: Duel | undefined): 'push' | 'start' | 'none' {
  if (!after) return 'none';
  if (after.state === 'invite' && (!before || before.state !== 'invite' || before.seed !== after.seed)) return 'push';
  if (after.state === 'accepted' && before?.state === 'invite' && after.startAt == null) return 'start';
  return 'none';
}

/** न्योते के बचे ms (push का ttl और सूचना कब हटे) — 0 = समय पूरा, भेजें नहीं */
export function inviteLeft(d: Duel, nowMs: number): number {
  if (d.at == null) return INVITE_MS;
  return Math.max(0, Math.min(INVITE_MS, d.at + INVITE_MS - nowMs));
}

export type StartWrite = { state: 'live'; startAt: number } | { state: 'done'; why: 'left'; gone: string };

/** स्वीकार के बाद (transaction के अंदर ताज़ा डेटा से) — null = कुछ नहीं (पहले से शुरू/बंद) */
export function startDecision(d: Duel, pA: Presence | undefined, nowMs: number): StartWrite | null {
  if (d.state !== 'accepted' || d.startAt != null) return null;
  const here = pA != null && pA.g === d.seed && pA.seen != null && nowMs - pA.seen <= GONE_MS;
  if (!here) return { state: 'done', why: 'left', gone: d.a };
  return { state: 'live', startAt: nowMs + START_LEAD_MS };
}
