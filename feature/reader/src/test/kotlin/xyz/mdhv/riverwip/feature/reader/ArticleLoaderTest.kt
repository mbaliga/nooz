package xyz.mdhv.riverwip.feature.reader

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test
import xyz.mdhv.riverwip.data.repo.ArticleRepository.ArticleText
import xyz.mdhv.riverwip.model.Item

@OptIn(ExperimentalCoroutinesApi::class)
class ArticleLoaderTest {
    private fun story(id: String) =
        Item(id = id, sourceId = "s", canonicalUrl = "https://ex.com/$id", title = id, publishedAt = 0L, fetchedAt = 0L, summary = "summary $id")

    @Test fun textThatArrivesLateForAnotherStoryIsDropped() = runTest {
        val texts = mapOf("resting" to CompletableDeferred<ArticleText?>(), "tapped" to CompletableDeferred())
        val lengths = ArrayList<Int>()
        val loader = ArticleLoader(this, { texts.getValue(it.id).await() }, { lengths += it })

        loader.open(story("resting")); runCurrent()
        loader.open(story("tapped")); runCurrent()
        texts.getValue("tapped").complete(ArticleText(listOf("the tapped story"), fromCache = false)); runCurrent()
        assertEquals(ArticleUiState.Loaded(listOf("the tapped story"), false), loader.state.value)

        texts.getValue("resting").complete(ArticleText(listOf("the resting story"), fromCache = false)); runCurrent()
        assertEquals(ArticleUiState.Loaded(listOf("the tapped story"), false), loader.state.value)
        assertEquals(listOf("the tapped story".length), lengths)
    }

    @Test fun anotherStorysLateTextDoesNotEndTheWait() = runTest {
        val texts = mapOf("a" to CompletableDeferred<ArticleText?>(), "b" to CompletableDeferred())
        val loader = ArticleLoader(this, { texts.getValue(it.id).await() })
        loader.open(story("a")); runCurrent()
        loader.open(story("b")); runCurrent()
        texts.getValue("a").complete(ArticleText(listOf("a"), fromCache = false)); runCurrent()
        assertEquals("b is still loading", ArticleUiState.Loading, loader.state.value)
        texts.getValue("b").complete(null); runCurrent()
        assertEquals(ArticleUiState.Fallback("summary b"), loader.state.value)
    }
}
