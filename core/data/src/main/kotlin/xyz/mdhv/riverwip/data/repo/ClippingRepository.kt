package xyz.mdhv.riverwip.data.repo

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.withContext
import xyz.mdhv.riverwip.data.cache.FullTextCache
import xyz.mdhv.riverwip.data.db.ClippingDao
import xyz.mdhv.riverwip.data.db.ClippingEntity
import xyz.mdhv.riverwip.data.mapping.toClipping
import xyz.mdhv.riverwip.data.mapping.toClippingEntity
import xyz.mdhv.riverwip.model.Clipping
import xyz.mdhv.riverwip.model.Item

/**
 * The clippings shelf (owner's Clippings section). A clipping is a denormalized
 * snapshot of the article plus its full text, kept in [texts] apart from the
 * article cache, so it outlives both item retention and a cleared cache. Local
 * only — never synced or transmitted.
 */
class ClippingRepository(
    private val dao: ClippingDao,
    private val texts: FullTextCache,
    private val articles: ArticleRepository,
) {

    fun observeClippings(): Flow<List<Clipping>> =
        dao.observeAll().map { list -> list.map(ClippingEntity::toClipping) }

    fun observeSavedIds(): Flow<Set<String>> =
        dao.observeSavedIds().map { it.toSet() }

    suspend fun save(item: Item, sourceTitle: String?, now: Long = System.currentTimeMillis()) {
        dao.upsert(item.toClippingEntity(sourceTitle, now))
        keepText(item.id)
    }

    suspend fun remove(itemId: String) {
        dao.delete(itemId)
        withContext(Dispatchers.IO) { texts.remove(itemId) }
    }

    /** A clipping's full text, or null if this story isn't clipped or its text never arrived. */
    suspend fun textFor(itemId: String): ArticleRepository.ArticleText? =
        withContext(Dispatchers.IO) { texts.get(itemId) }
            ?.let { ArticleRepository.ArticleText(it.split(ArticleRepository.PARAGRAPH_SEP), fromCache = true) }

    /**
     * Keeps the story's text with its clipping, if it is clipped and the text is
     * on this phone. Called both when a story is clipped and when its text
     * arrives, because either can come first. Never fetches.
     */
    suspend fun keepText(itemId: String) {
        if (!dao.isSaved(itemId)) return
        withContext(Dispatchers.IO) {
            if (!texts.contains(itemId)) articles.cachedBody(itemId)?.let { texts.put(itemId, it) }
        }
    }

    /** The same for every clipping: ones made before Nooz kept their text get it while the cache still has it. */
    suspend fun keepCachedTexts() {
        for (id in dao.observeSavedIds().first()) keepText(id)
    }
}
