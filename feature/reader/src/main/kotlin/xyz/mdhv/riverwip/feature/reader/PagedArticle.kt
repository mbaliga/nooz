package xyz.mdhv.riverwip.feature.reader

import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import kotlinx.coroutines.launch
import xyz.mdhv.riverwip.design.R as DesignR
import xyz.mdhv.riverwip.design.Tokens
import xyz.mdhv.riverwip.design.paperGrain
import xyz.mdhv.riverwip.feature.lens.LensAnnotatedParagraph
import xyz.mdhv.riverwip.feature.lens.LensViewModel
import xyz.mdhv.riverwip.model.Item
import xyz.mdhv.riverwip.model.PagePlanner
import xyz.mdhv.riverwip.model.PaperGrain

/** How long a page takes to turn. The web newspaper's turn is 0.52s; a hand-held screen reads better a touch quicker. */
private const val TURN_MS = 460

/** What the headline block takes of the first page, as a share of the room a page has. */
private const val HEADER_SHARE = 0.42f

/** The room kept under the last line so a measured line is never clipped by a rounding error. */
private val LINE_SLACK = 4.dp

/** The controls that float at the bottom of the reader sit over the page, so the text stops above them. */
private val BOTTOM_RESERVE = 96.dp

/**
 * The article as pages you turn, the way the web newspaper does, instead of a
 * list that jumps by a screen at a time.
 *
 * The text is measured once at the page's width and cut into whole lines
 * ([PagePlanner]), so a page break falls between lines and a paragraph that runs
 * over carries on at the top of the next page. Pages sit stacked: turning moves
 * the page you are leaving as if it were hinged at the left edge, narrowing
 * away over a shadow, and the page beneath is already in place, which is what
 * the web's page turn looks like. Page 1 is the headline block, the feed image
 * if there is one, and as much text as fits under them; the last page holds
 * Previous/Next, since an article ends.
 *
 * Taps and vertical swipes turn pages (see [pageTurnGestures]); sideways drags
 * are left alone because they open the Stand and Settings. The pager's own
 * swiping is off for the same reason. A screen reader gets the same two turns as
 * custom actions and is told "page N of M".
 *
 * Words still respond: each run of text is a [LensAnnotatedParagraph], so
 * loaded-language marks and long-press definitions work as they do when
 * scrolling. Two things differ from the scrolling layout, on purpose: the
 * mid-article reading aside is not shown (its height is not known until it is
 * drawn, so it cannot be paginated), and a loaded-language mark that straddles a
 * page break is only marked on the part that holds its trigger word.
 */
@Composable
internal fun PagedArticle(
    item: Item,
    state: ArticleUiState,
    lensVm: LensViewModel,
    showFeedImage: Boolean,
    background: Color,
    paperGrain: PaperGrain,
    header: @Composable (Modifier) -> Unit,
    feedImage: @Composable (Modifier) -> Unit,
    loading: @Composable () -> Unit,
    fallback: @Composable (ArticleUiState.Fallback) -> Unit,
    endOfArticle: @Composable () -> Unit,
    onProgress: (Float) -> Unit,
    onAtEnd: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
) {
    val density = LocalDensity.current
    val textMeasurer = rememberTextMeasurer()
    val bodyStyle: TextStyle = androidx.compose.material3.LocalTextStyle.current.merge(MaterialTheme.typography.bodyLarge)
    val realDirection = LocalLayoutDirection.current
    val onBackground = MaterialTheme.colorScheme.onBackground

    BoxWithConstraints(modifier.fillMaxSize()) {
        val contentWidth = maxWidth - Tokens.Spacing.md * 2
        val usable = (maxHeight - Tokens.Spacing.xxl - BOTTOM_RESERVE - LINE_SLACK).coerceAtLeast(120.dp)
        val gap = Tokens.Spacing.md
        val headerHeight = usable * HEADER_SHARE
        // A 16:9 image is exactly as tall as its width says, so it can be budgeted.
        val imageBlock = if (showFeedImage) contentWidth * 9f / 16f + gap * 2 else 0.dp

        val paragraphs = (state as? ArticleUiState.Loaded)?.paragraphs.orEmpty()
        val plan = remember(paragraphs, contentWidth, maxHeight, bodyStyle, showFeedImage) {
            val widthPx = with(density) { contentWidth.roundToPx() }.coerceAtLeast(1)
            val oneLine = textMeasurer.measure("A", bodyStyle, constraints = Constraints(maxWidth = widthPx))
            val lineHeight = oneLine.getLineBottom(0) - oneLine.getLineTop(0)
            PagePlanner.plan(
                paragraphs = paragraphs,
                firstCapacity = with(density) { (usable - headerHeight - imageBlock).toPx() },
                capacity = with(density) { usable.toPx() },
                gap = with(density) { gap.toPx() },
                minFirstBody = lineHeight * MIN_FIRST_PAGE_LINES,
            ) { text -> MeasuredLines(textMeasurer.measure(text, bodyStyle, constraints = Constraints(maxWidth = widthPx))) }
        }
        // Loading and the summary-only fallback are a single page: the headline
        // block and one thing under it. A real article adds its end page.
        val pageCount = if (state is ArticleUiState.Loaded) plan.size + 1 else 1

        val pager = rememberPagerState(pageCount = { pageCount })
        val scope = rememberCoroutineScope()
        // Opening another article (Previous/Next) lands on its first page.
        LaunchedEffect(item.id) { pager.scrollToPage(0) }
        LaunchedEffect(pager.currentPage, pageCount) { onProgress((pager.currentPage + 1f) / pageCount) }
        // The last page of text, not the Previous/Next page after it.
        val atEnd = plan.isNotEmpty() && pager.currentPage >= plan.size - 1
        LaunchedEffect(item.id, atEnd) { onAtEnd(atEnd) }

        fun turn(direction: Int) {
            val target = (pager.currentPage + direction).coerceIn(0, pageCount - 1)
            if (target == pager.currentPage) return
            scope.launch { pager.animateScrollToPage(target, animationSpec = tween(TURN_MS, easing = FastOutSlowInEasing)) }
        }

        val nextLabel = stringResource(DesignR.string.reader_page_next)
        val previousLabel = stringResource(DesignR.string.reader_page_previous)
        val position = stringResource(DesignR.string.reader_page_position, pager.currentPage + 1, pageCount)

        // The pager stacks its pages by cancelling its own sideways placement
        // below, which assumes left-to-right; each page restores the real
        // direction for its own content, so right-to-left text still reads
        // right-to-left. The spine stays on the left either way.
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            HorizontalPager(
                state = pager,
                userScrollEnabled = false,
                modifier = Modifier
                    .fillMaxSize()
                    .semantics {
                        stateDescription = position
                        customActions = listOf(
                            CustomAccessibilityAction(nextLabel) { turn(1); true },
                            CustomAccessibilityAction(previousLabel) { turn(-1); true },
                        )
                    }
                    .pageTurnGestures { direction -> turn(direction) },
            ) { page ->
                // How far this page is from rest: 0 at rest, 0..1 while it is the
                // page being turned (leaving going forward, arriving going back),
                // -1..0 while it is the page waiting underneath.
                fun offset(): Float = (pager.currentPage - page) + pager.currentPageOffsetFraction
                Box(
                    Modifier
                        .fillMaxSize()
                        // Lower pages sit above higher ones, so the page being turned is on top.
                        .zIndex(-page.toFloat())
                        .graphicsLayer {
                            val off = offset()
                            // Cancel the pager's own sideways placement so every page sits at the origin.
                            translationX = off * size.width
                            if (off >= 1f) {
                                alpha = 0f
                            } else if (off > 0f) {
                                transformOrigin = TransformOrigin(0f, 0.5f)
                                scaleX = 1f - off
                            }
                        }
                        .background(background)
                        .paperGrain(paperGrain, onBackground)
                        .drawWithContent {
                            drawContent()
                            val off = offset()
                            // The page beneath darkens toward the spine until the turn uncovers it; the page turning away dims.
                            val shade = when {
                                off < 0f && off > -1f -> 0.22f * -off
                                off > 0f && off < 1f -> 0.28f * off
                                else -> 0f
                            }
                            if (shade > 0f) {
                                drawRect(
                                    Brush.horizontalGradient(
                                        listOf(Color.Black.copy(alpha = shade), Color.Transparent),
                                        startX = 0f,
                                        endX = size.width,
                                    ),
                                )
                            }
                        },
                ) {
                    CompositionLocalProvider(LocalLayoutDirection provides realDirection) {
                        PageBody(
                            page = page,
                            plan = plan,
                            state = state,
                            item = item,
                            lensVm = lensVm,
                            bodyStyle = bodyStyle,
                            showFeedImage = showFeedImage,
                            headerHeight = headerHeight,
                            gap = gap,
                            header = header,
                            feedImage = feedImage,
                            loading = loading,
                            fallback = fallback,
                            endOfArticle = endOfArticle,
                        )
                    }
                }
            }
        }
    }
}

/** The first page shows at least this many lines of text under the headline, or the text starts on page 2. */
private const val MIN_FIRST_PAGE_LINES = 3

@Composable
private fun PageBody(
    page: Int,
    plan: List<List<PagePlanner.Slice>>,
    state: ArticleUiState,
    item: Item,
    lensVm: LensViewModel,
    bodyStyle: TextStyle,
    showFeedImage: Boolean,
    headerHeight: androidx.compose.ui.unit.Dp,
    gap: androidx.compose.ui.unit.Dp,
    header: @Composable (Modifier) -> Unit,
    feedImage: @Composable (Modifier) -> Unit,
    loading: @Composable () -> Unit,
    fallback: @Composable (ArticleUiState.Fallback) -> Unit,
    endOfArticle: @Composable () -> Unit,
) {
    // A summary-only story is one page however long the summary runs, and its
    // way out ("Read the full story") comes last. So that page scrolls; pages of
    // measured text never need to. The scroll sees a drag before the page-turn
    // gestures do, and there is no second page for it to get in the way of.
    val scrolls = state is ArticleUiState.Fallback
    Column(
        Modifier
            .fillMaxSize()
            .then(if (scrolls) Modifier.verticalScroll(rememberScrollState()) else Modifier)
            .padding(start = Tokens.Spacing.md, end = Tokens.Spacing.md, top = Tokens.Spacing.xxl)
            .padding(bottom = if (scrolls) BOTTOM_RESERVE else 0.dp),
    ) {
        if (page == 0) {
            header(Modifier.fillMaxWidth().height(headerHeight))
            if (showFeedImage) {
                Spacer(Modifier.height(gap))
                feedImage(
                    Modifier
                        .fillMaxWidth()
                        .aspectRatio(16f / 9f)
                        .clip(RoundedCornerShape(Tokens.Radius.md)),
                )
                Spacer(Modifier.height(gap))
            }
        }
        when {
            state is ArticleUiState.Loading -> if (page == 0) loading()
            state is ArticleUiState.Fallback -> if (page == 0) fallback(state)
            page < plan.size -> for (slice in plan[page]) {
                LensAnnotatedParagraph(
                    itemId = item.id,
                    text = slice.text,
                    vm = lensVm,
                    style = bodyStyle,
                )
                if (slice.endsParagraph) Spacer(Modifier.height(gap))
            }
            else -> Column(Modifier.fillMaxWidth().padding(top = Tokens.Spacing.lg)) { endOfArticle() }
        }
    }
}

/** A measured paragraph, seen by [PagePlanner] as plain line geometry. */
private class MeasuredLines(private val layout: TextLayoutResult) : PagePlanner.Lines {
    override val count: Int get() = layout.lineCount
    override fun top(line: Int): Float = layout.getLineTop(line)
    override fun bottom(line: Int): Float = layout.getLineBottom(line)
    override fun start(line: Int): Int = layout.getLineStart(line)
    override fun end(line: Int): Int = layout.getLineEnd(line)
}
