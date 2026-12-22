package xyz.mdhv.riverwip.model

/**
 * Why the Stand has nothing on it, and so what a tap on the empty page does.
 *
 * Each reason has a different way out. Saying "tap to check again" to a reader
 * whose own filter is hiding every story sends them round in a circle, and so
 * does fetching again while Offline is on.
 */
enum class StandEmpty {
    /** Nothing has been chosen yet. The way out is Sources. */
    NO_SOURCES,

    /** A fetch is under way. Nothing to do but wait. */
    FETCHING,

    /** There are stories; the region and topic filter hides all of them. The way out is clearing it. */
    FILTERED,

    /** Offline is on, so nothing will be fetched. The way out is Settings. */
    OFFLINE,

    /** Every source failed. Try again. */
    UNREACHABLE,

    /** The sources answered with nothing new. Try again later. */
    NOTHING_NEW,

    /** Sources are chosen and nothing has been fetched yet. */
    NOT_FETCHED,
    ;

    companion object {
        /**
         * @param storiesBeforeFilter stories from the chosen sources, ignoring the region and topic filter.
         * @param lastFetchFailed true when every source failed the last time, null when there has been no fetch.
         */
        fun of(
            sources: Int,
            fetching: Boolean,
            storiesBeforeFilter: Int,
            offline: Boolean,
            lastFetchFailed: Boolean?,
        ): StandEmpty = when {
            sources == 0 -> NO_SOURCES
            storiesBeforeFilter > 0 -> FILTERED
            fetching -> FETCHING
            offline -> OFFLINE
            lastFetchFailed == null -> NOT_FETCHED
            lastFetchFailed -> UNREACHABLE
            else -> NOTHING_NEW
        }
    }
}
