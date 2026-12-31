// OPrep firestore.rules — emulator tests. चलाएँ (firebase/ में): npm test
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, collection, query, where, getDocs, getCountFromServer, limit,
  serverTimestamp, Timestamp, writeBatch, arrayUnion, arrayRemove, orderBy,
} from 'firebase/firestore';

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

function profile(over = {}) {
  return {
    username: 'alice_01', district: 'Kishanganj', state: 'BR', exams: ['sipahi'], level: 2, equipped: [],
    earnedCoins: 100, dayCoins: 0, dayStart: serverTimestamp(), coinsAt: serverTimestamp(), achievements: [],
    updatedAt: serverTimestamp(), ...over,
  };
}
// पहले से मौजूद प्रोफ़ाइल (पुराने समय की लिखावट)
async function seedProfile(uid, { coins = 100, dayCoins = 0, coinsMinAgo = 10, dayMinAgo = 60, username = 'alice_01' } = {}) {
  await seed(async (f) => {
    await setDoc(doc(f, 'usernames', username), { uid });
    await setDoc(doc(f, 'users', uid), {
      username, district: 'Kishanganj', state: 'BR', exams: ['sipahi'], level: 2, equipped: [], earnedCoins: coins,
      dayCoins, dayStart: ago(dayMinAgo), coinsAt: ago(coinsMinAgo), achievements: [], updatedAt: ago(coinsMinAgo),
    });
  });
}
const bump = (uid, over) => updateDoc(doc(db(uid), 'users', uid), { updatedAt: serverTimestamp(), ...over });

describe('usernames (अनोखे)', () => {
  test('अपना नाम आरक्षित; ग़लत रूप / दूसरे का uid / पहले से लिया नाम नहीं', async () => {
    await assertSucceeds(setDoc(doc(db(A), 'usernames', 'alice_01'), { uid: A }));
    await assertFails(setDoc(doc(db(B), 'usernames', 'alice_01'), { uid: B })); // पहले से = update = मना
    await assertFails(setDoc(doc(db(B), 'usernames', 'Bob!'), { uid: B }));
    await assertFails(setDoc(doc(db(B), 'usernames', 'ab'), { uid: B }));
    await assertFails(setDoc(doc(db(B), 'usernames', 'bob_x'), { uid: A }));
    await assertFails(setDoc(doc(db(B), 'usernames', 'bob_y'), { uid: B, extra: 1 }));
    await assertFails(setDoc(doc(db(null), 'usernames', 'anon_1'), { uid: 'x' }));
  });
  test('get हाँ, list नहीं; सिर्फ़ मालिक मिटाए', async () => {
    await seed((f) => setDoc(doc(f, 'usernames', 'alice_01'), { uid: A }));
    await assertSucceeds(getDoc(doc(db(B), 'usernames', 'alice_01')));
    await assertFails(getDocs(collection(db(B), 'usernames')));
    await assertFails(deleteDoc(doc(db(B), 'usernames', 'alice_01')));
    await assertSucceeds(deleteDoc(doc(db(A), 'usernames', 'alice_01')));
  });
});

describe('users — प्रोफ़ाइल', () => {
  test('पहली बार: आरक्षित username के साथ; ≤30,000 सिक्के', async () => {
    await assertFails(setDoc(doc(db(A), 'users', A), profile())); // नाम आरक्षित नहीं
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'alice_01'), { uid: A });
    b.set(doc(f, 'users', A), profile({ earnedCoins: 1200 }));
    await assertSucceeds(b.commit());
    const fb = db(B);
    const b2 = writeBatch(fb);
    b2.set(doc(fb, 'usernames', 'bob_99'), { uid: B });
    b2.set(doc(fb, 'users', B), profile({ username: 'bob_99', earnedCoins: 30001 }));
    await assertFails(b2.commit());
    // किसी और के नाम से
    await assertFails(setDoc(doc(db(C), 'users', C), profile({ username: 'alice_01' })));
    // दूसरे का दस्तावेज़
    await assertFails(setDoc(doc(db(B), 'users', A), profile()));
  });

  test('अतिरिक्त/निजी फ़ील्ड सार्वजनिक प्रोफ़ाइल में नहीं', async () => {
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'alice_01'), { uid: A });
    b.set(doc(f, 'users', A), profile({ dob: '2006-01-01' }));
    await assertFails(b.commit());
  });

  test('सब login वाले पढ़ें; बिना login नहीं', async () => {
    await seedProfile(A);
    await assertSucceeds(getDoc(doc(db(B), 'users', A)));
    await assertFails(getDoc(doc(db(null), 'users', A)));
  });

  test('निजी प्रोफ़ाइल और प्रगति — सिर्फ़ ख़ुद', async () => {
    await assertSucceeds(setDoc(doc(db(A), 'users', A, 'private', 'profile'), { dob: '2006-01-01', category: 'BC' }));
    await assertSucceeds(getDoc(doc(db(A), 'users', A, 'private', 'profile')));
    await assertFails(getDoc(doc(db(B), 'users', A, 'private', 'profile')));
    await assertFails(setDoc(doc(db(B), 'users', A, 'private', 'profile'), { dob: 'x' }));
    await assertSucceeds(setDoc(doc(db(A), 'users', A, 'progress', 'c0'), { v: 1, data: 'abc' }));
    await assertFails(getDoc(doc(db(B), 'users', A, 'progress', 'c0')));
    await assertFails(getDocs(collection(db(B), 'users', A, 'progress')));
  });

  test('सिक्के: घट नहीं सकते', async () => {
    await seedProfile(A, { coins: 500 });
    await assertFails(bump(A, { earnedCoins: 400, coinsAt: serverTimestamp(), dayCoins: 0 }));
  });

  test('सिक्के: 60 सेकंड से पहले बढ़त नहीं', async () => {
    await seedProfile(A, { coins: 500, coinsMinAgo: 0.5 });
    await assertFails(bump(A, { earnedCoins: 510, coinsAt: serverTimestamp(), dayCoins: 10 }));
  });

  test('सिक्के: दर-सीमा 30/मिनट + 200, एक बार में ≤500', async () => {
    await seedProfile(A, { coins: 500, coinsMinAgo: 2 });
    await assertFails(bump(A, { earnedCoins: 500 + 300, coinsAt: serverTimestamp(), dayCoins: 300 })); // 2 मिनट → ≤260
    await assertSucceeds(bump(A, { earnedCoins: 500 + 250, coinsAt: serverTimestamp(), dayCoins: 250 }));
    await seedProfile(B, { coins: 0, coinsMinAgo: 600, username: 'bob_99' });
    await assertFails(bump(B, { earnedCoins: 501, coinsAt: serverTimestamp(), dayCoins: 501 })); // >500 एक बार में
  });

  test('सिक्के: coinsAt = सर्वर-समय, dayCoins में उतनी ही बढ़त', async () => {
    await seedProfile(A, { coins: 100, dayCoins: 50, coinsMinAgo: 10 });
    await assertFails(bump(A, { earnedCoins: 150, coinsAt: ago(0), dayCoins: 100 })); // client-समय
    await assertFails(bump(A, { earnedCoins: 150, coinsAt: serverTimestamp(), dayCoins: 60 })); // गिनती नहीं मिली
    await assertSucceeds(bump(A, { earnedCoins: 150, coinsAt: serverTimestamp(), dayCoins: 100 }));
  });

  test('रोज़ की सीमा 3,000; नया दिन 24 घंटे बाद ही', async () => {
    await seedProfile(A, { coins: 5000, dayCoins: 2900, coinsMinAgo: 60, dayMinAgo: 600 });
    await assertFails(bump(A, { earnedCoins: 5200, coinsAt: serverTimestamp(), dayCoins: 3100 }));
    // "नया दिन" बताकर सीमा तोड़ना — 24 घंटे पूरे नहीं
    await assertFails(bump(A, { earnedCoins: 5200, coinsAt: serverTimestamp(), dayStart: serverTimestamp(), dayCoins: 200 }));
    await assertSucceeds(bump(A, { earnedCoins: 5100, coinsAt: serverTimestamp(), dayCoins: 3000 }));
    await seedProfile(B, { coins: 5000, dayCoins: 2990, coinsMinAgo: 60, dayMinAgo: 25 * 60, username: 'bob_99' });
    await assertSucceeds(bump(B, { earnedCoins: 5200, coinsAt: serverTimestamp(), dayStart: serverTimestamp(), dayCoins: 200 }));
  });

  test('सिक्के नहीं बदले तो सिक्के-फ़ील्ड भी नहीं; ज़िला/लेवल बदल सकते', async () => {
    await seedProfile(A, { coins: 100, coinsMinAgo: 10 });
    await assertFails(bump(A, { coinsAt: serverTimestamp() }));
    await assertFails(bump(A, { dayCoins: 0, dayStart: serverTimestamp() }));
    await assertSucceeds(bump(A, { district: 'Purnia', level: 3 }));
    await assertFails(bump(A, { level: 99 }));
  });

  test('username बदलना: नया आरक्षित हो तभी; दूसरे का नहीं', async () => {
    await seedProfile(A);
    await seed((f) => setDoc(doc(f, 'usernames', 'bob_99'), { uid: B }));
    await assertFails(bump(A, { username: 'bob_99' }));
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'usernames', 'alice_new'), { uid: A });
    b.update(doc(f, 'users', A), { username: 'alice_new', updatedAt: serverTimestamp() });
    b.delete(doc(f, 'usernames', 'alice_01'));
    await assertSucceeds(b.commit());
  });

  test('दूसरे की प्रोफ़ाइल नहीं बदल/मिटा सकते; अपनी मिटा सकते', async () => {
    await seedProfile(A);
    await assertFails(updateDoc(doc(db(B), 'users', A), { district: 'X', updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(db(B), 'users', A)));
    await assertSucceeds(deleteDoc(doc(db(A), 'users', A)));
  });
});

describe('boards — लीडरबोर्ड', () => {
  const entry = (o = {}) => ({ username: 'alice_01', district: 'Kishanganj', level: 2, coins: 120, studyMin: 30, at: serverTimestamp(), ...o });
  const W = 'sipahi_2026-W49';
  test('अपनी entry बनाएँ; दूसरे की नहीं; ग़लत board id नहीं; मॉक-अंक नहीं', async () => {
    await assertSucceeds(setDoc(doc(db(A), 'boards', W, 'entries', A), entry()));
    await assertSucceeds(setDoc(doc(db(A), 'boards', 'sipahi_all', 'entries', A), entry({ coins: 20000, studyMin: 5000 })));
    await assertFails(setDoc(doc(db(B), 'boards', W, 'entries', A), entry()));
    await assertFails(setDoc(doc(db(A), 'boards', 'sipahi_week49', 'entries', A), entry()));
    await assertFails(setDoc(doc(db(A), 'boards', W, 'entries', A), entry({ mockScore: 88 })));
    await assertFails(setDoc(doc(db(A), 'boards', W, 'entries', A), entry({ coins: 3001 }))); // नई साप्ताहिक entry ≤ 3000
    await assertFails(setDoc(doc(db(A), 'boards', W, 'entries', A), entry({ at: ago(1) })));
  });
  test('सब login वाले पढ़ें (top-N, count); बिना login नहीं', async () => {
    await seed((f) => Promise.all([A, B, C].map((u, i) =>
      setDoc(doc(f, 'boards', W, 'entries', u), { username: u, coins: 100 * (i + 1), studyMin: 10, at: ago(5) }))));
    await assertSucceeds(getDocs(query(collection(db(A), 'boards', W, 'entries'), orderBy('coins', 'desc'), limit(10))));
    const c = await assertSucceeds(getCountFromServer(query(collection(db(A), 'boards', W, 'entries'), where('coins', '>', 150))));
    if (c.data().count !== 2) throw new Error('count ' + c.data().count);
    await assertFails(getDocs(collection(db(null), 'boards', W, 'entries')));
  });
  test('बढ़त की दर-सीमा और पढ़ाई-मिनट ≤ बीता समय + 5', async () => {
    await seed((f) => setDoc(doc(f, 'boards', W, 'entries', A), { username: 'alice_01', coins: 100, studyMin: 20, at: ago(10) }));
    const ref = doc(db(A), 'boards', W, 'entries', A);
    await assertFails(updateDoc(ref, { coins: 90, at: serverTimestamp() }));
    await assertFails(updateDoc(ref, { coins: 100 + 600, at: serverTimestamp() })); // >500
    await assertFails(updateDoc(ref, { studyMin: 20 + 30, at: serverTimestamp() })); // 10 मिनट में 30 मिनट पढ़ाई?
    await assertSucceeds(updateDoc(ref, { coins: 100 + 250, studyMin: 20 + 12, at: serverTimestamp() }));
    await assertFails(updateDoc(ref, { coins: 360, studyMin: 32, at: serverTimestamp() })); // 60 सेकंड से पहले
  });
  // v0.3.1 सेटिंग "लीडरबोर्ड पर मेरा नाम दिखे" बंद → ऐप अपनी entries मिटाता है — कभी भी, खाता मिटाए बिना
  test('नाम हटाना (opt-out): अपनी entries कभी भी मिटाएँ (साप्ताहिक + कुल); दूसरे की नहीं; बिना login नहीं', async () => {
    await seedProfile(A);
    await seed(async (f) => {
      await setDoc(doc(f, 'boards', W, 'entries', A), { username: 'alice_01', coins: 100, studyMin: 20, at: ago(0.2) }); // अभी-अभी लिखी
      await setDoc(doc(f, 'boards', 'sipahi_all', 'entries', A), { username: 'alice_01', coins: 900, studyMin: 300, at: ago(600) });
      await setDoc(doc(f, 'boards', W, 'entries', B), { username: 'bob_01', coins: 50, studyMin: 5, at: ago(5) });
    });
    await assertFails(deleteDoc(doc(db(B), 'boards', W, 'entries', A)));
    await assertFails(deleteDoc(doc(db(null), 'boards', W, 'entries', A)));
    await assertSucceeds(deleteDoc(doc(db(A), 'boards', W, 'entries', A))); // 60 सेकंड की सीमा मिटाने पर नहीं
    await assertSucceeds(deleteDoc(doc(db(A), 'boards', 'sipahi_all', 'entries', A)));
    await assertSucceeds(deleteDoc(doc(db(A), 'boards', W, 'entries', A))); // पहले से नहीं है — फिर भी ठीक (ऐप दोबारा बुलाए)
    // प्रोफ़ाइल बची रहती है (खाता नहीं मिटा); दूसरे की entry बची
    await assertSucceeds(getDoc(doc(db(A), 'users', A)));
    const left = await assertSucceeds(getDocs(collection(db(A), 'boards', W, 'entries')));
    if (left.size !== 1 || left.docs[0].id !== B) throw new Error('left ' + left.size);
  });
});

describe('presence — अभी पढ़ रहे', () => {
  test('ख़ुद लिखें (सर्वर-समय), 30 सेकंड से जल्दी नहीं; count() सबको', async () => {
    await assertSucceeds(setDoc(doc(db(A), 'presence', A), { lastActive: serverTimestamp(), studying: true, exam: 'sipahi' }));
    await assertFails(setDoc(doc(db(B), 'presence', A), { lastActive: serverTimestamp(), studying: true, exam: 'sipahi' }));
    await assertFails(setDoc(doc(db(A), 'presence', A), { lastActive: serverTimestamp(), studying: true, exam: 'sipahi' })); // <30s
    await assertFails(setDoc(doc(db(B), 'presence', B), { lastActive: ago(0), studying: true, exam: 'sipahi' }));
    await seed((f) => setDoc(doc(f, 'presence', C), { lastActive: ago(10), studying: true, exam: 'sipahi' }));
    await assertSucceeds(setDoc(doc(db(C), 'presence', C), { lastActive: serverTimestamp(), studying: false, exam: 'sipahi' }));
    const c = await assertSucceeds(getCountFromServer(query(collection(db(B), 'presence'), where('lastActive', '>', ago(2)))));
    if (c.data().count !== 2) throw new Error('count ' + c.data().count);
    await assertFails(getCountFromServer(query(collection(db(null), 'presence'), where('lastActive', '>', ago(2)))));
  });
});

describe('groups — स्टडी ग्रुप', () => {
  const G = 'g1', CODE = 'K7Q2ZP';
  // आपसी दोस्त (दोनों की सूची में ok)
  const pals = (x, y) => seed(async (f) => {
    await setDoc(doc(f, 'friends', x, 'list', y), { status: 'ok', username: y, at: ago(60) });
    await setDoc(doc(f, 'friends', y, 'list', x), { status: 'ok', username: x, at: ago(60) });
  });
  async function makeGroup(members = [A]) {
    await seed(async (f) => {
      await setDoc(doc(f, 'groups', G), { name: 'पुलिस टीम', host: A, exam: 'sipahi', members, topic: '', code: CODE, createdAt: ago(60) });
      await setDoc(doc(f, 'groupCodes', CODE), { gid: G, host: A });
      for (const m of members) await setDoc(doc(f, 'groups', G, 'members', m), { lastMessageAt: ago(10), joinedAt: ago(60) });
    });
  }
  test('बनाना: सिर्फ़ ख़ुद मेज़बान/सदस्य; code-दस्तावेज़ उसी batch में', async () => {
    const f = db(A);
    const b = writeBatch(f);
    b.set(doc(f, 'groups', G), { name: 'टीम', host: A, exam: 'sipahi', members: [A], topic: 'राजव्यवस्था', code: CODE, createdAt: serverTimestamp() });
    b.set(doc(f, 'groupCodes', CODE), { gid: G, host: A });
    b.set(doc(f, 'groups', G, 'members', A), { lastMessageAt: Timestamp.fromMillis(0), joinedAt: serverTimestamp() });
    await assertSucceeds(b.commit());
    // जो सदस्य नहीं, वह सदस्य-दस्तावेज़ नहीं बना सकता
    await assertFails(setDoc(doc(db(C), 'groups', G, 'members', C), { lastMessageAt: Timestamp.fromMillis(0), joinedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db(B), 'groups', 'g2'), { name: 'x', host: B, exam: 'sipahi', members: [B, C], code: 'AAAAAA', createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db(B), 'groups', 'g3'), { name: 'x', host: A, exam: 'sipahi', members: [A], code: 'AAAAAB', createdAt: serverTimestamp() }));
    // किसी और के ग्रुप का code-दस्तावेज़ नहीं
    await assertFails(setDoc(doc(db(B), 'groupCodes', 'ZZZZZZ'), { gid: G, host: B }));
  });
  test('पढ़ना: सिर्फ़ सदस्य; code-दस्तावेज़ get हाँ, list नहीं', async () => {
    await makeGroup([A, B]);
    await assertSucceeds(getDoc(doc(db(B), 'groups', G)));
    await assertFails(getDoc(doc(db(C), 'groups', G)));
    await assertSucceeds(getDocs(query(collection(db(B), 'groups'), where('members', 'array-contains', B))));
    await assertSucceeds(getDoc(doc(db(C), 'groupCodes', CODE)));
    await assertFails(getDocs(collection(db(C), 'groupCodes')));
  });
  test('मेज़बान जोड़े/हटाए; सदस्य दूसरे को नहीं जोड़-हटा सकता; ख़ुद छोड़ सकता', async () => {
    await makeGroup([A, B]);
    await assertFails(updateDoc(doc(db(B), 'groups', G), { members: arrayUnion(C) }));
    // 28 दिसं 2026: मेज़बान केवल आपसी दोस्त को सीधे जोड़े; अनजान को कोड से ख़ुद आना है
    await assertFails(updateDoc(doc(db(A), 'groups', G), { members: arrayUnion(C) }));
    await seed((f) => setDoc(doc(f, 'friends', A, 'list', C), { status: 'out', username: C, at: ago(5) }));
    await assertFails(updateDoc(doc(db(A), 'groups', G), { members: arrayUnion(C) })); // अनुरोध भर भेजा है
    await pals(A, C);
    await assertFails(updateDoc(doc(db(A), 'groups', G), { members: arrayUnion('uX', C) })); // दोस्त की आड़ में दूसरा
    await assertFails(updateDoc(doc(db(A), 'groups', G), { members: arrayUnion(C, 'uX') }));
    await assertSucceeds(updateDoc(doc(db(A), 'groups', G), { members: arrayUnion(C) }));
    await assertFails(updateDoc(doc(db(B), 'groups', G), { members: arrayRemove(C) }));
    await assertSucceeds(updateDoc(doc(db(B), 'groups', G), { members: arrayRemove(B) }));
    await assertSucceeds(updateDoc(doc(db(A), 'groups', G), { members: arrayRemove(C) }));
    // मेज़बान ख़ुद को हटाकर ग्रुप बिना मेज़बान नहीं छोड़ सकता
    await assertFails(updateDoc(doc(db(A), 'groups', G), { members: arrayRemove(A) }));
    await assertFails(updateDoc(doc(db(B), 'groups', G), { name: 'हैक' }));
  });
  test('मेज़बानी किसी सदस्य को देकर मेज़बान छोड़ सकता; बाहरी को नहीं', async () => {
    await makeGroup([A, B]);
    await assertFails(updateDoc(doc(db(A), 'groups', G), { host: C }));
    await assertSucceeds(updateDoc(doc(db(A), 'groups', G), { host: B }));
    await assertSucceeds(deleteDoc(doc(db(A), 'groups', G, 'members', A)));
    await assertSucceeds(updateDoc(doc(db(A), 'groups', G), { members: arrayRemove(A) }));
    await assertFails(updateDoc(doc(db(A), 'groups', G), { name: 'वापस' }));
  });
  test('code से जुड़ना: सही code, सिर्फ़ ख़ुद; अधिकतम 10', async () => {
    await makeGroup([A]);
    await assertFails(updateDoc(doc(db(C), 'groups', G), { members: arrayUnion(C), lastJoinCode: 'WRONG1' }));
    await assertFails(updateDoc(doc(db(C), 'groups', G), { members: arrayUnion(C, B), lastJoinCode: CODE }));
    await assertSucceeds(updateDoc(doc(db(C), 'groups', G), { members: arrayUnion(C), lastJoinCode: CODE }));
    await assertSucceeds(setDoc(doc(db(C), 'groups', G, 'members', C), { lastMessageAt: Timestamp.fromMillis(0), joinedAt: serverTimestamp() }));
    await env.clearFirestore();
    await makeGroup([A, 'u2', 'u3', 'u4', 'u5', 'u6', 'u7', 'u8', 'u9', 'u10']);
    await assertFails(updateDoc(doc(db(C), 'groups', G), { members: arrayUnion(C), lastJoinCode: CODE }));
    await assertFails(updateDoc(doc(db(A), 'groups', G), { members: arrayUnion(C) }));
  });
  test('संदेश: सदस्य, ≤300 अक्षर, कोई इंतज़ार नहीं (छिपी दूरी 1 s), अपने नाम से', async () => {
    await makeGroup([A, B]);
    const send = (uid, text, over = {}) => {
      const f = db(uid);
      const b = writeBatch(f);
      b.update(doc(f, 'groups', G, 'members', uid), { lastMessageAt: serverTimestamp() });
      b.set(doc(collection(f, 'groups', G, 'messages')), { uid, name: uid, text, at: serverTimestamp(), ...over });
      return b.commit();
    };
    await assertSucceeds(send(A, 'नमस्ते, आज राजव्यवस्था पढ़ें?'));
    await assertFails(send(A, 'दूसरा संदेश उसी पल')); // v0.3.8: छिपी दूरी 1 s (ऐप ख़ुद कतार में रखता है)
    await new Promise((r) => setTimeout(r, 1100));
    await assertSucceeds(send(A, 'दूसरा संदेश — 1 सेकंड बाद')); // v0.3.8: 2 मिनट का इंतज़ार नहीं
    await assertFails(send(B, 'x'.repeat(301)));
    await assertFails(send(B, ''));
    await assertFails(send(B, 'नकली', { uid: A }));
    await assertFails(send(C, 'मैं सदस्य नहीं'));
    // सदस्य-दस्तावेज़ बदले बिना संदेश नहीं
    await assertFails(setDoc(doc(collection(db(B), 'groups', G, 'messages')), { uid: B, name: B, text: 'hi', at: serverTimestamp() }));
    // lastMessageAt पीछे करके सीमा तोड़ना नहीं
    await assertFails(updateDoc(doc(db(B), 'groups', G, 'members', B), { lastMessageAt: ago(100) }));
    await assertSucceeds(send(B, 'ठीक है'));
    await assertSucceeds(getDocs(collection(db(B), 'groups', G, 'messages')));
    await assertFails(getDocs(collection(db(C), 'groups', G, 'messages')));
  });
  test('खाता मिटाने पर अपने संदेश गुमनाम (पाठ नहीं बदलता); दूसरे के नहीं', async () => {
    await makeGroup([A, B]);
    await seed((f) => setDoc(doc(f, 'groups', G, 'messages', 'm1'), { uid: B, name: 'bob_99', text: 'हाय', at: ago(5) }));
    await assertFails(updateDoc(doc(db(A), 'groups', G, 'messages', 'm1'), { uid: 'deleted', name: '' }));
    await assertFails(updateDoc(doc(db(B), 'groups', G, 'messages', 'm1'), { uid: 'deleted', name: '', text: 'बदला' }));
    await assertSucceeds(updateDoc(doc(db(B), 'groups', G, 'messages', 'm1'), { uid: 'deleted', name: '' }));
  });
  test('ग्रुप छोड़ने के बाद भी अपने संदेश ढूँढ सकें (गुमनाम करने को)', async () => {
    await makeGroup([A]);
    await seed((f) => setDoc(doc(f, 'groups', G, 'messages', 'm2'), { uid: B, name: 'bob_99', text: 'पुराना', at: ago(50) }));
    await assertSucceeds(getDocs(query(collection(db(B), 'groups', G, 'messages'), where('uid', '==', B))));
    await assertFails(getDocs(collection(db(B), 'groups', G, 'messages')));
  });
  test('हटाना + नया कोड एक साथ; पुराने कोड से वापसी नहीं; मेज़बानी बदलने पर भी कोड बदले', async () => {
    await makeGroup([A, B, C]);
    const swap = (uid, code, old, out) => {
      const f = db(uid);
      const b = writeBatch(f);
      b.update(doc(f, 'groups', G), { ...(out ? { members: arrayRemove(out) } : {}), code });
      b.set(doc(f, 'groupCodes', code), { gid: G, host: uid });
      b.delete(doc(f, 'groupCodes', old));
      if (out) b.delete(doc(f, 'groups', G, 'members', out));
      return b.commit();
    };
    await assertFails(swap(B, 'NEW111', CODE)); // सदस्य कोड नहीं बदल सकता
    await assertFails(updateDoc(doc(db(A), 'groups', G), { code: 'NEW222' })); // कोड-दस्तावेज़ के बिना नहीं
    await assertSucceeds(swap(A, 'NEW333', CODE, C));
    await assertFails(updateDoc(doc(db(C), 'groups', G), { members: arrayUnion(C), lastJoinCode: CODE }));
    await assertFails(getDoc(doc(db(C), 'groups', G)));
    await assertSucceeds(updateDoc(doc(db(A), 'groups', G), { host: B }));
    await assertSucceeds(swap(B, 'NEW444', 'NEW333')); // पुराना कोड A के नाम था
  });
  test('18 से कम: न बनाना, न कोड से जुड़ना', async () => {
    await makeGroup([A]);
    await seed((f) => setDoc(doc(f, 'users', C), { username: 'kid_01', minor: true }));
    await assertFails(updateDoc(doc(db(C), 'groups', G), { members: arrayUnion(C), lastJoinCode: CODE }));
    const f = db(C);
    const b = writeBatch(f);
    b.set(doc(f, 'groups', 'gk'), { name: 'टीम', host: C, exam: 'sipahi', members: [C], topic: '', code: 'KIDKID', createdAt: serverTimestamp() });
    b.set(doc(f, 'groupCodes', 'KIDKID'), { gid: 'gk', host: C });
    await assertFails(b.commit());
  });
  test('नंबर/लिंक सर्वर पर भी नहीं; साल, गिनती और छिपा हुआ पाठ चलता है', async () => {
    const f = db(A);
    const put = async (text) => {
      await makeGroup([A, B]);
      const b = writeBatch(f);
      b.update(doc(f, 'groups', G, 'members', A), { lastMessageAt: serverTimestamp() });
      b.set(doc(collection(f, 'groups', G, 'messages')), { uid: A, name: A, text, at: serverTimestamp() });
      return b.commit();
    };
    for (const t of ['9876543210', 'कॉल करो 98765 43210 पर', '+91-9876543210', '91 9876543210', '09876543210', '९८७६५४३२१०', 'नंबर\n9876543210\nहै', 'https://x.y/z', 'WWW.abc', 'wa.me/12', 'T.me/abc']) await assertFails(put(t));
    for (const t of ['1757 1857 1947', 'कुल पद 19838', 'नंबर •••••••••• है', '2/3 + 4/5 = 22/15', 'अनुच्छेद 12 से 35', 'कल 6 बजे', '123456789012345']) await assertSucceeds(put(t));
  });
  test('आज के मिनट: केवल अपने, सीमा में', async () => {
    await makeGroup([A, B]);
    await assertSucceeds(updateDoc(doc(db(A), 'groups', G, 'members', A), { day: '2026-12-28', min: 45 }));
    await assertFails(updateDoc(doc(db(A), 'groups', G, 'members', A), { day: '2026-12-28', min: 2000 }));
    await assertFails(updateDoc(doc(db(A), 'groups', G, 'members', B), { day: '2026-12-28', min: 45 }));
    await assertSucceeds(getDocs(collection(db(B), 'groups', G, 'members')));
    await assertFails(getDocs(collection(db(C), 'groups', G, 'members')));
  });
  test('संदेश हटाना: अपना, या मेज़बान किसी का; दूसरा सदस्य नहीं', async () => {
    await makeGroup([A, B, C]);
    await seed(async (f) => { for (const m of ['m1', 'm2']) await setDoc(doc(f, 'groups', G, 'messages', m), { uid: B, name: 'bob', text: 'हाय', at: ago(5) }); });
    await assertFails(deleteDoc(doc(db(C), 'groups', G, 'messages', 'm1')));
    await assertSucceeds(deleteDoc(doc(db(B), 'groups', G, 'messages', 'm1')));
    await assertSucceeds(deleteDoc(doc(db(A), 'groups', G, 'messages', 'm2')));
  });
  test('ग्रुप मिटाना सिर्फ़ मेज़बान', async () => {
    await makeGroup([A, B]);
    await assertFails(deleteDoc(doc(db(B), 'groups', G)));
    await assertSucceeds(deleteDoc(doc(db(A), 'groups', G)));
  });
});

describe('friends — दोनों की हाँ', () => {
  const req = (from, to) => {
    const f = db(from);
    const b = writeBatch(f);
    b.set(doc(f, 'friends', from, 'list', to), { status: 'out', username: to, at: serverTimestamp() });
    b.set(doc(f, 'friends', to, 'list', from), { status: 'in', username: from, at: serverTimestamp() });
    return b.commit();
  };
  const accept = (me, other) => {
    const f = db(me);
    const b = writeBatch(f);
    b.update(doc(f, 'friends', me, 'list', other), { status: 'ok', username: other, at: serverTimestamp() });
    b.update(doc(f, 'friends', other, 'list', me), { status: 'ok', username: me, at: serverTimestamp() });
    return b.commit();
  };
  test('अनुरोध → स्वीकार; ख़ुद अपना अनुरोध स्वीकार नहीं; दूसरे की सूची नहीं पढ़ सकते', async () => {
    await assertSucceeds(req(A, B));
    await assertFails(accept(A, B)); // भेजने वाला ख़ुद "ok" नहीं कर सकता
    await assertFails(getDocs(collection(db(C), 'friends', A, 'list')));
    await assertSucceeds(accept(B, A));
    const s = await getDoc(doc(db(A), 'friends', A, 'list', B));
    if (s.data().status !== 'ok') throw new Error('not ok');
  });
  test('बिना "out" के किसी की सूची में "in" नहीं; "ok" सीधे नहीं', async () => {
    await assertFails(setDoc(doc(db(A), 'friends', B, 'list', A), { status: 'in', username: 'a', at: serverTimestamp() }));
    await assertFails(setDoc(doc(db(A), 'friends', A, 'list', B), { status: 'ok', username: 'b', at: serverTimestamp() }));
  });
  test('कोई भी पक्ष रिश्ता हटा सकता; तीसरा नहीं', async () => {
    await assertSucceeds(req(A, B));
    await assertFails(deleteDoc(doc(db(C), 'friends', A, 'list', B)));
    await assertSucceeds(deleteDoc(doc(db(B), 'friends', A, 'list', B)));
    await assertSucceeds(deleteDoc(doc(db(B), 'friends', B, 'list', A)));
  });
});

describe('संचालक (रिपोर्ट, रोक) और "ग्रुप में पूछो"', () => {
  // संचालक का ईमेल repo में नहीं (केवल SHA-256): MOD_TEST_MAIL=… npm test से ये तीन टेस्ट चलते हैं, वरना छूटते हैं
  const MOD = 'director', MAIL = process.env.MOD_TEST_MAIL;
  const modDb = (tok = {}) => env.authenticatedContext(MOD, { email: MAIL, email_verified: true, ...tok }).firestore();
  const rep = { reporter: A, kind: 'message', target: B, gid: 'g1', mid: 'm1', text: 'गाली', why: 'abuse' };
  const grp = () => seed(async (f) => {
    await setDoc(doc(f, 'groups', 'g1'), { name: 'G', host: A, exam: 'sipahi', members: [A, B], topic: '', code: 'ABC234', createdAt: ago(60) });
    for (const u of [A, B]) await setDoc(doc(f, 'groups/g1/members', u), { lastMessageAt: ago(5), joinedAt: ago(60) });
    await setDoc(doc(f, 'groups/g1/messages/m1'), { uid: B, name: 'bob', text: 'x', at: ago(3) });
    await setDoc(doc(f, 'reports', 'r1'), { ...rep, at: ago(2) });
  });
  const say = (uid, id, over = {}) => {
    const d = db(uid), b = writeBatch(d);
    b.update(doc(d, 'groups/g1/members', uid), { lastMessageAt: serverTimestamp() });
    b.set(doc(d, 'groups/g1/messages', id), { uid, name: 'x', text: 'इस प्रश्न में मदद चाहिए', at: serverTimestamp(), ...over });
    return b.commit();
  };
  const ban = (days, by = MOD) => ({ until: Timestamp.fromMillis(Date.now() + days * 864e5), name: 'bob', at: serverTimestamp(), by });

  test('केवल जाँचे हुए ईमेल वाला संचालक रिपोर्ट पढ़े और फ़ैसला लिखे', { skip: !MAIL }, async () => {
    await grp();
    await assertSucceeds(getDocs(query(collection(modDb(), 'reports'), orderBy('at', 'desc'), limit(30))));
    await assertSucceeds(updateDoc(doc(modDb(), 'reports', 'r1'), { st: 'del', by: MOD, doneAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(modDb(), 'reports', 'r1'), { st: 'none', by: MOD, doneAt: serverTimestamp(), text: 'बदला' }));
    await assertFails(updateDoc(doc(modDb(), 'reports', 'r1'), { st: 'xyz', by: MOD, doneAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(modDb(), 'reports', 'r1')));
    // बड़े अक्षर वाला वही ईमेल चले; बिना जाँचा या दूसरा न चले
    await assertSucceeds(getDoc(doc(modDb({ email: MAIL.toUpperCase() }), 'reports', 'r1')));
    await assertFails(getDoc(doc(modDb({ email_verified: false }), 'reports', 'r1')));
    await assertFails(getDoc(doc(modDb({ email: 'x' + MAIL }), 'reports', 'r1')));
  });
  test('संचालक एक संदेश देखे और हटाए, पर ग्रुप की पूरी चैट या सदस्य-सूची नहीं', { skip: !MAIL }, async () => {
    await grp();
    await assertSucceeds(getDoc(doc(modDb(), 'groups/g1/messages/m1')));
    await assertFails(getDocs(collection(modDb(), 'groups/g1/messages')));
    await assertFails(getDoc(doc(modDb(), 'groups/g1')));
    await assertSucceeds(deleteDoc(doc(modDb(), 'groups/g1/messages/m1')));
  });
  test('रोक: संदेश, नया ग्रुप, कोड से जुड़ना बंद; तारीख़ बीतते ही या हटाते ही खुला', { skip: !MAIL }, async () => {
    await grp();
    await assertSucceeds(say(B, 'n1'));
    await assertSucceeds(setDoc(doc(modDb(), 'bans', B), ban(7)));
    await assertFails(setDoc(doc(modDb(), 'bans', MOD), ban(7)));
    await seed((f) => updateDoc(doc(f, 'groups/g1/members', B), { lastMessageAt: ago(5) }));
    await assertFails(say(B, 'n2'));
    await assertSucceeds(say(A, 'n3'));
    await assertSucceeds(getDoc(doc(db(B), 'bans', B)));
    await assertFails(getDoc(doc(db(A), 'bans', B)));
    await assertFails(deleteDoc(doc(db(B), 'bans', B)));
    await seed((f) => updateDoc(doc(f, 'bans', B), { until: ago(1) }));
    await assertSucceeds(say(B, 'n4'));
  });
  test('छात्र न रोक लगा सके, न संचालक बन सके', async () => {
    await grp();
    await assertFails(setDoc(doc(db(A), 'bans', B), ban(7, A)));
    await assertFails(setDoc(doc(db(A), 'mods', A), { at: serverTimestamp() }));
    await assertFails(getDocs(collection(db(A), 'reports')));
    if (MAIL) await assertSucceeds(setDoc(doc(modDb(), 'mods', MOD), { at: serverTimestamp() }));
  });
  test('q (MCQ) साथ जाए; बहुत लंबा, नंबर या लिंक वाला नहीं', async () => {
    await grp();
    await assertSucceeds(say(A, 'q1', { q: 'संविधान कब लागू हुआ?\n(A) 1947\n(B) 1950' }));
    for (const q of ['x'.repeat(1201), '', 'फ़ोन 9876543210', 'https://x.com', 5]) {
      await seed((f) => updateDoc(doc(f, 'groups/g1/members', A), { lastMessageAt: ago(5) }));
      await assertFails(say(A, 'q2', { q }));
    }
  });
});

describe('reports — सिर्फ़ बनाना', () => {
  test('बनाओ; पढ़/बदल/मिटा नहीं; दूसरे के नाम से नहीं', async () => {
    const r = { reporter: A, kind: 'message', target: B, gid: 'g1', mid: 'm1', text: 'गाली', at: serverTimestamp() };
    await assertSucceeds(setDoc(doc(db(A), 'reports', 'r1'), r));
    await assertFails(setDoc(doc(db(A), 'reports', 'r2'), { ...r, reporter: B }));
    await assertFails(setDoc(doc(db(A), 'reports', 'r3'), { ...r, text: 'x'.repeat(501) }));
    await assertFails(getDoc(doc(db(A), 'reports', 'r1')));
    await assertFails(updateDoc(doc(db(A), 'reports', 'r1'), { text: 'x' }));
    await assertFails(deleteDoc(doc(db(A), 'reports', 'r1')));
    await assertFails(setDoc(doc(db(null), 'reports', 'r4'), { ...r, reporter: 'x' }));
  });
});

describe('बाकी सब बंद', () => {
  test('अनजान collection', async () => {
    await assertFails(setDoc(doc(db(A), 'secrets', 'x'), { a: 1 }));
    await assertFails(getDoc(doc(db(A), 'secrets', 'x')));
  });
});

describe('खाता मिटाना (ऐप का क्रम, नियमों के साथ)', () => {
  test('अपना सब मिटा सकें, ग्रुप से निकलें, संदेश गुमनाम, मित्र-कड़ियाँ हटें', async () => {
    const G = 'gdel';
    await seedProfile(B, { username: 'bob_99' });
    await seed(async (f) => {
      await setDoc(doc(f, 'users', B, 'private', 'profile'), { dob: '2006-01-01' });
      await setDoc(doc(f, 'users', B, 'private', 'meta'), { boards: ['sipahi_all', 'sipahi_2026-W49'], groups: [G] });
      await setDoc(doc(f, 'users', B, 'progress', 'c0'), { d: 'x' });
      await setDoc(doc(f, 'boards', 'sipahi_all', 'entries', B), { username: 'bob_99', coins: 10, studyMin: 1, at: ago(5) });
      await setDoc(doc(f, 'boards', 'sipahi_2026-W49', 'entries', B), { username: 'bob_99', coins: 10, studyMin: 1, at: ago(5) });
      await setDoc(doc(f, 'presence', B), { lastActive: ago(5), studying: false, exam: 'sipahi' });
      await setDoc(doc(f, 'groups', G), { name: 'टीम', host: A, exam: 'sipahi', members: [A, B], code: 'DELDEL', createdAt: ago(60) });
      await setDoc(doc(f, 'groups', G, 'members', B), { lastMessageAt: ago(10), joinedAt: ago(60) });
      await setDoc(doc(f, 'groups', G, 'messages', 'm1'), { uid: B, name: 'bob_99', text: 'हाय', at: ago(9) });
      await setDoc(doc(f, 'friends', B, 'list', A), { status: 'ok', username: 'alice_01', at: ago(9) });
      await setDoc(doc(f, 'friends', A, 'list', B), { status: 'ok', username: 'bob_99', at: ago(9) });
    });
    const f = db(B);
    // 1) संदेश गुमनाम → 2) ग्रुप छोड़ें → 3) बाकी दस्तावेज़ मिटाएँ
    const mine = await getDocs(query(collection(f, 'groups', G, 'messages'), where('uid', '==', B)));
    for (const m of mine.docs) await assertSucceeds(updateDoc(m.ref, { uid: 'deleted', name: '' }));
    await assertSucceeds(deleteDoc(doc(f, 'groups', G, 'members', B)));
    await assertSucceeds(updateDoc(doc(f, 'groups', G), { members: arrayRemove(B) }));
    for (const p of [
      ['users', B, 'progress', 'c0'], ['users', B, 'private', 'profile'], ['users', B, 'private', 'meta'],
      ['boards', 'sipahi_all', 'entries', B], ['boards', 'sipahi_2026-W49', 'entries', B], ['presence', B],
      ['friends', B, 'list', A], ['friends', A, 'list', B], ['users', B], ['usernames', 'bob_99'],
    ]) await assertSucceeds(deleteDoc(doc(f, ...p)));
    // जाँच (नियम बंद करके): कुछ नहीं बचा, संदेश गुमनाम
    await seed(async (s) => {
      for (const p of [['users', B], ['usernames', 'bob_99'], ['presence', B], ['boards', 'sipahi_all', 'entries', B], ['friends', A, 'list', B]]) {
        if ((await getDoc(doc(s, ...p))).exists()) throw new Error('बचा: ' + p.join('/'));
      }
      const m = (await getDoc(doc(s, 'groups', G, 'messages', 'm1'))).data();
      if (m.uid !== 'deleted' || m.name !== '' || m.text !== 'हाय') throw new Error('गुमनाम नहीं');
      const g = (await getDoc(doc(s, 'groups', G))).data();
      if (g.members.includes(B)) throw new Error('ग्रुप में बचा');
    });
  });
});
