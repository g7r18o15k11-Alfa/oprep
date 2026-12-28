// शिक्षक मोड "मेरा ग्रुप": सीटें, सहमति, 18+, और शिक्षक को केवल अपने दिए काम का नतीजा
import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, collection, query, where, serverTimestamp, Timestamp, writeBatch, increment, arrayUnion } from 'firebase/firestore';

// ऐप का proAccount() और भुगतान-सर्वर, दोनों यही निशान बनाते हैं
const mark = (u) => createHash('sha256').update('oprep-acct|' + u).digest('hex').slice(0, 32);

let env;
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-oprep', firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 } });
});
after(async () => { await env.cleanup(); });
const db = (u) => env.authenticatedContext(u).firestore();
const seed = (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));
const day = 86400000, soon = () => Timestamp.fromMillis(Date.now() + day);
const T = 'teach', T2 = 'teach2', B = 'b1';

// जो काम असल में सर्वर करेगा: परख या ख़रीदा पैक लिखना
const plan = (u = T, over = {}) => seed((f) => setDoc(doc(f, 'tutors', mark(u)), { cap: 3, kids: 3, until: Timestamp.fromMillis(Date.now() + 3 * day), ...over }));
const past = () => Timestamp.fromMillis(Date.now() - 1000);
const mkBatch = async (u = T, bid = B, code = 'ABC123', tname = 'राजेश सर') => {
  const f = db(u), w = writeBatch(f);
  if (!(await getDoc(doc(f, 'tutorSeats', mark(u)))).exists()) w.set(doc(f, 'tutorSeats', mark(u)), { own: u, n: 0, ever: [], last: [] });
  w.set(doc(f, 'batches', bid), { owner: u, tname, name: 'शाम का बैच', exam: 'sipahi', code, open: true, ban: [], createdAt: serverTimestamp() });
  w.set(doc(f, 'batchCodes', code), { bid, owner: u, name: 'शाम का बैच', tname, exam: 'sipahi' });
  return w.commit();
};
const join = (u, { bid = B, code = 'ABC123', owner = T, ok = true, count = true } = {}) => {
  const f = db(u), w = writeBatch(f);
  w.set(doc(f, 'batches', bid, 'members', u), { name: u, ok, code, at: serverTimestamp(), r: {} });
  if (count) w.update(doc(f, 'tutorSeats', mark(owner)), { n: increment(1), ever: arrayUnion(u), last: [bid, u] });
  return w.commit();
};
const out = (by, u, { bid = B, owner = T, count = true } = {}) => {
  const f = db(by), w = writeBatch(f);
  w.delete(doc(f, 'batches', bid, 'members', u));
  if (count) w.update(doc(f, 'tutorSeats', mark(owner)), { n: increment(-1), last: [bid, u] });
  return w.commit();
};
const task = (by = T, tid = 't1', over = {}) => setDoc(doc(db(by), 'batches', B, 'tasks', tid), { kind: 'mcq', title: 'संधि', exam: 'sipahi', ref: 'hin-1-1', n: 10, due: soon(), at: serverTimestamp(), ...over });
const result = (u, tid = 't1', over = {}) => updateDoc(doc(db(u), 'batches', B, 'members', u), { [`r.${tid}`]: { s: 7, n: 10, sec: 300, w: ['q1', 'q2'], at: serverTimestamp(), ...over }, last: tid });

beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (f) => {
    for (const u of [T, T2, 's1', 's2', 's3', 's4']) await setDoc(doc(f, 'users', u), { username: u, minor: false });
    for (const u of [T, T2]) await setDoc(doc(f, 'tutors', mark(u)), { cap: 3, kids: 3, until: Timestamp.fromMillis(Date.now() + 3 * day) });
    for (const u of ['s1', 's2', 's3', 's4', 'kid', 'nodob', T2]) await setDoc(doc(f, 'proUsers', mark(u)), { until: soon() });
    await setDoc(doc(f, 'users', 'kid'), { username: 'kid', minor: true });
    await setDoc(doc(f, 'users', 'nodob'), { username: 'nodob' });
  });
});

test('ग्रुप → न्योता → सहमति → काम → नतीजा, पूरा रास्ता', async () => {
  await assertSucceeds(mkBatch());
  assert((await assertSucceeds(getDoc(doc(db('s1'), 'batchCodes', 'ABC123')))).data().bid === B);
  await assertFails(getDoc(doc(db('s1'), 'batches', B)));
  await assertSucceeds(join('s1'));
  await assertSucceeds(task());
  await assertSucceeds(getDocs(collection(db('s1'), 'batches', B, 'tasks')));
  await assertSucceeds(result('s1'));
  const r = await assertSucceeds(getDocs(collection(db(T), 'batches', B, 'members')));
  assert(r.docs[0].data().r.t1.s === 7);
  await assertSucceeds(getDocs(query(collection(db(T), 'batches'), where('owner', '==', T))));
});
function assert(x) { if (!x) throw new Error('assert'); }

test('बिना हाँ, ग़लत कोड, 18 से कम, उम्र अज्ञात, बिना गिनती: नहीं जुड़ता', async () => {
  await mkBatch();
  await assertFails(join('s1', { ok: false }));
  await assertFails(join('s1', { code: 'XXXXXX' }));
  await assertFails(join('kid'));
  await assertFails(join('nodob'));
  await assertFails(join('s1', { count: false }));
  await assertFails(updateDoc(doc(db('s1'), 'tutorSeats', mark(T)), { n: increment(1), ever: arrayUnion('s1'), last: [B, 's1'] }));
  await assertFails(updateDoc(doc(db(T), 'tutorSeats', mark(T)), { n: 0, ever: [], last: [] }));
  await assertFails(mkBatch('kid', 'bk', 'KID123'));
});

test('हमेशा मुफ़्त कुछ नहीं: बिना पैक ग्रुप नहीं, मियाद के बाद काम और रिपोर्ट बंद, बच्चे का नतीजा चालू', async () => {
  await seed((f) => deleteDoc(doc(f, 'tutors', mark(T))));
  await assertFails(mkBatch());
  await assertFails(setDoc(doc(db(T), 'tutors', mark(T)), { cap: 3, kids: 3, until: soon() }));
  await plan();
  await mkBatch(); await join('s1'); await task(); await result('s1');
  await assertFails(task(T, 't9', { due: Timestamp.fromMillis(Date.now() + 30 * day) })); // पैक के बाद की तारीख़ वाला काम
  await plan(T, { until: past() });
  await assertFails(task(T, 't2'));
  await assertFails(join('s2'));
  await assertFails(getDocs(collection(db(T), 'batches', B, 'members')));
  await assertFails(updateDoc(doc(db(T), 'batches', B, 'tasks', 't1'), { due: soon() }));
  await assertSucceeds(getDoc(doc(db('s1'), 'batches', B, 'members', 's1')));
  await plan(); // रिचार्ज: वही रिपोर्ट फिर दिखे
  assert((await getDocs(collection(db(T), 'batches', B, 'members'))).size === 1);
});

test('सीटें: सारे ग्रुप मिलाकर; हटाकर नया बच्चा जोड़ने की चाल सीमित', async () => {
  await mkBatch();
  await assertSucceeds(mkBatch(T, 'b2', 'DEF456'));
  for (const s of ['s1', 's2']) await assertSucceeds(join(s));
  await assertSucceeds(join('s3', { bid: 'b2', code: 'DEF456' }));
  await assertFails(join('s4'));
  await out(T, 's1');
  await assertFails(join('s4')); // परख में कुल 3 बच्चे, बारी-बारी से भी नहीं
  for (let i = 0; i < 5; i++) { await assertSucceeds(join('s1')); await out('s1', 's1'); } // शरारत से कोटा ख़त्म नहीं होता
  await plan(T, { cap: 10, kids: 12 });
  await assertSucceeds(join('s4'));
  await seed((f) => updateDoc(doc(f, 'tutorSeats', mark(T)), { ever: ['s2', 's3', 's4', 'a', 'b', 'c', 'd', 'e', 'g', 'h', 'i', 'j'] }));
  await assertFails(join('s1')); // 10 सीट ख़ाली हैं, पर महीने के 12 अलग बच्चे पूरे
  await assertFails(updateDoc(doc(db(T), 'tutorSeats', mark(T)), { ever: [] }));
});

test('निजता: दूसरा शिक्षक, दूसरा बच्चा, और छोड़ने के बाद', async () => {
  await mkBatch(); await mkBatch(T2, 'x', 'ZZZ999');
  await join('s1'); await join('s2'); await task(); await result('s1');
  await assertFails(getDocs(collection(db(T2), 'batches', B, 'members')));
  await assertFails(getDoc(doc(db('s2'), 'batches', B, 'members', 's1')));
  await assertFails(getDocs(collection(db('s2'), 'batches', B, 'members')));
  await assertFails(getDoc(doc(db('s3'), 'batches', B, 'tasks', 't1')));
  await assertFails(getDoc(doc(db(T), 'users', 's1', 'private', 'p')));
  await assertFails(out('s1', 's1', { count: false }));
  await assertSucceeds(out('s1', 's1'));
  assert((await getDocs(collection(db(T), 'batches', B, 'members'))).size === 1);
  assert((await getDoc(doc(db(T), 'tutorSeats', mark(T)))).data().n === 1);
});

test('नतीजा एक बार, सही नाप का, केवल अपना; शिक्षक नहीं बदल सकता', async () => {
  await mkBatch(); await join('s1'); await join('s2'); await task(); await task(T, 't2');
  await assertFails(result('s1', 'nope'));
  await assertFails(result('s1', 't1', { s: 11 }));
  await assertFails(result('s1', 't1', { n: 5, s: 5, w: [] }));
  await assertFails(result('s1', 't1', { w: ['a', 'b', 'c', 'd'] }));
  await assertSucceeds(result('s1'));
  await assertFails(result('s1', 't1', { s: 8 }));
  await assertSucceeds(result('s1', 't2'));
  await assertFails(updateDoc(doc(db('s1'), 'batches', B, 'members', 's1'), { r: {}, last: 't1' }));
  await assertFails(updateDoc(doc(db(T), 'batches', B, 'members', 's1'), { 'r.t1.s': 1 }));
  await assertFails(updateDoc(doc(db('s2'), 'batches', B, 'members', 's1'), { name: 'x' }));
  await assertFails(task('s1', 't3'));
});

test('हटाना, दोबारा न आना, और शिकायत पर रोक', async () => {
  await mkBatch(); await join('s1');
  await assertSucceeds(out(T, 's1'));
  await assertSucceeds(updateDoc(doc(db(T), 'batches', B), { ban: arrayUnion('s1') }));
  await assertFails(join('s1'));
  await assertFails(updateDoc(doc(db(T), 'batches', B), { owner: T2 }));
  await assertFails(deleteDoc(doc(db(T), 'batches', B)));
  await seed((f) => setDoc(doc(f, 'tutors', mark(T)), { cap: 10, kids: 12, until: Timestamp.fromMillis(Date.now() + 3 * day), stop: true }));
  await assertFails(join('s2'));
  await assertFails(task());
  await assertFails(mkBatch(T, 'b3', 'GHI789'));
});

test('दरवाज़ा बंद करने पर लिंक बेकार; ALFA/OPrep के नाम से शिक्षक नहीं', async () => {
  await mkBatch();
  await assertSucceeds(updateDoc(doc(db(T), 'batches', B), { open: false }));
  await assertFails(join('s1'));
  await assertSucceeds(updateDoc(doc(db(T), 'batches', B), { open: true }));
  await assertSucceeds(join('s1'));
  await assertFails(updateDoc(doc(db('s1'), 'batches', B), { open: false }));
  await assertFails(mkBatch(T2, 'z', 'QQQ111', 'ALFA Academy Sir'));
});

test('न्योते में मालिक का नाम झूठा नहीं; चैट का विकल्प केवल शिक्षक बदले', async () => {
  await mkBatch();
  await assertFails(setDoc(doc(db(T2), 'batchCodes', 'AAA111'), { bid: B, owner: T2, name: 'शाम का बैच', tname: 'राजेश सर', exam: 'sipahi' }));
  await join('s1');
  await assertSucceeds(updateDoc(doc(db(T), 'batches', B), { say: 'owner' }));
  await assertFails(updateDoc(doc(db(T), 'batches', B), { say: 'x' }));
  await assertFails(updateDoc(doc(db('s1'), 'batches', B), { say: 'all' }));
});

test('शिक्षक का खाता मिटाना: पैक ख़त्म हो तब भी सदस्य, काम, न्योता और ग्रुप मिटें, पर नतीजे पढ़े न जा सकें', async () => {
  await mkBatch(); await join('s1'); await task(); await result('s1');
  await plan(T, { until: past() });
  await assertFails(getDocs(collection(db(T), 'batches', B, 'members')));
  await assertFails(deleteDoc(doc(db(T), 'batches', B)));
  await assertSucceeds(out(T, 's1'));
  await assertSucceeds(deleteDoc(doc(db(T), 'batches', B, 'tasks', 't1')));
  await assertFails(deleteDoc(doc(db(T2), 'batchCodes', 'ABC123')));
  await assertSucceeds(deleteDoc(doc(db(T), 'batchCodes', 'ABC123')));
  await assertFails(deleteDoc(doc(db(T2), 'batches', B)));
  await assertSucceeds(deleteDoc(doc(db(T), 'batches', B)));
});

test('ट्यूशन में जुड़ने को PRO ज़रूरी: न हो या ख़त्म हो तो मना; फ़ोन ख़ुद नहीं लिख सकता', async () => {
  await mkBatch();
  await seed((f) => deleteDoc(doc(f, 'proUsers', mark('s1'))));
  await seed((f) => setDoc(doc(f, 'proUsers', mark('s2')), { until: past() }));
  await assertFails(join('s1'));
  await assertFails(join('s2'));
  await assertFails(setDoc(doc(db('s1'), 'proUsers', mark('s1')), { until: soon() }));
  await assertFails(updateDoc(doc(db('s2'), 'proUsers', mark('s2')), { until: soon() }));
  await assertFails(getDoc(doc(db('s1'), 'proUsers', mark('s2'))));
  await assertSucceeds(join('s3'));
  // PRO बीच में ख़त्म: पहले से किया काम और उसका नतीजा जमा हो सकता है, नया जुड़ना नहीं
  await task();
  await seed((f) => setDoc(doc(f, 'proUsers', mark('s3')), { until: past() }));
  await assertSucceeds(result('s3'));
});

test('जिस पर रोक लगी है वह न ग्रुप बनाए, न किसी ग्रुप में जुड़े', async () => {
  const ban = (u, until) => seed((f) => setDoc(doc(f, 'bans', u), { until, name: 'x', at: past(), by: 'mod' }));
  await ban(T, soon());
  await assertFails(mkBatch());
  await ban(T, past());
  await assertSucceeds(mkBatch());
  await ban('s1', soon());
  await assertFails(join('s1'));
  await assertSucceeds(join('s2'));
});

test('शिक्षक, ग्रुप और छात्र के नाम में मोबाइल नंबर या लिंक नहीं; आम नाम चलें', async () => {
  const named = (bid, code, name, tname) => {
    const f = db(T), w = writeBatch(f);
    w.set(doc(f, 'tutorSeats', mark(T)), { own: T, n: 0, ever: [], last: [] });
    w.set(doc(f, 'batches', bid), { owner: T, tname, name, exam: 'sipahi', code, open: true, ban: [], createdAt: serverTimestamp() });
    w.set(doc(f, 'batchCodes', code), { bid, owner: T, name, tname, exam: 'sipahi' });
    return w.commit();
  };
  const enter = (u, name) => {
    const f = db(u), w = writeBatch(f);
    w.set(doc(f, 'batches', B, 'members', u), { name, ok: true, code: 'ABC123', at: serverTimestamp(), r: {} });
    w.update(doc(f, 'tutorSeats', mark(T)), { n: increment(1), ever: arrayUnion(u), last: [B, u] });
    return w.commit();
  };
  for (const bad of ['सर 9876543210', '98765 43210', '+919876543210', 'सर ९८७६५४३२१०', 'wa.me/x', 'https://x.in']) {
    await assertFails(named('n1', 'NNN111', bad, 'राजेश सर'));
    await assertFails(named('n1', 'NNN111', 'शाम का बैच', bad));
  }
  const good = ['शाम का बैच', 'SSC GD 2025-26', 'सिपाही बैच 2', '10वीं के बाद 2026', 'Batch A (6:30 - 7:30)', 'BPSC 71वीं 2026', 'गणित १०० दिन', "O'Brien Kumar", 'अमित कु. सिंह'];
  let i = 0;
  for (const g of good) {
    await seed((f) => deleteDoc(doc(f, 'tutorSeats', mark(T))));
    await assertSucceeds(named(`g${i}`, `GGG11${i++}`, g, g));
  }
  await seed((f) => deleteDoc(doc(f, 'tutorSeats', mark(T))));
  await mkBatch();
  await assertFails(enter('s1', 'रवि 9876543210'));
  await assertSucceeds(enter('s1', 'रवि कुमार 2'));
});
