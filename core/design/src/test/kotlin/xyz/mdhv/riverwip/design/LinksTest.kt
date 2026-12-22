package xyz.mdhv.riverwip.design

import android.app.Application
import android.content.ActivityNotFoundException
import android.content.ContextWrapper
import android.content.Intent
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowToast

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class LinksTest {
    private val app: Application = ApplicationProvider.getApplicationContext()

    @Test fun aStoryLinkGoesToTheBrowser() {
        app.openLink("https://example.com/story?id=1")
        assertEquals("https://example.com/story?id=1", shadowOf(app).nextStartedActivity.dataString)
        assertNull("nothing to apologise for", ShadowToast.getLatestToast())
    }

    @Test fun aPhoneWithNoBrowserIsToldSoInsteadOfCrashing() {
        val noBrowser = object : ContextWrapper(app) {
            override fun startActivity(intent: Intent) = throw ActivityNotFoundException("no browser")
        }
        noBrowser.openLink("https://example.com/story")
        assertEquals(app.getString(R.string.link_cannot_open), ShadowToast.getTextOfLatestToast())
    }

    @Test fun aFeedCannotStartAnotherAppWithAStoryLink() {
        for (bad in listOf("intent://x#Intent;end", "tel:123", "file:///sdcard/x", "javascript:alert(1)", "", null)) {
            app.openLink(bad)
            assertNull("$bad was sent out", shadowOf(app).nextStartedActivity)
        }
    }

    @Test fun webAddresses() {
        assertTrue(isWebAddress("HTTP://example.com"))
        assertTrue(isWebAddress(" https://example.com "))
        assertFalse(isWebAddress("https://"))
        assertFalse(isWebAddress("https:///path"))
        assertFalse(isWebAddress("example.com"))
    }
}
