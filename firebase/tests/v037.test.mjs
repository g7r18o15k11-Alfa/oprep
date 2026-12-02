// v0.3.7: production में दिखी "सर्वर ने अनुमति नहीं दी" — ऐप के असली क्रम (पहले पढ़ना, फिर लिखना) के साथ, पुराने (v0.3.0–v0.3.5)
// ढाँचे के डेटा पर। साथ में: Coin Loot (कोई भी खिलाड़ी शुरू करे, 4 वाले कमरे में 2 भी), "फिर याद दिलाएँ", "अभी क्या हो रहा"
// (ticker), दोस्तों वाली फ़ोटो।
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, query, where, orderBy, limit, serverTimestamp, Timestamp, writeBatch, Bytes,
} from 'firebase/firestore';

let env, oldEnv;
const A = 'alice', B = 'bob', C = 'chandan';
const MID = `${A}_${B}`;
const ago = (sec) => Timestamp.fromMillis(Date.now() - sec * 1000);
const later = (sec) => Timestamp.fromMillis(Date.now() + sec * 1000);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-oprep',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 },
  });
  // director के फ़ोन पर जो चल रहे थे — v0.3.6 के नियम (production में deployed)
  oldEnv = await initializeTestEnvironment({
    projectId: 'demo-oprep-v036',
    firestore: { rules: readFileSync(new URL('../../challenge_audit/OPrep-firestore-rules-v0.3.6.txt', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 },
  });
});
after(async () => { await env.cleanup(); await oldEnv.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); await oldEnv.clearFirestore(); });

const db = (uid, e = env) => e.authenticatedContext(uid).firestore();
const seed = (fn, e = env) => e.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));

/** v0.3.0–v0.3.5 के फ़ोन जैसा पुराना डेटा: users (v0.3.0 के खाने), मित्र-कड़ी (v0.3.3 का ch: true), पुरानी challenges/ */
async function oldShapes(e = env) {
  await seed(async (f) => {
    for (const [u, n] of [[A, 'alice'], [B, 'bob'], [C, 'chandan']]) {
      await setDoc(doc(f, 'usernames', n), { uid: u });
      await setDoc(doc(f, 'users', u), { username: n, earnedCoins: 900, dayCoins: 0, dayStart: ago(90000), coinsAt: ago(90000), updatedAt: ago(90000) });
    }
    await setDoc(doc(f, 'friends', A, 'list', B), { status: 'ok', username: 'bob', at: ago(86400 * 9), ch: true });
    await setDoc(doc(f, 'friends', B, 'list', A), { status: 'ok', username: 'alice', at: ago(86400 * 9), ch: true });
    await setDoc(doc(f, 'challenges', `${A}_${B}_0`), { a: A, b: B, an: 'alice', bn: 'bob', kind: 'mcq', title: 'x', seed: 1, n: 3, state: 'done', at: ago(86400 * 5) });
  }, e);
}
const invite = (o = {}) => ({
  a: A, b: B, an: 'alice', bn: 'bob', kind: 'mcq', title: 'इतिहास', sub: '', exam: 'sipahi', ref: 'history', att: 'lv-77',
  seed: 77, n: 10, ids: Array.from({ length: 10 }, (_, i) => `history|sipahi-q-${i}`), state: 'invite', at: serverTimestamp(), ...o,
});

/** ऐप (live_service.dart send) का असली क्रम */
async function appSend(e = env, d = invite()) {
  const f = db(A, e);
  await setDoc(doc(f, 'clock', A), { t: serverTimestamp() }); // घड़ी-मिलान
  await getDoc(doc(f, 'clock', A));
  const old = await getDoc(doc(f, 'duel', MID)); // "पिछला मैच है?"
  if (old.exists()) {
    const ps = [...(await getDocs(collection(f, 'duel', MID, 'ans'))).docs, ...(await getDocs(collection(f, 'duel', MID, 'p'))).docs];
    if (ps.length) {
      const b = writeBatch(f);
      for (const x of ps) b.delete(x.ref);
      await b.commit();
    }
  }
  const b = writeBatch(f);
  b.set(doc(f, 'duel', MID), d);
  b.set(doc(f, 'duel', MID, 'p', A), { g: d.seed, seen: serverTimestamp() });
  await b.commit();
}

describe('लाइव चैलेंज — production की ग़लती (मूल कारण)', () => {
  test('v0.3.6 नियम: पहली बार भेजते समय "पिछला मैच है?" पढ़ना ही मना (न-मौजूद दस्तावेज़) — यही "सर्वर ने अनुमति नहीं दी"', async () => {
    await oldShapes(oldEnv);
    await assertFails(getDoc(doc(db(A, oldEnv), 'duel', MID)));
    await assertFails(appSend(oldEnv));
    // बिना पढ़े लिखना पुराने नियमों पर भी ठीक था — इसलिए emulator tests (सीधे setDoc) पास होते रहे
    const fo = db(A, oldEnv);
    const b = writeBatch(fo);
    b.set(doc(fo, 'duel', MID), invite());
    b.set(doc(fo, 'duel', MID, 'p', A), { g: 77, seen: serverTimestamp() });
    await assertSucceeds(b.commit());
  });

  test('v0.3.7 नियम: वही क्रम, पुराने ढाँचे के डेटा पर — भेजना, दोस्त का स्वीकार, फिर से भेजना', async () => {
    await oldShapes();
    await assertSucceeds(getDoc(doc(db(A), 'duel', MID))); // न-मौजूद पढ़ना = null
    await assertSucceeds(appSend());
    // दोस्त: listener (where b == मैं) और स्वीकार + "मैं हूँ"
    await assertSucceeds(getDocs(query(collection(db(B), 'duel'), where('b', '==', B), limit(20))));
    const fb = db(B);
    const acc = writeBatch(fb);
    acc.update(doc(fb, 'duel', MID), { state: 'accepted', acceptedAt: serverTimestamp() });
    acc.set(doc(fb, 'duel', MID, 'p', B), { g: 77, seen: serverTimestamp() });
    await assertSucceeds(acc.commit());
    // मैच ख़त्म → फिर से भेजना (पुराने p/ans साफ़ करके)
    await seed((f) => updateDoc(doc(f, 'duel', MID), { state: 'done', why: 'left', gone: B, endAt: ago(1) }));
    await assertSucceeds(appSend(env, invite({ seed: 78 })));
  });

  test('दूसरा छात्र: मौजूद मैच नहीं पढ़ सकता; न-मौजूद पढ़ने से कुछ पता नहीं चलता', async () => {
    await oldShapes();
    await assertSucceeds(appSend());
    await assertFails(getDoc(doc(db(C), 'duel', MID)));
    await assertSucceeds(getDoc(doc(db(C), 'duel', `${C}_${A}`)));
  });
});

describe('Coin Loot v0.3.7 — कोई भी खिलाड़ी शुरू करे, 4 वाले कमरे में 2 भी', () => {
  const R = 'r1', CODE = 'K7Q2ZP';
  async function room(players, { size = 4, ready = true, teams = ['A', 'B', 'A', 'B'] } = {}) {
    await oldShapes();
    const e = later(3 * 3600);
    await seed(async (f) => {
      await setDoc(doc(f, 'loot', R), {
        host: A, code: CODE, mode: 'qa', size, entry: 20, nq: 10, exam: 'sipahi', subj: 'mix', sname: 'मिश्रित',
        players, pot: 20 * players.length, state: 'lobby', createdAt: ago(60), exp: e,
      });
      for (const [i, u] of players.entries()) {
        await setDoc(doc(f, 'loot', R, 'lootP', u), { name: u, team: teams[i], paid: 20, ready, seen: ago(5), exp: e });
      }
    });
  }
  const start = (u) => updateDoc(doc(db(u), 'loot', R), { state: 'live', startAt: serverTimestamp() });

  test('4 वाले कमरे में 2 (1 बनाम 1): host नहीं, दोस्त ने शुरू किया', async () => {
    await room([A, B]);
    await assertSucceeds(start(B));
  });
  test('3 खिलाड़ी / एक ही टीम / कोई तैयार नहीं / बाहरी — नहीं', async () => {
    await room([A, B, C]);
    await assertFails(start(A));
    await env.clearFirestore();
    await room([A, B], { teams: ['A', 'A'] });
    await assertFails(start(A));
    await env.clearFirestore();
    await room([A, B], { ready: false });
    await assertFails(start(A));
    await assertSucceeds(updateDoc(doc(db(A), 'loot', R, 'lootP', A), { ready: true })); // आते ही तैयार (ऐप ख़ुद)
    await assertSucceeds(updateDoc(doc(db(B), 'loot', R, 'lootP', B), { ready: true }));
    await assertFails(start(C));
    await assertSucceeds(start(A));
  });
  test('"फिर याद दिलाएँ": वही भेजने वाला, नया समय, 20 सेकंड में एक बार', async () => {
    await room([A]);
    const inv = (at) => ({ from: A, name: 'alice', code: CODE, mode: 'qa', entry: 20, exp: later(3600), at });
    await assertSucceeds(setDoc(doc(db(A), 'lootInv', B, 'list', R), inv(serverTimestamp())));
    await assertFails(setDoc(doc(db(A), 'lootInv', B, 'list', R), inv(serverTimestamp()))); // तुरंत दोबारा नहीं
    await seed((f) => updateDoc(doc(f, 'lootInv', B, 'list', R), { at: ago(25) }));
    await assertSucceeds(setDoc(doc(db(A), 'lootInv', B, 'list', R), inv(serverTimestamp())));
    await assertFails(setDoc(doc(db(C), 'lootInv', B, 'list', R), { ...inv(serverTimestamp()), from: C })); // कोई और नहीं
  });
});

describe('"अभी क्या हो रहा" (ticker) — username से, अपना ही, 5 मिनट में एक', () => {
  const ev = (o = {}) => ({ uid: A, a: 'alice', k: 'grp', b: 'bob', exam: 'sipahi', at: serverTimestamp(), ...o });
  test('अपना, अपने username से; दूसरे के नाम/id से नहीं; 5 मिनट से पहले बदलना नहीं', async () => {
    await oldShapes();
    await assertFails(setDoc(doc(db(A), 'ticker', `${A}_grp`), ev({ a: 'topper' })));
    await assertFails(setDoc(doc(db(A), 'ticker', `${B}_grp`), ev()));
    await assertFails(setDoc(doc(db(A), 'ticker', `${A}_loot`), ev())); // id ≠ k
    await assertFails(setDoc(doc(db(A), 'ticker', `${A}_hack`), ev({ k: 'hack' })));
    await assertFails(setDoc(doc(db(A), 'ticker', `${A}_grp`), ev({ name: 'असली नाम' })));
    await assertSucceeds(setDoc(doc(db(A), 'ticker', `${A}_grp`), ev()));
    await assertFails(setDoc(doc(db(A), 'ticker', `${A}_grp`), ev()));
    await seed((f) => updateDoc(doc(f, 'ticker', `${A}_grp`), { at: ago(301) }));
    const { b: _b, ...noName } = ev(); // दूसरे ने नाम छिपाया हो तो b के बिना
    await assertSucceeds(setDoc(doc(db(A), 'ticker', `${A}_grp`), noName));
  });
  test('सब login छात्र नई घटनाएँ पढ़ें (orderBy at); मिटाना सिर्फ़ अपना', async () => {
    await oldShapes();
    await assertSucceeds(setDoc(doc(db(A), 'ticker', `${A}_fr`), ev({ k: 'fr' })));
    await assertSucceeds(getDocs(query(collection(db(C), 'ticker'), orderBy('at', 'desc'), limit(8))));
    await assertFails(deleteDoc(doc(db(C), 'ticker', `${A}_fr`)));
    await assertSucceeds(deleteDoc(doc(db(A), 'ticker', `${A}_fr`)));
    await assertSucceeds(deleteDoc(doc(db(A), 'ticker', `${A}_win`))); // न-मौजूद भी (purge)
  });
});

describe('दोस्तों वाली फ़ोटो — सिर्फ़ ख़ुद और आपसी मित्र', () => {
  const jpg = (n) => Bytes.fromUint8Array(new Uint8Array(n).fill(7));
  test('अपनी फ़ोटो लगाना/हटाना; 60 KB से बड़ी नहीं; दूसरे की नहीं', async () => {
    await oldShapes();
    await assertFails(setDoc(doc(db(A), 'photo', A), { b: jpg(61441), at: serverTimestamp() }));
    await assertFails(setDoc(doc(db(A), 'photo', B), { b: jpg(100), at: serverTimestamp() }));
    await assertFails(setDoc(doc(db(A), 'photo', A), { b: jpg(100), at: serverTimestamp(), public: true }));
    await assertSucceeds(setDoc(doc(db(A), 'photo', A), { b: jpg(61440), at: serverTimestamp() }));
    await assertFails(deleteDoc(doc(db(B), 'photo', A)));
    await assertSucceeds(deleteDoc(doc(db(A), 'photo', A)));
  });
  test('पढ़ना: ख़ुद, आपसी मित्र — हाँ; अनजान/आधा-मित्र/सूची — नहीं', async () => {
    await oldShapes();
    await seed(async (f) => {
      await setDoc(doc(f, 'photo', A), { b: jpg(100), at: ago(10) });
      await setDoc(doc(f, 'friends', A, 'list', C), { status: 'out', username: 'chandan', at: ago(10) });
      await setDoc(doc(f, 'friends', C, 'list', A), { status: 'in', username: 'alice', at: ago(10) });
    });
    await assertSucceeds(getDoc(doc(db(A), 'photo', A)));
    await assertSucceeds(getDoc(doc(db(B), 'photo', A)));
    await assertFails(getDoc(doc(db(C), 'photo', A)));
    await assertFails(getDoc(doc(db('stranger'), 'photo', A)));
    await assertFails(getDocs(collection(db(B), 'photo')));
  });
});
