// The lens: charged wording in an article, found with the Android app's own word
// lists (BiasLexicon.kt) and by its own rule (AffectSpanDetector.kt). An opinion
// that a reader can inspect: every mark carries the word and the list it is from.
// Written without a regular expression per word, because Qt's engine is an
// interpreter and an article has a few hundred paragraphs' worth of words.

import LEXICON from '../build/lexicon.mjs';
import { isWordChar } from './topics.mjs';

export { LEXICON };

const inWord = (c) => c === '_' || isWordChar(c);

/** Lower case, one character for one, so that places in it are places in the text. */
function lower(text) {
  const whole = text.toLowerCase();
  if (whole.length === text.length) return whole;
  let out = '';
  for (let i = 0; i < text.length; i++) { const c = text.charAt(i).toLowerCase(); out += c.length === 1 ? c : text.charAt(i); }
  return out;
}

/** The first run of word characters, by which a term is looked up. */
function firstWord(s, from) {
  let end = from;
  while (end < s.length && inWord(s.charAt(end))) end += 1;
  return s.substring(from, end);
}

function indexed(list, into) {
  list.forEach((t) => {
    const key = ' ' + firstWord(t.word, 0);
    if (!into[key]) into[key] = [];
    into[key].push(t);
    // The longest first, so that a phrase wins over a word inside it.
    into[key].sort((a, b) => b.word.length - a.word.length);
  });
  return into;
}

const DEFAULTS = [];
LEXICON.forEach((c) => c.terms.forEach((term) => DEFAULTS.push({ term, word: term.toLowerCase(), category: c.key })));
const DEFAULT_INDEX = indexed(DEFAULTS, {});

/** A reader's own words, tidied: no blanks, no spaces at the ends or doubled within, each once. */
export function tidyTerms(list) {
  const seen = {};
  return (list || []).map((t) => String(t).replace(/\s+/g, ' ').trim()).filter((t) => {
    const key = ' ' + t.toLowerCase();
    if (!t || seen[key]) return false;
    seen[key] = true;
    return true;
  });
}

/**
 * The marks in one paragraph, left to right and never overlapping. Where two
 * could start at the same place the longer wins.
 * options.off: shipped terms the reader has silenced. options.own: words of their own.
 * -> [{ start, end, text, term, category }]
 */
export function detect(text, options) {
  const o = options || {};
  const off = {};
  (o.off || []).forEach((t) => { off[' ' + t] = true; });
  const own = tidyTerms(o.own).map((term) => ({ term, word: lower(term), category: 'custom' }));
  const ownIndex = indexed(own.filter((t) => inWord(t.word.charAt(0))), {});
  // Something like "#ad" has no word at its start to be looked up by.
  const odd = own.filter((t) => !inWord(t.word.charAt(0)));

  const low = lower(String(text || ''));
  const fits = (t, at) => low.substr(at, t.word.length) === t.word
    && !(inWord(t.word.charAt(t.word.length - 1)) && inWord(low.charAt(at + t.word.length)));
  const marks = [];
  let at = 0;
  while (at < low.length) {
    const c = low.charAt(at);
    let found = null;
    if (inWord(c)) {
      const word = firstWord(low, at);
      const try_ = (list) => (list || []).forEach((t) => {
        if ((!found || t.word.length > found.word.length) && !(t.category !== 'custom' && off[' ' + t.term]) && fits(t, at)) found = t;
      });
      try_(DEFAULT_INDEX[' ' + word]);
      try_(ownIndex[' ' + word]);
      if (!found) { at += word.length; continue; }
    } else {
      odd.forEach((t) => { if ((!found || t.word.length > found.word.length) && fits(t, at)) found = t; });
      if (!found) { at += 1; continue; }
    }
    const end = at + found.word.length;
    marks.push({ start: at, end, text: text.substring(at, end), term: found.term, category: found.category });
    at = end;
  }
  return marks;
}

/** The marks of a whole article: [{ paragraph, start, end, text, term, category }]. */
export function marksIn(paragraphs, options) {
  const out = [];
  (paragraphs || []).forEach((p, paragraph) => detect(p, options).forEach((m) => {
    out.push({ paragraph, start: m.start, end: m.end, text: m.text, term: m.term, category: m.category });
  }));
  return out;
}

/** The sentence a mark sits in: what a rewrite is asked about and checked against. */
export function sentenceAround(text, start, end) {
  const closes = (i) => /[.!?\u0964]/.test(text.charAt(i)) && (i + 1 >= text.length || /[\s"'\u201d\u2019)]/.test(text.charAt(i + 1)));
  let from = start;
  while (from > 0 && !(closes(from - 1) && /\s/.test(text.charAt(from)))) from -= 1;
  let to = end;
  while (to < text.length && !closes(to - 1)) to += 1;
  while (to < text.length && /["'\u201d\u2019)]/.test(text.charAt(to))) to += 1;
  while (from < start && /\s/.test(text.charAt(from))) from += 1;
  return { start: from, end: to, text: text.substring(from, to) };
}
