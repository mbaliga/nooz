package xyz.mdhv.riverwip.model

/**
 * What Nooz Flash shows: the last day's stories from the reader's own sources,
 * with the ones several of those sources are carrying brought forward.
 *
 * **"Important" here is one rule, and it can be read off the screen:** a story
 * is on the ticker when **two or more of the reader's chosen sources** ran it.
 * Nothing is scored, learned or boosted for engagement, and the card says which
 * sources carried it, so the reader can disagree with the call. A story only one
 * source is running is not unimportant, only uncorroborated by the reader's own
 * set, and it still appears in the deck, after the corroborated ones.
 *
 * Grouping is [StoryClustering]'s, a headline-word heuristic that will miss some
 * pairings and occasionally over-merge. That is why the sources are always
 * shown with the story.
 *
 * Pure: no clock, no I/O. Callers pass `now`.
 */
object FlashDesk {

    /** How far back a story can be and still count. A rolling day, not "since midnight", so the ticker is not empty at 00:05. */
    const val WINDOW_MS = 24L * 60 * 60 * 1000

    /** The ticker is a headline strip, not a feed: this many, at most. */
    const val TICKER_MAX = 12

    /** The deck has an end. This many cards, then the last one says so. */
    const val DECK_MAX = 30

    /** A card's summary is cut to about this many words, which reads in roughly 15 seconds. */
    const val CARD_WORDS = 40

    /** Average silent reading speed used for the "about N sec" estimate. */
    const val WORDS_PER_MINUTE = 170

    /** A feed that dates an item in the future is wrong, but a little clock skew is normal. */
    private const val FUTURE_TOLERANCE_MS = 60L * 60 * 1000

    /**
     * One story: every item judged to be the same story, and the newest of them
     * as the one shown. [members] is never empty.
     */
    data class Story(val lead: Item, val members: List<Item>) {
        /** The distinct sources that carried it, in the order they appear. */
        val sourceIds: List<String> = members.map { it.sourceId }.distinct()
        val carriedBy: Int get() = sourceIds.size
        val publishedAt: Long get() = lead.publishedAt
    }

    /**
     * [ticker] is only the corroborated stories; [deck] is everything in the
     * window, corroborated first, capped at [DECK_MAX]. [storyCount] and
     * [sourceCount] are the denominator the deck's closing card states:
     * every story in the window and the number of sources behind them.
     */
    data class Desk(
        val ticker: List<Story>,
        val deck: List<Story>,
        val storyCount: Int,
        val sourceCount: Int,
    ) {
        companion object {
            val EMPTY = Desk(emptyList(), emptyList(), 0, 0)
        }
    }

    fun desk(items: List<Item>, now: Long, windowMs: Long = WINDOW_MS): Desk {
        val recent = items.filter { it.publishedAt >= now - windowMs && it.publishedAt <= now + FUTURE_TOLERANCE_MS }
        if (recent.isEmpty()) return Desk.EMPTY

        val byId = recent.associateBy { it.id }
        val clusters = StoryClustering.cluster(recent.map { StoryClustering.Doc(it.id, it.title, it.sourceId) })
        val clustered = HashSet<String>()
        val stories = ArrayList<Story>()
        for (cluster in clusters) {
            val members = cluster.members.mapNotNull { byId[it.id] }
            if (members.isEmpty()) continue
            members.forEach { clustered += it.id }
            stories += Story(lead = newest(members), members = members)
        }
        for (item in recent) {
            if (item.id !in clustered) stories += Story(lead = item, members = listOf(item))
        }

        val corroboratedFirst = compareByDescending<Story> { it.carriedBy >= 2 }
            .thenByDescending { it.carriedBy }
            .thenByDescending { it.publishedAt }
            .thenBy { it.lead.id }
        val deck = stories.sortedWith(corroboratedFirst).take(DECK_MAX)
        val ticker = stories.filter { it.carriedBy >= 2 }.sortedWith(corroboratedFirst).take(TICKER_MAX)
        return Desk(
            ticker = ticker,
            deck = deck,
            storyCount = stories.size,
            sourceCount = recent.map { it.sourceId }.distinct().size,
        )
    }

    private fun newest(members: List<Item>): Item =
        members.maxWith(compareBy<Item> { it.publishedAt }.thenBy { it.id })

    /**
     * [text] cut to about [maxWords] words for a card: markup removed, and when
     * it has to be cut, cut at the last sentence end that keeps at least half
     * of the allowance, otherwise at the word limit with an ellipsis. Short
     * text is returned as it is. Null or blank gives "".
     */
    fun readable(text: String?, maxWords: Int = CARD_WORDS): String {
        if (text.isNullOrBlank()) return ""
        val clean = Html.strip(text)
        val words = clean.split(' ').filter { it.isNotEmpty() }
        if (words.size <= maxWords) return clean

        val cut = words.take(maxWords).joinToString(" ")
        val sentenceEnd = cut.indexOfLast { it == '.' || it == '!' || it == '?' }
        val keepsHalf = sentenceEnd >= 0 && cut.substring(0, sentenceEnd + 1).split(' ').size >= maxWords / 2
        if (keepsHalf) return cut.substring(0, sentenceEnd + 1)
        return cut.trimEnd(',', ';', ':', '-', ' ') + "…"
    }

    /** About how long [text] takes to read, in whole seconds rounded to the nearest 5, never under 5. */
    fun readSeconds(text: String): Int {
        val words = text.split(' ').count { it.isNotEmpty() }
        val seconds = words * 60.0 / WORDS_PER_MINUTE
        return maxOf(5, (Math.round(seconds / 5.0) * 5).toInt())
    }

    /**
     * The text Nooz Cast reads when no article is open: the day's lead stories,
     * a headline and a short summary each, in the deck's own order. Built from
     * what is already on the Stand, so it claims nothing the feeds didn't.
     */
    fun briefing(desk: Desk, stories: Int = 5): String {
        val lead = desk.deck.take(stories)
        if (lead.isEmpty()) return ""
        return lead.joinToString("\n\n") { story ->
            val summary = readable(story.lead.summary, maxWords = 25)
            val title = Html.strip(story.lead.title).trimEnd('.', '!', '?')
            if (summary.isBlank()) "$title." else "$title. $summary"
        }
    }
}
