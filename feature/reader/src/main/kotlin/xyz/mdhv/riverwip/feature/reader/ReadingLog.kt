package xyz.mdhv.riverwip.feature.reader

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import xyz.mdhv.riverwip.model.DwellBucket
import xyz.mdhv.riverwip.model.ReadingSession

/**
 * What the reading log learns from the reader: one row for each time a story is
 * opened, written as a glance and raised to "part" or "finished" only when
 * [ReadingSession] has the evidence. The row is written at once and raised when
 * the story is left or the app goes to the background, so nothing is lost if
 * Android ends the app there.
 *
 * Call it from one thread; [scope] is the view model's.
 */
internal class ReadingLog(
    private val scope: CoroutineScope,
    /** Writes the row for one open and returns its id. */
    private val record: suspend (itemId: String, viaRiver: Boolean) -> Long,
    /** Raises that row to a further grain. */
    private val grade: suspend (eventId: Long, bucket: DwellBucket) -> Unit,
    private val now: () -> Long = { System.nanoTime() / 1_000_000 },
) {
    private class Open(val row: Deferred<Long>, val session: ReadingSession, var stored: DwellBucket = DwellBucket.GLANCE)

    private var shownId: String? = null
    private var chars: Int? = null
    private var atEnd = false
    private var inView = false
    private var open: Open? = null

    /** A story is on the page, read or only resting there. Nothing is recorded yet. */
    fun show(itemId: String) {
        leave()
        // The same story opened again keeps its page, and so its place on it.
        if (itemId != shownId) atEnd = false
        shownId = itemId
        chars = null
    }

    /** The story on the page is now being read: record the open. Does nothing if it already is. */
    fun count(viaRiver: Boolean) {
        val itemId = shownId ?: return
        if (open != null) return
        val session = ReadingSession()
        session.setInView(inView, now())
        session.setAtEnd(atEnd, now())
        open = Open(scope.async { record(itemId, viaRiver) }, session)
    }

    /** The full text is on the page, this many characters of it. */
    fun textShown(length: Int) {
        chars = length
    }

    /** Whether the reading page is the thing on screen: not parked aside, not under another screen, not in the background. */
    fun setInView(value: Boolean) {
        inView = value
        open?.session?.setInView(value, now())
        if (!value) store()
    }

    /** Whether the end of the text is on screen. */
    fun setAtEnd(itemId: String, value: Boolean) {
        if (itemId != shownId) return
        atEnd = value
        open?.session?.setAtEnd(value, now())
    }

    /** The story was closed, or another is about to take its place. */
    fun leave() {
        store()
        open = null
    }

    private fun store() {
        val current = open ?: return
        val bucket = current.session.bucket(chars, now())
        if (bucket <= current.stored) return
        current.stored = bucket
        scope.launch { grade(current.row.await(), bucket) }
    }
}
