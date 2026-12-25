package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ReadingSessionTest {

    /** 6,000 characters: about 1,000 words. */
    private val length = 6_000

    @Test fun openingAndClosingIsAGlance() {
        val s = ReadingSession()
        s.setInView(true, 0)
        assertEquals(DwellBucket.GLANCE, s.bucket(length, 1_000))
    }

    @Test fun flickingToTheEndIsNotFinishing() {
        val s = ReadingSession()
        s.setInView(true, 0)
        s.setAtEnd(true, 1_000)
        assertEquals(DwellBucket.GLANCE, s.bucket(length, 4_000))
        assertEquals("nor is resting there a little", DwellBucket.PARTIAL, s.bucket(length, 20_000))
    }

    @Test fun stayingWithoutReachingTheEndIsPart() {
        val s = ReadingSession()
        s.setInView(true, 0)
        assertEquals(DwellBucket.PARTIAL, s.bucket(length, 600_000))
    }

    @Test fun reachingTheEndAfterTimeEnoughToReadItIsFinished() {
        val s = ReadingSession()
        s.setInView(true, 0)
        s.setAtEnd(true, 200_000)
        s.setAtEnd(false, 201_000) // scrolled back up afterwards
        assertEquals(DwellBucket.READ, s.bucket(length, 210_000))
    }

    @Test fun timeOutOfViewDoesNotCount() {
        val s = ReadingSession()
        s.setInView(true, 0)
        s.setAtEnd(true, 1_000)
        s.setInView(false, 3_000)
        assertEquals(DwellBucket.GLANCE, s.bucket(length, 3_600_000))
        s.setInView(true, 3_600_000)
        assertEquals(DwellBucket.PARTIAL, s.bucket(length, 3_608_000))
    }

    @Test fun passingTheEndForAFrameIsNotReachingIt() {
        val s = ReadingSession()
        s.setInView(true, 0)
        s.setAtEnd(true, 0)
        s.setAtEnd(false, 16)
        assertEquals(DwellBucket.PARTIAL, s.bucket(length, 600_000))
    }

    @Test fun aShortPieceIsFinishedInSecondsAndASummaryNever() {
        val s = ReadingSession()
        s.setInView(true, 0)
        s.setAtEnd(true, 0)
        assertEquals(DwellBucket.READ, s.bucket(200, 6_000))
        assertEquals(DwellBucket.PARTIAL, s.bucket(null, 60_000))
    }
}
