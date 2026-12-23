// Dates as feeds write them. Date.parse is not used: what it accepts differs
// between JavaScript engines, and Qt's is not the one these were tested on.

const MONTHS = { jan: 0, feb: 1, mar: 2, apr: 3, may: 4, jun: 5, jul: 6, aug: 7, sep: 8, oct: 9, nov: 10, dec: 11 };
const ZONES = { ut: 0, utc: 0, gmt: 0, z: 0, est: -300, edt: -240, cst: -360, cdt: -300, mst: -420, mdt: -360, pst: -480, pdt: -420, bst: 60, cet: 60, cest: 120, ist: 330, jst: 540, aest: 600, aedt: 660 };

function offsetMinutes(zone) {
  if (!zone) return 0;
  const m = /^([+-])(\d{2}):?(\d{2})?$/.exec(zone);
  if (m) return (m[1] === '-' ? -1 : 1) * (Number(m[2]) * 60 + Number(m[3] || 0));
  const named = ZONES[zone.toLowerCase()];
  return named === undefined ? 0 : named;
}

function utc(y, mo, d, h, mi, s, zone) {
  if (mo < 0 || mo > 11 || d < 1 || d > 31 || h > 24 || mi > 59 || s > 60) return null;
  return Date.UTC(y, mo, d, h, mi, s) - offsetMinutes(zone) * 60000;
}

/** Milliseconds since 1970, or null. Takes RFC 822 (RSS), ISO 8601 (Atom) and GDELT's 20260707T193000Z. */
export function parseDate(raw) {
  const s = String(raw || '').trim();
  if (!s) return null;
  let m = /^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:[.,]\d+)?)?\s*([A-Za-z]{1,4}|[+-]\d{2}:?(?:\d{2})?)?)?$/.exec(s);
  if (m) return utc(+m[1], m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0), +(m[6] || 0), m[7]);
  m = /^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})Z?$/.exec(s);
  if (m) return utc(+m[1], m[2] - 1, +m[3], +m[4], +m[5], +m[6], 'Z');
  m = /^(?:[A-Za-z]+\.?,?\s+)?(\d{1,2})[\s-]+([A-Za-z]{3})[a-z]*\.?[\s-]+(\d{4}|\d{2})(?:,?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([A-Za-z]{1,4}|[+-]\d{2}:?(?:\d{2})?)?)?/.exec(s);
  if (m && MONTHS[m[2].toLowerCase()] !== undefined) {
    const year = m[3].length === 2 ? +m[3] + (+m[3] < 70 ? 2000 : 1900) : +m[3];
    return utc(year, MONTHS[m[2].toLowerCase()], +m[1], +(m[4] || 0), +(m[5] || 0), +(m[6] || 0), m[7]);
  }
  return null;
}
