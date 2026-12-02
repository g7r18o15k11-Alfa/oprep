// OPrep firestore.rules — Coin Loot और सवाल-जवाब (v0.3.1) के emulator tests। चलाएँ (firebase/ में): npm test
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, collection, query, where, getDocs, limit,
  serverTimestamp, Timestamp, writeBatch, arrayUnion, arrayRemove, increment, Bytes,
} from 'firebase/firestore';

let env;
const A = 'alice', B = 'bob', C = 'chandan', D = 'dev', E = 'esha';
const ago = (sec) => Timestamp.fromMillis(Date.now() - sec * 1000);
const later = (sec) => Timestamp.fromMillis(Date.now() + sec * 1000);
const sha = (s) => createHash('sha256').update(s).digest('hex');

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
const NAMES = { [A]: 'alice_01', [B]: 'bob_99', [C]: 'chandan_k', [D]: 'dev_x', [E]: 'esha_s' };

async function seedUsers(coins = { [A]: 500, [B]: 500, [C]: 500, [D]: 500, [E]: 10 }) {
  await seed(async (f) => {
    for (const [u, c] of Object.entries(coins)) {
      await setDoc(doc(f, 'usernames', NAMES[u]), { uid: u });
      await setDoc(doc(f, 'users', u), {
        username: NAMES[u], earnedCoins: c, dayCoins: 0, dayStart: ago(3600), coinsAt: ago(3600), updatedAt: ago(3600),
      });
    }
  });
}

// ================================================================ Coin Loot
describe('Coin Loot — कमरा, entry, पॉट', () => {
  const R = 'room1', CODE = 'K7Q2ZP';
  const exp = () => later(3 * 3600);
  function roomDoc(over = {}) {
    return {
      host: A, code: CODE, mode: 'qa', size: 2, entry: 40, nq: 10, exam: 'sipahi', subj: 'polity', sname: 'राजव्यवस्था',
      players: [A], pot: 40, state: 'lobby', createdAt: serverTimestamp(), exp: exp(), ...over,
    };
  }
  function create(uid = A, over = {}, pOver = {}, codeOver = {}) {
    const f = db(uid);
    const b = writeBatch(f);
    const r = roomDoc({ host: uid, players: [uid], ...over });
    b.set(doc(f, 'loot', R), r);
    b.set(doc(f, 'lootCodes', r.code), { rid: R, host: uid, exp: r.exp, ...codeOver });
    b.set(doc(f, 'loot', R, 'lootP', uid), { name: NAMES[uid], team: 'A', paid: r.entry, ready: false, seen: serverTimestamp(), exp: r.exp, ...pOver });
    return b.commit();
  }
  async function seedRoom(over = {}, players = [A], extra = {}) {
    const e = Timestamp.fromMillis(Date.now() + 3 * 3600 * 1000);
    await seed(async (f) => {
      await setDoc(doc(f, 'loot', R), { ...roomDoc(), createdAt: ago(60), exp: e, players, pot: 40 * players.length, ...over });
      await setDoc(doc(f, 'lootCodes', CODE), { rid: R, host: A, exp: e });
      for (const [i, u] of players.entries()) {
        await setDoc(doc(f, 'loot', R, 'lootP', u), {
          name: NAMES[u], team: (extra.teams ?? ['A', 'B', 'A', 'B'])[i], paid: over.entry ?? 40, ready: extra.ready ?? false,
          seen: extra.seen?.[u] ?? ago(5), exp: e,
        });
      }
    });
    return e;
  }
  function join(uid, e, over = {}, pOver = {}) {
    const f = db(uid);
    const b = writeBatch(f);
    b.set(doc(f, 'loot', R, 'lootP', uid), { name: NAMES[uid], team: 'B', paid: 40, ready: false, seen: serverTimestamp(), exp: e, ...pOver });
    b.update(doc(f, 'loot', R), { players: arrayUnion(uid), pot: increment(40), ...over });
    return b.commit();
  }

  test('बनाना: entry = कमरे की entry, पॉट = entry, कोड उसी batch में, सिक्के काफ़ी हों', async () => {
    await seedUsers();
    await assertFails(create(E, { entry: 20, pot: 20 })); // सिर्फ़ 10 सिक्के कमाए
    await assertFails(create(A, {}, { paid: 20 })); // दिया entry अलग
    await assertFails(create(A, { pot: 80 })); // पॉट ≠ entry
    await assertFails(create(A, { players: [A, B] }));
    await assertFails(create(A, { entry: 30, pot: 30 }, { paid: 30 })); // 20/40/80 ही
    await assertFails(create(A, { mode: 'fff', nq: 10 })); // Fastest Finger: कम-से-कम 20 सवाल
    await assertFails(create(A, { size: 3 }));
    await assertFails(create(A, { exp: later(3 * 86400) })); // TTL ≤ 1 दिन
    await assertFails(create(A, { state: 'live' }));
    await assertSucceeds(create(A));
    // किसी और के कमरे का कोड नहीं
    await assertFails(setDoc(doc(db(B), 'lootCodes', 'ZZZZZZ'), { rid: R, host: B, exp: later(60) }));
    // कोड दोबारा नहीं (पहले से है)
    await assertFails(setDoc(doc(db(A), 'lootCodes', CODE), { rid: R, host: A, exp: later(60) }));
  });

  test('जुड़ना: सिर्फ़ ख़ुद को, पूरा entry देकर, पॉट +entry; भरा कमरा नहीं; छोड़ने पर entry वापस', async () => {
    await seedUsers();
    const e = await seedRoom();
    await assertFails(join(E, e)); // सिक्के कम
    await assertFails(join(B, e, { pot: increment(20) }));
    await assertFails(join(B, e, {}, { paid: 20 }));
    await assertFails(join(B, e, { players: arrayUnion(B, C), pot: increment(80) }));
    await assertFails(join(B, e, {}, { ready: true }));
    await assertSucceeds(join(B, e));
    await assertFails(join(C, e)); // 2 का कमरा भरा
    // B छोड़े: अपना खिलाड़ी-दस्तावेज़ मिटे + पॉट −entry
    const fb = db(B);
    const bad = writeBatch(fb);
    bad.update(doc(fb, 'loot', R), { players: arrayRemove(B), pot: increment(-20) });
    bad.delete(doc(fb, 'loot', R, 'lootP', B));
    await assertFails(bad.commit());
    const ok = writeBatch(fb);
    ok.update(doc(fb, 'loot', R), { players: arrayRemove(B), pot: increment(-40) });
    ok.delete(doc(fb, 'loot', R, 'lootP', B));
    await assertSucceeds(ok.commit());
    // host छोड़ नहीं सकता (रद्द करे)
    const fa = db(A);
    const h = writeBatch(fa);
    h.update(doc(fa, 'loot', R), { players: arrayRemove(A), pot: increment(-40) });
    h.delete(doc(fa, 'loot', R, 'lootP', A));
    await assertFails(h.commit());
  });

  test('शुरू: कोई भी खिलाड़ी (v0.3.7), सब तैयार, टीमें बराबर; खेल में टीम/तैयार नहीं बदलते', async () => {
    await seedUsers();
    await seedRoom({}, [A, B]);
    await assertFails(updateDoc(doc(db(A), 'loot', R), { state: 'live', startAt: serverTimestamp() })); // कोई तैयार नहीं
    await assertSucceeds(updateDoc(doc(db(A), 'loot', R, 'lootP', A), { ready: true }));
    await assertFails(updateDoc(doc(db(A), 'loot', R, 'lootP', B), { ready: true })); // दूसरे का नहीं
    await assertSucceeds(updateDoc(doc(db(B), 'loot', R, 'lootP', B), { ready: true }));
    await assertFails(updateDoc(doc(db(C), 'loot', R), { state: 'live', startAt: serverTimestamp() })); // खिलाड़ी नहीं
    // v0.3.7: host ही नहीं — कोई भी खिलाड़ी शुरू कर सकता है
    await assertSucceeds(updateDoc(doc(db(B), 'loot', R), { state: 'live', startAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(B), 'loot', R, 'lootP', B), { team: 'A' }));
    await assertFails(updateDoc(doc(db(A), 'loot', R), { entry: 80 }));
    // 4 खिलाड़ी: 3–1 टीमें नहीं
    await env.clearFirestore();
    await seedUsers();
    await seedRoom({ size: 4 }, [A, B, C, D], { ready: true, teams: ['A', 'A', 'A', 'B'] });
    await assertFails(updateDoc(doc(db(A), 'loot', R), { state: 'live', startAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db(C), 'loot', R, 'lootP', C), { team: 'B' }));
    await assertSucceeds(updateDoc(doc(db(A), 'loot', R), { state: 'live', startAt: serverTimestamp() }));
  });

  test('"मैं हूँ" (heartbeat): सर्वर-समय, 15 सेकंड से जल्दी नहीं', async () => {
    await seedUsers();
    await seedRoom({}, [A, B], { seen: { [A]: ago(40), [B]: ago(5) } });
    await assertSucceeds(updateDoc(doc(db(A), 'loot', R, 'lootP', A), { seen: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(B), 'loot', R, 'lootP', B), { seen: serverTimestamp() })); // 5 s पहले ही लिखा
    await assertFails(updateDoc(doc(db(A), 'loot', R, 'lootP', A), { seen: later(600) }));
    await assertFails(updateDoc(doc(db(A), 'loot', R, 'lootP', A), { paid: 80 }));
  });

  // ---- खेल
  async function live(mode = 'qa', size = 2, nq = 10) {
    await seedUsers();
    const players = size === 2 ? [A, B] : [A, B, C, D];
    return seedRoom({ mode, size, nq, state: 'live', startAt: ago(30) }, players, { ready: true });
  }
  const salt = 'a1b2c3d4e5f60718293a4b5c6d7e8f90';
  const payload = { id: 'sipahi-q-1', s: 'polity', q: 'भारत का संविधान कब लागू हुआ?', o: ['1947', '1949', '1950', '1952'] };
  function postQ(uid, i, k, e, over = {}) {
    return setDoc(doc(db(uid), 'loot', R, 'lootQ', String(i)), {
      by: uid, team: over.team ?? 'A', h: sha(`${R}:${i}:${k}:${salt}`), t: payload, ref: { e: 'sipahi', id: 'sipahi-q-1' },
      at: serverTimestamp(), exp: e, ...over,
    });
  }
  async function seedQ(i, k, e, { by = A, team = 'A', atSec = 5, revealed = false } = {}) {
    await seed((f) => setDoc(doc(f, 'loot', R, 'lootQ', String(i)), {
      by, team, h: sha(`${R}:${i}:${k}:${salt}`), t: payload, ref: {}, at: ago(atSec), exp: e,
      ...(revealed ? { k, salt, closedAt: ago(atSec - 2) } : {}),
    }));
  }
  const answer = (uid, i, c, e, over = {}) =>
    setDoc(doc(db(uid), 'loot', R, 'lootA', `${i}_${uid}`), { uid, i, c, at: serverTimestamp(), exp: e, ...over });
  const reveal = (uid, i, k, s = salt) => updateDoc(doc(db(uid), 'loot', R, 'lootQ', String(i)), { k, salt: s, closedAt: serverTimestamp() });

  test('सवाल: पाठ में उत्तर/व्याख्या नहीं; सही टीम/क्रम से; बाहरी पढ़ न सके', async () => {
    const e = await live('qa');
    await assertFails(postQ(A, 0, 2, e, { t: { ...payload, a: 2 } })); // उत्तर साथ नहीं भेज सकते
    await assertFails(postQ(A, 0, 2, e, { t: { ...payload, x: 'व्याख्या' } }));
    await assertFails(postQ(B, 0, 2, e, { team: 'B' })); // सवाल 0 टीम A का
    await assertFails(postQ(A, 0, 2, e, { at: ago(0) })); // सर्वर-समय ही
    await assertSucceeds(postQ(A, 0, 2, e));
    await assertFails(postQ(B, 1, 1, e, { team: 'B' })); // पिछला अभी खुला नहीं
    await assertFails(getDoc(doc(db(C), 'loot', R, 'lootQ', '0'))); // खिलाड़ी नहीं
    await assertSucceeds(getDoc(doc(db(B), 'loot', R, 'lootQ', '0')));
    await assertFails(postQ(A, 10, 2, e)); // nq = 10 → 0..9
  });

  test('Fastest Finger: सवाल सिर्फ़ host; उत्तर 3 s बाद से 23 s तक, सर्वर-समय, हर कोई एक बार अपना', async () => {
    const e = await live('fff', 2, 20);
    await assertFails(postQ(B, 0, 1, e, { team: 'H' }));
    await assertSucceeds(postQ(A, 0, 1, e, { team: 'H' }));
    await assertFails(answer(B, 0, 1, e)); // अभी 3 सेकंड नहीं हुए
    await env.clearFirestore();
    const e2 = await live('fff', 2, 20);
    await seedQ(0, 1, e2, { team: 'H', atSec: 6 });
    await assertFails(answer(B, 0, 1, e2, { at: ago(1) })); // फ़ोन की घड़ी नहीं
    await assertFails(setDoc(doc(db(B), 'loot', R, 'lootA', `0_${A}`), { uid: A, i: 0, c: 1, at: serverTimestamp(), exp: e2 })); // दूसरे का
    await assertFails(setDoc(doc(db(B), 'loot', R, 'lootA', `0_${B}`), { uid: B, i: 0, c: 1, at: serverTimestamp(), exp: e2, k: 1 }));
    await assertSucceeds(answer(B, 0, 3, e2));
    await assertFails(answer(B, 0, 1, e2)); // बदल नहीं सकते
    await assertSucceeds(answer(A, 0, 1, e2));
    await assertFails(answer(C, 0, 1, e2)); // खिलाड़ी नहीं
    await seedQ(1, 2, e2, { team: 'H', atSec: 30 });
    await assertFails(answer(B, 1, 2, e2)); // 23 सेकंड बीत गए
  });

  test('सवाल-जवाब: पूछने वाली टीम ख़ुद उत्तर नहीं दे सकती; 30 s की खिड़की', async () => {
    const e = await live('qa');
    await seedQ(0, 2, e, { atSec: 3 });
    await assertFails(answer(A, 0, 2, e));
    await assertSucceeds(answer(B, 0, 2, e));
    await seedQ(1, 0, e, { by: B, team: 'B', atSec: 40, revealed: false });
    await assertFails(answer(A, 1, 0, e));
  });

  test('उत्तर का ताला: खुलना सिर्फ़ लेखक, hash मिलने पर, एक बार; बिना उत्तर समय से पहले नहीं; खुलने के बाद उत्तर नहीं', async () => {
    const e = await live('qa');
    await seedQ(0, 2, e, { atSec: 3 });
    await assertFails(reveal(A, 0, 2)); // अभी किसी ने उत्तर नहीं दिया, 30 s भी नहीं हुए
    await assertSucceeds(answer(B, 0, 1, e));
    await assertFails(reveal(A, 0, 1)); // ग़लत उत्तर बताकर (hash नहीं मिलता)
    await assertFails(reveal(A, 0, 2, 'b'.repeat(32))); // ग़लत salt
    await assertFails(reveal(B, 0, 2)); // लेखक नहीं
    await assertSucceeds(reveal(A, 0, 2));
    await assertFails(reveal(A, 0, 3)); // दोबारा नहीं
    // खुलने के बाद उत्तर नहीं
    await seed((f) => deleteDoc(doc(f, 'loot', R, 'lootA', `0_${B}`)));
    await assertFails(answer(B, 0, 2, e));
    // समय पूरा (30 s) हो तो बिना उत्तर भी खुले
    await seedQ(1, 3, e, { by: B, team: 'B', atSec: 35 });
    await assertSucceeds(reveal(B, 1, 3));
    // अब अगला सवाल (2, टीम A)
    await assertSucceeds(postQ(A, 2, 0, e));
  });

  test('हिसाब: जोड़ = पॉट, कोई ऋणात्मक नहीं, सिर्फ़ खिलाड़ी, आख़िरी सवाल खुलने के बाद, एक ही बार', async () => {
    const e = await live('qa', 2, 10);
    const settle = (uid, pay, over = {}) => updateDoc(doc(db(uid), 'loot', R), { state: 'done', pay, endAt: serverTimestamp(), why: 'end', ...over });
    await seedQ(8, 1, e, { revealed: true, atSec: 20 });
    await assertFails(settle(A, { [A]: 50, [B]: 30 })); // सवाल 9 अभी नहीं हुआ
    await seedQ(9, 1, e, { by: B, team: 'B', revealed: true, atSec: 10 });
    await assertFails(settle(A, { [A]: 60, [B]: 30 })); // जोड़ 90 ≠ 80
    await assertFails(settle(A, { [A]: 90, [B]: -10 }));
    await assertFails(settle(A, { [A]: 80 })); // सबकी राशि
    await assertFails(settle(A, { [A]: 40, [C]: 40 }));
    await assertFails(settle(C, { [A]: 50, [B]: 30 })); // खिलाड़ी नहीं
    await assertFails(settle(A, { [A]: 50, [B]: 30 }, { pot: 100 }));
    await assertSucceeds(settle(B, { [A]: 50, [B]: 30 }));
    await assertFails(settle(A, { [A]: 80, [B]: 0 })); // दोबारा नहीं
    await assertFails(updateDoc(doc(db(A), 'loot', R), { pay: { [A]: 80, [B]: 0 } }));
    // हिसाब के बाद कोई सवाल नहीं खुलता / नया नहीं आता
    await seedQ(5, 2, e, { atSec: 40 });
    await assertFails(reveal(A, 5, 2));
  });

  test('60 सेकंड का नियम: बताया गया खिलाड़ी सच में ग़ायब हो तभी जल्दी ख़त्म', async () => {
    await seedUsers();
    await seedRoom({ state: 'live', startAt: ago(300) }, [A, B], { ready: true, seen: { [A]: ago(10), [B]: ago(20) } });
    const early = (uid, gone) => updateDoc(doc(db(uid), 'loot', R), { state: 'done', pay: { [A]: 40, [B]: 40 }, endAt: serverTimestamp(), why: 'left', gone });
    await assertFails(early(A, B)); // B 20 s पहले था
    await assertFails(early(A, C));
    await seed((f) => updateDoc(doc(f, 'loot', R, 'lootP', B), { seen: ago(75) }));
    await assertSucceeds(early(A, B));
  });

  test('लॉबी में रद्द: सिर्फ़ host, सबको पूरा entry वापस', async () => {
    await seedUsers();
    await seedRoom({}, [A, B]);
    const cancel = (uid, pay) => updateDoc(doc(db(uid), 'loot', R), { state: 'done', pay, endAt: serverTimestamp(), why: 'cancel' });
    await assertFails(cancel(B, { [A]: 40, [B]: 40 }));
    await assertFails(cancel(A, { [A]: 60, [B]: 20 }));
    await assertSucceeds(cancel(A, { [A]: 40, [B]: 40 }));
  });

  test('न्योता: सिर्फ़ अपने कमरे का, सिर्फ़ मित्र को; पाने वाला ही पढ़े', async () => {
    await seedUsers();
    const e = await seedRoom();
    await seed(async (f) => {
      await setDoc(doc(f, 'friends', A, 'list', B), { status: 'ok', username: 'bob_99', at: ago(60) });
      await setDoc(doc(f, 'friends', A, 'list', C), { status: 'out', username: 'chandan_k', at: ago(60) });
    });
    const inv = (from, to, over = {}) => setDoc(doc(db(from), 'lootInv', to, 'list', R), { from, name: NAMES[from], code: CODE, mode: 'qa', entry: 40, exp: e, at: serverTimestamp(), ...over });
    await assertFails(inv(A, C)); // अभी मित्र नहीं
    await assertFails(inv(B, D)); // कमरा B का नहीं
    await assertFails(inv(A, B, { code: 'AAAAAA' }));
    await assertSucceeds(inv(A, B));
    await assertSucceeds(getDocs(collection(db(B), 'lootInv', B, 'list')));
    await assertFails(getDocs(collection(db(C), 'lootInv', B, 'list')));
    await assertSucceeds(deleteDoc(doc(db(B), 'lootInv', B, 'list', R)));
  });

  test('सफ़ाई: ख़त्म होने पर host मिटाए; बीच में/बाहरी नहीं; समय (exp) बीतने पर कोई भी', async () => {
    const e = await live('qa');
    await seedQ(0, 2, e, { revealed: true });
    await assertFails(deleteDoc(doc(db(A), 'loot', R, 'lootQ', '0'))); // खेल चल रहा
    await seed((f) => updateDoc(doc(f, 'loot', R), { state: 'done', pay: { [A]: 40, [B]: 40 } }));
    await assertFails(deleteDoc(doc(db(B), 'loot', R, 'lootQ', '0'))); // host नहीं
    const fa = db(A);
    const b = writeBatch(fa);
    b.delete(doc(fa, 'loot', R, 'lootQ', '0'));
    b.delete(doc(fa, 'loot', R, 'lootP', A));
    b.delete(doc(fa, 'loot', R, 'lootP', B));
    b.delete(doc(fa, 'lootCodes', CODE));
    b.delete(doc(fa, 'loot', R));
    await assertSucceeds(b.commit());
    // बीत चुका कमरा: कोई भी (login)
    await seed((f) => setDoc(doc(f, 'loot', 'old'), { ...roomDoc(), createdAt: ago(9e4), exp: ago(60) }));
    await assertSucceeds(deleteDoc(doc(db(C), 'loot', 'old')));
  });
});

// ================================================================ सवाल-जवाब
describe('सवाल-जवाब', () => {
  const Q1 = '8200000000000abcd';
  async function seedQa(uid, over = {}) {
    await seed((f) => setDoc(doc(f, 'qaUser', uid), {
      dayStart: ago(3600), qN: 0, aN: 0, iN: 0, lastQ: Timestamp.fromMillis(0), lastA: Timestamp.fromMillis(0), lastI: Timestamp.fromMillis(0),
      acc: 72, att: 120, ...over,
    }));
  }
  function ask(uid, qid = Q1, over = {}, uOver = {}, img = null) {
    const f = db(uid);
    const b = writeBatch(f);
    b.set(doc(f, 'qa', qid), {
      uid, name: NAMES[uid], exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 किस अधिकार से जुड़ा है?', img: !!img,
      at: serverTimestamp(), ans: 0, ok: false, reports: 0, hidden: false, ...over,
    });
    b.update(doc(f, 'qaUser', uid), { qN: increment(1), lastQ: serverTimestamp(), ...(img ? { iN: increment(1), lastI: serverTimestamp() } : {}), ...uOver });
    if (img) b.set(doc(f, 'qa', qid, 'img', '0'), { b: img, uid, at: serverTimestamp(), exp: later(120 * 86400) });
    return b.commit();
  }
  async function seedQuestion(uid = A, qid = Q1, over = {}) {
    await seed((f) => setDoc(doc(f, 'qa', qid), {
      uid, name: NAMES[uid], exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 किस अधिकार से जुड़ा है?', img: false,
      at: ago(600), ans: 0, ok: false, reports: 0, hidden: false, ...over,
    }));
  }
  function reply(uid, qid = Q1, over = {}, uOver = {}) {
    const f = db(uid);
    const b = writeBatch(f);
    b.set(doc(f, 'qa', qid, 'ans', uid), {
      uid, name: NAMES[uid], text: 'जीवन और व्यक्तिगत स्वतंत्रता का अधिकार।', at: serverTimestamp(), votes: 0, ok: false, byAsker: false,
      reports: 0, hidden: false, ...over,
    });
    b.update(doc(f, 'qa', qid), { ans: increment(1) });
    b.update(doc(f, 'qaUser', uid), { aN: increment(1), lastA: serverTimestamp(), aq: arrayUnion(qid), ...uOver });
    return b.commit();
  }
  async function seedAnswer(uid, qid = Q1, over = {}) {
    await seed(async (f) => {
      await setDoc(doc(f, 'qa', qid, 'ans', uid), {
        uid, name: NAMES[uid], text: 'जीवन और व्यक्तिगत स्वतंत्रता।', at: ago(300), votes: 0, ok: false, byAsker: false, reports: 0, hidden: false, ...over,
      });
      await updateDoc(doc(f, 'qa', qid), { ans: increment(1) });
    });
  }
  function vote(voter, author, qid = Q1, over = {}) {
    const f = db(voter);
    const b = writeBatch(f);
    b.update(doc(f, 'qa', qid, 'ans', author), { votes: increment(1), ...over });
    b.set(doc(f, 'qa', qid, 'ans', author, 'v', voter), { at: serverTimestamp() });
    return b.commit();
  }

  test('दैनिक-गिनती दस्तावेज़: पहली बार शून्य से; दूसरे का नहीं पढ़/बदल सकते; प्रश्न-संख्या घट नहीं सकती', async () => {
    const z = Timestamp.fromMillis(0);
    const fresh = { dayStart: serverTimestamp(), qN: 0, aN: 0, iN: 0, lastQ: z, lastA: z, lastI: z, acc: 64, att: 80 };
    await assertFails(setDoc(doc(db(A), 'qaUser', A), { ...fresh, qN: 5 }));
    await assertFails(setDoc(doc(db(B), 'qaUser', A), fresh));
    await assertSucceeds(setDoc(doc(db(A), 'qaUser', A), fresh));
    await assertFails(getDoc(doc(db(B), 'qaUser', A)));
    await assertSucceeds(updateDoc(doc(db(A), 'qaUser', A), { acc: 70, att: 90 }));
    await assertFails(updateDoc(doc(db(A), 'qaUser', A), { att: 10 }));
    await assertFails(updateDoc(doc(db(A), 'qaUser', A), { qN: 0, aN: 0, dayStart: serverTimestamp() })); // 24 घंटे नहीं हुए
  });

  test('सवाल पूछना: कोई भी (login), अपने नाम से, गिनती उसी batch में; 60 s की दूरी; दिन में 10', async () => {
    await seedUsers();
    await seedQa(A);
    await assertFails(ask(A, Q1, { name: 'bob_99' })); // दूसरे का नाम
    await assertFails(ask(A, Q1, {}, { qN: increment(0), lastQ: Timestamp.fromMillis(0) })); // गिनती नहीं बढ़ी
    await assertFails(ask(A, Q1, { ans: 3 }));
    await assertFails(ask(A, Q1, { text: 'हाँ' })); // बहुत छोटा
    await assertFails(ask(A, Q1, { text: 'x'.repeat(601) }));
    await assertFails(ask(A, Q1, { hidden: true }));
    await assertSucceeds(ask(A));
    await assertFails(ask(A, '8200000000001zzzz')); // 60 सेकंड नहीं हुए
    await seedQa(B, { qN: 10, lastQ: ago(120) });
    await assertFails(ask(B, '8200000000002yyyy')); // आज के 10 पूरे
    await seedQa(C, { qN: 10, lastQ: ago(120), dayStart: ago(25 * 3600) });
    await assertSucceeds(ask(C, '8200000000003xxxx', {}, { qN: 1, aN: 0, iN: 0, dayStart: serverTimestamp() })); // नया दिन
    await assertFails(setDoc(doc(db(null), 'qa', '8200000000004wwww'), {
      uid: 'x', name: 'anon_x', exam: 'sipahi', subj: 'polity', text: 'बिना login का सवाल', img: false, at: serverTimestamp(), ans: 0, ok: false, reports: 0, hidden: false,
    }));
  });

  test('फ़ोटो: सवाल के साथ ही, ≤150 KB, दिन में 5; छिपे सवाल की फ़ोटो दूसरे नहीं खोल सकते', async () => {
    await seedUsers();
    await seedQa(A);
    const small = Bytes.fromUint8Array(new Uint8Array(120 * 1024).fill(7));
    const big = Bytes.fromUint8Array(new Uint8Array(151 * 1024).fill(7));
    await assertFails(ask(A, Q1, {}, {}, big));
    await assertSucceeds(ask(A, Q1, {}, {}, small));
    await assertSucceeds(getDoc(doc(db(B), 'qa', Q1, 'img', '0')));
    // अलग से (सवाल के बाद) फ़ोटो नहीं
    await assertFails(setDoc(doc(db(A), 'qa', Q1, 'img', '1'), { b: small, uid: A, at: serverTimestamp() }));
    await seedQa(B, { iN: 5, lastI: ago(300), lastQ: ago(300) });
    await assertFails(ask(B, '8200000000005vvvv', {}, {}, small)); // आज की 5 फ़ोटो पूरी
    await seed((f) => updateDoc(doc(f, 'qa', Q1), { hidden: true }));
    await assertFails(getDoc(doc(db(B), 'qa', Q1, 'img', '0')));
    await assertSucceeds(getDoc(doc(db(A), 'qa', Q1, 'img', '0'))); // अपनी
  });

  test('जवाब: सिर्फ़ योग्य (60%+, 50+ प्रश्न, सर्वर पर 100+ सिक्के), हर सवाल पर एक, गिनती +1; 20 s; दिन में 30', async () => {
    await seedUsers({ [A]: 500, [B]: 500, [C]: 500, [D]: 50, [E]: 500 });
    await seedQuestion(A);
    await seedQa(B, { acc: 55 });
    await assertFails(reply(B)); // 55%
    await seedQa(B, { acc: 72, att: 30 });
    await assertFails(reply(B)); // 30 प्रश्न ही
    await seedQa(D);
    await assertFails(reply(D)); // सर्वर पर 50 सिक्के
    await seedQa(C);
    await assertFails(reply(C, Q1, { name: 'alice_01' }));
    await assertFails(reply(C, Q1, { votes: 3, ok: true }));
    await assertSucceeds(reply(C));
    await assertFails(reply(C)); // दूसरा जवाब नहीं (update मना)
    await seedQa(E, { aN: 30, lastA: ago(60) });
    await assertFails(reply(E)); // आज के 30 पूरे
    await seedQa(E, { aN: 3, lastA: ago(5) });
    await assertFails(reply(E)); // 20 सेकंड नहीं हुए
    await seed((f) => updateDoc(doc(f, 'qa', Q1), { hidden: true }));
    await seedQa(E, { aN: 3, lastA: ago(60) });
    await assertFails(reply(E)); // छिपे सवाल पर नहीं
  });

  test('सत्यापन: 3 योग्य "सही" या पूछने वाला; लेखक ख़ुद नहीं; एक छात्र एक बार', async () => {
    await seedUsers({ [A]: 500, [B]: 500, [C]: 500, [D]: 500, [E]: 500 });
    await seedQuestion(A);
    await seedAnswer(B);
    for (const u of [A, B, C, D, E]) await seedQa(u);
    await seedQa(E, { acc: 40 });
    await assertFails(vote(B, B)); // अपना
    await assertFails(vote(E, B)); // योग्य नहीं
    await assertFails(vote(C, B, Q1, { ok: true })); // 1 वोट पर सत्यापित नहीं
    await assertSucceeds(vote(C, B));
    await assertFails(vote(C, B)); // दोबारा
    await assertSucceeds(vote(D, B));
    // तीसरा वोट: ok = true ज़रूरी
    await seed((f) => setDoc(doc(f, 'qaUser', 'fifth'), { dayStart: ago(3600), qN: 0, aN: 0, iN: 0, lastQ: ago(1e5), lastA: ago(1e5), lastI: ago(1e5), acc: 90, att: 400 }));
    await seed((f) => setDoc(doc(f, 'users', 'fifth'), { username: 'fifth_u', earnedCoins: 900, dayCoins: 0, dayStart: ago(3600), coinsAt: ago(3600), updatedAt: ago(3600) }));
    await assertFails(vote('fifth', B));
    await assertSucceeds(vote('fifth', B, Q1, { ok: true }));
    // सवाल पर "सत्यापित जवाब है"
    await assertFails(updateDoc(doc(db(C), 'qa', Q1), { ok: true, okBy: C }));
    await assertSucceeds(updateDoc(doc(db(C), 'qa', Q1), { ok: true, okBy: B }));
    // पूछने वाला सीधे सत्यापित करे; दूसरा नहीं
    await seedAnswer(C);
    await assertFails(updateDoc(doc(db(D), 'qa', Q1, 'ans', C), { byAsker: true, ok: true }));
    await assertSucceeds(updateDoc(doc(db(A), 'qa', Q1, 'ans', C), { byAsker: true, ok: true }));
  });

  test('शिकायत: एक छात्र एक बार; 3 पर अपने-आप छिपे; छिपे सवाल सूची में नहीं आते', async () => {
    await seedUsers();
    await seedQuestion(A);
    const rep = (uid, hidden = false) => {
      const f = db(uid);
      const b = writeBatch(f);
      b.update(doc(f, 'qa', Q1), { reports: increment(1), hidden });
      b.set(doc(f, 'qa', Q1, 'rep', uid), { at: serverTimestamp(), why: 'abuse' });
      return b.commit();
    };
    await assertFails(rep(B, true)); // 1 शिकायत पर नहीं छिपता
    await assertSucceeds(rep(B));
    await assertFails(rep(B)); // दोबारा नहीं
    await assertSucceeds(rep(C));
    await assertFails(rep(D, false)); // तीसरी पर छिपना ज़रूरी
    await assertSucceeds(rep(D, true));
    // सूची: hidden == false वाली query ही चलती है
    await assertFails(getDocs(query(collection(db(B), 'qa'), where('exam', '==', 'sipahi'), limit(20))));
    const r = await assertSucceeds(getDocs(query(collection(db(B), 'qa'), where('exam', '==', 'sipahi'), where('hidden', '==', false), limit(20))));
    if (r.size !== 0) throw new Error('छिपा सवाल दिखा');
    await assertFails(getDoc(doc(db(B), 'qa', Q1)));
    await assertSucceeds(getDoc(doc(db(A), 'qa', Q1))); // अपना सवाल लेखक देख सके
    await assertSucceeds(getDocs(query(collection(db(A), 'qa'), where('uid', '==', A), limit(50)))); // खाता मिटाने को अपने सब
    await assertFails(getDocs(query(collection(db(B), 'qa'), where('uid', '==', A), limit(50))));
    // जवाब पर शिकायत
    await seedQuestion(A, 'q2');
    await seedAnswer(B, 'q2');
    const f = db(C);
    const b = writeBatch(f);
    b.update(doc(f, 'qa', 'q2', 'ans', B), { reports: increment(1), hidden: false });
    b.set(doc(f, 'qa', 'q2', 'ans', B, 'rep', C), { at: serverTimestamp(), why: 'wrong' });
    await assertSucceeds(b.commit());
    await assertSucceeds(getDoc(doc(db(C), 'qa', 'q2', 'ans', B, 'rep', C)));
    await assertFails(getDoc(doc(db(D), 'qa', 'q2', 'ans', B, 'rep', C))); // किसने शिकायत की — दूसरे नहीं देखते
  });

  test('खाता मिटाना: अपने सवाल/जवाब गुमनाम, फ़ोटो हटे; दूसरे के नहीं', async () => {
    await seedUsers();
    await seedQuestion(A, Q1, { img: true });
    await seed((f) => setDoc(doc(f, 'qa', Q1, 'img', '0'), { b: Bytes.fromUint8Array(new Uint8Array(10)), uid: A, at: ago(600) }));
    await seedAnswer(B);
    await assertFails(updateDoc(doc(db(B), 'qa', Q1), { uid: 'deleted', name: '', img: false }));
    await assertFails(deleteDoc(doc(db(B), 'qa', Q1, 'img', '0')));
    await assertSucceeds(deleteDoc(doc(db(A), 'qa', Q1, 'img', '0')));
    await assertSucceeds(updateDoc(doc(db(A), 'qa', Q1), { uid: 'deleted', name: '', img: false }));
    await assertFails(updateDoc(doc(db(A), 'qa', Q1, 'ans', B), { uid: 'deleted', name: '' }));
    await assertSucceeds(updateDoc(doc(db(B), 'qa', Q1, 'ans', B), { uid: 'deleted', name: '' }));
    await assertFails(updateDoc(doc(db(B), 'qa', Q1, 'ans', B), { text: 'बदला' }));
    await assertSucceeds(deleteDoc(doc(db(A), 'qaUser', A)));
  });
});
