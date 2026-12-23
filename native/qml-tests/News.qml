import QtQuick 2.12

// A day's news from four papers that do not exist, for the tests that look at whole pages.
QtObject {
    readonly property string picture: "data:image/svg+xml;utf8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='1200' height='720'>"
        + "<rect width='1200' height='720' fill='#cfd8dc'/><rect y='430' width='1200' height='290' fill='#6d8792'/><circle cx='880' cy='250' r='70' fill='#f4e3c1'/>"
        + "<path d='M0 440l180-90 150 60 220-140 260 150 170-60 220 80v30H0z' fill='#90a4ae'/><path d='M300 560h340l-50 70H350z' fill='#37474f'/><path d='M460 300v250H330zM480 340v210h120z' fill='#eceff1'/></svg>")
    readonly property var papers: ["The Harbour Post", "Deccan Wire", "Northern Ledger", "Observatory"]
    readonly property var regions: ["europe", "india", "americas", "global"]
    // title, summary, topic, paper, hours ago
    readonly property var stories: [
        ["Harbour reopens after the longest storm in a decade", "Ferries sailed at dawn with fishing boats behind them. The port expects the backlog to clear by Friday.", "general", 0, 1],
        ["Parliament passes the water bill by eleven votes", "The minister spoke for an hour before the vote. Two states have said they will challenge it.", "politics", 1, 2],
        ["A telescope in the desert finds a ring where none was expected", "The object is too small to hold one, on every model in use.", "science", 3, 3],
        ["Rail strike called off hours before it was due to start", "Unions accepted a pay offer that runs to the end of next year.", "business", 2, 3],
        ["Cricket: the final goes to the last over", "Six were needed from two balls.", "sport", 1, 4],
        ["Night trains return to the coast line", "", "general", 0, 5],
        ["Central bank holds rates and changes its language", "", "business", 1, 5],
        ["Vaccine trial reports a second year of protection", "", "health", 3, 6],
        ["Glacier survey finished with drones after the bridge washed out", "", "climate", 2, 7],
        ["The museum that lends its paintings to bus drivers", "", "culture", 0, 8],
        ["Opposition leaders meet to agree a common list", "", "politics", 1, 8],
        ["Chip maker opens its design tools to universities", "", "tech", 2, 9],
        ["Marathon route moved away from the old town", "", "sport", 0, 10],
        ["Court asks for the election rolls in full", "", "politics", 1, 11],
        ["Ceasefire monitors reach the northern crossing", "", "conflict", 2, 11],
        ["Bus lanes cut asthma admissions, study finds", "", "health", 3, 12]
    ]
    readonly property var charged: [
        "The minister slammed the so-called reform on Monday, and critics say the plan was utterly rushed.",
        "Officials confirmed that 12 of the 40 stations will close in March. The others keep their hours.",
        "It was a dramatic reversal. Reportedly, the committee had agreed on a quiet compromise the week before, and the harbour authority was told of it by letter.",
        "The vote is expected on Thursday. Nobody from the ministry was available to comment on the timetable."
    ]
    function fill(session) {
        // Always today, even just after midnight.
        var midnight = session.today()
        papers.forEach(function (p, i) {
            var url = "https://paper" + i + ".example/feed"
            session.store.addSources([{ id: session.sourceId(url), url: url, title: p, region: regions[i] }], Date.now())
            session.store.ingest(session.sourceId(url), stories.map(function (s, n) {
                return { id: "n" + n, title: s[0], link: "https://paper" + i + ".example/" + n, author: "", publishedAt: Math.max(midnight + 60 - n, Date.now() - s[4] * 600000), summary: s[1], image: n === 0 ? picture : "", topic: s[2], paragraphs: n === 1 ? charged : [], paper: s[3] }
            }).filter(function (s) { return s.paper === i }), Date.now())
        })
        session.changed()
    }
}
