import { test } from 'node:test';
import assert from 'node:assert/strict';
import { acceptLabel, text, typeOf } from './text';

test('हिंदी/English शब्द और खाने भरना', () => {
  assert.deepEqual(text('live', 'hi', { u: 'rahul', t: 'इतिहास', n: '10' }), ['@rahul ने आपको लाइव चैलेंज भेजा है', 'इतिहास · 10 प्रश्न — 2 मिनट के अंदर स्वीकार करें।']);
  assert.equal(text('live', 'en', { u: 'rahul', t: 'x', n: '20' })[0], '@rahul sent you a live challenge');
  assert.equal(text('group', undefined, { g: 'टीम' })[0], 'आपको स्टडी ग्रुप "टीम" में जोड़ा गया है');
  assert.equal(typeOf('fr_ch'), 'friend');
  assert.equal(typeOf('live'), 'challenge');
  assert.equal(typeOf('loot'), 'loot');
  assert.equal(acceptLabel('hi'), 'स्वीकार करें');
  assert.equal(acceptLabel(undefined), 'स्वीकार करें');
  assert.equal(acceptLabel('en'), 'Accept');
  // v0.3.7 ग्रुप-संदेश: 'group' switch से ही बंद/चालू
  // v0.3.8: सिर्फ़ "@username" + संदेश (≤ 80), ग्रुप का नाम नहीं
  assert.deepEqual(text('group_msg', 'hi', { u: 'neha', g: 'टीम', t: 'कल 6 बजे टेस्ट' }), ['@neha', 'कल 6 बजे टेस्ट']);
  assert.deepEqual(text('group_msg', 'en', { u: 'neha', g: 'Team', t: 'x'.repeat(100) }), ['@neha', 'x'.repeat(80)]);
  assert.equal(typeOf('group_msg'), 'group');
  assert.deepEqual(text('report', 'hi', { t: 'गाली' }), ['नई रिपोर्ट आई है', 'गाली']);
  assert.equal(typeOf('report'), 'group');
});
