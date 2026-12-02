import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Duel, duelAction, GONE_MS, INVITE_MS, inviteLeft, START_LEAD_MS, startDecision } from './duel';

const base: Duel = { a: 'alice', b: 'bob', an: 'alice', title: 'इतिहास', n: 10, seed: 7, state: 'invite', at: 1_000_000 };

test('नया न्योता → push; दोबारा वही लिखावट / दूसरी स्थिति → कुछ नहीं', () => {
  assert.equal(duelAction(undefined, base), 'push');
  assert.equal(duelAction({ ...base, state: 'done' }, base), 'push'); // पिछला मैच ख़त्म, फिर से भेजा
  assert.equal(duelAction(base, { ...base, seed: 8 }), 'push'); // नया seed = नया न्योता
  assert.equal(duelAction(base, base), 'none');
  assert.equal(duelAction(base, undefined), 'none'); // मिटाया
  assert.equal(duelAction(base, { ...base, state: 'declined' }), 'none');
  assert.equal(duelAction(base, { ...base, state: 'cancelled' }), 'none');
});

test('स्वीकार → शुरुआत; अपनी ही लिखावट (accepted → live) पर दोबारा नहीं; फ़ोन ने पहले शुरू कर दिया तो नहीं', () => {
  const acc = { ...base, state: 'accepted' };
  assert.equal(duelAction(base, acc), 'start');
  assert.equal(duelAction(acc, { ...acc, state: 'live', startAt: 5 }), 'none');
  assert.equal(duelAction(base, { ...acc, startAt: 5 }), 'none');
});

test('शुरुआत = सर्वर-समय + 4 s, अगर भेजने वाला अभी कमरे में (15 s); नहीं तो मैच बंद, जीत किसी की नहीं', () => {
  const acc: Duel = { ...base, state: 'accepted' };
  const now = 2_000_000;
  assert.deepEqual(startDecision(acc, { g: 7, seen: now - 3_000 }, now), { state: 'live', startAt: now + START_LEAD_MS });
  assert.deepEqual(startDecision(acc, { g: 7, seen: now - GONE_MS - 1 }, now), { state: 'done', why: 'left', gone: 'alice' });
  assert.deepEqual(startDecision(acc, { g: 6, seen: now }, now), { state: 'done', why: 'left', gone: 'alice' }); // पिछले मैच का "मैं हूँ"
  assert.deepEqual(startDecision(acc, undefined, now), { state: 'done', why: 'left', gone: 'alice' });
  assert.equal(startDecision({ ...acc, startAt: now }, { g: 7, seen: now }, now), null);
  assert.equal(startDecision({ ...acc, state: 'live' }, { g: 7, seen: now }, now), null);
});

test('न्योते का बचा समय (push का ttl); 2 मिनट बाद भेजें नहीं', () => {
  assert.equal(inviteLeft(base, base.at!), INVITE_MS);
  assert.equal(inviteLeft(base, base.at! + 30_000), 90_000);
  assert.equal(inviteLeft(base, base.at! + INVITE_MS + 1), 0);
  assert.equal(inviteLeft({ ...base, at: undefined }, 0), INVITE_MS);
});
