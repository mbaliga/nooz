package xyz.mdhv.riverwip.inference.local.kokoro

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The Android build unpacks any asset named *.gz and ships it under the name
 * without the extension. KokoroLexicon was bundled as kokoro_lexicon_us.tsv.gz
 * and looked itself up by that name, so in every built app the lookup found
 * nothing and Nooz Cast could not narrate. Nothing about the source tree looked
 * wrong, and no unit test ever builds an app, so this checks the source tree
 * for the one thing that causes it.
 */
class AssetPackagingTest {
    private val assetDirs = listOf(
        File("src/main/assets"),
        File("../data/src/main/assets"),
        File("../../app/src/main/assets"),
    ).filter { it.isDirectory }

    @Test
    fun `no asset is named gz, because the build would rename it`() {
        assertTrue("run from the module directory", assetDirs.isNotEmpty())
        val gz = assetDirs.flatMap { dir -> dir.walkTopDown().filter { it.isFile && it.extension.equals("gz", true) }.toList() }
        assertEquals("rename these (e.g. to .bin); the packager unpacks .gz: $gz", emptyList<File>(), gz)
    }

    @Test
    fun `the pronunciation lexicon is still bundled, gzipped, under the name the loader opens`() {
        val file = File("src/main/assets/kokoro_lexicon_us.tsv.bin")
        assertTrue("missing $file", file.isFile)
        val head = file.inputStream().use { ByteArray(2).also { b -> it.read(b) } }
        assertEquals(0x1f.toByte(), head[0])
        assertEquals(0x8b.toByte(), head[1])
    }
}
