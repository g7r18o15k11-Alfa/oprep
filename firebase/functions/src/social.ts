// v0.3.7 — न्योते/ग्रुप-संदेश की सूचना के शुद्ध फ़ैसले (टेस्ट योग्य; Firestore/FCM index.ts में)।
// • Coin Loot / साथ-पढ़ाई का न्योता: नया बना, या भेजने वाले ने "फिर याद दिलाएँ" दबाया (उसी दस्तावेज़ का `at` बदला) → push।
// • स्टडी ग्रुप का नया संदेश: लिखने वाले को छोड़कर हर सदस्य को (एक ग्रुप = एक सूचना, नई पुरानी को बदलती है)।

/** न्योता-दस्तावेज़ की इस लिखावट पर push भेजें? (at = सर्वर-समय ms) */
export function inviteShouldPush(before: { at?: number } | undefined, after: { at?: number } | undefined): boolean {
  if (!after) return false; // मिटाया
  if (!before) return true; // नया
  return after.at != null && before.at !== after.at; // "फिर याद दिलाएँ"
}

/** किसे सूचना: ग्रुप के सदस्य, लेखक को छोड़कर (अधिकतम 10; 'deleted' नहीं) */
export function groupMsgTargets(members: unknown, author: string): string[] {
  if (!Array.isArray(members)) return [];
  const out: string[] = [];
  for (const m of members) {
    if (typeof m !== 'string' || m === author || m === 'deleted' || out.includes(m)) continue;
    out.push(m);
    if (out.length >= 10) break;
  }
  return out;
}

/** संदेश का छोटा अंश (सूचना में; ऐप पहले ही फ़ोन नंबर/लिंक छिपा चुका होता है) */
export function excerpt(text: unknown, max = 80): string {
  const s = typeof text === 'string' ? text.replace(/\s+/g, ' ').trim() : '';
  return s.length > max ? `${s.slice(0, max - 1)}…` : s;
}
