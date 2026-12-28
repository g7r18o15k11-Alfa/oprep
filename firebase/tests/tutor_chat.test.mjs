// शिक्षक-ग्रुप की चैट: batches/{bid}/messages + clock
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, updateDoc, deleteDoc, collection, getDoc, getDocs, query, where, serverTimestamp, Timestamp, writeBatch } from 'firebase/firestore';

const mark = (u) => createHash('sha256').update('oprep-acct|' + u).digest('hex').slice(0, 32);
let env;
const T = 'teacher', S = 'sita', R = 'ravi', X = 'xeno', B = 'b1';
const at = (min) => Timestamp.fromMillis(Date.now() + min * 60000);
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-oprep', firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 } });
});
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });
const db = (uid) => env.authenticatedContext(uid).firestore();
const seed = (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));
const make = ({ say, until = 60, stop = false } = {}) => seed(async (f) => {
  await setDoc(doc(f, 'tutors', mark(T)), { cap: 30, kids: 30, until: at(until), stop });
  for (const u of [S, R]) await setDoc(doc(f, 'proUsers', mark(u)), { until: at(60) });
  await setDoc(doc(f, 'batches', B), { owner: T, tname: 'राजेश सर', name: 'गणित', exam: 'sipahi', code: 'AAAAAA', open: true, ban: [], createdAt: at(-60), ...(say ? { say } : {}) });
  for (const [u, n] of [[S, 'सीता'], [R, 'रवि']]) await setDoc(doc(f, 'batches', B, 'members', u), { name: n, ok: true, code: 'AAAAAA', at: at(-30), r: {} });
});
const NAMES = { [T]: 'राजेश सर', [S]: 'सीता', [R]: 'रवि', [X]: 'x' };
const say = (uid, text, over = {}) => {
  const f = db(uid), b = writeBatch(f);
  b.set(doc(f, 'batches', B, 'clock', uid), { lastMessageAt: serverTimestamp() });
  b.set(doc(collection(f, 'batches', B, 'messages')), { uid, name: NAMES[uid], text, at: serverTimestamp(), ...over });
  return b.commit();
};
const read = (uid) => getDocs(collection(db(uid), 'batches', B, 'messages'));

describe('शिक्षक-ग्रुप की चैट', () => {
  test('शिक्षक और सदस्य लिखें-पढ़ें; बाहरी नहीं; नक़ली नाम, नंबर, जल्दबाज़ी नहीं', async () => {
    await make();
    await assertSucceeds(say(T, 'कल 6 बजे क्लास'));
    await assertSucceeds(say(S, 'जी सर'));
    await assertFails(say(S, 'उसी पल दूसरा'));
    await assertFails(say(X, 'मैं कौन'));
    await assertFails(say(R, 'मैं शिक्षक हूँ', { name: 'राजेश सर' }));
    await assertFails(say(R, 'मुझे 9876543210 पर कॉल करो'));
    await assertFails(setDoc(doc(collection(db(R), 'batches', B, 'messages')), { uid: R, name: 'रवि', text: 'घड़ी के बिना', at: serverTimestamp() }));
    await assertSucceeds(read(R));
    await assertFails(read(X));
  });
  test('"केवल शिक्षक लिखे"', async () => {
    await make({ say: 'owner' });
    await assertFails(say(S, 'मैं भी'));
    await assertSucceeds(say(T, 'सूचना'));
    await assertSucceeds(read(S));
  });
  test('पैक ख़त्म या रोका गया: पढ़ना हाँ, लिखना नहीं', async () => {
    await make({ until: -5 });
    await assertFails(say(T, 'x'));
    await assertFails(say(S, 'x'));
    await assertSucceeds(read(S));
    await assertSucceeds(read(T));
    await make({ stop: true });
    await assertFails(say(T, 'x'));
  });
  test('हटाना: शिक्षक किसी का, छात्र केवल अपना; हटते ही पढ़ना बंद', async () => {
    await make();
    await seed(async (f) => { for (const m of ['m1', 'm2']) await setDoc(doc(f, 'batches', B, 'messages', m), { uid: S, name: 'सीता', text: 'हाय', at: at(-5) }); });
    await assertFails(deleteDoc(doc(db(R), 'batches', B, 'messages', 'm1')));
    await assertFails(updateDoc(doc(db(S), 'batches', B, 'messages', 'm1'), { text: 'बदला' }));
    await assertSucceeds(deleteDoc(doc(db(S), 'batches', B, 'messages', 'm1')));
    await assertSucceeds(deleteDoc(doc(db(T), 'batches', B, 'messages', 'm2')));
    await seed((f) => deleteDoc(doc(f, 'batches', B, 'members', S)));
    await assertFails(read(S));
    await assertFails(say(S, 'वापस'));
  });
  test('छात्र का PRO ख़त्म: पढ़ सकता है, लिख नहीं सकता', async () => {
    await make();
    await seed((f) => setDoc(doc(f, 'proUsers', mark(S)), { until: at(-1) }));
    await assertFails(say(S, 'मैं'));
    await assertSucceeds(read(S));
    await assertSucceeds(say(R, 'जी'));
  });
  test('खाता मिटाना: ग्रुप छोड़ चुका छात्र भी अपने संदेशों से नाम हटा सके', async () => {
    await make();
    await seed(async (f) => { await setDoc(doc(f, 'batches', B, 'messages', 'm1'), { uid: S, name: 'सीता', text: 'हाय', at: at(-5) }); await deleteDoc(doc(f, 'batches', B, 'members', S)); });
    await assertSucceeds(getDocs(query(collection(db(S), 'batches', B, 'messages'), where('uid', '==', S))));
    await assertSucceeds(updateDoc(doc(db(S), 'batches', B, 'messages', 'm1'), { uid: 'deleted', name: '' }));
    await assertSucceeds(deleteDoc(doc(db(S), 'batches', B, 'clock', S)));
  });
  const ban = (uid, min = 60) => seed((f) => setDoc(doc(f, 'bans', uid), { until: at(min), name: 'x', at: at(-1), by: 'mod' }));
  test('रोक: छात्र और शिक्षक दोनों का लिखना बंद, पढ़ना चालू; तारीख़ बीतते ही खुल जाए', async () => {
    await make();
    await ban(S);
    await assertFails(say(S, 'मैं'));
    await assertSucceeds(read(S));
    await assertSucceeds(say(R, 'जी'));
    await ban(T);
    await assertFails(say(T, 'x'));
    await ban(S, -1);
    await assertSucceeds(say(S, 'वापस'));
  });
  test('"ग्रुप में पूछो": प्रश्न साथ जाए; लंबा, नंबर वाला या ग़लत रूप नहीं', async () => {
    await make();
    await assertSucceeds(say(S, 'यह कैसे?', { q: '2 + 2 = ?\n(A) 3\n(B) 4' }));
    await assertFails(say(R, 'x', { q: 'अ'.repeat(1201) }));
    await assertFails(say(R, 'x', { q: '9876543210 पर पूछो' }));
    await assertFails(say(R, 'x', { q: '' }));
    await assertFails(say(R, 'x', { q: 5 }));
    await assertFails(say(R, 'x', { img: 'y' }));
    await assertSucceeds(say(R, 'x', { q: 'अ'.repeat(1200) }));
  });
  test('बाहरी एक संदेश भी न देखे, न हटाए; बिना जाँचे ईमेल वाला संचालक नहीं', async () => {
    await make();
    await seed((f) => setDoc(doc(f, 'batches', B, 'messages', 'm1'), { uid: S, name: 'सीता', text: 'हाय', at: at(-5) }));
    for (const f of [db(X), env.authenticatedContext('mod', { email: 'x@example.com', email_verified: true }).firestore()]) {
      await assertFails(getDoc(doc(f, 'batches', B, 'messages', 'm1')));
      await assertFails(deleteDoc(doc(f, 'batches', B, 'messages', 'm1')));
    }
  });
  // संचालक का ईमेल repo में नहीं: MOD_TEST_MAIL=… npm test (rules.test.mjs जैसा)
  const MAIL = process.env.MOD_TEST_MAIL;
  test('संचालक रिपोर्ट वाला एक संदेश देखे और हटाए, पूरी चैट या ग्रुप नहीं', { skip: !MAIL }, async () => {
    await make();
    await seed((f) => setDoc(doc(f, 'batches', B, 'messages', 'm1'), { uid: S, name: 'सीता', text: 'हाय', at: at(-5) }));
    const f = env.authenticatedContext('mod', { email: MAIL, email_verified: true }).firestore();
    await assertSucceeds(getDoc(doc(f, 'batches', B, 'messages', 'm1')));
    await assertFails(getDocs(collection(f, 'batches', B, 'messages')));
    await assertFails(getDoc(doc(f, 'batches', B)));
    await assertFails(getDocs(collection(f, 'batches', B, 'members')));
    await assertSucceeds(deleteDoc(doc(f, 'batches', B, 'messages', 'm1')));
  });
});
