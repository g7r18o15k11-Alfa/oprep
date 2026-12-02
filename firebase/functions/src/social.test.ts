import { test } from 'node:test';
import assert from 'node:assert/strict';
import { excerpt, groupMsgTargets, inviteShouldPush } from './social';

test('न्योता: नया → push; "फिर याद दिलाएँ" (at बदला) → push; वही/मिटाया → नहीं', () => {
  assert.equal(inviteShouldPush(undefined, { at: 5 }), true);
  assert.equal(inviteShouldPush({ at: 5 }, { at: 9 }), true);
  assert.equal(inviteShouldPush({ at: 5 }, { at: 5 }), false);
  assert.equal(inviteShouldPush({ at: 5 }, undefined), false);
  assert.equal(inviteShouldPush({ at: 5 }, {}), false);
});

test('ग्रुप-संदेश: लेखक को नहीं, दोहराव नहीं, deleted नहीं, अधिकतम 10', () => {
  assert.deepEqual(groupMsgTargets(['a', 'b', 'c'], 'b'), ['a', 'c']);
  assert.deepEqual(groupMsgTargets(['a', 'a', 'deleted', 7], 'x'), ['a']);
  assert.deepEqual(groupMsgTargets(undefined, 'x'), []);
  assert.equal(groupMsgTargets(Array.from({ length: 15 }, (_, i) => `u${i}`), 'z').length, 10);
});

test('अंश: छोटा, एक पंक्ति', () => {
  assert.equal(excerpt('  नमस्ते\n  सब  '), 'नमस्ते सब');
  assert.equal(excerpt('x'.repeat(100)).length, 80);
  assert.equal(excerpt(undefined), '');
});
