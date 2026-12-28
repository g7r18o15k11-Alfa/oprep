// दोस्त-खोज (28 दिसं 2026): पुरुष को केवल पुरुष, महिला को केवल महिला; 18 से कम, "अन्य" और छिपे हुए किसी सूची में नहीं;
// लिंग बदलना, नाम में फ़ोन नंबर, सीमा से बड़ी सूची और रोज़ की गिनती के बिना अनुरोध: सब मना।
import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, collection, getDocs, query, where, limit, orderBy, startAfter, documentId, serverTimestamp, Timestamp, writeBatch,
} from 'firebase/firestore';

let env;
const ago = (h) => Timestamp.fromMillis(Date.now() - h * 3600 * 1000);
const db = (uid) => env.authenticatedContext(uid).firestore();
const seed = (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));
const user = (n, o = {}) => ({ username: n, earnedCoins: 0, dayCoins: 0, dayStart: ago(30), coinsAt: ago(30), updatedAt: ago(30), minor: false, ...o });
const row = (n, g, o = {}) => ({ u: n, n: 'राहुल कुमार', d: 'पटना', dk: 'ptn', ex: { sipahi: true }, lv: 1, eq: [], k: ['~rhl', '@' + n], g, on: true, at: serverTimestamp(), ...o });

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-oprep-search',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 },
  });
});
after(async () => { await env.cleanup(); });
beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (f) => {
    // m1, m2 पुरुष · f1, f2 महिला · t1 अन्य · h1 छिपा पुरुष · k1 18 से कम · n1 ने लिंग नहीं चुना
    for (const [u, o] of [['m1'], ['m2'], ['f1'], ['f2'], ['t1'], ['h1'], ['k1', { minor: true }], ['n1'], ['n2']]) {
      await setDoc(doc(f, 'users', u), user(u, o));
      await setDoc(doc(f, 'usernames', u), { uid: u });
    }
    for (const [u, g, o] of [['m1', 'M'], ['m2', 'M'], ['f1', 'F'], ['f2', 'F'], ['t1', 'T', { on: false }], ['h1', 'M', { on: false }]]) await setDoc(doc(f, 'search', u), row(u, g, o));
  });
});

const mine = (f, g, ...w) => query(collection(f, 'search'), where('on', '==', true), where('g', '==', g), ...w, limit(21));
const ids = async (q) => (await assertSucceeds(getDocs(q))).docs.map((d) => d.id).sort();

test('पुरुष को केवल पुरुष, महिला को केवल महिला: नाम, username, ज़िला, परीक्षा से', async () => {
  for (const w of [where('k', 'array-contains', '~rhl'), where('dk', '==', 'ptn'), where('ex.sipahi', '==', true)]) {
    if ((await ids(mine(db('m1'), 'M', w))).join() !== 'm1,m2') throw new Error('M');
    if ((await ids(mine(db('f1'), 'F', w))).join() !== 'f1,f2') throw new Error('F');
    await assertFails(getDocs(mine(db('m1'), 'F', w)));
    await assertFails(getDocs(mine(db('f1'), 'M', w)));
  }
  if ((await ids(mine(db('m1'), 'M', where('k', 'array-contains', '@m2')))).join() !== 'm2') throw new Error('username');
  if ((await ids(query(collection(db('m1'), 'search'), where('on', '==', true), where('g', '==', 'M'), where('dk', '==', 'ptn'), orderBy(documentId()), startAfter('m1'), limit(21)))).join() !== 'm2') throw new Error('page');
});
test('बिना लिंग-शर्त, बिना सीमा, बड़ी सीमा या छिपे हुओं की सूची: मना', async () => {
  const c = collection(db('m1'), 'search');
  await assertFails(getDocs(query(c, limit(10))));
  await assertFails(getDocs(query(c, where('on', '==', true), limit(10))));
  await assertFails(getDocs(query(c, where('g', '==', 'M'), limit(10))));
  await assertFails(getDocs(query(c, where('on', '==', true), where('g', '==', 'M'))));
  await assertFails(getDocs(query(c, where('on', '==', true), where('g', '==', 'M'), limit(22))));
  await assertFails(getDocs(query(c, where('on', '==', false), where('g', '==', 'M'), limit(10))));
});
test('जिसने लिंग नहीं चुना, "अन्य", 18 से कम, बिना login: खोज नहीं', async () => {
  for (const u of ['n1', 't1', 'k1']) for (const g of ['M', 'F', 'T']) await assertFails(getDocs(mine(db(u), g)));
  await assertFails(getDocs(mine(env.unauthenticatedContext().firestore(), 'M')));
});
test('18 से कम, जिसने पहले लिंग चुनकर खोज छिपाई: न सूची, न किसी की एक प्रविष्टि; अपनी प्रविष्टि हाँ', async () => {
  await seed((f) => setDoc(doc(f, 'search', 'k1'), row('k1', 'M', { on: false })));
  const f = db('k1');
  await assertFails(getDocs(mine(f, 'M')));
  await assertFails(getDocs(mine(f, 'M', where('dk', '==', 'ptn'))));
  await assertFails(getDoc(doc(f, 'search', 'm1')));
  await assertSucceeds(getDoc(doc(f, 'search', 'k1')));
  await assertSucceeds(getDoc(doc(db('m2'), 'search', 'm1')));
});
test('नाम और ज़िले में अंक मना: रोमन, देवनागरी और मिले-जुले', async () => {
  const f = db('n1');
  for (const n of ['राहुल ९८७६', '९८', '०', 'राहुल 98', 'a@b']) {
    await assertFails(setDoc(doc(f, 'search', 'n1'), row('n1', 'M', { n })));
    await assertFails(setDoc(doc(f, 'search', 'n1'), row('n1', 'M', { d: n })));
  }
  await assertSucceeds(setDoc(doc(f, 'search', 'n1'), row('n1', 'M')));
});
test('एक दस्तावेज़: अपना हमेशा; दूसरे का केवल उसी लिंग और दिखने वाले का', async () => {
  await assertSucceeds(getDoc(doc(db('n1'), 'search', 'n1')));
  await assertSucceeds(getDoc(doc(db('h1'), 'search', 'h1')));
  await assertSucceeds(getDoc(doc(db('m1'), 'search', 'm2')));
  for (const u of ['f1', 'h1', 't1', 'n1']) await assertFails(getDoc(doc(db('m1'), 'search', u)));
});
test('users की पूरी सूची नहीं, एक-एक हाँ', async () => {
  await assertSucceeds(getDoc(doc(db('m1'), 'users', 'f1')));
  await assertFails(getDocs(query(collection(db('m1'), 'users'), limit(5))));
  await assertFails(getDocs(query(collection(db('m1'), 'users'), where('district', '==', 'पटना'), limit(5))));
});
test('अपना दस्तावेज़ बनाना: सही रूप ही', async () => {
  const f = db('n1');
  const put = (o) => setDoc(doc(f, 'search', 'n1'), row('n1', 'F', o));
  await assertFails(put({ u: 'm1' }));
  await assertFails(put({ n: 'राहुल 9876543210' }));
  await assertFails(put({ n: 'राहुल ९८७६५' }));
  await assertFails(put({ n: 'a@b.com' }));
  await assertFails(put({ n: 'राहुल\n98765' }));
  await assertFails(put({ d: '98765' }));
  await assertFails(put({ g: 'X' }));
  await assertFails(put({ g: 'T' })); // अन्य: on=true नहीं
  await assertFails(put({ dob: '2000-01-01' }));
  await assertFails(put({ phone: '1' }));
  await assertFails(put({ k: Array(91).fill('x') }));
  await assertFails(put({ at: ago(1) }));
  await assertFails(setDoc(doc(db('m1'), 'search', 'n1'), row('n1', 'F')));
  await assertSucceeds(put({}));
  // 18 से कम: दिखने वाला नहीं
  await assertFails(setDoc(doc(db('k1'), 'search', 'k1'), row('k1', 'M')));
});
test('लिंग बदलना और मिटाकर फिर बनाना मना; छिपना/नाम बदलना हाँ', async () => {
  const f = db('m1');
  await assertFails(updateDoc(doc(f, 'search', 'm1'), { g: 'F', at: serverTimestamp() }));
  await assertFails(setDoc(doc(f, 'search', 'm1'), row('m1', 'F')));
  const b = writeBatch(f); b.delete(doc(f, 'search', 'm1')); await assertFails(b.commit());
  await assertSucceeds(updateDoc(doc(f, 'search', 'm1'), { on: false, at: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(f, 'search', 'm1'), { on: true, n: 'अमित', at: serverTimestamp() }));
  const d = writeBatch(f); d.delete(doc(f, 'users', 'm1')); d.delete(doc(f, 'search', 'm1')); await assertSucceeds(d.commit());
});
test('18 से कम हो जाने पर (जन्मतिथि सुधारी): केवल छिपाना चलता है', async () => {
  await seed((f) => updateDoc(doc(f, 'users', 'm1'), { minor: true }));
  await assertFails(updateDoc(doc(db('m1'), 'search', 'm1'), { n: 'अमित', at: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(db('m1'), 'search', 'm1'), { on: false, at: serverTimestamp() }));
});

const ask = (f, me, to, quota) => {
  const b = writeBatch(f);
  b.set(doc(f, 'friends', me, 'list', to), { status: 'out', username: to, at: serverTimestamp() });
  b.set(doc(f, 'friends', to, 'list', me), { status: 'in', username: me, at: serverTimestamp() });
  if (quota) b.set(doc(f, 'friendQuota', me), quota);
  return b.commit();
};
test('अनुरोध: खोज वाला बिना गिनती नहीं; पुराना ऐप पहले जैसा', async () => {
  await assertSucceeds(ask(db('n1'), 'n1', 'n2'));
  const f = db('m1');
  await assertFails(ask(f, 'm1', 'm2'));
  await assertFails(ask(f, 'm1', 'm2', { n: 1, from: serverTimestamp(), at: serverTimestamp(), to: 'n1' }));
  await assertFails(ask(f, 'm1', 'm2', { n: 2, from: serverTimestamp(), at: serverTimestamp(), to: 'm2' }));
  await assertSucceeds(ask(f, 'm1', 'm2', { n: 1, from: serverTimestamp(), at: serverTimestamp(), to: 'm2' }));
  await assertFails(ask(f, 'm1', 'n1', { n: 1, from: serverTimestamp(), at: serverTimestamp(), to: 'n1' }));
  const q = (await getDoc(doc(f, 'friendQuota', 'm1'))).data();
  await assertSucceeds(ask(f, 'm1', 'n1', { n: 2, from: q.from, at: serverTimestamp(), to: 'n1' }));
  await assertFails(getDoc(doc(db('m2'), 'friendQuota', 'm1')));
});
test('अनुरोध: 24 घंटे में 20 के बाद नहीं, 24 घंटे बाद फिर हाँ; गिनती मिटाना नहीं', async () => {
  const from = ago(5);
  await seed((f) => setDoc(doc(f, 'friendQuota', 'm1'), { n: 20, from, at: ago(1), to: 'x' }));
  const f = db('m1');
  await assertFails(ask(f, 'm1', 'm2', { n: 21, from, at: serverTimestamp(), to: 'm2' }));
  await assertFails(ask(f, 'm1', 'm2', { n: 1, from: serverTimestamp(), at: serverTimestamp(), to: 'm2' }));
  const b = writeBatch(f); b.delete(doc(f, 'friendQuota', 'm1')); await assertFails(b.commit());
  await seed((g) => setDoc(doc(g, 'friendQuota', 'm1'), { n: 20, from: ago(25), at: ago(5), to: 'x' }));
  await assertSucceeds(ask(f, 'm1', 'm2', { n: 1, from: serverTimestamp(), at: serverTimestamp(), to: 'm2' }));
});
