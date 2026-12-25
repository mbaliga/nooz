package xyz.mdhv.riverwip.feature.reader

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import xyz.mdhv.riverwip.model.DwellBucket

@OptIn(ExperimentalCoroutinesApi::class)
class ReadingLogTest {

    /** The log's table, as pairs of story and grain, and a clock that only moves when told. */
    private class Desk(scope: TestScope) {
        val rows = ArrayList<Pair<String, DwellBucket>>()
        var now = 0L
        val log = ReadingLog(
            scope = scope,
            record = { id, _ -> rows += id to DwellBucket.GLANCE; rows.size - 1L },
            grade = { row, bucket -> rows[row.toInt()] = rows[row.toInt()].first to bucket },
            now = { now },
        )

        fun open(id: String, length: Int = 3_000) {
            log.show(id)
            log.count(viaRiver = false)
            log.textShown(length)
            log.setInView(true)
        }
    }

    private fun desk(block: TestScope.(Desk) -> Unit) = runTest { block(Desk(this)) }

    @Test fun openingAndClosingAStoryIsOneGlance() = desk { d ->
        d.open("a")
        d.now = 1_000
        d.log.leave(); runCurrent()
        assertEquals(listOf("a" to DwellBucket.GLANCE), d.rows)
    }

    @Test fun readingToTheEndRaisesTheSameRow() = desk { d ->
        d.open("a")
        d.now = 100_000
        d.log.setAtEnd("a", true)
        d.now = 101_000
        d.log.leave(); runCurrent()
        assertEquals(listOf("a" to DwellBucket.READ), d.rows)
    }

    @Test fun goingToTheBackgroundStoresWhatIsKnownSoFar() = desk { d ->
        d.open("a")
        d.now = 20_000
        d.log.setInView(false); runCurrent()
        assertEquals(listOf("a" to DwellBucket.PARTIAL), d.rows)
        d.now = 3_600_000
        d.log.setAtEnd("a", true)
        d.log.leave(); runCurrent()
        assertEquals("time away is not reading", listOf("a" to DwellBucket.PARTIAL), d.rows)
    }

    @Test fun movingToTheNextStorySettlesTheOneBefore() = desk { d ->
        d.open("a")
        d.now = 15_000
        d.log.show("b")
        d.log.count(viaRiver = false)
        d.log.setAtEnd("a", true)
        d.now = 16_000
        d.log.leave(); runCurrent()
        assertEquals(listOf("a" to DwellBucket.PARTIAL, "b" to DwellBucket.GLANCE), d.rows)
    }

    @Test fun aRestingStoryIsNotRecordedUntilItIsReadAndThenOnce() = desk { d ->
        d.log.show("a")
        d.log.textShown(100)
        d.log.setAtEnd("a", true)
        d.now = 60_000
        d.log.leave(); runCurrent()
        assertTrue(d.rows.isEmpty())
        d.log.count(viaRiver = false)
        d.log.count(viaRiver = false)
        d.log.setInView(true)
        d.now = 70_000
        d.log.leave(); runCurrent()
        assertEquals(listOf("a" to DwellBucket.READ), d.rows)
    }
}
