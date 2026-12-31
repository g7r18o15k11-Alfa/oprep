// v0.3.2: मित्र की "अभी क्या पढ़ रहा" (friendStatus) — सिर्फ़ आपसी मित्र; साथ-पढ़ाई (together) और उसका न्योता।
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, serverTimestamp, Timestamp, writeBatch } from 'firebase/firestore';

let env;
const A = 'alice', B = 'bob', C = 'chandan';
const ago = (min) => Timestamp.fromMillis(Date.now() - min * 60000);
const later = (min) => Timestamp.fromMillis(Date.now() + min * 60000);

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
const fs = (over = {}) => ({ subj: 'इतिहास', subjE: 'History', studying: true, todayMin: 80, day: '2026-12-02', streak: 5, tg: '', tgMin: 0, lastActive: serverTimestamp(), ...over });

async function friends(a, b, status = 'ok') {
  await seed(async (f) => {
    await setDoc(doc(f, 'friends', a, 'list', b), { status: status === 'ok' ? 'ok' : 'out', username: 'b', at: ago(5) });
    await setDoc(doc(f, 'friends', b, 'list', a), { status: status === 'ok' ? 'ok' : 'in', username: 'a', at: ago(5) });
  });
}
async function group(gid, members) {
  await seed(async (f) => {
    await setDoc(doc(f, 'groups', gid), { name: 'साथ', host: members[0], exam: 'sipahi', members, topic: '', code: 'ABC234', createdAt: ago(10) });
  });
}

describe('friendStatus — सिर्फ़ आपसी मित्र', () => {
  test('मालिक लिखे; आकार सही; कोई अंक-फ़ील्ड नहीं', async () => {
    await assertSucceeds(setDoc(doc(db(A), 'friendStatus', A), fs()));
    await assertFails(setDoc(doc(db(B), 'friendStatus', A), fs()));
    await assertFails(setDoc(doc(db(C), 'friendStatus', C), fs({ score: 88 })));
    await assertFails(setDoc(doc(db(C), 'friendStatus', C), fs({ todayMin: 5000 })));
    await assertFails(setDoc(doc(db(C), 'friendStatus', C), fs({ lastActive: ago(1) })));
  });
  test('पढ़ना: ख़ुद + आपसी मित्र हाँ; अनजान / आधा-मित्र (न्योता भेजा, माना नहीं) / बिना login नहीं; सूची कभी नहीं', async () => {
    await seed((f) => setDoc(doc(f, 'friendStatus', A), { ...fs(), lastActive: ago(2) }));
    await friends(A, B, 'ok');
    await friends(A, C, 'pending');
    await assertSucceeds(getDoc(doc(db(A), 'friendStatus', A)));
    await assertSucceeds(getDoc(doc(db(B), 'friendStatus', A)));
    await assertFails(getDoc(doc(db(C), 'friendStatus', A)));
    await assertFails(getDoc(doc(db('stranger'), 'friendStatus', A)));
    await assertFails(getDoc(doc(db(null), 'friendStatus', A)));
    await assertFails(getDocs(collection(db(B), 'friendStatus')));
  });
  test('मित्रता हटते ही पढ़ना बंद', async () => {
    await seed((f) => setDoc(doc(f, 'friendStatus', A), { ...fs(), lastActive: ago(2) }));
    await friends(A, B, 'ok');
    await assertSucceeds(getDoc(doc(db(B), 'friendStatus', A)));
    await assertSucceeds(deleteDoc(doc(db(B), 'friends', A, 'list', B)));
    await assertFails(getDoc(doc(db(B), 'friendStatus', A)));
  });
  test('ताल: एक मिनट में एक से ज़्यादा बदलाव नहीं', async () => {
    await seed((f) => setDoc(doc(f, 'friendStatus', A), { ...fs(), lastActive: ago(0.2) }));
    await assertFails(setDoc(doc(db(A), 'friendStatus', A), fs()));
    await seed((f) => setDoc(doc(f, 'friendStatus', A), { ...fs(), lastActive: ago(4) }));
    await assertSucceeds(setDoc(doc(db(A), 'friendStatus', A), fs({ subj: '' })));
  });
});

describe('साथ पढ़ाई — न्योता और सत्र', () => {
  const inv = (over = {}) => ({ from: A, name: 'alice_01', topic: 'मौर्य साम्राज्य', topicId: 'history-1-2', exam: 'sipahi', exp: later(120), at: serverTimestamp(), ...over });
  const ses = (over = {}) => ({ host: A, guest: B, topic: 'मौर्य साम्राज्य', topicId: 'history-1-2', exam: 'sipahi', state: 'invited', at: serverTimestamp(), ...over });

  test('न्योता: सिर्फ़ आपसी मित्र, दोनों ग्रुप में; पाने वाला पढ़े/मिटाए', async () => {
    await friends(A, B, 'ok');
    await group('g1', [A, B]);
    await assertSucceeds(setDoc(doc(db(A), 'togetherInv', B, 'list', 'g1'), inv()));
    await assertSucceeds(getDoc(doc(db(B), 'togetherInv', B, 'list', 'g1')));
    await assertFails(getDoc(doc(db(C), 'togetherInv', B, 'list', 'g1')));
    await assertSucceeds(deleteDoc(doc(db(B), 'togetherInv', B, 'list', 'g1')));
    // मित्र नहीं
    await group('g2', [A, C]);
    await assertFails(setDoc(doc(db(A), 'togetherInv', C, 'list', 'g2'), inv()));
    // किसी और के नाम से
    await assertFails(setDoc(doc(db(A), 'togetherInv', B, 'list', 'g1'), inv({ from: C })));
    // बहुत लंबी अवधि
    await assertFails(setDoc(doc(db(A), 'togetherInv', B, 'list', 'g1'), inv({ exp: later(600) })));
  });

  test('सत्र: सदस्य बनाए; मेहमान स्वीकारे; कोई भी ख़त्म करे; बाहर वाला कुछ नहीं', async () => {
    await friends(A, B, 'ok');
    await group('g1', [A, B]);
    await assertFails(setDoc(doc(db(C), 'groups', 'g1', 'together', 's'), ses({ host: C })));
    await assertFails(setDoc(doc(db(A), 'groups', 'g1', 'together', 's'), ses({ guest: C })));
    await assertSucceeds(setDoc(doc(db(A), 'groups', 'g1', 'together', 's'), ses()));
    await assertFails(getDoc(doc(db(C), 'groups', 'g1', 'together', 's')));
    await assertSucceeds(getDoc(doc(db(B), 'groups', 'g1', 'together', 's')));
    await assertFails(updateDoc(doc(db(B), 'groups', 'g1', 'together', 's'), { state: 'live', liveAt: serverTimestamp(), topic: 'x' }));
    await assertSucceeds(updateDoc(doc(db(B), 'groups', 'g1', 'together', 's'), { state: 'live', liveAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(C), 'groups', 'g1', 'together', 's'), { state: 'done', endAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db(B), 'groups', 'g1', 'together', 's'), { state: 'done', endAt: serverTimestamp() }));
  });

  test('एक batch में सत्र + न्योता (ऐप जैसा)', async () => {
    await friends(A, B, 'ok');
    await group('g1', [A, B]);
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'groups', 'g1', 'together', 's'), ses());
    b.set(doc(f, 'togetherInv', B, 'list', 'g1'), inv());
    await assertSucceeds(b.commit());
  });
});

describe('सार्वजनिक प्रोफ़ाइल: बिल्ले और लगातार दिन (v0.3.2 प्रोफ़ाइल-कार्ड)', () => {
  const base = (over = {}) => ({
    username: 'alice_01', district: 'Kishanganj', state: 'BR', exams: ['sipahi'], level: 2, equipped: [],
    earnedCoins: 100, dayCoins: 0, dayStart: serverTimestamp(), coinsAt: serverTimestamp(), achievements: ['first_step', 'streak_3'],
    streak: 6, updatedAt: serverTimestamp(), ...over,
  });
  async function reserve(f) { await setDoc(doc(f, 'usernames', 'alice_01'), { uid: A }); }
  test('streak (0–5000) और ≤30 बिल्ले मान्य; ग़लत मान/निजी खाने नहीं', async () => {
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'alice_01'), { uid: A });
    b.set(doc(f, 'users', A), base());
    await assertSucceeds(b.commit());
    await assertFails(updateDoc(doc(db(A), 'users', A), { streak: 6000, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'users', A), { streak: 'x', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'users', A), { achievements: Array.from({ length: 31 }, (_, i) => `b${i}`), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'users', A), { mockScore: 88, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'users', A), { dob: '2005-06-15', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db(A), 'users', A), { streak: 7, achievements: ['first_step'], updatedAt: serverTimestamp() }));
    // कोई भी login वाला पढ़ सकता है (सार्वजनिक प्रोफ़ाइल)
    await assertSucceeds(getDoc(doc(db(B), 'users', A)));
    void reserve;
  });
});

describe('username बदलना ("मेरी प्रोफ़ाइल", v0.3.2) — एक batch: नया आरक्षित, प्रोफ़ाइल, पुराना छोड़ें', () => {
  const prof = (u) => ({
    username: u, district: 'Kishanganj', state: 'BR', exams: ['sipahi'], level: 2, equipped: [],
    earnedCoins: 100, dayCoins: 0, dayStart: serverTimestamp(), coinsAt: serverTimestamp(), updatedAt: serverTimestamp(),
  });
  async function account() {
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'alice_01'), { uid: A });
    b.set(doc(f, 'users', A), prof('alice_01'));
    await assertSucceeds(b.commit());
  }
  test('अपना नया नाम: हाँ; पुराना नाम दूसरे के लिए ख़ाली', async () => {
    await account();
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'alice_2026'), { uid: A });
    b.update(doc(f, 'users', A), { username: 'alice_2026', updatedAt: serverTimestamp() });
    b.delete(doc(f, 'usernames', 'alice_01'));
    await assertSucceeds(b.commit());
    await assertSucceeds(setDoc(doc(db(B), 'usernames', 'alice_01'), { uid: B }));
  });
  test('दूसरे का नाम / बिना आरक्षण के नाम / दूसरे का पुराना नाम मिटाना: नहीं', async () => {
    await account();
    await seed((f) => setDoc(doc(f, 'usernames', 'bob_x'), { uid: B }));
    await assertFails(updateDoc(doc(db(A), 'users', A), { username: 'bob_x', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(A), 'users', A), { username: 'nobody_1', updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(db(A), 'usernames', 'bob_x')));
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'bob_x'), { uid: A }); // पहले से = update = मना
    b.update(doc(f, 'users', A), { username: 'bob_x', updatedAt: serverTimestamp() });
    await assertFails(b.commit());
  });
});

describe('मित्रता — केवल अपने आयु-वर्ग में (minor फ़ील्ड)', () => {
  const user = (uid, minor) => seed((f) => setDoc(doc(f, 'users', uid), minor === undefined ? { username: uid } : { username: uid, minor }));
  const req = (a, b) => setDoc(doc(db(a), 'friends', a, 'list', b), { status: 'out', username: b, at: serverTimestamp() });
  test('नाबालिग ↔ नाबालिग और वयस्क ↔ वयस्क (फ़ील्ड न हो = वयस्क) ठीक', async () => {
    await user(A, true); await user(B, true); await user(C); await user('dev');
    await assertSucceeds(req(A, B));
    await assertSucceeds(req(C, 'dev'));
  });
  test('नाबालिग ↔ वयस्क रद्द, दोनों दिशाओं में', async () => {
    await user(A, true); await user(C);
    await assertFails(req(A, C));
    await assertFails(req(C, A));
    await assertFails(setDoc(doc(db(C), 'friends', A, 'list', C), { status: 'in', username: 'c', at: serverTimestamp() }));
  });
});
