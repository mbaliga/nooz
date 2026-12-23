import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';
import { isInternalHost } from '../src/net.mjs';

const { cases } = JSON.parse(readFileSync(new URL('./host-guard-vectors.json', import.meta.url), 'utf8'));

// The web reader's guards are private to its two server functions, so they are
// read out of those files: a change there is a change here.
const webGuard = (file) => {
  const m = /function isBlockedTarget\(hostname\) \{[\s\S]*?\n\}/.exec(readFileSync(new URL(`../../web/api/${file}`, import.meta.url), 'utf8'));
  assert.ok(m, file);
  return vm.runInNewContext(`(${m[0]})`);
};

for (const [name, guard] of [
  ['native', (h) => isInternalHost(h.includes(':') && !h.startsWith('[') ? `[${h}]` : h)],
  ['web/api/feed.js', webGuard('feed.js')],
  ['web/api/article.js', webGuard('article.js')],
]) {
  test(`addresses inside a private network are refused, and football clubs are not: ${name}`, () => {
    assert.ok(cases.length > 10);
    for (const c of cases) assert.equal(guard(c.host), c.blocked, c.host);
  });
}
