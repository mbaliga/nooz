// The dictionary a reader may download: Webster's of 1913, one flat JSON object of
// { word: meaning }, kept in the same database as everything else and looked up on
// the device. A port of DictionaryRepository.kt's lookup and DictionaryFormatting.kt.

export const DICTIONARY = {
  id: 'websters-1913',
  name: 'Webster\u2019s 1913',
  url: 'https://raw.githubusercontent.com/matthewreagan/WebstersEnglishDictionary/master/dictionary.json',
  megabytes: 22,
  maxBytes: 40000000,
};

/** The word as it is written, then the base forms an English ending may hide: "quibbles" is under "quibble". */
export function wordForms(word) {
  const w = String(word || '').replace(/\u2019/g, "'").toLowerCase();
  const out = [w];
  const add = (s) => { if (s.length >= 2 && out.indexOf(s) < 0) out.push(s); };
  const ends = (s) => w.substr(-s.length) === s;
  const less = (n) => w.substr(0, w.length - n);
  if (ends("'s")) add(less(2));
  if (ends('ies') && w.length > 4) add(less(3) + 'y');
  else if (ends('es') && w.length > 3) { add(less(2)); add(less(1)); } else if (ends('s') && !ends('ss') && w.length > 3) add(less(1));
  // "stopped" and "running" double a letter that the base does not have.
  const undouble = (s) => { const n = s.length; if (n > 3 && s.charAt(n - 1) === s.charAt(n - 2)) add(s.substr(0, n - 1)); };
  if (ends('ing') && w.length > 5) { add(less(3)); add(less(3) + 'e'); undouble(less(3)); } else if (ends('ed') && w.length > 4) { add(less(2)); add(less(1)); undouble(less(2)); } else if (ends('ly') && w.length > 4) add(less(2));
  // An American dictionary, read mostly beside British spelling.
  out.slice().forEach((s) => add(s.replace(/our/, 'or').replace(/is(e|ation)$/, 'iz$1').replace(/yse$/, 'yze').replace(/([bt])re$/, '$1er')));
  return out;
}

/** The word at a place in some text, without the punctuation around it, or ''. */
export function wordAt(text, at) {
  const letter = (c) => c !== '' && (c.toLowerCase() !== c.toUpperCase() || c === '-' || c === "'" || c === '\u2019');
  let from = at;
  if (!letter(text.charAt(from)) && from > 0) from -= 1;
  if (!letter(text.charAt(from))) return '';
  let to = from;
  while (from > 0 && letter(text.charAt(from - 1))) from -= 1;
  while (to < text.length && letter(text.charAt(to))) to += 1;
  const word = text.substring(from, to).replace(/^[-'\u2019]+|[-'\u2019]+$/g, '');
  return word.length >= 2 ? word : '';
}

/**
 * Up to `many` entries from a place in the file, without reading all of it at once,
 * so that a phone's screen goes on moving. -> { rows: [[word, meaning]], next }, next -1 at the end, or null when it is not such a file.
 */
export function entriesFrom(body, from, many) {
  const string = (at) => {
    let end = at;
    do { end = body.indexOf('"', end + 1); if (end < 0) return null; } while (escaped(end));
    return end;
  };
  const escaped = (at) => { let n = 0; while (body.charAt(at - 1 - n) === '\\') n += 1; return n % 2 === 1; };
  const gap = (a, b, sign) => body.substring(a, b).replace(/\s+/g, '') === sign;
  const read = (a, b) => { const inside = body.substring(a + 1, b); return inside.indexOf('\\') < 0 ? inside : JSON.parse('"' + inside + '"'); };
  const rows = [];
  let at = from;
  try {
    while (rows.length < many) {
      const open = body.indexOf('"', at);
      if (open < 0) return gap(at, body.length, '}') ? { rows, next: -1 } : null;
      if (!gap(at, open, at === 0 ? '{' : ',')) return null;
      const close = string(open);
      const second = close && body.indexOf('"', close + 1);
      if (!close || second < 0 || !gap(close + 1, second, ':')) return null;
      const last = string(second);
      if (!last) return null;
      rows.push([read(open, close).toLowerCase(), read(second, last)]);
      at = last + 1;
    }
  } catch (e) { return null; }
  return { rows, next: at };
}

/**
 * A meaning, which arrives as one run of text, in its senses. A number that starts
 * again at 1 is the only sign there is of a new part of speech.
 * -> [{ number (0 for none), text, group, synonyms }]
 */
export function parseMeaning(raw) {
  const s = String(raw || '').replace(/\s+/g, ' ').trim();
  if (!s) return [];
  const marks = [];
  const find = (pattern, numbered) => {
    let m = pattern.exec(s);
    while (m) {
      // Only after the end of a sentence: "3 bills" and "3.5 per cent" are not senses.
      if (m.index === 0 || /[.;] $/.test(s.substring(m.index - 2, m.index))) marks.push({ start: m.index, body: m.index + m[0].length, number: numbered ? Number(m[1]) : 0 });
      m = pattern.exec(s);
    }
  };
  find(/(\d{1,2})\. /g, true);
  find(/Syn\. ?-- ?/g, false);
  if (!marks.length) return [{ number: 0, text: s, group: false, synonyms: false }];
  marks.sort((a, b) => a.start - b.start);
  const out = [];
  const lead = s.substring(0, marks[0].start).trim();
  if (lead) out.push({ number: 0, text: lead, group: false, synonyms: false });
  marks.forEach((m, i) => {
    const body = s.substring(m.body, i + 1 < marks.length ? marks[i + 1].start : s.length).trim();
    if (body) out.push({ number: m.number, text: body, group: m.number === 1 && out.some((x) => !x.synonyms), synonyms: !m.number });
  });
  return out;
}
