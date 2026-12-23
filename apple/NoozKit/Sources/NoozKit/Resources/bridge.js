// Between Swift and the core. Swift gives: __sql, __get, __done, __progress, __later.
// It calls: open(), call(name, args), begin(name, args, token), answered(...), carryOn().
// Everything that crosses is a string, so neither side holds the other's objects.
var store, fetcher, i18n;
var waiting = {};
var asked = 0;

var db = {
  transaction: function (fn) {
    __sql('BEGIN', '[]');
    try {
      fn({
        executeSql: function (sql, args) {
          var r = JSON.parse(__sql(sql, JSON.stringify(args || [])));
          if (r.error) throw new Error(r.error);
          return { rows: { length: r.rows.length, item: function (i) { return r.rows[i]; } }, rowsAffected: r.changed };
        },
      });
      __sql('COMMIT', '[]');
    } catch (e) {
      __sql('ROLLBACK', '[]');
      throw e;
    }
  },
};

function get(url, options, done) {
  asked += 1;
  waiting[asked] = done;
  __get(asked, url, options.accept || '*/*', options.agent || '', options.timeoutMs, options.maxBytes);
}
function answered(id, status, body, url) {
  var done = waiting[id];
  delete waiting[id];
  if (done) done({ status: status, body: body, url: url });
}

// What is left of a long job, for after whatever else is waiting.
var rest = [];
function later(fn) { rest.push(fn); __later(); }
function carryOn() { rest.shift()(); }

function now() { return Date.now(); }
function open() {
  i18n = Nooz.createI18n(Nooz.STRINGS, Nooz.LOCALES);
  store = Nooz.createStore(db);
  fetcher = Nooz.createFetcher(get, store, now);
}

var answers = {
  sources: function () { return store.sources(); },
  starters: function () { return Nooz.STARTERS.map(function (s) { return { id: Nooz.sourceId(s.url), url: s.url, title: s.title, region: s.region, quick: s.quick }; }); },
  topics: function () { return Nooz.TOPICS.map(function (t) { return t.key; }); },
  addSources: function (list) { return store.addSources(list, now()); },
  removeSource: function (id) { store.removeSource(id); },
  stories: function (options) { return store.stories(options); },
  story: function (id) { return store.story(id); },
  saved: function () { return store.saved(); },
  count: function () { return store.count(); },
  markRead: function (id) { store.markRead(id, now()); },
  setSaved: function (id, on) { if (on) store.save(id, now()); else store.unsave(id); },
  flow: function (days) { var end = Nooz.dayStart(now()) + 86400000; return store.flow(end - days * 86400000, end); },
  front: function (pictures, seconds, columns) {
    var f = Nooz.frontPage(store.stories({ limit: 400 }), { pictures: pictures, seconds: seconds });
    if (f) f.columns = Nooz.inColumns(f.sections, columns);
    return f;
  },
  loom: function (span, back, order, tag) {
    var v = store.loom(now(), span, back, order);
    v.spoken = Nooz.spoken(function (key, args) { return i18n.text(tag, key, args); }, v.woven, v.sources);
    return v;
  },
  glance: function () {
    var v = store.loom(now(), 1, 0, 'flowed');
    var newest = store.stories({ limit: 6 }).map(function (s) { return { id: s.id, title: s.title, sourceTitle: s.sourceTitle, publishedAt: s.publishedAt }; });
    return { at: now(), sources: v.sources, stories: newest, woven: v.woven, ease: Nooz.EASE };
  },
  topicAt: function (woven, x, y) { return Nooz.topicAt(woven, x, y); },
  ease: function () { return Nooz.EASE; },
  lexicon: function () { return Nooz.LEXICON; },
  marks: function (paragraphs) { return Nooz.marksIn(paragraphs, { off: store.setting('lensOff', []), own: store.setting('lensOwn', []) }); },
  silence: function (term, silent) {
    var off = store.setting('lensOff', []).filter(function (t) { return t !== term; });
    store.set('lensOff', silent ? off.concat([term]) : off);
  },
  addTerm: function (term) { store.set('lensOwn', Nooz.tidyTerms(store.setting('lensOwn', []).concat([term]))); },
  removeTerm: function (term) { store.set('lensOwn', store.setting('lensOwn', []).filter(function (t) { return t !== term; })); },
  sentence: function (text, start, end) { return Nooz.sentenceAround(text, start, end); },
  checkRewrite: function (from, to) { return Nooz.checkRewrite(from, to); },
  dictionary: function () { return { id: store.setting('dictionary', ''), name: Nooz.DICTIONARY.name, megabytes: Nooz.DICTIONARY.megabytes }; },
  removeDictionary: function () { store.set('dictionary', ''); store.forgetWords(); },
  define: function (word) { var d = store.define(word); return d && { word: d.word, senses: Nooz.parseMeaning(d.meaning) }; },
  historyCredit: function () { return { credit: Nooz.HISTORY_CREDIT, page: Nooz.HISTORY_PAGE }; },
  minutes: function (paragraphs) { return Nooz.readingMinutes(paragraphs); },
  importOpml: function (text) { var list = Nooz.parseOpml(text); store.addSources(list, now()); return list.length; },
  exportOpml: function () { return Nooz.writeOpml(store.sources()); },
  setting: function (key, fallback) { return store.setting(key, fallback); },
  set: function (key, value) { store.set(key, value); },
  match: function (wanted) { return i18n.match(wanted); },
  locales: function () { return Nooz.LOCALES; },
  words: function (tag) {
    var out = {};
    for (var k in Nooz.STRINGS.en) out[k] = (Nooz.STRINGS[tag] || {})[k] || Nooz.STRINGS.en[k];
    return out;
  },
};
var errands = {
  refresh: function (progress, done) { fetcher.refresh(function (n, of) { progress({ landed: n, total: of }); }, done); },
  article: function (progress, done, story) { fetcher.article(story, done); },
  addByUrl: function (progress, done, url) { fetcher.addByUrl(url, done); },
  history: function (progress, done) { fetcher.history(done); },
  getDictionary: function (progress, done) { fetcher.dictionary(later, function (n, of) { progress({ landed: n, total: of }); }, done); },
  keepForOffline: function (progress, done, limit) { fetcher.keepForOffline(limit, function () {}, done); },
};
function text(value) { return JSON.stringify(value === undefined ? null : value); }
function call(name, args) { return text(answers[name].apply(null, JSON.parse(args))); }
function begin(name, args, token) {
  errands[name].apply(null, [function (p) { __progress(token, text(p)); }, function (r) { __done(token, text(r)); }].concat(JSON.parse(args)));
}
