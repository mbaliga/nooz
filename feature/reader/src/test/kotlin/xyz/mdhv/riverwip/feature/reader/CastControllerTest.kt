package xyz.mdhv.riverwip.feature.reader

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import xyz.mdhv.riverwip.inference.Provenance
import xyz.mdhv.riverwip.inference.SynthesisRequest
import xyz.mdhv.riverwip.inference.SynthesisResult
import xyz.mdhv.riverwip.inference.TtsProvider
import java.io.File

@OptIn(ExperimentalCoroutinesApi::class)
class CastControllerTest {

    private class FakeTts(var installed: Boolean = true) : TtsProvider {
        override val id = "fake"
        val asked = ArrayList<String>()
        var gate: CompletableDeferred<Unit>? = null
        override suspend fun isAvailable() = installed
        override suspend fun synthesize(request: SynthesisRequest): SynthesisResult {
            asked += request.text
            gate?.await()
            return SynthesisResult.Success(File(request.text), Provenance.NATIVE)
        }
    }

    private class Desk(val tts: FakeTts, scope: TestScope) {
        var open: String? = null
        var text: String? = "article text"
        var briefing = "lead stories"
        val cast = CastController(scope, tts, { open }, { text }, { briefing })
        val state get() = cast.state.value
        fun go(article: String?) { open = article; cast.subjectChanged() }
    }

    private fun desk(installed: Boolean = true, block: TestScope.(Desk) -> Unit) = runTest {
        block(Desk(FakeTts(installed), this))
    }

    @Test fun theStandReadsTheBriefingAndAnOpenArticleReadsItself() = desk { d ->
        d.cast.request(); runCurrent()
        assertFalse(d.cast.readsArticle)
        d.go("a")
        assertTrue(d.cast.readsArticle)
        d.cast.request(); runCurrent()
        assertEquals(listOf("lead stories", "article text"), d.tts.asked)
    }

    @Test fun downloadingTheModelMakesTheCardWorkWithoutARestart() = desk(installed = false) { d ->
        d.cast.recheckSetup(); runCurrent()
        assertEquals(CastUiState.Unavailable(CAST_NOT_CONFIGURED_REASON, needsSetup = true), d.state)
        d.tts.installed = true
        d.cast.recheckSetup(); runCurrent()
        assertEquals(CastUiState.Idle, d.state)
    }

    @Test fun deletingTheModelIsNoticedToo() = desk { d ->
        d.tts.installed = false
        d.cast.recheckSetup(); runCurrent()
        assertTrue((d.state as CastUiState.Unavailable).needsSetup)
    }

    @Test fun leavingAnArticleMidRenderDropsItsNarrationAndStopsTheSpinner() = desk { d ->
        val gate = CompletableDeferred<Unit>().also { d.tts.gate = it }
        d.go("a")
        d.cast.request(); runCurrent()
        assertEquals(CastUiState.Loading, d.state)
        d.go(null)
        assertEquals("not left spinning", CastUiState.Idle, d.state)
        gate.complete(Unit); runCurrent()
        assertEquals("a's narration is not offered on the Stand", CastUiState.Idle, d.state)
    }

    @Test fun aLateResultDoesNotReplaceANewerOne() = desk { d ->
        val slow = CompletableDeferred<Unit>().also { d.tts.gate = it }
        d.go("a"); d.text = "text a"
        d.cast.request(); runCurrent()
        d.tts.gate = null
        d.go("b"); d.text = "text b"
        d.cast.request(); runCurrent()
        slow.complete(Unit); runCurrent()
        assertEquals("text b", (d.state as CastUiState.Ready).audioFile.path)
    }

    @Test fun theStorysPeekSettlingAtTheEdgeKeepsAFinishedBriefing() = desk { d ->
        d.cast.request(); runCurrent()
        d.go(null)
        assertTrue(d.state is CastUiState.Ready)
    }

    @Test fun nothingToReadSaysWhich() = desk { d ->
        d.briefing = ""
        d.cast.request(); runCurrent()
        assertEquals(CastUiState.Unavailable(CAST_NOTHING_TO_READ_REASON), d.state)
        d.go("a"); d.text = null
        assertEquals("the last answer was about the briefing", CastUiState.Idle, d.state)
        d.cast.request(); runCurrent()
        assertEquals(CastUiState.Unavailable(CAST_STILL_LOADING_REASON), d.state)
    }
}
