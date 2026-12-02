// v0.3.4 config/promo — promo-रिकॉर्डिंग की allowlist (सिर्फ़ SHA-256 hash)। चलाएँ (firebase/ में): npm test
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs } from 'firebase/firestore';

let env;
const A = 'alice';
const HASH = 'a'.repeat(64);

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

describe('config/promo (v0.3.4)', () => {
  test('signed-in पढ़ सकते हैं; बिना login नहीं; सूची नहीं', async () => {
    await seed((f) => setDoc(doc(f, 'config', 'promo'), { h: [HASH] }));
    await assertSucceeds(getDoc(doc(db(A), 'config', 'promo')));
    await assertFails(getDoc(doc(db(null), 'config', 'promo')));
    await assertFails(getDocs(collection(db(A), 'config')));
  });
  test('client से कोई नहीं लिख/बदल/मिटा सकता (allowlist में ख़ुद को जोड़ना असंभव)', async () => {
    await assertFails(setDoc(doc(db(A), 'config', 'promo'), { h: [HASH] }));
    await seed((f) => setDoc(doc(f, 'config', 'promo'), { h: [] }));
    await assertFails(updateDoc(doc(db(A), 'config', 'promo'), { h: [HASH] }));
    await assertFails(deleteDoc(doc(db(A), 'config', 'promo')));
    await assertFails(setDoc(doc(db(null), 'config', 'promo'), { h: [HASH] }));
  });
  test('config का कोई दूसरा doc खुला नहीं', async () => {
    await seed((f) => setDoc(doc(f, 'config', 'other'), { x: 1 }));
    await assertFails(getDoc(doc(db(A), 'config', 'other')));
  });
});
