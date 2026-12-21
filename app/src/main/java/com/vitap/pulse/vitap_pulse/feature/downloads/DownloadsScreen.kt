package com.vitap.pulse.vitap_pulse.feature.downloads

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.model.DownloadCategory
import com.vitap.pulse.vitap_pulse.core.model.DownloadedItem
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.ui.components.EmptyStateCard
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import kotlinx.coroutines.launch

@Composable
fun DownloadsScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
) {
    val items by repo.downloadedItems.collectAsState()
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(pageCount = { 2 })

    LaunchedEffect(Unit) {
        repo.refreshDownloads()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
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

        SingleChoiceSegmentedButtonRow(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp),
        ) {
            SegmentedButton(
                selected = pagerState.currentPage == 0,
                onClick = { scope.launch { pagerState.animateScrollToPage(0) } },
                shape = SegmentedButtonDefaults.itemShape(index = 0, count = 2),
                label = { Text("Materials") },
            )
            SegmentedButton(
                selected = pagerState.currentPage == 1,
                onClick = { scope.launch { pagerState.animateScrollToPage(1) } },
                shape = SegmentedButtonDefaults.itemShape(index = 1, count = 2),
                label = { Text("Passes") },
            )
        }

        Spacer(Modifier.height(10.dp))

        HorizontalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
            val cat = if (page == 0) DownloadCategory.MATERIALS else DownloadCategory.PASSES
            val filtered = items.filter { it.category == cat }

            if (filtered.isEmpty()) {
                Box(Modifier.padding(20.dp)) {
                    EmptyStateCard(
                        icon = Icons.Rounded.FolderOpen,
                        title = if (cat == DownloadCategory.MATERIALS) "No downloaded materials" else "No downloaded passes",
                        description = "Files saved from Course Page or Outings appear here for offline access.",
                    )
                }
            } else {
                val grouped = filtered.groupBy { it.courseName.ifBlank { "General" } }
                LazyColumn(
                    contentPadding = PaddingValues(20.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.fillMaxSize(),
                ) {
                    grouped.forEach { (courseName, files) ->
                        if (cat == DownloadCategory.MATERIALS) {
                            item(key = "hdr_$courseName") {
                                Text(
                                    text = courseName,
                                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                    color = MaterialTheme.colorScheme.primary,
                                )
                            }
                        }
                        itemsIndexed(files, key = { idx, item -> "${idx}_${item.id}" }) { _, item ->
                            DownloadRowCard(
                                item = item,
                                onOpen = { repo.downloads.openFile(item) },
                                onShare = { repo.downloads.shareFile(item) },
                                onDelete = { scope.launch { repo.deleteDownload(item.id) } },
                            )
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
    Surface(
        onClick = onOpen,
        shape = RoundedCornerShape(18.dp),
        color = MaterialTheme.colorScheme.surfaceContainer,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.padding(14.dp),
        ) {
            Icon(Icons.Rounded.PictureAsPdf, contentDescription = null, tint = MaterialTheme.colorScheme.primary)
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(item.title, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(
                    text = listOf(item.subtitle, "${(item.sizeBytes / 1024).coerceAtLeast(1)} KB")
                        .filter { it.isNotBlank() }
                        .joinToString(" · "),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                )
            }
            IconButton(onClick = onShare) {
                Icon(Icons.Rounded.Share, contentDescription = "Share")
            }
            IconButton(onClick = onDelete) {
                Icon(Icons.Rounded.DeleteOutline, contentDescription = "Delete")
            }
        }
    }
}
