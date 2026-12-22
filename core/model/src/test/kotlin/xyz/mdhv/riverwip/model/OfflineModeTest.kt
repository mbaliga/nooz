package xyz.mdhv.riverwip.model

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class OfflineModeTest {
    @After fun reset() { OfflineMode.enabled = false }

    @Test fun offlineRefusesAndOnlineDoesNot() {
        OfflineMode.check()
        OfflineMode.enabled = true
        assertThrows(OfflineException::class.java) { OfflineMode.check() }
    }

    /**
     * "Make no network requests" is a promise about every connection the app can
     * open, and a new one added in some other module would break it silently. So
     * this reads the app's own source: each file that opens a connection asks
     * [OfflineMode] at least once for each place it does so.
     */
    @Test fun everyConnectionTheAppOpensAsksFirst() {
        val root = generateSequence(File("").absoluteFile) { it.parentFile }.first { File(it, "settings.gradle.kts").exists() && File(it, "core/model").exists() }
        val sources = listOf("app", "core", "feature").flatMap { top ->
            File(root, top).walkTopDown().filter { it.extension == "kt" && "/src/test/" !in it.invariantSeparatorsPath }
        }
        val opening = sources.filter { "openConnection(" in it.readText() }
        assertTrue("found the connections to check: ${opening.map { it.name }}", opening.size >= 5)
        val unguarded = opening.filter { file ->
            val text = file.readText()
            count(text, "OfflineMode.check()") < count(text, "openConnection(")
        }
        assertEquals("files that connect without asking OfflineMode", emptyList<String>(), unguarded.map { it.name })
    }

    private fun count(text: String, needle: String) = text.split(needle).size - 1
}
