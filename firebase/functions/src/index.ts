// OPrep — ऐप बंद होने पर भी सूचना (FCM)। Blaze plan चालू होने के बाद deploy करें (../DEPLOY.md)।
// ऐप बिना इनके भी पूरा चलता है (खुला/पीछे ज़िंदा रहने पर Firestore listeners से फ़ोन की सूचना)।
// • token: users/{uid}/private/push {t: [tokens], lang, off: [बंद प्रकार]} — ऐप login के बाद लिखता है, logout/खाता मिटाने
//   पर हटाता है। बेकार token यहीं से हटते हैं।
// • tag = ऐप की listener वाली सूचना का ही tag, इसलिए फ़ोन पर एक ही सूचना दिखती है।
// • निजता: सूचना में सिर्फ़ username और खेल/टॉपिक का नाम — कोई अंक, असली नाम या फ़ोन नंबर नहीं। Analytics नहीं।
import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { setGlobalOptions } from 'firebase-functions/v2';
import { onDocumentCreated, onDocumentUpdated, onDocumentWritten } from 'firebase-functions/v2/firestore';
import { Duel, duelAction, inviteLeft, Presence, startDecision } from './duel';
import { excerpt, groupMsgTargets, inviteShouldPush } from './social';
import { acceptLabel, Kind, text, typeOf } from './text';

initializeApp();
// Firestore asia-south1 (मुंबई) — trigger भी वहीं; कम संसाधन (Blaze के मुफ़्त हिस्से में रहें)
setGlobalOptions({ region: 'asia-south1', memory: '256MiB', maxInstances: 5 });

const db = () => getFirestore();
const ms = (t: unknown) => (t instanceof Timestamp ? t.toMillis() : '');
const msOrUndef = (t: unknown) => (t instanceof Timestamp ? t.toMillis() : undefined);

/** उपयोगकर्ता के token (उसका प्रकार बंद हो तो कोई नहीं) */
async function tokensFor(uid: string, kind: Kind): Promise<{ tokens: string[]; lang: string | undefined; ref: FirebaseFirestore.DocumentReference }> {
  const ref = db().doc(`users/${uid}/private/push`);
  const d = (await ref.get()).data() ?? {};
  const tokens: string[] = Array.isArray(d.t) ? d.t.filter((x: unknown) => typeof x === 'string').slice(0, 10) : [];
  const off = Array.isArray(d.off) && d.off.includes(typeOf(kind));
  return { tokens: off ? [] : tokens, lang: d.lang, ref };
}

async function dropDead(ref: FirebaseFirestore.DocumentReference, tokens: string[], res: { responses: { success: boolean; error?: { code: string } }[] }) {
  const dead = res.responses
    .map((r, i) => (!r.success && ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token'].includes(r.error?.code ?? '') ? tokens[i] : null))
    .filter((x): x is string => x != null);
  if (dead.length) await ref.set({ t: FieldValue.arrayRemove(...dead) }, { merge: true });
}

/** एक छात्र को सूचना (उसका प्रकार बंद हो या token न हो = कुछ नहीं)। [data] = सूचना छूने पर ऐप को इशारा */
export async function notify(uid: string, kind: Kind, args: Record<string, string>, tag: string, data?: Record<string, string>): Promise<number> {
  const { tokens, lang, ref } = await tokensFor(uid, kind);
  if (tokens.length === 0) return 0;
  const [title, body] = text(kind, lang, args);
  const res = await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    ...(data ? { data } : {}),
    android: { priority: 'high', notification: { channelId: `oprep_${typeOf(kind)}`, tag, icon: 'ic_stat_oprep' } },
  });
  await dropDead(ref, tokens, res);
  return res.successCount;
}

// ---------------------------------------------------------------- v0.3.6 दोस्तों के साथ लाइव मैच (duel/{a}_{b})
// (पुराने v0.3.3 challengeCreated/challengeUpdated हटाए गए — 48 घंटे वाला "बाद में खेलें" अब नहीं)

/** लाइव चैलेंज: data-only, high-priority — ऐप (LiveInviteReceiver) "स्वीकार करें" बटन वाली सूचना बनाता है; 2 मिनट बाद बेकार */
export async function notifyLive(uid: string, mid: string, d: Duel, nowMs: number): Promise<number> {
  const left = inviteLeft(d, nowMs);
  if (left <= 0) return 0;
  const { tokens, lang, ref } = await tokensFor(uid, 'live');
  if (tokens.length === 0) return 0;
  const [title, body] = text('live', lang, { u: d.an ?? '', t: d.title ?? '', n: String(d.n ?? '') });
  const res = await getMessaging().sendEachForMulticast({
    tokens,
    data: { oprep: 'live', mid, tag: `lv:${mid}:${d.at ?? ''}`, title, body, accept: acceptLabel(lang), left: String(left) },
    android: { priority: 'high', ttl: left },
  });
  await dropDead(ref, tokens, res);
  return res.successCount;
}

function duelOf(x: FirebaseFirestore.DocumentData | undefined): Duel | undefined {
  if (!x) return undefined;
  return {
    a: String(x.a ?? ''), b: String(x.b ?? ''), an: String(x.an ?? ''), title: String(x.title ?? ''), n: Number(x.n ?? 0),
    seed: Number(x.seed ?? 0), state: String(x.state ?? ''), at: msOrUndef(x.at), startAt: msOrUndef(x.startAt),
  };
}

export const duelWritten = onDocumentWritten('duel/{mid}', async (e) => {
  const mid = e.params.mid;
  const before = duelOf(e.data?.before.data());
  const after = duelOf(e.data?.after.data());
  const act = duelAction(before, after);
  if (act === 'push') {
    await notifyLive(after!.b, mid, after!, Date.now());
  } else if (act === 'start') {
    // सर्वर-घड़ी पर शुरुआत: transaction (फ़ोन का fallback पहले लिख चुका हो तो कुछ नहीं)
    const ref = db().doc(`duel/${mid}`);
    await db().runTransaction(async (tx) => {
      const cur = duelOf((await tx.get(ref)).data());
      if (!cur) return;
      const p = (await tx.get(db().doc(`duel/${mid}/p/${cur.a}`))).data();
      const pa: Presence | undefined = p ? { g: Number(p.g), seen: msOrUndef(p.seen) } : undefined;
      const now = Timestamp.now().toMillis();
      const w = startDecision(cur, pa, now);
      if (!w) return;
      if (w.state === 'live') tx.update(ref, { state: 'live', startAt: Timestamp.fromMillis(w.startAt) });
      else tx.update(ref, { state: 'done', why: 'left', gone: w.gone, endAt: FieldValue.serverTimestamp() });
    });
  }
});

// ---------------------------------------------------------------- दोस्ती
// friends/{uid}/list/{other}: uid को 'in' मिला = नया निवेदन; uid का 'out' → 'ok' = दूसरे ने मान लिया
export const friendCreated = onDocumentCreated('friends/{uid}/list/{other}', async (e) => {
  const f = e.data?.data();
  if (!f || f.status !== 'in') return;
  await notify(e.params.uid, f.ch === true ? 'fr_ch' : 'fr_new', { u: f.username }, `fr:${e.params.other}:in:${ms(f.at)}`);
});

export const friendUpdated = onDocumentUpdated('friends/{uid}/list/{other}', async (e) => {
  const before = e.data?.before.data();
  const f = e.data?.after.data();
  if (!before || !f || before.status !== 'out' || f.status !== 'ok') return;
  await notify(e.params.uid, 'fr_ok', { u: f.username }, `fr:${e.params.other}:ok`);
});

// ---------------------------------------------------------------- न्योते
// v0.3.7: onDocumentWritten — नया न्योता या "फिर याद दिलाएँ" (at बदला) दोनों पर push (पहले सिर्फ़ नया बनने पर)।
// trigger का प्रकार (created → written) Firebase में उसी नाम पर नहीं बदलता — इसलिए नए नाम (…W); पुराने togetherInvite/lootInvite deploy पर हटते हैं।
const atOf = (x: FirebaseFirestore.DocumentData | undefined) => (x ? { at: msOrUndef(x.at) } : undefined);

export const togetherInviteW = onDocumentWritten('togetherInv/{uid}/list/{gid}', async (e) => {
  const before = e.data?.before.data();
  const i = e.data?.after.data();
  if (!i || !inviteShouldPush(atOf(before), atOf(i))) return;
  await notify(e.params.uid, 'together', { u: i.name, t: i.topic }, `tg:${e.params.gid}`, { open: 'together', gid: e.params.gid });
});

export const lootInviteW = onDocumentWritten('lootInv/{uid}/list/{rid}', async (e) => {
  const before = e.data?.before.data();
  const i = e.data?.after.data();
  if (!i || !inviteShouldPush(atOf(before), atOf(i))) return;
  await notify(e.params.uid, 'loot', { u: i.name }, `loot:${e.params.rid}`, { open: 'loot', code: String(i.code ?? '') });
});

// स्टडी ग्रुप: किसी को members में जोड़ा गया (मेज़बान ख़ुद नहीं)
export const groupMembers = onDocumentUpdated('groups/{gid}', async (e) => {
  const before = e.data?.before.data();
  const g = e.data?.after.data();
  if (!before || !g) return;
  const old = new Set<string>(before.members ?? []);
  const added = ((g.members ?? []) as string[]).filter((m) => !old.has(m) && m !== g.host);
  for (const m of added) await notify(m, 'group', { g: g.name }, `gr:${e.params.gid}`);
});

// v0.3.7 स्टडी ग्रुप का नया संदेश → लेखक को छोड़कर हर सदस्य (ऐप बंद हो तब; खुला हो तो ऐप का अपना पत्ता/घंटी)
export const groupMessage = onDocumentCreated('groups/{gid}/messages/{mid}', async (e) => {
  const m = e.data?.data();
  if (!m || typeof m.uid !== 'string') return;
  const g = (await db().doc(`groups/${e.params.gid}`).get()).data();
  if (!g) return;
  const to = groupMsgTargets(g.members, m.uid);
  const args = { u: String(m.name ?? ''), g: String(g.name ?? ''), t: excerpt(m.text) };
  for (const uid of to) await notify(uid, 'group_msg', args, `gm:${e.params.gid}`, { open: 'group', gid: e.params.gid });
});

// छात्र की नई रिपोर्ट → संचालक (mods/{uid}; नियम वहाँ केवल निदेशक के खाते को लिखने देते हैं)। नाम या संदेश सूचना में नहीं।
export const reportCreated = onDocumentCreated('reports/{id}', async (e) => {
  const r = e.data?.data();
  if (!r) return;
  const why: Record<string, string> = { abuse: 'गाली या बुरी भाषा', harass: 'परेशान करना', photo: 'ग़लत फ़ोटो', fake: 'नकली खाता' };
  const mods = await db().collection('mods').limit(5).get();
  for (const m of mods.docs) await notify(m.id, 'report', { t: why[String(r.why ?? '')] ?? 'छूकर देखें' }, `rp:${e.params.id}`, { open: 'mod' });
});
