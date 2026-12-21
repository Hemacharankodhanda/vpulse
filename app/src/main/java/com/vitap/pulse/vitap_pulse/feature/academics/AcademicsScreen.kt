package com.vitap.pulse.vitap_pulse.feature.academics

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.SkeletonCardList
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.groupedItemShape
import com.vitap.pulse.vitap_pulse.ui.components.heroCookie
import com.vitap.pulse.vitap_pulse.ui.components.pressableScale
import kotlinx.coroutines.launch

@Composable
fun AcademicsScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
) {
    val dashboardState by repo.dashboard.collectAsState()
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(pageCount = { 3 })
    val tabs = listOf("Grades & CGPA", "Marks", "Exams")

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "SCHOLASTIC PERFORMANCE",
            title = "Academics",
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
                    onClick = { scope.launch { repo.refreshDashboard(force = true) } },
                )
            },
        )

        SingleChoiceSegmentedButtonRow(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp),
        ) {
            tabs.forEachIndexed { idx, label ->
                SegmentedButton(
                    selected = pagerState.currentPage == idx,
                    onClick = { scope.launch { pagerState.animateScrollToPage(idx) } },
                    shape = SegmentedButtonDefaults.itemShape(index = idx, count = tabs.size),
                    label = { Text(label, maxLines = 1) },
                )
            }
        }

        Spacer(Modifier.height(10.dp))

        when (val state = dashboardState) {
            UiState.Loading -> SkeletonCardList(count = 5, cardHeight = 90.dp)
            is UiState.Error -> Box(Modifier.padding(20.dp)) {
                Text(state.message, color = MaterialTheme.colorScheme.error)
            }
            is UiState.Data -> {
                val data = state.value
                HorizontalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
                    when (page) {
                        0 -> LazyColumn(
                            contentPadding = PaddingValues(20.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier.fillMaxSize(),
                        ) {
                            item(key = "cgpa_hero") {
                                Surface(
                                    shape = RoundedCornerShape(24.dp),
                                    color = MaterialTheme.colorScheme.primaryContainer,
                                    modifier = Modifier.fillMaxWidth().pressableScale(),
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        modifier = Modifier
                                            .heroCookie(MaterialTheme.colorScheme.primary.copy(alpha = 0.12f))
                                            .padding(20.dp),
                                    ) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text("CGPA", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onPrimaryContainer)
                                            Text(
                                                text = "%.2f".format(data.gradeHistory.cgpa),
                                                style = MaterialTheme.typography.displaySmall.copy(fontWeight = FontWeight.Bold),
                                                color = MaterialTheme.colorScheme.onPrimaryContainer,
                                            )
                                        }
                                        Column(horizontalAlignment = Alignment.End) {
                                            Text("Credits Earned", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onPrimaryContainer)
                                            Text(
                                                text = "${data.gradeHistory.creditsEarned} / ${data.gradeHistory.creditsRegistered}",
                                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                                color = MaterialTheme.colorScheme.onPrimaryContainer,
                                            )
                                        }
                                    }
                                }
                            }
                            items(data.gradeHistory.courses) { c ->
                                Surface(
                                    shape = RoundedCornerShape(18.dp),
                                    color = MaterialTheme.colorScheme.surfaceContainer,
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        modifier = Modifier.padding(16.dp),
                                    ) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(c.courseTitle, style = MaterialTheme.typography.titleSmall)
                                            Text("${c.courseCode} · ${c.credits} credits", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                        StatusChip(
                                            label = c.grade,
                                            containerColor = MaterialTheme.colorScheme.secondaryContainer,
                                            contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
                                        )
                                    }
                                }
                            }
                        }
                        1 -> LazyColumn(
                            contentPadding = PaddingValues(20.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier.fillMaxSize(),
                        ) {
                            items(data.marks) { cm ->
                                var expanded by remember { mutableStateOf(false) }
                                val totalScored = cm.assessments.sumOf { it.weightageMark }
                                val totalMax = cm.assessments.sumOf { it.weightage }
                                val rot by animateFloatAsState(if (expanded) 180f else 0f, tween(220), label = "marksChevron")
                                Surface(
                                    shape = RoundedCornerShape(22.dp),
                                    color = MaterialTheme.colorScheme.surfaceContainer,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .pressableScale(0.99f)
                                        .clickable { expanded = !expanded },
                                ) {
                                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                        Row(verticalAlignment = Alignment.CenterVertically) {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(cm.courseTitle, style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold))
                                                Text("${cm.courseCode} · ${cm.courseType}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                            }
                                            if (totalMax > 0.0) {
                                                StatusChip(label = "${"%.1f".format(totalScored)}/${totalMax.toInt()}")
                                            }
                                            Spacer(Modifier.width(4.dp))
                                            Icon(
                                                Icons.Rounded.ExpandMore,
                                                contentDescription = null,
                                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                                modifier = Modifier.graphicsLayer { rotationZ = rot },
                                            )
                                        }
                                        AnimatedVisibility(visible = expanded) {
                                            Surface(
                                                shape = RoundedCornerShape(16.dp),
                                                color = MaterialTheme.colorScheme.surfaceContainerHigh,
                                                modifier = Modifier.fillMaxWidth(),
                                            ) {
                                                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                                    cm.assessments.forEach { a ->
                                                        Row(modifier = Modifier.fillMaxWidth()) {
                                                            Text(a.markTitle, style = MaterialTheme.typography.bodySmall, modifier = Modifier.weight(1f))
                                                            Text(
                                                                text = "${a.scoredMark}/${a.maxMark} (${a.weightageMark}%)",
                                                                style = MaterialTheme.typography.bodySmall.copy(fontWeight = FontWeight.SemiBold),
                                                            )
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        else -> LazyColumn(
                            contentPadding = PaddingValues(20.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier.fillMaxSize(),
                        ) {
                            data.examSchedule.forEach { group ->
                                item(key = "hdr_${group.examType}") {
                                    Text(
                                        text = group.examType.uppercase(),
                                        style = MaterialTheme.typography.labelMedium,
                                        color = MaterialTheme.colorScheme.primary,
                                    )
                                }
                                items(group.subjects) { ex ->
                                    Surface(
                                        shape = RoundedCornerShape(18.dp),
                                        color = MaterialTheme.colorScheme.surfaceContainer,
                                        modifier = Modifier.fillMaxWidth(),
                                    ) {
                                        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                            Text(ex.courseName, style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold))
                                            Text("${ex.courseCode} · ${ex.examDate} · ${ex.examTime}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                            if (ex.venue.isNotEmpty() || ex.seatNumber.isNotEmpty()) {
                                                Text("Venue: ${ex.venue} · Seat: ${ex.seatNumber}", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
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
    }
}
