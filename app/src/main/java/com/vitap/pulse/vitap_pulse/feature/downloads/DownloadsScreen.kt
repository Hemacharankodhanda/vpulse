package com.vitap.pulse.vitap_pulse.feature.downloads

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.model.DownloadCategory
import com.vitap.pulse.vitap_pulse.core.model.DownloadedItem
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import kotlinx.coroutines.launch

@Composable
fun DownloadsScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val items by repo.downloadedItems.collectAsState()
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(pageCount = { 2 })

    LaunchedEffect(Unit) {
        repo.refreshDownloads()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "OFFLINE LIBRARY",
            title = "Downloads",
            leading = {
                RoundedIconButton(
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "Refresh",
                    onClick = { scope.launch { repo.refreshDownloads() } },
                )
            },
        )

        AppSegmentedControl(
            options = listOf("Materials", "Passes"),
            selectedIndex = pagerState.currentPage,
            onSelect = { idx -> scope.launch { pagerState.animateScrollToPage(idx) } },
            modifier = Modifier.padding(horizontal = theme.spacing.screenHorizontal),
        )

        Spacer(Modifier.height(10.dp))

        val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
        HorizontalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
            val cat = if (page == 0) DownloadCategory.MATERIALS else DownloadCategory.PASSES
            val filtered = items.filter { it.category == cat }

            if (filtered.isEmpty()) {
                Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                    EmptyStateCard(
                        icon = Icons.Rounded.FolderOpen,
                        title = if (cat == DownloadCategory.MATERIALS) "No downloaded materials" else "No downloaded passes",
                        description = "Files saved from Course Page or Outings appear here for offline access.",
                    )
                }
            } else {
                val grouped = filtered.groupBy { it.courseName.ifBlank { "General" } }
                LazyColumn(
                    contentPadding = PaddingValues(
                        start = theme.spacing.screenHorizontal,
                        end = theme.spacing.screenHorizontal,
                        top = 6.dp,
                        bottom = bottomInset,
                    ),
                    verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
                    modifier = Modifier.fillMaxSize(),
                ) {
                    grouped.forEach { (courseName, files) ->
                        if (cat == DownloadCategory.MATERIALS) {
                            item(key = "hdr_$courseName") {
                                Spacer(Modifier.height(4.dp))
                                AppSectionLabel(text = courseName)
                            }
                        }
                        item(key = "grp_${cat}_$courseName") {
                            AppInsetGroup {
                                files.forEachIndexed { idx, item ->
                                    DownloadRowCard(
                                        item = item,
                                        onOpen = { repo.downloads.openFile(item) },
                                        onShare = { repo.downloads.shareFile(item) },
                                        onDelete = { scope.launch { repo.deleteDownload(item.id) } },
                                    )
                                    if (idx < files.lastIndex) {
                                        AppInsetDivider(insetStart = theme.spacing.dividerInsetStart, modifier = Modifier.padding(end = 16.dp))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DownloadRowCard(
    item: DownloadedItem,
    onOpen: () -> Unit,
    onShare: () -> Unit,
    onDelete: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    Surface(
        onClick = onOpen,
        color = androidx.compose.ui.graphics.Color.Transparent,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.padding(
                horizontal = theme.spacing.groupRowPaddingH,
                vertical = 12.dp,
            ),
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(40.dp)
                    .clip(theme.shapes.iconContainer)
                    .background(colors.secondaryContainer),
            ) {
                Icon(Icons.Rounded.PictureAsPdf, contentDescription = null, tint = colors.onSecondaryContainer, modifier = Modifier.size(20.dp))
            }
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = item.title,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.onSurface,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Text(
                    text = listOf(item.subtitle, "${(item.sizeBytes / 1024).coerceAtLeast(1)} KB")
                        .filter { it.isNotBlank() }
                        .joinToString(" · "),
                    style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                    color = colors.onSurfaceVariant,
                    maxLines = 1,
                )
            }
            IconButton(onClick = onShare, modifier = Modifier.size(44.dp)) {
                Icon(Icons.Rounded.Share, contentDescription = "Share", modifier = Modifier.size(19.dp), tint = colors.onSurfaceVariant)
            }
            IconButton(onClick = onDelete, modifier = Modifier.size(44.dp)) {
                Icon(Icons.Rounded.DeleteOutline, contentDescription = "Delete", modifier = Modifier.size(19.dp), tint = colors.danger)
            }
        }
    }
}
