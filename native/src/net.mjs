// What Nooz will and will not ask the network for.

/** Splits an http(s) address, or null when it is not one. No WHATWG URL in Qt's engine. */
export function parseUrl(url) {
  const s = String(url || '').trim();
  if (!s || s.length > 4096 || /[\u0000-\u0020\u007f-\u009f\\]/.test(s)) return null;
  const m = /^(https?):\/\/([^\/?#]*)([^?#]*)(\?[^#]*)?(#.*)?$/i.exec(s);
  if (!m || !m[2] || m[2].indexOf('@') >= 0) return null;
  const hm = /^(\[[0-9a-fA-F:.]+\]|[^:\[\]]+)(?::(\d{1,5}))?$/.exec(m[2]);
  if (!hm) return null;
  return { scheme: m[1].toLowerCase(), host: hm[1].toLowerCase(), port: hm[2] || '', path: m[3] || '/', query: m[4] || '', hash: m[5] || '' };
}

const join = (u, path, query, hash) => u.scheme + '://' + u.host + (u.port ? ':' + u.port : '') + path + (query || '') + (hash || '');

/** A link found on a page, made whole. Null for anything that is not a web address. */
export function resolveUrl(base, href) {
  const h = String(href || '').trim();
  if (/^https?:\/\//i.test(h)) return parseUrl(h) ? h : null;
  const b = parseUrl(base);
  if (!b || !h || /^[a-z][a-z0-9+.-]*:/i.test(h)) return null;
  if (h.substr(0, 2) === '//') return resolveUrl(base, b.scheme + ':' + h);
  if (h.charAt(0) === '#') return join(b, b.path, b.query, h);
  if (h.charAt(0) === '?') return join(b, b.path, h);
  const cut = h.search(/[?#]/);
  const path = cut < 0 ? h : h.substring(0, cut);
  const rest = cut < 0 ? '' : h.substring(cut);
  const parts = (path.charAt(0) === '/' ? path : b.path.replace(/[^\/]*$/, '') + path).split('/');
  const out = [];
  parts.forEach((p, i) => {
    const last = i === parts.length - 1;
    if (p === '..') { if (out.length > 1) out.pop(); if (last) out.push(''); } else if (p === '.') { if (last) out.push(''); } else out.push(p);
  });
  return join(b, out.join('/') || '/', rest);
}

/** True for a host that names this device or the network it is on. A feed has no business sending the app there. */
export function isInternalHost(host) {
  const h = String(host || '').toLowerCase().replace(/\.$/, '');
  if (h === 'localhost' || /\.(localhost|local|internal|home\.arpa)$/.test(h)) return true;
  const v4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(h);
  if (v4) {
    const a = +v4[1];
    const b = +v4[2];
    return a === 127 || a === 10 || a === 0 || a > 223 || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) || (a === 169 && b === 254) || (a === 100 && b >= 64 && b <= 127);
  }
  if (/^(0x[0-9a-f]+|\d+)(\.(0x[0-9a-f]+|\d+)){0,3}$/.test(h)) return true;
  if (h.charAt(0) === '[') {
    const v6 = h.substring(1, h.length - 1);
    // The prefixes only mean anything inside brackets: "fcbarcelona.com" is a football club.
    return v6 === '::' || v6 === '::1' || /^f[cd]/.test(v6) || /^fe[89ab]/.test(v6) || /^::ffff:/.test(v6);
  }
  return h.indexOf('.') < 0;
}

/**
 * The address to fetch for something the reader typed or a feed linked to.
 * A bare "example.com/feed" becomes https; http is upgraded, since every feed in
 * the catalogue answers on https and nothing should travel in the clear.
 * -> { ok: true, url } or { ok: false, error: a key in the string catalogue }
 */
export function checkTarget(input) {
  let s = String(input || '').trim();
  if (!s) return { ok: false, error: 'net_not_an_address' };
  if (/^feed:/i.test(s)) s = s.replace(/^feed:(\/\/)?/i, '');
  if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(s)) s = 'https://' + s;
  s = s.replace(/^http:\/\//i, 'https://').replace(/^(https:\/\/[^\/?#]*):80(?=[\/?#]|$)/i, '$1');
  const u = parseUrl(s);
  if (!u) return { ok: false, error: 'net_not_an_address' };
  if (isInternalHost(u.host)) return { ok: false, error: 'net_internal' };
  return { ok: true, url: s };
}
