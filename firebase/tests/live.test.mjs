// v0.3.6: दोस्तों के साथ लाइव मैच (duel/{a}_{b}, p/{uid}, ans/{seed}_{i}_{uid}) और घड़ी-मिलान (clock/{uid})।
// a सब चुनता/बनाता; b सिर्फ़ स्वीकार/मना (2 मिनट); शुरुआत सर्वर-समय +2…8 s (दोनों मौजूद); ग़ायब 15 s; ख़ुद छोड़ना; सिर्फ़ आपसी मित्र।
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, query, where, serverTimestamp, Timestamp, writeBatch } from 'firebase/firestore';

let env;
const A = 'alice', B = 'bob', C = 'chandan';
const MID = `${A}_${B}`;
const ago = (sec) => Timestamp.fromMillis(Date.now() - sec * 1000);
const ahead = (sec) => Timestamp.fromMillis(Date.now() + sec * 1000);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-oprep',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 },
  });
});
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

const db = (uid) => (uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore());
const seed = (fn) => env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));

async function users() {
  await seed(async (f) => {
    for (const [u, n] of [[A, 'alice'], [B, 'bob'], [C, 'chandan']]) await setDoc(doc(f, 'users', u), { username: n });
  });
}
async function friends(a, b, status = 'ok') {
  await seed(async (f) => {
    await setDoc(doc(f, 'friends', a, 'list', b), { status: status === 'ok' ? 'ok' : 'out', username: 'x', at: ago(300) });
    await setDoc(doc(f, 'friends', b, 'list', a), { status: status === 'ok' ? 'ok' : 'in', username: 'y', at: ago(300) });
  });
}
const invite = (o = {}) => ({
  a: A, b: B, an: 'alice', bn: 'bob', kind: 'mcq', title: 'इतिहास', sub: '', exam: 'sipahi', ref: 'history', att: 'lv-77',
  seed: 77, n: 10, ids: Array.from({ length: 10 }, (_, i) => `history|sipahi-q-${i}`), state: 'invite', at: serverTimestamp(), ...o,
});
const mathInvite = (o = {}) => {
  const { ids, ...m } = invite({ kind: 'math', title: 'गुणा', ref: 'mr.mul.0', ...o });
  return { ...m, items: Array.from({ length: m.n }, (_, i) => ({ p: `${i} × 7 = ?`, o: ['1', '2', '3', '4'], a: 1 })) };
};
/** a के फ़ोन जैसा: मैच + अपना "मैं हूँ" एक batch में */
function sendBatch(f, d = invite()) {
  const b = writeBatch(f);
  b.set(doc(f, 'duel', MID), d);
  b.set(doc(f, 'duel', MID, 'p', A), { g: d.seed, seen: serverTimestamp() });
  return b.commit();
}
async function seeded(state = 'invite', o = {}, pres = {}) {
  await seed(async (f) => {
    const { at, ...d } = invite();
    await setDoc(doc(f, 'duel', MID), { ...d, state, at: ago(30), ...o });
    if (pres.a !== undefined) await setDoc(doc(f, 'duel', MID, 'p', A), { g: 77, seen: ago(pres.a) });
    if (pres.b !== undefined) await setDoc(doc(f, 'duel', MID, 'p', B), { g: 77, seen: ago(pres.b) });
  });
}

describe('भेजना (सिर्फ़ a, सिर्फ़ आपसी मित्र, doc-id = a_b)', () => {
  test('मित्र को MCQ और गणित का न्योता + अपना "मैं हूँ" एक batch में', async () => {
    await users(); await friends(A, B);
    await assertSucceeds(sendBatch(db(A)));
    await env.clearFirestore(); await users(); await friends(A, B);
    await assertSucceeds(sendBatch(db(A), mathInvite({ n: 20 })));
  });
  test('ग़ैर-मित्र / आधा-मित्र / बिना login / दूसरे के नाम से / ग़लत id — नहीं', async () => {
    await users(); await friends(A, C, 'pending');
    await assertFails(setDoc(doc(db(A), 'duel', `${A}_${C}`), invite({ b: C, bn: 'chandan' })));
    await assertFails(setDoc(doc(db(A), 'duel', MID), invite()));
    await friends(A, B);
    await assertFails(setDoc(doc(db(null), 'duel', MID), invite()));
    await assertFails(setDoc(doc(db(B), 'duel', MID), invite()));
    await assertFails(setDoc(doc(db(A), 'duel', MID), invite({ an: 'topper' })));
    await assertFails(setDoc(doc(db(A), 'duel', `${A}_${B}_x`), invite()));
    await assertFails(setDoc(doc(db(A), 'duel', `${A}_${A}`), invite({ b: A })));
    await assertSucceeds(setDoc(doc(db(A), 'duel', MID), invite()));
  });
  test('आकार: 5…30 प्रश्न, गिनती मेल खाए, नकली समय/स्थिति नहीं, शुरुआत पहले से नहीं, अंक नहीं', async () => {
    await users(); await friends(A, B);
    const bad = [
      invite({ n: 4, ids: ['a|1', 'a|2', 'a|3', 'a|4'] }), invite({ n: 31, ids: Array.from({ length: 31 }, (_, i) => `a|${i}`) }), invite({ n: 9 }),
      invite({ at: ago(60) }), invite({ state: 'live' }), invite({ startAt: ahead(4) }), invite({ score: 100 }), invite({ kind: 'mock' }),
      invite({ title: '' }), invite({ seed: 'x' }), { ...mathInvite(), ids: ['a|1'] },
    ];
    for (const d of bad) await assertFails(setDoc(doc(db(A), 'duel', MID), d));
    await assertSucceeds(setDoc(doc(db(A), 'duel', MID), invite({ n: 30, ids: Array.from({ length: 30 }, (_, i) => `a|${i}`) })));
  });
  test('एक दिशा में एक ही: न्योता खुला हो तो फिर से नहीं; ख़त्म/2 मिनट बाद फिर से (नया seed)', async () => {
    await users(); await friends(A, B);
    await seeded('invite', { at: ago(30) });
    await assertFails(setDoc(doc(db(A), 'duel', MID), invite({ seed: 78 })));
    await seeded('invite', { at: ago(130) });
    await assertSucceeds(setDoc(doc(db(A), 'duel', MID), invite({ seed: 78 })));
    await seeded('done', { at: ago(30) });
    await assertSucceeds(setDoc(doc(db(A), 'duel', MID), invite({ seed: 79 })));
    await seeded('live', { at: ago(60), startAt: ago(50) });
    await assertFails(setDoc(doc(db(A), 'duel', MID), invite({ seed: 80 })));
    await assertFails(setDoc(doc(db(B), 'duel', MID), invite({ seed: 81 }))); // b, a की id पर नहीं
  });
});

describe('पढ़ना — सिर्फ़ दोनों', () => {
  test('a और b; तीसरा/बिना login नहीं; अपनी सूची हाँ, पूरी नहीं', async () => {
    await seeded();
    await assertSucceeds(getDoc(doc(db(A), 'duel', MID)));
    await assertSucceeds(getDoc(doc(db(B), 'duel', MID)));
    await assertFails(getDoc(doc(db(C), 'duel', MID)));
    await assertFails(getDoc(doc(db(null), 'duel', MID)));
    await assertSucceeds(getDocs(query(collection(db(B), 'duel'), where('b', '==', B))));
    await assertSucceeds(getDocs(query(collection(db(A), 'duel'), where('a', '==', A))));
    await assertFails(getDocs(query(collection(db(C), 'duel'), where('b', '==', B))));
    await assertFails(getDocs(collection(db(A), 'duel')));
  });
});

describe('b: एक छुअन में स्वीकार (2 मिनट) / मना; a: वापस / समय पूरा', () => {
  function acceptBatch(f, extra = {}) {
    const b = writeBatch(f);
    b.update(doc(f, 'duel', MID), { state: 'accepted', acceptedAt: serverTimestamp(), ...extra });
    b.set(doc(f, 'duel', MID, 'p', B), { g: 77, seen: serverTimestamp() });
    return b.commit();
  }
  test('स्वीकार: अपने "मैं हूँ" के साथ, 2 मिनट के अंदर, अब भी मित्र', async () => {
    await friends(A, B); await seeded();
    await assertSucceeds(acceptBatch(db(B)));
  });
  test('बिना "मैं हूँ" / 2 मिनट बाद / a ख़ुद / मित्रता टूटी / शुरुआत ख़ुद लिखना — नहीं', async () => {
    await friends(A, B); await seeded();
    await assertFails(updateDoc(doc(db(B), 'duel', MID), { state: 'accepted', acceptedAt: serverTimestamp() }));
    await assertFails(acceptBatch(db(A)));
    await assertFails(acceptBatch(db(B), { startAt: ahead(4) }));
    await seeded('invite', { at: ago(125) });
    await assertFails(acceptBatch(db(B)));
    await env.clearFirestore(); await seeded();
    await assertFails(acceptBatch(db(B))); // मित्र नहीं
  });
  test('मना (b); वापस लेना (a); समय पूरा सिर्फ़ 2 मिनट बाद (a)', async () => {
    await seeded();
    await assertFails(updateDoc(doc(db(A), 'duel', MID), { state: 'declined' }));
    await assertSucceeds(updateDoc(doc(db(B), 'duel', MID), { state: 'declined' }));
    await seeded();
    await assertFails(updateDoc(doc(db(B), 'duel', MID), { state: 'cancelled' }));
    await assertSucceeds(updateDoc(doc(db(A), 'duel', MID), { state: 'cancelled' }));
    await seeded();
    await assertFails(updateDoc(doc(db(A), 'duel', MID), { state: 'expired' }));
    await seeded('invite', { at: ago(121) });
    await assertSucceeds(updateDoc(doc(db(A), 'duel', MID), { state: 'expired' }));
  });
});

describe('शुरुआत का समय (फ़ोन का fallback — सर्वर-समय पर जाँच)', () => {
  test('दोनों मौजूद, startAt = सर्वर +4 s — हाँ; +1 s / +10 s / पहले से शुरू — नहीं', async () => {
    await seeded('accepted', { acceptedAt: ago(4) }, { a: 2, b: 1 });
    await assertFails(updateDoc(doc(db(B), 'duel', MID), { state: 'live', startAt: ahead(1) }));
    await assertFails(updateDoc(doc(db(B), 'duel', MID), { state: 'live', startAt: ahead(10) }));
    await assertFails(updateDoc(doc(db(C), 'duel', MID), { state: 'live', startAt: ahead(4) }));
    await assertSucceeds(updateDoc(doc(db(B), 'duel', MID), { state: 'live', startAt: ahead(4) }));
    await assertFails(updateDoc(doc(db(A), 'duel', MID), { state: 'live', startAt: ahead(5) }));
  });
  test('भेजने वाला 15 s से ग़ायब / पिछले मैच का "मैं हूँ" — नहीं', async () => {
    await seeded('accepted', { acceptedAt: ago(4) }, { a: 20, b: 1 });
    await assertFails(updateDoc(doc(db(B), 'duel', MID), { state: 'live', startAt: ahead(4) }));
    await seeded('accepted', { acceptedAt: ago(4), seed: 99 }, { a: 1, b: 1 });
    await assertFails(updateDoc(doc(db(B), 'duel', MID), { state: 'live', startAt: ahead(4) }));
  });
});

describe('"मैं हूँ" (p/{uid})', () => {
  test('सिर्फ़ अपना, इसी मैच का, सर्वर-समय; 2 s से कम दूरी नहीं; तीसरा नहीं पढ़ सके', async () => {
    await seeded('live', { startAt: ago(10) }, { a: 1, b: 5 });
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'p', A), { g: 77, seen: serverTimestamp() })); // 1 s पहले ही
    await assertSucceeds(setDoc(doc(db(B), 'duel', MID, 'p', B), { g: 77, seen: serverTimestamp() }));
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'p', B), { g: 77, seen: serverTimestamp() }));
    await assertFails(setDoc(doc(db(C), 'duel', MID, 'p', C), { g: 77, seen: serverTimestamp() }));
    await seeded('live', { startAt: ago(10) }, { a: 5 });
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'p', A), { g: 76, seen: serverTimestamp() }));
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'p', A), { g: 77, seen: ago(0) }));
    await assertSucceeds(getDoc(doc(db(B), 'duel', MID, 'p', A)));
    await assertFails(getDoc(doc(db(C), 'duel', MID, 'p', A)));
  });
});

describe('उत्तर (ans/{seed}_{i}_{uid})', () => {
  test('मैच चलते समय, अपना, सर्वर-समय, एक बार; बदल/दूसरे का/ग़लत id/पहले/बाद — नहीं', async () => {
    await seeded('live', { startAt: ago(5) });
    const ok = { uid: A, i: 0, c: 2, g: 77, at: serverTimestamp() };
    await assertSucceeds(setDoc(doc(db(A), 'duel', MID, 'ans', `77_0_${A}`), ok));
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_0_${A}`), { ...ok, c: 1 })); // बदलना नहीं
    await assertFails(setDoc(doc(db(B), 'duel', MID, 'ans', `77_0_${A}`), ok)); // दूसरे का
    await assertFails(setDoc(doc(db(C), 'duel', MID, 'ans', `77_0_${C}`), { ...ok, uid: C }));
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 2 })); // id मेल नहीं
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `76_1_${A}`), { ...ok, i: 1, g: 76 })); // पुराना मैच
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_10_${A}`), { ...ok, i: 10 })); // n से बाहर
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 1, c: 7 }));
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 1, at: ago(0) }));
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 1, score: 15 }));
    await assertSucceeds(setDoc(doc(db(B), 'duel', MID, 'ans', `77_0_${B}`), { ...ok, uid: B }));
    await assertSucceeds(getDoc(doc(db(B), 'duel', MID, 'ans', `77_0_${A}`)));
    await assertFails(getDoc(doc(db(C), 'duel', MID, 'ans', `77_0_${A}`)));
    await seeded('accepted', {});
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 1 })); // अभी शुरू नहीं
    await seeded('live', { startAt: ahead(5) });
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 1 })); // 3-2-1 से पहले
    await seeded('live', { startAt: ago(10 * 25 + 60) });
    await assertFails(setDoc(doc(db(A), 'duel', MID, 'ans', `77_1_${A}`), { ...ok, i: 1 })); // बहुत बाद
  });
});

describe('अंत / ग़ायब (15 s) / छोड़ना', () => {
  test('दूसरे का "मैं हूँ" 15 s से पुराना → जीत लिखें; ताज़ा हो तो नहीं; ख़ुद छोड़ना कभी भी', async () => {
    await seeded('live', { startAt: ago(40) }, { a: 20, b: 1 });
    const left = (gone) => ({ state: 'done', why: 'left', gone, endAt: serverTimestamp() });
    await assertFails(updateDoc(doc(db(A), 'duel', MID), left(B))); // b ताज़ा
    await assertFails(updateDoc(doc(db(C), 'duel', MID), left(A)));
    await assertFails(updateDoc(doc(db(B), 'duel', MID), left(C)));
    await assertSucceeds(updateDoc(doc(db(B), 'duel', MID), left(A)));
    await seeded('live', { startAt: ago(40) }, { a: 1, b: 1 });
    await assertSucceeds(updateDoc(doc(db(A), 'duel', MID), left(A))); // ख़ुद छोड़ा
    await seeded('done', { startAt: ago(40), why: 'end' }, { a: 30, b: 1 });
    await assertFails(updateDoc(doc(db(B), 'duel', MID), left(A))); // ख़त्म के बाद कुछ नहीं बदलता
  });
  test('अंत सिर्फ़ शुरुआत के कुछ देर बाद (कोई पहले "ख़त्म" लिखकर आगे न रहे)', async () => {
    const end = { state: 'done', why: 'end', endAt: serverTimestamp() };
    await seeded('live', { startAt: ago(5) });
    await assertFails(updateDoc(doc(db(A), 'duel', MID), end));
    await seeded('live', { startAt: ago(120) });
    await assertFails(updateDoc(doc(db(A), 'duel', MID), { ...end, gone: B }));
    await assertSucceeds(updateDoc(doc(db(A), 'duel', MID), end));
  });
  test('मिटाना: दोनों में से कोई (दोस्ती ख़त्म / खाता मिटाना); तीसरा नहीं', async () => {
    await seeded('done', {}, { a: 1 });
    await assertFails(deleteDoc(doc(db(C), 'duel', MID)));
    await assertSucceeds(deleteDoc(doc(db(B), 'duel', MID, 'p', A)));
    await assertSucceeds(deleteDoc(doc(db(B), 'duel', MID)));
  });
});

describe('घड़ी-मिलान (clock/{uid})', () => {
  test('सिर्फ़ अपना, t = सर्वर-समय; दूसरे का न पढ़ें, न लिखें', async () => {
    await assertSucceeds(setDoc(doc(db(A), 'clock', A), { t: serverTimestamp() }));
    await assertSucceeds(getDoc(doc(db(A), 'clock', A)));
    await assertSucceeds(setDoc(doc(db(A), 'clock', A), { t: serverTimestamp() }));
    await assertFails(setDoc(doc(db(A), 'clock', A), { t: ago(0) }));
    await assertFails(setDoc(doc(db(A), 'clock', A), { t: serverTimestamp(), x: 1 }));
    await assertFails(setDoc(doc(db(B), 'clock', A), { t: serverTimestamp() }));
    await assertFails(getDoc(doc(db(B), 'clock', A)));
    await assertSucceeds(deleteDoc(doc(db(A), 'clock', A)));
  });
});
