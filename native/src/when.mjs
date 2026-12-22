// Times as a newspaper would put them. The unit letters are kept short and
// international; the day names come from the device's own language, in QML.

const MIN = 60000;

/** "4m", "3h", "2d", or '' for something older than a week, where a date reads better. */
export function ago(then, now) {
  const minutes = Math.max(0, Math.floor((now - then) / MIN));
  if (minutes < 60) return Math.max(1, minutes) + 'm';
  if (minutes < 60 * 24) return Math.floor(minutes / 60) + 'h';
  if (minutes < 60 * 24 * 7) return Math.floor(minutes / (60 * 24)) + 'd';
  return '';
}

/** Whole days between the local dates of two times: 0 for today, 1 for yesterday. */
export function dayLabel(then, now) {
  const a = new Date(then);
  const b = new Date(now);
  return Math.round((Date.UTC(b.getFullYear(), b.getMonth(), b.getDate()) - Date.UTC(a.getFullYear(), a.getMonth(), a.getDate())) / 86400000);
}
