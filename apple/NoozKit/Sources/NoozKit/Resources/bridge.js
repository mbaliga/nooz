// Between Swift and the core. Swift gives: __sql, __get, __done, __progress.
// It calls: open(), call(name, args), begin(name, args, token), answered(...).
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
  __get(asked, url, options.kind, options.timeoutMs, options.maxBytes);
}
function answered(id, status, body, url) {
  var done = waiting[id];
  delete waiting[id];
  if (done) done({ status: status, body: body, url: url });
}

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
  keepForOffline: function (progress, done, limit) { fetcher.keepForOffline(limit, function () {}, done); },
};
function text(value) { return JSON.stringify(value === undefined ? null : value); }
function call(name, args) { return text(answers[name].apply(null, JSON.parse(args))); }
function begin(name, args, token) {
  errands[name].apply(null, [function (p) { __progress(token, text(p)); }, function (r) { __done(token, text(r)); }].concat(JSON.parse(args)));
}
