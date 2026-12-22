// The reader's own language, from the same catalogue as every other Nooz.

/** pick(systemLocale) -> a shipped tag. "hi_IN" finds hi; "zh_CN" finds zh-Hans; anything unknown is English. */
export function matchLocale(locales, wanted) {
  const w = String(wanted || '').replace(/_/g, '-').replace(/\..*$/, '').toLowerCase();
  if (!w) return 'en';
  const tags = locales.map((l) => l.tag);
  const exact = tags.filter((t) => t.toLowerCase() === w)[0];
  if (exact) return exact;
  const base = w.split('-')[0];
  if (base === 'zh') return /hant|tw|hk|mo/.test(w) ? 'en' : (tags.indexOf('zh-Hans') >= 0 ? 'zh-Hans' : 'en');
  return tags.filter((t) => t.toLowerCase() === base)[0] || 'en';
}

export function createI18n(strings, locales) {
  return {
    match: (wanted) => matchLocale(locales, wanted),
    rtl: (tag) => locales.some((l) => l.tag === tag && l.dir === 'rtl'),
    /** The words for [key] in [tag], English where it is not translated yet, with %1$s and %2$d filled in. */
    text(tag, key, args) {
      const own = strings[tag] && strings[tag][key];
      const s = own || strings.en[key];
      if (s === undefined) return key;
      return s.replace(/%(\d)\$[sd]|%%/g, (whole, n) => (whole === '%%' ? '%' : String((args || [])[n - 1])));
    },
  };
}
