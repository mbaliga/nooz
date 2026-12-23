// Why a rewrite can be shown at all: a port of FidelityGuard.kt. A small model
// makes things up, so a rewrite is refused when a number or a name appears or
// goes missing, or when the count of negations changes.

const NUMBER = /\d[\d,]*(?:\.\d+)?%?/g;
const CAP = /\b[A-Z][A-Za-z'\u2019.\-]*[A-Za-z]|\b[A-Z]\b/g;
const CAP_STOP = {};
('The A An This That These Those It He She They We I You His Her Its Their Our In On At But And Or If When While After Before As For To Of With By From '
  + 'Is Are Was Were Be Been Has Have Had Not No').split(' ').forEach((w) => { CAP_STOP[w] = true; });
const NEG_WORD = /\b(?:no|not|never|none|neither|nor|cannot|without)\b/gi;
const NEG_CONTRACTION = /n['`\u2019]t\b/gi;

function counted(list) {
  const out = {};
  list.forEach((w) => { out[w] = (Object.prototype.hasOwnProperty.call(out, w) ? out[w] : 0) + 1; });
  return out;
}
const more = (a, b) => Object.keys(a).filter((k) => a[k] > (Object.prototype.hasOwnProperty.call(b, k) ? b[k] : 0));
const numbers = (s) => counted((s.match(NUMBER) || []).map((n) => n.replace(/,/g, '')));
const names = (s) => counted((s.match(CAP) || []).filter((w) => !Object.prototype.hasOwnProperty.call(CAP_STOP, w)));
const negations = (s) => (s.match(NEG_WORD) || []).length + (s.match(NEG_CONTRACTION) || []).length;

/** -> { accepted, problems: [{ kind, what }] } */
export function checkRewrite(source, rewrite) {
  const problems = [];
  const add = (kind, list) => list.forEach((what) => problems.push({ kind, what }));
  const n = [numbers(source), numbers(rewrite)];
  const e = [names(source), names(rewrite)];
  add('number_added', more(n[1], n[0]));
  add('number_removed', more(n[0], n[1]));
  add('name_added', more(e[1], e[0]));
  add('name_removed', more(e[0], e[1]));
  if (negations(source) !== negations(rewrite)) add('negation_changed', ['']);
  return { accepted: problems.length === 0, problems };
}
