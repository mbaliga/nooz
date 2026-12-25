package xyz.mdhv.riverwip.data.repo

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import xyz.mdhv.riverwip.data.cache.FullTextCache
import xyz.mdhv.riverwip.data.db.ArticleTextDao
import xyz.mdhv.riverwip.data.db.ArticleTextEntity
import xyz.mdhv.riverwip.data.db.ArticleTextHit
import xyz.mdhv.riverwip.data.db.ClippingDao
import xyz.mdhv.riverwip.data.db.ClippingEntity
import xyz.mdhv.riverwip.data.db.ItemDao
import xyz.mdhv.riverwip.data.db.ItemEntity
import xyz.mdhv.riverwip.data.net.HttpClient
import xyz.mdhv.riverwip.model.Item
import java.nio.file.Files

private class ShelfClippingDao : ClippingDao {
    val rows = MutableStateFlow<List<ClippingEntity>>(emptyList())
    override fun observeAll(): Flow<List<ClippingEntity>> = rows
    override fun observeSavedIds(): Flow<List<String>> = rows.map { list -> list.map { it.itemId } }
    override suspend fun isSaved(itemId: String): Boolean = rows.value.any { it.itemId == itemId }
    override suspend fun upsert(clipping: ClippingEntity) {
        rows.value = rows.value.filterNot { it.itemId == clipping.itemId } + clipping
    }
    override suspend fun delete(itemId: String) {
        rows.value = rows.value.filterNot { it.itemId == itemId }
    }
}

private class ShelfItemDao : ItemDao {
    override fun observeForSources(sourceIds: List<String>): Flow<List<ItemEntity>> = throw NotImplementedError()
    override suspend fun byId(id: String): ItemEntity? = null
    override suspend fun insertAllIgnoring(items: List<ItemEntity>): List<Long> = emptyList()
    override suspend fun setFullTextCached(id: String, cached: Boolean) = Unit
    override suspend fun inRange(fromMillis: Long, toMillis: Long): List<ItemEntity> = emptyList()
    override suspend fun allOnce(): List<ItemEntity> = emptyList()
    override suspend fun pruneOlderThan(beforeMillis: Long): Int = 0
    override suspend fun count(): Int = 0
}

private class ShelfTextDao : ArticleTextDao {
    override suspend fun insert(entity: ArticleTextEntity) = Unit
    override suspend fun deleteFor(itemId: String) = Unit
    override suspend fun search(match: String, limit: Int): List<ArticleTextHit> = emptyList()
    override suspend fun isIndexed(itemId: String): Boolean = true
    override suspend fun indexedItemIds(): List<String> = emptyList()
    override suspend fun count(): Int = 0
    override suspend fun pruneOrphans(): Int = 0
}

/** Any fetch at all is a failure: a clipping has to open with no connection. */
private object NoConnection : ArticleFetcher {
    override suspend fun fetch(url: String): HttpClient.Response = throw AssertionError("fetched $url")
}

class ClippingRepositoryTest {
    private val cache = FullTextCache(Files.createTempDirectory("article-cache").toFile(), maxBytes = 10_000_000)
    private val kept = FullTextCache(Files.createTempDirectory("clipping-texts").toFile(), maxBytes = Long.MAX_VALUE)
    private val dao = ShelfClippingDao()
    private val clippings =
        ClippingRepository(dao, kept, ArticleRepository(ShelfItemDao(), NoConnection, cache, ShelfTextDao()))

    private val story = Item(
        id = "i1", sourceId = "s1", canonicalUrl = "https://ex.com/a", title = "Title", publishedAt = 0L, fetchedAt = 0L,
    )

    @Test fun aClippingKeepsItsFullTextAfterTheArticleCacheIsCleared() = runTest {
        cache.put("i1", "First paragraph.\n\nSecond paragraph.")
        clippings.save(story, "The Paper")
        cache.clear()
        assertEquals(listOf("First paragraph.", "Second paragraph."), clippings.textFor("i1")?.paragraphs)
        assertEquals("s1", clippings.observeClippings().first().single().sourceId)
    }

    @Test fun textThatArrivesAfterTheClippingWasMadeIsKeptToo() = runTest {
        clippings.save(story, "The Paper")
        assertNull(clippings.textFor("i1"))
        cache.put("i1", "Late text.")
        clippings.keepText("i1")
        cache.clear()
        assertEquals(listOf("Late text."), clippings.textFor("i1")?.paragraphs)
    }

    @Test fun clippingsFromBeforeAreCompletedFromTheCache() = runTest {
        clippings.save(story, "The Paper")
        cache.put("i1", "Still cached.")
        clippings.keepCachedTexts()
        assertEquals(listOf("Still cached."), clippings.textFor("i1")?.paragraphs)
    }

    @Test fun aStoryThatIsNotClippedIsNotKeptAndRemovingAClippingRemovesItsText() = runTest {
        cache.put("i1", "Text.")
        clippings.keepText("i1")
        assertNull(clippings.textFor("i1"))
        clippings.save(story, null)
        clippings.remove("i1")
        assertNull(clippings.textFor("i1"))
    }
}
