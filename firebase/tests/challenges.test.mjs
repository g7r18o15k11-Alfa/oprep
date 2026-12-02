// v0.3.3: चुनौती (challenges/{a}_{b}_{0|1|2}) — सिर्फ़ आपसी मित्र; a बनाए, b स्वीकार/मना/अपना नतीजा; सेट कभी नहीं बदलता;
// दोनों ही पढ़ें; 48 घंटे; दिशा में 3 खाने। और: दोस्ती का निवेदन + चुनौती का निशान (friends.ch)।
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, query, where, serverTimestamp, Timestamp } from 'firebase/firestore';

let env;
const A = 'alice', B = 'bob', C = 'chandan';
const ago = (min) => Timestamp.fromMillis(Date.now() - min * 60000);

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
    await setDoc(doc(f, 'friends', a, 'list', b), { status: status === 'ok' ? 'ok' : 'out', username: 'x', at: ago(5) });
    await setDoc(doc(f, 'friends', b, 'list', a), { status: status === 'ok' ? 'ok' : 'in', username: 'y', at: ago(5) });
  });
}
const res = (o = {}) => ({ score: 85, correct: 7, ms: 60000, ...o });
const mcq = (o = {}) => ({
  a: A, b: B, an: 'alice', bn: 'bob', kind: 'mcq', title: 'मौर्य साम्राज्य', exam: 'sipahi', ref: 'history-1-2', att: 'ch-123',
  seed: 123, n: 10, ids: Array.from({ length: 10 }, (_, i) => `history|sipahi-q-${i}`), state: 'open', ar: res(), at: serverTimestamp(), ...o,
});
const math = (o = {}) => {
  const { ids, ...m } = mcq({ kind: 'math', title: 'गुणा · लेवल 1', ref: 'mr.mul.0', ...o });
  return { ...m, items: Array.from({ length: m.n }, (_, i) => ({ p: `${i} × 7 = ?`, o: ['1', '2', '3', '4'], a: 1 })) };
};
const cid = (s = 0, a = A, b = B) => `${a}_${b}_${s}`;
async function seeded(state = 'open', o = {}) {
  await seed((f) => setDoc(doc(f, 'challenges', cid()), { ...mcq(), state, at: ago(10), ...o }));
}

describe('चुनौती बनाना (सिर्फ़ a, सिर्फ़ आपसी मित्र)', () => {
  test('मित्र को MCQ और गणित — तीनों खाने; चौथा id नहीं', async () => {
    await users(); await friends(A, B);
    await assertSucceeds(setDoc(doc(db(A), 'challenges', cid(0)), mcq()));
    await assertSucceeds(setDoc(doc(db(A), 'challenges', cid(1)), math()));
    await assertSucceeds(setDoc(doc(db(A), 'challenges', cid(2)), mcq({ seed: 9 })));
    await assertFails(setDoc(doc(db(A), 'challenges', cid(3)), mcq()));
    await assertFails(setDoc(doc(db(A), 'challenges', 'random-id'), mcq()));
  });
  test('खाना भरा हो तो फिर से नहीं बना सकते (create = नया ही)', async () => {
    await users(); await friends(A, B);
    await assertSucceeds(setDoc(doc(db(A), 'challenges', cid(0)), mcq()));
    await assertFails(setDoc(doc(db(A), 'challenges', cid(0)), mcq({ seed: 5 })));
  });
  test('ग़ैर-मित्र / आधा-मित्र (निवेदन माना नहीं) / बिना login — नहीं', async () => {
    await users(); await friends(A, C, 'pending');
    await assertFails(setDoc(doc(db(A), 'challenges', cid(0, A, C)), mcq({ b: C, bn: 'chandan' })));
    await assertFails(setDoc(doc(db(A), 'challenges', cid(0)), mcq()));
    await assertFails(setDoc(doc(db(null), 'challenges', cid(0)), mcq()));
  });
  test('दूसरे के नाम से नहीं (a = मैं, an = मेरा username), ख़ुद को नहीं', async () => {
    await users(); await friends(A, B);
    await assertFails(setDoc(doc(db(B), 'challenges', cid(0)), mcq()));
    await assertFails(setDoc(doc(db(A), 'challenges', cid(0)), mcq({ an: 'topper' })));
    await assertFails(setDoc(doc(db(A), 'challenges', cid(0, A, A)), mcq({ b: A })));
  });
  test('आकार: अंक सीमा में, गिनती मेल खाए, नकली समय नहीं, पहले से नतीजा नहीं, ग़लत प्रकार नहीं', async () => {
    await users(); await friends(A, B);
    const bad = [
      mcq({ ar: res({ score: 9999 }) }), mcq({ ar: res({ correct: 11 }) }), mcq({ ar: res({ ms: 100 }) }), mcq({ ar: res({ extra: 1 }) }),
      mcq({ n: 9 }), mcq({ n: 2, ids: ['a|1', 'a|2'] }), mcq({ n: 25, ids: Array.from({ length: 25 }, (_, i) => `a|${i}`) }),
      mcq({ at: ago(60) }), mcq({ state: 'done' }), mcq({ br: res() }), mcq({ kind: 'mock' }), mcq({ mockScore: 120 }),
      mcq({ title: '' }), mcq({ seed: 'x' }), { ...math(), ids: ['a|1'] },
    ];
    for (const d of bad) await assertFails(setDoc(doc(db(A), 'challenges', cid(0)), d));
    await assertSucceeds(setDoc(doc(db(A), 'challenges', cid(0)), mcq()));
  });
});

describe('पढ़ना — सिर्फ़ दोनों', () => {
  test('a और b पढ़ें; तीसरा/बिना login नहीं; अपनी सूची (a== या b==) हाँ, पूरी सूची नहीं', async () => {
    await seeded();
    await assertSucceeds(getDoc(doc(db(A), 'challenges', cid())));
    await assertSucceeds(getDoc(doc(db(B), 'challenges', cid())));
    await assertFails(getDoc(doc(db(C), 'challenges', cid())));
    await assertFails(getDoc(doc(db(null), 'challenges', cid())));
    await assertSucceeds(getDocs(query(collection(db(A), 'challenges'), where('a', '==', A))));
    await assertSucceeds(getDocs(query(collection(db(B), 'challenges'), where('b', '==', B))));
    await assertFails(getDocs(query(collection(db(C), 'challenges'), where('a', '==', A))));
    await assertFails(getDocs(collection(db(A), 'challenges')));
  });
});

describe('b: स्वीकार / मना / नतीजा', () => {
  test('स्वीकार (सर्वर-समय), फिर अपना नतीजा एक ही बार', async () => {
    await friends(A, B); await seeded();
    await assertSucceeds(updateDoc(doc(db(B), 'challenges', cid()), { state: 'playing', acceptedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db(B), 'challenges', cid()), { state: 'done', br: res({ score: 90 }), doneAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { br: res({ score: 150 }), doneAt: serverTimestamp() }));
  });
  test('सीधे नतीजा (बिना अलग स्वीकार) भी ठीक', async () => {
    await friends(A, B); await seeded();
    await assertSucceeds(updateDoc(doc(db(B), 'challenges', cid()), { state: 'done', br: res(), doneAt: serverTimestamp() }));
  });
  test('a या तीसरा स्वीकार/नतीजा नहीं लिख सकता; a अपना अंक नहीं बदल सकता', async () => {
    await friends(A, B); await seeded();
    await assertFails(updateDoc(doc(db(A), 'challenges', cid()), { state: 'playing', acceptedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'challenges', cid()), { state: 'done', br: res(), doneAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'challenges', cid()), { ar: res({ score: 150 }) }));
    await assertFails(updateDoc(doc(db(C), 'challenges', cid()), { state: 'declined', doneAt: serverTimestamp() }));
  });
  test('सेट कभी नहीं बदलता (seed/ids/items/att/n/ar) — b भी नहीं', async () => {
    await friends(A, B); await seeded();
    for (const ch of [{ seed: 1 }, { ids: ['x|1'] }, { att: 'ch-1' }, { n: 3 }, { ar: res({ score: 0 }) }, { title: 'आसान' }]) {
      await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'playing', acceptedAt: serverTimestamp(), ...ch }));
    }
  });
  test('नतीजे की सीमाएँ: अंक/सही/समय सही दायरे में; नकली doneAt नहीं', async () => {
    await friends(A, B); await seeded();
    for (const r of [res({ score: 151 }), res({ correct: 11 }), res({ ms: 10 }), res({ ms: 4000000 }), { score: 10 }]) {
      await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'done', br: r, doneAt: serverTimestamp() }));
    }
    await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'done', br: res(), doneAt: ago(1) }));
  });
  test('मना करना; मना के बाद नतीजा नहीं', async () => {
    await friends(A, B); await seeded();
    await assertSucceeds(updateDoc(doc(db(B), 'challenges', cid()), { state: 'declined', doneAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'done', br: res(), doneAt: serverTimestamp() }));
  });
  test('48 घंटे बाद स्वीकार नहीं; 49 घंटे बाद नतीजा नहीं', async () => {
    await friends(A, B);
    await seeded('open', { at: ago(48 * 60 + 5) });
    await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'playing', acceptedAt: serverTimestamp() }));
    await seed((f) => setDoc(doc(f, 'challenges', cid()), { ...mcq(), state: 'playing', at: ago(49 * 60 + 5) }));
    await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'done', br: res(), doneAt: serverTimestamp() }));
  });
  test('दोस्ती ख़त्म → स्वीकार/नतीजा नहीं', async () => {
    await seeded();
    await assertFails(updateDoc(doc(db(B), 'challenges', cid()), { state: 'playing', acceptedAt: serverTimestamp() }));
  });
});

describe('हटाना', () => {
  test('a वापस ले, b साफ़ करे (खाता मिटाने के लिए भी); तीसरा नहीं', async () => {
    await seeded();
    await assertFails(deleteDoc(doc(db(C), 'challenges', cid())));
    await assertSucceeds(deleteDoc(doc(db(A), 'challenges', cid())));
    await seeded('done', { br: res() });
    await assertSucceeds(deleteDoc(doc(db(B), 'challenges', cid())));
  });
});

describe('दोस्ती का निवेदन + चुनौती (friends.ch)', () => {
  test('ch: true के साथ निवेदन; ch का प्रकार bool ही', async () => {
    const t = serverTimestamp();
    await assertSucceeds(setDoc(doc(db(A), 'friends', A, 'list', C), { status: 'out', username: 'chandan', at: t, ch: true }));
    await assertSucceeds(setDoc(doc(db(A), 'friends', C, 'list', A), { status: 'in', username: 'alice', at: t, ch: true }));
    await assertFails(setDoc(doc(db(B), 'friends', B, 'list', C), { status: 'out', username: 'chandan', at: t, ch: 'yes' }));
    await assertFails(setDoc(doc(db(B), 'friends', B, 'list', C), { status: 'out', username: 'chandan', at: t, score: 5 }));
  });
});
