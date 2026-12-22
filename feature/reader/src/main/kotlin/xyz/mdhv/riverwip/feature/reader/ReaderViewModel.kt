package xyz.mdhv.riverwip.feature.reader

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import xyz.mdhv.riverwip.data.repo.ArticleRepository
import xyz.mdhv.riverwip.data.repo.ClippingRepository
import xyz.mdhv.riverwip.data.repo.ItemRepository
import xyz.mdhv.riverwip.data.repo.ReadEventRepository
import xyz.mdhv.riverwip.data.repo.SettingsRepository
import xyz.mdhv.riverwip.data.repo.SourceRepository
import xyz.mdhv.riverwip.data.repo.TodayInHistoryRepository
import xyz.mdhv.riverwip.data.repo.WeeklyAggregateRepository
import xyz.mdhv.riverwip.inference.Provenance
import xyz.mdhv.riverwip.inference.SynthesisRequest
import xyz.mdhv.riverwip.inference.SynthesisResult
import xyz.mdhv.riverwip.inference.TtsProvider
import xyz.mdhv.riverwip.model.ArticleSearch
import xyz.mdhv.riverwip.model.Classifier
import xyz.mdhv.riverwip.model.FlashDesk
import xyz.mdhv.riverwip.model.DayLoomLayout
import xyz.mdhv.riverwip.model.DwellBucket
import xyz.mdhv.riverwip.model.HistoricalEvent
import xyz.mdhv.riverwip.model.Item
import xyz.mdhv.riverwip.model.ReaderFilter
import xyz.mdhv.riverwip.model.Region
import xyz.mdhv.riverwip.model.Starters
import xyz.mdhv.riverwip.model.Topic
import xyz.mdhv.riverwip.model.WeekBucketing
import java.io.File

/** The reader's article state, once a reading session has begun. */
sealed interface ArticleUiState {
    data object Loading : ArticleUiState
    data class Loaded(val paragraphs: List<String>, val fromCache: Boolean) : ArticleUiState
    /** Extraction failed or yielded nothing — fall back to the feed's own summary, if any. */
    data class Fallback(val summary: String?) : ArticleUiState
}

/**
 * Today in History's state (owner's ask, 2026-08). Deliberately has no
 * "needsSetup" case unlike [CastUiState]: there is nothing to
 * configure or download, so the only ways this ends are a column or an
 * honest line about not having reached Wikipedia.
 */
sealed interface HistoryUiState {
    data object Idle : HistoryUiState
    data object Loading : HistoryUiState
    data class Ready(val events: List<HistoricalEvent>) : HistoryUiState
    data class Unavailable(val reason: String) : HistoryUiState
}

/**
 * Nooz Cast's state (owner's ask: a natural on-device narrator for the full
 * body, not the robotic system-TTS "Play" the reader's own listen control
 * has) — the "tap, then wait, then either a result or an honest reason"
 * contract, over an on-device provider with no cloud fallback at all.
 */
sealed interface CastUiState {
    data object Idle : CastUiState
    data object Loading : CastUiState
    /**
     * [audioFile] is the rendered narration — always [Provenance.NATIVE];
     * Cast has no cloud path to mark otherwise (owner: "a private anchor
     * voice should never leave the device"). [skippedChunks] mirrors
     * [xyz.mdhv.riverwip.inference.SynthesisResult.Success.skippedChunks] — a
     * still-successful narration that's missing a piece of the article,
     * which is otherwise indistinguishable from a complete one.
     */
    data class Ready(val audioFile: File, val provenance: Provenance, val skippedChunks: Int = 0) : CastUiState
    /**
     * The provider ran but declined or errored — never silent (brief §3).
     * [needsSetup] distinguishes "the narration model isn't downloaded yet"
     * (actionable — point at Settings) from a genuine runtime error.
     */
    data class Unavailable(val reason: String, val needsSetup: Boolean = false) : CastUiState
}

/** Cast's own gate — the narration model is downloaded on its own, separately from any other model. */
private const val CAST_NOT_CONFIGURED_REASON = "Nooz Cast won't work until the on-device narration model is downloaded."

/** How often the reading-aside clock below checks in, and how long a real reading stretch must run before the next pick (matches the web reader's identical cadence). */
private const val READING_CLOCK_TICK_MS = 5_000L
private const val READING_ASIDE_INTERVAL_MS = 6 * 60 * 1_000L

/**
 * Debounce before a body search hits the FTS index (D37). The caller is a text
 * field, so without this every keystroke is a database query — and the early
 * keystrokes are the most expensive, since a one- or two-letter prefix matches
 * a large share of the corpus.
 */
private const val SEARCH_DEBOUNCE_MS = 220L

/** How often the Flash desk re-checks which stories are still inside its window. */
private const val FLASH_RECHECK_MS = 5L * 60 * 1000

/** Outcome of the last manual/auto refresh, so the reader can report it honestly (brief §3: nothing silent). */
data class RefreshResult(
    val newItems: Int,
    val sourcesTried: Int,
    val sourcesFailed: Int,
    val error: String? = null,
) {
    val allFailed: Boolean get() = error != null || (sourcesTried > 0 && sourcesFailed == sourcesTried)
}

class ReaderViewModel(
    private val itemRepository: ItemRepository,
    private val sourceRepository: SourceRepository,
    private val articleRepository: ArticleRepository,
    private val readEventRepository: ReadEventRepository,
    private val weeklyAggregateRepository: WeeklyAggregateRepository,
    private val clippingRepository: ClippingRepository,
    private val settingsRepository: SettingsRepository,
    private val todayInHistoryRepository: TodayInHistoryRepository,
    private val ttsProvider: TtsProvider,
    private val clock: () -> Long = { System.currentTimeMillis() },
) : ViewModel() {

    /** Which items are clipped, so the reader's bookmark shows filled/empty. */
    val savedIds: StateFlow<Set<String>> = clippingRepository.observeSavedIds()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptySet())

    /** Every item with at least one read event, for the Stand's read marking (owner's ask) and unread filter. */
    val readIds: StateFlow<Set<String>> = readEventRepository.observeAll()
        .map { events -> events.map { it.itemId }.toSet() }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptySet())

    /**
     * Snippets from article *bodies* matching the current search, keyed by item
     * id (D37).
     *
     * The Stand's search used to be a substring match on the headline alone,
     * which only ever worked if the reader remembered words from the headline —
     * and fuzzy recall almost never does. What survives is usually a phrase from
     * the middle of a piece. Those bodies live in the `article_text` FTS index,
     * which is a database query, so unlike the title filter it cannot be done
     * inline in composition.
     *
     * The value is the snippet rather than a bare id so the list can show *why*
     * a story matched — without that, a result whose headline contains none of
     * the search terms just looks like a bug.
     */
    private val _bodySearchMatches = MutableStateFlow<Map<String, String>>(emptyMap())
    val bodySearchMatches: StateFlow<Map<String, String>> = _bodySearchMatches.asStateFlow()

    private var bodySearchJob: Job? = null

    /**
     * Runs a body search, debounced, cancelling whatever was in flight — the
     * caller is a text field, so this is invoked on every keystroke.
     */
    fun searchBodies(raw: String) {
        bodySearchJob?.cancel()
        val match = ArticleSearch.toMatchQuery(raw)
        if (match == null) {
            // No query. Deliberately clears rather than leaving stale hits
            // behind, which would keep matches on screen after the box is
            // emptied.
            _bodySearchMatches.value = emptyMap()
            return
        }
        val terms = ArticleSearch.terms(raw)
        bodySearchJob = viewModelScope.launch {
            delay(SEARCH_DEBOUNCE_MS)
            // A malformed MATCH throws rather than returning nothing; the query
            // builder makes that structurally unreachable, but a search box is
            // the wrong place to find out it was wrong.
            val hits = runCatching { articleRepository.searchBodies(match) }.getOrDefault(emptyList())
            _bodySearchMatches.value = hits.mapNotNull { hit ->
                ArticleSearch.snippet(hit.body, terms)?.let { hit.itemId to it }
            }.toMap()
        }
    }

    /** Save or unsave the article as a Nooz-paper clipping. */
    fun toggleClip(item: Item) {
        viewModelScope.launch {
            if (savedIds.value.contains(item.id)) {
                clippingRepository.remove(item.id)
            } else {
                clippingRepository.save(item, sourceTitles.value[item.sourceId])
            }
        }
    }

    private val allItems: StateFlow<List<Item>> = itemRepository.observeItemsForEnabledSources()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptyList())

    /** The standing region + topics filter (set on the globe, persisted). */
    val filter: StateFlow<ReaderFilter> = settingsRepository.observeFilter()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), ReaderFilter())

    /** Region and topic interactions also reach the standing filter from here — the Stand's own quick-filter sheet, not just Contrast/the globe. */
    fun setRegion(region: Region) {
        viewModelScope.launch { settingsRepository.setFilter(filter.value.copy(region = region)) }
    }

    fun toggleTopic(topicKey: String) {
        viewModelScope.launch {
            val current = filter.value
            val topics = if (topicKey in current.topicKeys) current.topicKeys - topicKey else current.topicKeys + topicKey
            settingsRepository.setFilter(current.copy(topicKeys = topics))
        }
    }

    /** Resets region and topics together, atomically — the quick-filter sheet's "Clear". */
    fun clearFilter() {
        viewModelScope.launch { settingsRepository.setFilter(ReaderFilter()) }
    }

    /**
     * Per-topic article counts for the currently selected region only — the
     * cascading filter's second step (owner: "the topics with how many
     * articles for each remain for the selected region"). Deliberately
     * ignores the current topic selection itself (region-only filter), so
     * toggling a topic chip never changes the counts shown next to the
     * others.
     */
    val topicCountsForRegion: StateFlow<Map<Topic, Int>> = combine(allItems, filter) { list, f ->
        list.asSequence()
            .filter { f.includesSource(Starters.regionBySourceId[it.sourceId]) }
            .map { Classifier.dominantTopic(it.topics) }
            .groupingBy { it }
            .eachCount()
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptyMap())

    /**
     * The stand's stream: enabled sources, then the standing filter. Region
     * matches a source's declared starter region (URL/OPML additions carry no
     * declared region and count as global); topics match the item's dominant
     * topic.
     */
    val items: StateFlow<List<Item>> = combine(allItems, filter) { list, f ->
        list.filter { item ->
            f.includesSource(Starters.regionBySourceId[item.sourceId])
                && f.matchesTopic(Classifier.dominantTopic(item.topics))
        }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptyList())

    /** The honest denominator for this surface's copy. */
    val enabledSourceCount: StateFlow<Int> = sourceRepository.observeEnabledCount()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), 0)

    /** Source id → title, for the "Author | Source" bylines (owner's Stand/Paper mocks). */
    val sourceTitles: StateFlow<Map<String, String>> = sourceRepository.observeSources()
        .map { list -> list.associate { it.id to it.title } }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptyMap())

    /**
     * Today's supply compressed into the day bar (the loom, folded flat):
     * per-topic shares of everything that flowed today from the region's
     * source-set. Topics are never filtered out of the bar — supply is the
     * subject.
     */
    val todayMix: StateFlow<List<Pair<Topic, Double>>> = combine(allItems, filter) { list, f ->
        val dayStart = WeekBucketing.periodStart(clock(), periodDays = 1)
        val counts = HashMap<String, Int>()
        for (item in list) {
            if (item.publishedAt < dayStart) continue
            if (!f.includesSource(Starters.regionBySourceId[item.sourceId])) continue
            counts.merge(Classifier.dominantTopic(item.topics).key, 1, Int::plus)
        }
        DayLoomLayout.dayMix(counts)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptyList())

    /**
     * Today's *reading* distribution (owner's #5: the Stand's top bar must
     * show what the reader actually read, not what merely flowed). Joins each
     * read event back to its item's dominant topic; a read counts regardless
     * of the standing filter at read time — same "never hide" principle
     * [todayMix] applies to supply, applied here to consumption instead.
     */
    val todayReadMix: StateFlow<List<Pair<Topic, Double>>> = combine(allItems, readEventRepository.observeAll()) { list, reads ->
        val dayStart = WeekBucketing.periodStart(clock(), periodDays = 1)
        val itemsById = list.associateBy { it.id }
        val counts = HashMap<String, Int>()
        // Count each article once, not once per open — re-opening the same
        // story (or bouncing in and out) shouldn't tilt the read-distribution
        // bar toward its topic (owner: "tapping the same link over and over
        // changes the distribution"). The raw events still exist for the
        // dwell buckets; this surface just measures *what* was read, not how
        // many times.
        val counted = HashSet<String>()
        for (event in reads) {
            if (event.openedAt < dayStart) continue
            val item = itemsById[event.itemId] ?: continue
            if (!counted.add(event.itemId)) continue
            counts.merge(Classifier.dominantTopic(item.topics).key, 1, Int::plus)
        }
        DayLoomLayout.dayMix(counts)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), emptyList())

    /**
     * Nooz Flash: the last day's stories, with the ones two or more of the
     * reader's own sources carried brought forward (see [FlashDesk]). Built from
     * what is already in the database, so it needs no model, no key and no
     * download, and it recomputes whenever the feeds bring something in. The
     * slow tick only lets a story age out of its 24 hours while the app sits
     * open.
     */
    val flashDesk: StateFlow<FlashDesk.Desk> = combine(items, flow { while (true) { emit(Unit); delay(FLASH_RECHECK_MS) } }) { list, _ ->
        FlashDesk.desk(list, clock())
    }
        .flowOn(Dispatchers.Default)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000L), FlashDesk.Desk.EMPTY)

    private val _castState = MutableStateFlow<CastUiState>(CastUiState.Idle)

    /**
     * Nooz Cast (owner's ask): narrates whichever article is currently open
     * or resting ([articleState]) in a natural on-device voice — the full
     * body. With no article open (the Stand), it reads a short briefing of
     * the day's lead stories instead of refusing. [ttsProvider] is a single
     * on-device provider, never a router: Cast has no BYOK/cloud fallback at
     * all (owner: "a private anchor voice should never leave the device").
     */
    val castState: StateFlow<CastUiState> = _castState

    fun requestCast() {
        if (_castState.value is CastUiState.Loading) return
        // Captured now, not re-read after the suspend points below: Cast
        // narrates "whichever article is open" at the moment of the tap, and
        // requestCast()/synthesize() can take long enough (loading a 173k-word
        // lexicon, an 86MB ONNX session, a full forward pass) for the reader
        // to have opened a different article before either finishes. Without
        // this, a stale result would land in the one shared _castState and be
        // shown as if it belonged to whatever article happens to be open when
        // the coroutine resumes rather than the one that was open when Cast
        // was actually tapped.
        val requestedItemId = selectedItem?.id
        viewModelScope.launch {
            _castState.value = CastUiState.Loading
            if (!ttsProvider.isAvailable()) {
                if (selectedItem?.id == requestedItemId) {
                    _castState.value = CastUiState.Unavailable(CAST_NOT_CONFIGURED_REASON, needsSetup = true)
                }
                return@launch
            }
            val body = if (selectedItem != null) {
                currentArticleBody()
            } else {
                FlashDesk.briefing(FlashDesk.desk(items.value, clock()))
            }
            if (selectedItem?.id != requestedItemId) return@launch
            if (body.isNullOrBlank()) {
                _castState.value = CastUiState.Unavailable(
                    if (selectedItem != null) "This article is still loading." else "Nothing has flowed in the last day to read.",
                )
                return@launch
            }
            val result = ttsProvider.synthesize(SynthesisRequest(body))
            if (selectedItem?.id != requestedItemId) return@launch
            _castState.value = when (result) {
                is SynthesisResult.Success -> CastUiState.Ready(result.audioFile, result.provenance, result.skippedChunks)
                is SynthesisResult.Failed -> CastUiState.Unavailable(result.reason)
            }
        }
    }

    /** The open/resting article's full text — Cast's input, falling back to the feed summary only if the real body never loaded. */
    private fun currentArticleBody(): String? = when (val s = _articleState.value) {
        is ArticleUiState.Loaded -> s.paragraphs.joinToString("\n\n")
        is ArticleUiState.Fallback -> s.summary
        is ArticleUiState.Loading -> null
    }

    private val _historyState = MutableStateFlow<HistoryUiState>(HistoryUiState.Idle)

    /**
     * Today in History (owner's ask, 2026-08): a few dated lines above the
     * day's stories. Only ever populated by [loadTodayInHistory], which the
     * card itself calls when the setting is on, so a reader who leaves the
     * feature off never causes the fetch at all.
     */
    val historyState: StateFlow<HistoryUiState> = _historyState

    /**
     * Idempotent by design: the Stand's list recomposes constantly (every
     * scroll, filter, refresh), and the card asks on each first composition,
     * so anything past the first call while a result is already in hand must
     * be a no-op or this would hammer Wikipedia. The repository caches per
     * calendar day underneath this too, so even a process restart re-reads
     * from disk rather than refetching.
     */
    fun loadTodayInHistory() {
        if (_historyState.value !is HistoryUiState.Idle) return
        fetchTodayInHistory()
    }

    /**
     * An explicit retry, from tapping the card's own failure line. Needed
     * because [loadTodayInHistory]'s guard deliberately won't re-run itself
     * after a failure: someone who was offline when the Stand first opened
     * would otherwise be stuck with that line until the app restarted.
     */
    fun retryTodayInHistory() {
        if (_historyState.value is HistoryUiState.Loading) return
        fetchTodayInHistory()
    }

    private fun fetchTodayInHistory() {
        _historyState.value = HistoryUiState.Loading
        viewModelScope.launch {
            _historyState.value = todayInHistoryRepository.column()
                .fold(
                    onSuccess = { events ->
                        if (events.isEmpty()) {
                            HistoryUiState.Unavailable("Nothing recorded for today's date.")
                        } else {
                            HistoryUiState.Ready(events)
                        }
                    },
                    onFailure = { HistoryUiState.Unavailable("Couldn't reach Wikipedia for today's date.") },
                )
        }
    }

    private val _readingAside = MutableStateFlow<FoundQuote?>(null)

    /** The current found-quote/dateline pick (see [FoundQuote]), or null. Set by the reading clock below; cleared only by a later pick. */
    val readingAside: StateFlow<FoundQuote?> = _readingAside

    // Gates the reading clock below to whenever the reader screen is actually
    // the one on screen and resumed -- set from ReaderDetailScreen's own
    // lifecycle observer. A transient in-memory flag only, never persisted
    // (this app deliberately never stores precise reading duration -- see
    // ReadEventRepository's own doc comment).
    @Volatile
    private var readerActive = false
    private var readingClockMs = 0L

    fun setReaderActive(active: Boolean) {
        readerActive = active
    }

    private val _isRefreshing = MutableStateFlow(false)
    /** True while a fetch is in flight, so the UI can show progress instead of a bare empty state. */
    val isRefreshing: StateFlow<Boolean> = _isRefreshing

    private val _lastRefresh = MutableStateFlow<RefreshResult?>(null)
    val lastRefresh: StateFlow<RefreshResult?> = _lastRefresh

    init {
        // Fetch once, automatically, the first time the reader is opened with
        // sources added but nothing yet ingested — so adding sources and coming
        // back to the stand "just works" instead of waiting on the background
        // cadence. `.first { it }` suspends until the condition first holds.
        viewModelScope.launch {
            combine(enabledSourceCount, allItems) { count, list -> count > 0 && list.isEmpty() }
                .first { it }
            if (_lastRefresh.value == null) refresh()
        }
        // Nooz Cast knows upfront whether its model is on the device, rather
        // than only after a tap — its own gate, since Kokoro is a separate,
        // independently-downloaded model.
        viewModelScope.launch {
            if (!ttsProvider.isAvailable() && _castState.value == CastUiState.Idle) {
                _castState.value = CastUiState.Unavailable(CAST_NOT_CONFIGURED_REASON, needsSetup = true)
            }
        }
        // The reading-aside clock (owner's ask, matching the web reader): every
        // few minutes of actual reading -- gated on readerActive, so time spent
        // elsewhere in the app or with the screen off never counts -- pick a
        // real line from whatever article is currently open.
        viewModelScope.launch {
            while (isActive) {
                delay(READING_CLOCK_TICK_MS)
                if (!readerActive) continue
                readingClockMs += READING_CLOCK_TICK_MS
                if (readingClockMs < READING_ASIDE_INTERVAL_MS) continue
                readingClockMs = 0L
                val item = selectedItem ?: continue
                val loaded = _articleState.value as? ArticleUiState.Loaded ?: continue
                pickFoundQuote(item.id, sourceTitles.value[item.sourceId], loaded.paragraphs)?.let {
                    _readingAside.value = it
                }
            }
        }
    }

    /**
     * Fetch every enabled source now, ingest, and roll the aggregates forward —
     * the same work the background FetchWorker does, but on demand with visible
     * progress. Per-source failures are isolated.
     */
    fun refresh() {
        if (_isRefreshing.value) return
        _isRefreshing.value = true
        viewModelScope.launch {
            try {
                val outcomes = itemRepository.fetchAndIngestAllEnabled()
                weeklyAggregateRepository.recompute()
                _lastRefresh.value = RefreshResult(
                    newItems = outcomes.sumOf { it.newItemCount },
                    sourcesTried = outcomes.size,
                    sourcesFailed = outcomes.count { !it.succeeded },
                )
            } catch (e: Exception) {
                _lastRefresh.value = RefreshResult(0, 0, 0, error = e.message ?: e.javaClass.simpleName)
            } finally {
                _isRefreshing.value = false
            }
        }
    }

    var selectedItem: Item? by mutableStateOf(null)
        private set

    /**
     * True when the current item was auto-selected to *rest* in the parked home
     * (owner #8: the Stand list with the reader peeking), not opened to read.
     * A rest never records a read event — a peeking headline isn't a read — and
     * only becomes a real session once the reader engages it ([markEngaged]).
     */
    var openedAtRest: Boolean by mutableStateOf(false)
        private set

    private val _articleState = MutableStateFlow<ArticleUiState>(ArticleUiState.Loading)
    val articleState: StateFlow<ArticleUiState> = _articleState

    /**
     * Open an item. A real open ([rest] false) records a coarse read event
     * (brief §3 — glance/partial/read, never a precise duration) and loads its
     * text; a rest open ([rest] true — the parked-home peek) loads the text but
     * records nothing until the reader actually engages it.
     */
    fun openItem(item: Item, viaRiver: Boolean = false, rest: Boolean = false) {
        openedAtRest = rest
        selectedItem = item
        _articleState.value = ArticleUiState.Loading
        // castState's own doc comment says Cast narrates "whichever article
        // is currently open" — a Ready/Loading result belongs to whatever
        // article was open when it was requested, not necessarily this new
        // one, so it's reset rather than left showing (or about to show) the
        // previous article's narration under the newly-opened headline. A
        // needsSetup Unavailable (no model downloaded) is left alone: that
        // gate is true regardless of which article is open, not a per-article
        // result to discard. requestCast()'s own id check discards any
        // in-flight request that resolves after this point.
        resetCastForNewSubject()
        viewModelScope.launch {
            if (!rest) readEventRepository.record(item.id, DwellBucket.GLANCE, viaRiver)
            val text = articleRepository.textFor(item.id, item.canonicalUrl)
            _articleState.value = if (text != null) {
                ArticleUiState.Loaded(text.paragraphs, text.fromCache)
            } else {
                ArticleUiState.Fallback(item.summary)
            }
        }
    }

    /** The reader brought a resting (peeking) item to full — now it's a real read session; record the glance. */
    fun markEngaged() {
        if (!openedAtRest) return
        openedAtRest = false
        selectedItem?.let { viewModelScope.launch { readEventRepository.record(it.id, DwellBucket.GLANCE, false) } }
    }

    /** The user read past the initial glance — upgrade the dwell bucket (still coarse, never a duration). */
    fun markPartiallyRead(item: Item, viaRiver: Boolean = false) {
        viewModelScope.launch { readEventRepository.record(item.id, DwellBucket.PARTIAL, viaRiver) }
    }

    fun markFullyRead(item: Item, viaRiver: Boolean = false) {
        viewModelScope.launch { readEventRepository.record(item.id, DwellBucket.READ, viaRiver) }
    }

    /**
     * Closing after the text loaded successfully upgrades the dwell bucket to
     * READ — a coarse v1 heuristic (brief §3: buckets only, never a precise
     * duration or scroll-position tracking).
     */
    fun closeItem() {
        val item = selectedItem
        // A never-engaged resting peek isn't a read — don't count it on close.
        if (item != null && !openedAtRest && _articleState.value is ArticleUiState.Loaded) {
            markFullyRead(item)
        }
        openedAtRest = false
        selectedItem = null
        // Back on the Stand, Cast is about the briefing, not the article just
        // closed; and an article request still in flight now discards itself,
        // so leaving Loading here would spin forever.
        resetCastForNewSubject()
    }

    private fun resetCastForNewSubject() {
        if ((_castState.value as? CastUiState.Unavailable)?.needsSetup != true) {
            _castState.value = CastUiState.Idle
        }
    }

    class Factory(
        private val itemRepository: ItemRepository,
        private val sourceRepository: SourceRepository,
        private val articleRepository: ArticleRepository,
        private val readEventRepository: ReadEventRepository,
        private val weeklyAggregateRepository: WeeklyAggregateRepository,
        private val clippingRepository: ClippingRepository,
        private val settingsRepository: SettingsRepository,
        private val todayInHistoryRepository: TodayInHistoryRepository,
        private val ttsProvider: TtsProvider,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T =
            ReaderViewModel(
                itemRepository,
                sourceRepository,
                articleRepository,
                readEventRepository,
                weeklyAggregateRepository,
                clippingRepository,
                settingsRepository,
                todayInHistoryRepository,
                ttsProvider,
            ) as T
    }
}
