import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { parseDate } from '../src/dates.mjs';
import { checkTarget, isInternalHost, resolveUrl } from '../src/net.mjs';

test('what a reader might type becomes an https address', () => {
  assert.equal(checkTarget('example.com/feed').url, 'https://example.com/feed');
  assert.equal(checkTarget(' http://example.com/feed?a=b#c ').url, 'https://example.com/feed?a=b#c');
  assert.equal(checkTarget('http://example.com:80/feed').url, 'https://example.com/feed');
  assert.equal(checkTarget('feed://example.com/x').url, 'https://example.com/x');
  assert.equal(checkTarget('https://example.com:8443/x').url, 'https://example.com:8443/x');
});

test('what is not a web address is refused', () => {
  for (const bad of ['', 'two words', 'https://', 'https://user:pw@example.com/', 'ftp://example.com', 'https://exa\nmple.com', 'https://example.com:99999999/', 'javascript:alert(1)']) {
    assert.equal(checkTarget(bad).ok, false, bad);
  }
});

test('internal addresses, against the vectors the iOS and web guards use', () => {
  const vectors = JSON.parse(readFileSync(new URL('../../apple/shared/host-guard-vectors.json', import.meta.url)));
  assert.ok(vectors.cases.length > 5);
  for (const { host, blocked } of vectors.cases) assert.equal(isInternalHost(host.includes(':') && !host.startsWith('[') ? `[${host}]` : host), blocked, host);
  // Not by prefix alone: those guards also refuse football clubs.
  for (const ok of ['fcbarcelona.com', 'fdic.gov', '8.8.8.8', 'example.com', '172.32.0.1', '[2606:4700::1111]']) assert.equal(isInternalHost(ok), false, ok);
});

test('relative links resolve as a browser would', () => {
  const base = 'https://a.example/x/y/z.html?q=1';
  for (const href of ['/p', 'p', '../p', './p?r=2', '?s', '//b.example/p', 'https://c.example', '../../../../p', '..', 'p/#frag', './']) {
    const want = new URL(href, base).href;
    const got = resolveUrl(base, href);
    assert.equal(new URL(got).href, want, href);
  }
  for (const no of ['mailto:x@y.example', 'javascript:1', 'data:text/html,x', '']) assert.equal(resolveUrl(base, no), null, no);
});

test('dates as feeds write them', () => {
  const at = Date.UTC(2026, 11, 2, 13, 5, 9);
  for (const s of ['Wed, 02 Dec 2026 13:05:09 GMT', '2 Dec 2026 13:05:09 +0000', 'Wed, 2 Dec 26 13:05:09 Z', '2026-12-02T13:05:09Z', '2026-12-02T18:35:09+05:30', '2026-12-02 13:05:09',
    'Wed, 02 Dec 2026 08:05:09 EST', 'Wednesday, 02 December 2026 13:05:09 +0000', '2026-12-02T13:05:09.123456Z', '20261202T130509Z']) {
    assert.equal(parseDate(s), at, s);
  }
  assert.equal(parseDate('2026-12-02'), Date.UTC(2026, 11, 2));
  for (const bad of ['', null, 'yesterday', '32 Foo 2026', '2026-13-01']) assert.equal(parseDate(bad), null, String(bad));
});
