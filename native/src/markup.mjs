// A small tolerant parser for feeds (XML) and article pages (HTML), giving both
// the same plain tree. Qt's own XML reader stops at the first error, and real
// feeds have errors; it has no HTML parser at all.
//
// Node: { tag, attrs, kids, up } for an element, { text } for text.
// Tag names are lower case with any namespace prefix kept ("media:thumbnail").
//
// Nothing here runs or fetches anything: markup in, data out.

const VOID = { area: 1, base: 1, br: 1, col: 1, embed: 1, hr: 1, img: 1, input: 1, link: 1, meta: 1, param: 1, source: 1, track: 1, wbr: 1 };
const RAW = { script: 1, style: 1, textarea: 1, title: 1, noscript: 0 };
// An opening tag on the left closes an open one on the right, as browsers do.
const CLOSES = {
  li: ['li'], dt: ['dt', 'dd'], dd: ['dt', 'dd'], tr: ['tr', 'td', 'th'], td: ['td', 'th'], th: ['td', 'th'], option: ['option'],
};
const CLOSES_P = {
  address: 1, article: 1, aside: 1, blockquote: 1, div: 1, dl: 1, fieldset: 1, figure: 1, footer: 1, form: 1, h1: 1, h2: 1, h3: 1,
  h4: 1, h5: 1, h6: 1, header: 1, hr: 1, main: 1, nav: 1, ol: 1, p: 1, pre: 1, section: 1, table: 1, ul: 1,
};
// Boundaries an implied close does not reach past.
const SCOPE = { ul: 1, ol: 1, table: 1, article: 1, section: 1, body: 1, td: 1, th: 1 };

const MAX_DEPTH = 300;

const NAMED = {
  nbsp: 160, amp: 38, lt: 60, gt: 62, quot: 34, apos: 39, hellip: 8230, mdash: 8212, ndash: 8211, rsquo: 8217, lsquo: 8216,
  ldquo: 8220, rdquo: 8221, sbquo: 8218, bdquo: 8222, laquo: 171, raquo: 187, copy: 169, reg: 174, trade: 8482, deg: 176,
  middot: 183, bull: 8226, euro: 8364, pound: 163, yen: 165, cent: 162, sect: 167, para: 182, times: 215, divide: 247, frac12: 189,
  frac14: 188, frac34: 190, iexcl: 161, iquest: 191, shy: 173, zwnj: 8204, zwj: 8205, lrm: 8206, rlm: 8207, ensp: 8194, emsp: 8195,
  thinsp: 8201, aacute: 225, eacute: 233, iacute: 237, oacute: 243, uacute: 250, ntilde: 241, uuml: 252, ouml: 246, auml: 228,
  szlig: 223, ccedil: 231, egrave: 232, agrave: 224, ecirc: 234, acirc: 226, ocirc: 244, icirc: 238, ucirc: 251, euml: 235, iuml: 239,
  aring: 229, aelig: 230, oslash: 248, Eacute: 201, Aacute: 193, Uuml: 220, Ouml: 214, Auml: 196, Ccedil: 199, Agrave: 192, Ntilde: 209,
  larr: 8592, rarr: 8594, uarr: 8593, darr: 8595, minus: 8722, prime: 8242, infin: 8734, ne: 8800, le: 8804, ge: 8805,
};

function fromCode(code) {
  if (!(code > 0) || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) return '\ufffd';
  // Windows-1252 numbers written as if they were Unicode, which browsers also mend.
  if (code === 146) return '\u2019';
  if (code === 145) return '\u2018';
  if (code === 147) return '\u201c';
  if (code === 148) return '\u201d';
  if (code === 150) return '\u2013';
  if (code === 151) return '\u2014';
  if (code === 133) return '\u2026';
  if (code <= 0xffff) return String.fromCharCode(code);
  const c = code - 0x10000;
  return String.fromCharCode(0xd800 + (c >> 10), 0xdc00 + (c & 0x3ff));
}

export function unescapeEntities(s) {
  if (!s || s.indexOf('&') < 0) return s || '';
  return s.replace(/&(#[xX][0-9a-fA-F]{1,6}|#[0-9]{1,7}|[A-Za-z][A-Za-z0-9]{1,7});/g, (whole, name) => {
    if (name.charAt(0) === '#') {
      const hex = name.charAt(1) === 'x' || name.charAt(1) === 'X';
      return fromCode(parseInt(name.substring(hex ? 2 : 1), hex ? 16 : 10));
    }
    const code = Object.prototype.hasOwnProperty.call(NAMED, name) ? NAMED[name] : 0;
    return code ? String.fromCharCode(code) : whole;
  });
}

function parseAttrs(src) {
  const attrs = {};
  const re = /([^\s"'<>\/=]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?/g;
  let m;
  while ((m = re.exec(src)) !== null) {
    const name = m[1].toLowerCase();
    if (!Object.prototype.hasOwnProperty.call(attrs, name)) {
      const raw = m[2] !== undefined ? m[2] : m[3] !== undefined ? m[3] : m[4] !== undefined ? m[4] : '';
      attrs[name] = unescapeEntities(raw);
    }
  }
  return attrs;
}

/** Index just past the `>` that ends a tag starting at `from`, minding quotes. -1 when it never ends. */
function tagEnd(s, from) {
  let quote = '';
  for (let i = from; i < s.length; i++) {
    const c = s.charAt(i);
    if (quote) {
      if (c === quote) quote = '';
    } else if ((c === '"' || c === "'") && /=\s*$/.test(s.substring(Math.max(from, i - 4), i))) quote = c;
    else if (c === '>') return i + 1;
  }
  return -1;
}

export function parseMarkup(source, html) {
  const s = String(source || '');
  const root = { tag: '#root', attrs: {}, kids: [], up: null, depth: 0 };
  let at = root;
  let i = 0;
  let lower = null; // of the whole source, made once and only if a <script> needs its end found

  const addText = (t, raw) => {
    if (t) at.kids.push({ text: raw ? t : unescapeEntities(t) });
  };
  const closeNamed = (tag) => {
    for (let n = at; n && n !== root; n = n.up) {
      if (n.tag === tag) { at = n.up; return; }
    }
  };
  const closeImplied = (tag) => {
    const names = CLOSES[tag];
    if (names) {
      for (let n = at; n && n !== root && !(SCOPE[n.tag] && names.indexOf(n.tag) < 0); n = n.up) {
        if (names.indexOf(n.tag) >= 0) { at = n.up; break; }
      }
    }
    if (CLOSES_P[tag]) {
      for (let n = at; n && n !== root && !SCOPE[n.tag]; n = n.up) {
        if (n.tag === 'p') { at = n.up; break; }
      }
    }
  };

  while (i < s.length) {
    const lt = s.indexOf('<', i);
    if (lt < 0) { addText(s.substring(i)); break; }
    if (lt > i) addText(s.substring(i, lt));
    if (s.substr(lt, 4) === '<!--') {
      const commentEnd = s.indexOf('-->', lt + 4);
      i = commentEnd < 0 ? s.length : commentEnd + 3;
      continue;
    }
    if (s.substr(lt, 9) === '<![CDATA[') {
      const dataEnd = s.indexOf(']]>', lt + 9);
      addText(s.substring(lt + 9, dataEnd < 0 ? s.length : dataEnd), true);
      i = dataEnd < 0 ? s.length : dataEnd + 3;
      continue;
    }
    const next = s.charAt(lt + 1);
    if (next === '!' || next === '?') {
      const oddEnd = s.indexOf('>', lt);
      i = oddEnd < 0 ? s.length : oddEnd + 1;
      continue;
    }
    if (next === '/') {
      const closeEnd = s.indexOf('>', lt);
      if (closeEnd < 0) break;
      closeNamed(s.substring(lt + 2, closeEnd).trim().toLowerCase());
      i = closeEnd + 1;
      continue;
    }
    if (!/[A-Za-z_]/.test(next)) { addText('<'); i = lt + 1; continue; }

    const end = tagEnd(s, lt + 1);
    if (end < 0) { addText(s.substring(lt)); break; }
    let inner = s.substring(lt + 1, end - 1);
    const selfClosed = inner.charAt(inner.length - 1) === '/';
    if (selfClosed) inner = inner.substring(0, inner.length - 1);
    const name = /^[^\s\/>]+/.exec(inner)[0];
    const tag = name.toLowerCase();
    if (html) closeImplied(tag);
    const node = { tag, attrs: parseAttrs(inner.substring(name.length)), kids: [], up: at, depth: at.depth + 1 };
    at.kids.push(node);
    i = end;
    if (html && RAW[tag]) {
      if (lower === null) lower = s.toLowerCase();
      const close = lower.indexOf('</' + tag, end);
      const stop = close < 0 ? s.length : close;
      if (tag === 'title' || tag === 'textarea') node.kids.push({ text: unescapeEntities(s.substring(end, stop)) });
      const gt = close < 0 ? -1 : s.indexOf('>', close);
      i = gt < 0 ? s.length : gt + 1;
      continue;
    }
    // Past this depth a page is broken or hostile, and everything below walks the
    // tree by recursion: keep the text, stop nesting.
    if (!selfClosed && !(html && VOID[tag]) && node.depth < MAX_DEPTH) at = node;
  }
  return root;
}

/** "media:thumbnail" -> "thumbnail": feeds use prefixes inconsistently. */
export function local(node) {
  const colon = node.tag ? node.tag.indexOf(':') : -1;
  return colon < 0 ? node.tag : node.tag.substring(colon + 1);
}

export function each(node, fn) {
  for (const kid of node.kids || []) {
    if (kid.tag) { if (fn(kid) !== false) each(kid, fn); }
  }
}

export function find(node, test) {
  let hit = null;
  each(node, (n) => { if (hit) return false; if (test(n)) { hit = n; return false; } return true; });
  return hit;
}

export function findAll(node, test) {
  const out = [];
  each(node, (n) => { if (test(n)) out.push(n); });
  return out;
}

export const children = (node, name) => node.kids.filter((k) => k.tag && local(k) === name);
export const child = (node, name) => children(node, name)[0] || null;

const BLOCK = { p: 1, div: 1, br: 1, li: 1, ul: 1, ol: 1, tr: 1, td: 1, th: 1, table: 1, h1: 1, h2: 1, h3: 1, h4: 1, h5: 1, h6: 1, blockquote: 1, section: 1, article: 1, figure: 1, figcaption: 1 };

/** All text below [node], exactly as written. */
export function rawText(node) {
  if (!node) return '';
  if (node.text !== undefined) return node.text;
  let out = '';
  for (const kid of node.kids) out += rawText(kid);
  return out;
}

/** Text as read: spaces collapsed, and a space where one block meets the next. */
export function text(node) {
  const walk = (n) => {
    if (n.text !== undefined) return n.text;
    let out = '';
    for (const kid of n.kids) out += walk(kid);
    return BLOCK[n.tag] ? ' ' + out + ' ' : out;
  };
  return node ? squash(walk(node)) : '';
}

export const squash = (s) => String(s || '').replace(/[\s\u00a0]+/g, ' ').trim();

/** Clean display text from a feed's title or summary, which may be plain, escaped or real markup. */
export function plain(s) {
  if (!s) return '';
  if (s.indexOf('<') < 0 && s.indexOf('&') < 0) return squash(s);
  return text(parseMarkup(s, true));
}
