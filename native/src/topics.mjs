// Which topic a story belongs to: the same words and the same rule as the web
// reader and the Android app, matched without the regular-expression features
// Qt's engine lacks. `topics.test.mjs` holds the two to the same answers.

import LOCALIZED from '../../web/js/topics-l10n.js';
import { CATEGORY_MAP, TERMS, TOPICS } from '../../web/js/topics-terms.js';

export { TOPICS };

const ALL = {};
TOPICS.forEach((t) => {
  const words = (TERMS[t.key] || []).concat(LOCALIZED[t.key] || []);
  if (words.length) ALL[t.key] = words.map((w) => ({ word: w.toLowerCase(), unspaced: isUnspaced(w) }));
});

/** Han, kana, Thai, Lao and Khmer are written without spaces, so a word there has no edges to check. */
function isUnspaced(word) {
  return /[\u0e00-\u0eff\u1780-\u17ff\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/.test(word);
}

/** Letters, digits and combining marks in any script. Everything else, and the edge of the text, ends a word. */
export function isWordChar(c) {
  if (c === '') return false;
  const code = c.charCodeAt(0);
  if (code < 128) return /[0-9A-Za-z]/.test(c);
  if (code < 0xc0) return code === 0xaa || code === 0xb2 || code === 0xb3 || code === 0xb5 || code === 0xb9 || code === 0xba || (code >= 0xbc && code <= 0xbe);
  if (code === 0xd7 || code === 0xf7) return false;
  // Punctuation blocks, and the full stops and commas the shipped scripts use.
  if (code >= 0x2000 && code <= 0x206f) return false;
  if (code >= 0x20a0 && code <= 0x20cf) return false;
  if (code >= 0x2190 && code <= 0x2bff) return false;
  if (code >= 0x3000 && code <= 0x3004) return false;
  if (code >= 0x3008 && code <= 0x3020) return false;
  if (code >= 0xff00 && code <= 0xff0f) return false;
  // Arabic, Syriac, Hebrew and Armenian signs, and the currency marks of the Indian scripts.
  if ((code >= 0x55a && code <= 0x55f) || (code >= 0x600 && code <= 0x60f) || (code >= 0x61b && code <= 0x61f) || (code >= 0x700 && code <= 0x70f)) return false;
  return '\u0387\u05f3\u05f4\u05c6\u06dd\u06de\u06e9\u06fd\u06fe\u09f2\u09f3\u09fb\u09fd\u0af0\u0af1\u0bf9\u0df4\u0964\u0965\u0970\u060c\u061b\u061f\u066a\u066b\u066c\u066d\u06d4\u055d\u0589\u05be\u05c0\u05c3\u30fb\uff1a\uff1b\uff1f\uff3b\uff3d\ufffd\ufeff'.indexOf(c) < 0;
}

function contains(text, term) {
  let at = text.indexOf(term.word);
  while (at >= 0) {
    if (term.unspaced) return true;
    const before = at === 0 ? '' : text.charAt(at - 1);
    const after = text.charAt(at + term.word.length);
    if (!isWordChar(before) && !isWordChar(after)) return true;
    at = text.indexOf(term.word, at + 1);
  }
  return false;
}

/** The source's own category when it maps to a topic; otherwise the topic most of whose words appear. */
export function classify(title, summary, categories) {
  const cat = String((categories && categories[0]) || '').trim().toLowerCase();
  if (cat) {
    if (Object.prototype.hasOwnProperty.call(CATEGORY_MAP, cat)) return CATEGORY_MAP[cat];
    for (const key of Object.keys(CATEGORY_MAP)) if (cat.indexOf(key) >= 0) return CATEGORY_MAP[key];
  }
  const text = (String(title || '') + ' ' + String(summary || '')).toLowerCase();
  let best = 'general';
  let most = 0;
  for (const key of Object.keys(ALL)) {
    let score = 0;
    for (const term of ALL[key]) if (contains(text, term)) score += 1;
    if (score > most) { most = score; best = key; }
  }
  return best;
}
