package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ClippingTest {
    @Test fun aClippingOpensAsAStoryWithItsOwnTopicAndSummary() {
        val clip = Clipping("i1", "Title", "The Paper", "A Writer", "https://ex.com/a", "sport", 1L, 2L, "Summary.", "s1")
        val item = clip.toItem()
        assertEquals("i1", item.id)
        assertEquals("s1", item.sourceId)
        assertEquals("Summary.", item.summary)
        assertEquals(Topic.SPORT, Classifier.dominantTopic(item.topics))
    }
}
