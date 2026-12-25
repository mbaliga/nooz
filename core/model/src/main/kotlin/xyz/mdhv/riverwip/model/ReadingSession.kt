package xyz.mdhv.riverwip.model

/**
 * One open article, from being brought in to being left, reduced to the three
 * grains the reading log keeps (see [DwellBucket]). Times are used here to pick
 * a grain and then dropped; none is ever stored.
 *
 * - finished: the end of the text was on screen, and the article was in view for
 *   at least as long as a very fast reader needs for its length;
 * - part: in view for [PART_MS] or more;
 * - glanced: anything less.
 */
class ReadingSession {
    private var inViewMs = 0L
    private var inViewSince: Long? = null
    private var atEndSince: Long? = null
    private var reachedEnd = false

    /** The article came into view, or left it: parked, covered, or the app in the background. */
    fun setInView(inView: Boolean, now: Long) {
        val since = inViewSince
        if (inView) {
            if (since == null) inViewSince = now
        } else if (since != null) {
            inViewMs += now - since
            inViewSince = null
        }
    }

    /** The end of the text is on screen, or no longer is. A layout still settling can pass the end for a frame, so it has to stay. */
    fun setAtEnd(atEnd: Boolean, now: Long) {
        val since = atEndSince
        if (atEnd) {
            if (since == null) atEndSince = now
        } else if (since != null) {
            if (now - since >= SETTLED_MS) reachedEnd = true
            atEndSince = null
        }
    }

    /** @param chars the length of the full text, or null if only a summary could be shown. A summary is never "finished". */
    fun bucket(chars: Int?, now: Long): DwellBucket {
        val seenMs = inViewMs + (inViewSince?.let { now - it } ?: 0L)
        val end = reachedEnd || atEndSince?.let { now - it >= SETTLED_MS } == true
        return when {
            chars != null && end && seenMs >= finishMs(chars) -> DwellBucket.READ
            seenMs >= PART_MS -> DwellBucket.PARTIAL
            else -> DwellBucket.GLANCE
        }
    }

    companion object {
        const val PART_MS = 10_000L
        private const val SETTLED_MS = 500L
        private const val MIN_FINISH_MS = 5_000L

        /** About 600 words a minute, well past ordinary reading. Counted in characters, so it also holds where words aren't spaced. */
        private const val CHARS_PER_SECOND = 60L

        fun finishMs(chars: Int): Long = maxOf(MIN_FINISH_MS, chars * 1_000L / CHARS_PER_SECOND)
    }
}
