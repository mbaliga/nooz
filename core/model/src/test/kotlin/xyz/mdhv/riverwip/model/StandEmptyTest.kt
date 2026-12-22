package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Test

class StandEmptyTest {
    private fun of(
        sources: Int = 3,
        fetching: Boolean = false,
        stories: Int = 0,
        offline: Boolean = false,
        failed: Boolean? = null,
    ) = StandEmpty.of(sources, fetching, stories, offline, failed)

    @Test fun skippingSetupLeadsToSourcesWhateverElseIsTrue() {
        assertEquals(StandEmpty.NO_SOURCES, of(sources = 0))
        assertEquals(StandEmpty.NO_SOURCES, of(sources = 0, offline = true, failed = true))
    }

    /** The case the old wording got wrong: a region alone could hide everything, and it said "tap to check again". */
    @Test fun aFilterHidingEveryStoryIsNamedEvenWhenAFetchJustFinishedOrFailed() {
        assertEquals(StandEmpty.FILTERED, of(stories = 40, failed = false))
        assertEquals(StandEmpty.FILTERED, of(stories = 40, failed = true))
        assertEquals(StandEmpty.FILTERED, of(stories = 40, offline = true))
    }

    @Test fun offlineIsNamedInsteadOfOfferingAFetchThatCannotHappen() {
        assertEquals(StandEmpty.OFFLINE, of(offline = true))
        assertEquals(StandEmpty.OFFLINE, of(offline = true, failed = true))
    }

    @Test fun theLastFetchDecidesTheRest() {
        assertEquals(StandEmpty.NOT_FETCHED, of(failed = null))
        assertEquals(StandEmpty.UNREACHABLE, of(failed = true))
        assertEquals(StandEmpty.NOTHING_NEW, of(failed = false))
        assertEquals(StandEmpty.FETCHING, of(fetching = true, failed = true))
    }
}
