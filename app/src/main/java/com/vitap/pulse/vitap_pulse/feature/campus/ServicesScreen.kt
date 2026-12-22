package com.vitap.pulse.vitap_pulse.feature.campus

import android.Manifest
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.R
import com.vitap.pulse.vitap_pulse.core.calendar.DeviceCalendarSync
import com.vitap.pulse.vitap_pulse.core.model.AcademicCalendarDay
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.AppShapes
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.connectedHorizontalShape
import com.vitap.pulse.vitap_pulse.ui.components.designCardBorder
import com.vitap.pulse.vitap_pulse.ui.components.heroWatermark
import com.vitap.pulse.vitap_pulse.ui.components.pressableScale
import com.vitap.pulse.vitap_pulse.ui.navigation.LocalNavBottomPadding
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale

enum class CampusServiceType(val title: String) {
    OUTINGS("Outings"),
    BIOMETRIC("Biometric"),
    FINANCE("Finance"),
    TASKS("Tasks"),
    FACULTY("Faculty"),
    MENTOR("Mentor"),
    CALENDAR("Calendar"),
}

@Composable
fun ServicesScreen(
    repo: PulseRepository,
    onOpenAcademics: () -> Unit,
    onOpenCoursePage: () -> Unit,
    onOpenDownloads: () -> Unit,
    onOpenService: (CampusServiceType) -> Unit,
    onOpenProfile: () -> Unit,
    onOpenAppearance: () -> Unit,
) {
    val designStyle = AppTheme.current.style
    val colors = MaterialTheme.colorScheme
    val campusState by repo.campus.collectAsState()
    val dashboardState by repo.dashboard.collectAsState()
    val selectedSemester by repo.selectedSemester.collectAsState()
    val downloads by repo.downloadedItems.collectAsState()
    val lastSyncMs by repo.lastCalendarSyncMs.collectAsState()
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var isRefreshing by remember { mutableStateOf(false) }
    var isSyncingCalendar by remember { mutableStateOf(false) }

    fun performCalendarSync() {
        val weekly = (dashboardState as? UiState.Data)?.value?.timetable
        if (weekly.isNullOrEmpty()) {
            Toast.makeText(context, "Load timetable first before syncing", Toast.LENGTH_SHORT).show()
            return
        }
        isSyncingCalendar = true
        scope.launch {
            val res = DeviceCalendarSync.syncTimetableToCalendar(
                context = context,
                weeklyClasses = weekly,
                semesterName = selectedSemester?.name ?: "Current Semester",
            )
            isSyncingCalendar = false
            res.onSuccess { count ->
                repo.markCalendarSynced()
                Toast.makeText(context, "Synced $count classes to your calendar", Toast.LENGTH_SHORT).show()
            }.onFailure { err ->
                Toast.makeText(context, err.message ?: "Calendar sync failed", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val calendarPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions(),
    ) { grants ->
        if (grants.values.all { it }) {
            performCalendarSync()
        } else {
            Toast.makeText(context, "Calendar permission denied", Toast.LENGTH_SHORT).show()
        }
    }

    LaunchedEffect(Unit) {
        repo.refreshCampus()
        repo.refreshDownloads()
    }

    val syncStatusText = remember(lastSyncMs) {
        if (lastSyncMs <= 0L) {
            "Not synced"
        } else {
            val mins = (System.currentTimeMillis() - lastSyncMs) / 60_000L
            when {
                mins < 1 -> "Synced just now"
                mins < 60 -> "Synced ${mins}m ago"
                mins < 1440 -> "Synced ${mins / 60}h ago"
                else -> "Synced ${mins / 1440}d ago"
            }
        }
    }

    val campusData = (campusState as? UiState.Data)?.value
    val calendarSubtitle = remember(campusData?.calendarDays) {
        nextUpcomingEventSubtitle(campusData?.calendarDays ?: emptyList())
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "CAMPUS HUB",
            title = "More",
            action = {
                FilledTonalIconButton(onClick = { scope.launch { repo.refreshCampus(force = true) } }) {
                    Icon(Icons.Rounded.Refresh, contentDescription = "Refresh services")
                }
            },
        )

        LazyColumn(
            contentPadding = PaddingValues(
                start = 20.dp,
                end = 20.dp,
                top = 4.dp,
                bottom = LocalNavBottomPadding.current,
            ),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.fillMaxSize(),
        ) {
            item(key = "sync_banner") {
                Surface(
                    shape = AppShapes.card,
                    color = colors.primaryContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder().pressableScale(),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .heroWatermark(colors.primary.copy(alpha = 0.12f))
                            .padding(18.dp),
                    ) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(48.dp)
                                .clip(AppTheme.current.shapes.iconContainer)
                                .background(colors.primary),
                        ) {
                            Icon(
                                Icons.Rounded.CalendarMonth,
                                contentDescription = null,
                                tint = colors.onPrimary,
                                modifier = Modifier.size(24.dp),
                            )
                        }
                        Spacer(Modifier.width(14.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Google Calendar Sync",
                                style = MaterialTheme.typography.titleMedium,
                                color = colors.onPrimaryContainer,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                            Text(
                                text = syncStatusText,
                                style = MaterialTheme.typography.bodySmall,
                                color = colors.onPrimaryContainer.copy(alpha = 0.85f),
                            )
                        }
                        Spacer(Modifier.width(10.dp))
                        Button(
                            enabled = !isSyncingCalendar,
                            onClick = {
                                if (DeviceCalendarSync.hasCalendarPermission(context)) {
                                    performCalendarSync()
                                } else {
                                    calendarPermissionLauncher.launch(
                                        arrayOf(
                                            Manifest.permission.READ_CALENDAR,
                                            Manifest.permission.WRITE_CALENDAR,
                                        ),
                                    )
                                }
                            },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = colors.primary,
                                contentColor = colors.onPrimary,
                            ),
                            contentPadding = PaddingValues(horizontal = 14.dp, vertical = 8.dp),
                        ) {
                            Text(
                                when {
                                    isSyncingCalendar -> "Syncing..."
                                    syncStatusText == "Not synced" -> "Sync now"
                                    else -> "Sync"
                                },
                            )
                        }
                    }
                }
            }

            item(key = "study_label") {
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "STUDY & FILES",
                    style = MaterialTheme.typography.labelMedium,
                    color = colors.onSurfaceVariant,
                )
            }

            if (designStyle != DesignStyle.ONE_UI) {
            item(key = "academics_wide") {
                WideServiceTile(
                    title = "Academics",
                    subtitle = "Grades, CGPA, marks & exam schedule",
                    icon = Icons.Rounded.School,
                    onClick = onOpenAcademics,
                )
            }
            }

            item(key = "study_grid") {
                val downloadsSubtitle = pluralStringResource(R.plurals.offline_files_count, downloads.size, downloads.size)
                if (AppTheme.current.style == DesignStyle.ONE_UI) {
                    OneUiServiceGroup(
                        rows = listOf(
                            Triple("Academics", "Grades, CGPA, marks & exam schedule", Icons.Rounded.School to onOpenAcademics),
                            Triple("Course Page", "Materials & slides", Icons.Rounded.MenuBook to onOpenCoursePage),
                            Triple("Downloads", downloadsSubtitle, Icons.Rounded.FolderCopy to onOpenDownloads),
                        ),
                    )
                } else {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Max),
                    ) {
                        BentoServiceTile(
                            title = "Course Page",
                            subtitle = "Materials & slides",
                            icon = Icons.Rounded.MenuBook,
                            shape = connectedHorizontalShape(0, 2),
                            onClick = onOpenCoursePage,
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                        BentoServiceTile(
                            title = "Downloads",
                            subtitle = downloadsSubtitle,
                            icon = Icons.Rounded.FolderCopy,
                            shape = connectedHorizontalShape(1, 2),
                            onClick = onOpenDownloads,
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                    }
                }
            }

            item(key = "campus_label") {
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "CAMPUS LIFE",
                    style = MaterialTheme.typography.labelMedium,
                    color = colors.onSurfaceVariant,
                )
            }

            item(key = "campus_row_1") {
                val outingCount = campusData?.outings?.size ?: 0
                val outingSub = pluralStringResource(R.plurals.passes_count, outingCount, outingCount)
                val bioSub = campusData?.biometrics?.firstOrNull()?.let { "Last: ${it.inTime}" } ?: "No logs today"
                val feeCount = campusData?.pendingFees?.size ?: 0
                val feeSub = pluralStringResource(R.plurals.pending_count, feeCount, feeCount)
                val dueCount = campusData?.assignments?.count { !it.isSubmitted } ?: 0
                val dueSub = pluralStringResource(R.plurals.due_count, dueCount, dueCount)
                val mentorSub = campusData?.mentor?.name?.ifBlank { "Proctor details" } ?: "Proctor details"

                if (AppTheme.current.style == DesignStyle.ONE_UI) {
                    OneUiServiceGroup(
                        rows = listOf(
                            Triple("Outings", outingSub, Icons.Rounded.DirectionsBus to { onOpenService(CampusServiceType.OUTINGS) }),
                            Triple("Biometric", bioSub, Icons.Rounded.Fingerprint to { onOpenService(CampusServiceType.BIOMETRIC) }),
                            Triple("Finance", feeSub, Icons.Rounded.AccountBalanceWallet to { onOpenService(CampusServiceType.FINANCE) }),
                            Triple("Tasks", dueSub, Icons.Rounded.Assignment to { onOpenService(CampusServiceType.TASKS) }),
                            Triple("Faculty", "Directory & cabins", Icons.Rounded.Groups to { onOpenService(CampusServiceType.FACULTY) }),
                            Triple("Mentor", mentorSub, Icons.Rounded.PersonPin to { onOpenService(CampusServiceType.MENTOR) }),
                            Triple("Calendar", calendarSubtitle, Icons.Rounded.EventNote to { onOpenService(CampusServiceType.CALENDAR) }),
                        ),
                    )
                } else {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Max),
                    ) {
                        BentoServiceTile(
                            title = "Outings",
                            subtitle = outingSub,
                            icon = Icons.Rounded.DirectionsBus,
                            shape = connectedHorizontalShape(0, 2),
                            onClick = { onOpenService(CampusServiceType.OUTINGS) },
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                        BentoServiceTile(
                            title = "Biometric",
                            subtitle = bioSub,
                            icon = Icons.Rounded.Fingerprint,
                            shape = connectedHorizontalShape(1, 2),
                            onClick = { onOpenService(CampusServiceType.BIOMETRIC) },
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                    }
                }
            }

            if (designStyle != DesignStyle.ONE_UI) {
            item(key = "campus_row_2") {
                val feeCount = campusData?.pendingFees?.size ?: 0
                val feeSub = pluralStringResource(R.plurals.pending_count, feeCount, feeCount)
                val dueCount = campusData?.assignments?.count { !it.isSubmitted } ?: 0
                val dueSub = pluralStringResource(R.plurals.due_count, dueCount, dueCount)
                Row(
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Max),
                ) {
                    BentoServiceTile(
                        title = "Finance",
                        subtitle = feeSub,
                        icon = Icons.Rounded.AccountBalanceWallet,
                        shape = connectedHorizontalShape(0, 2),
                        onClick = { onOpenService(CampusServiceType.FINANCE) },
                        modifier = Modifier.weight(1f).fillMaxHeight(),
                    )
                    BentoServiceTile(
                        title = "Tasks",
                        subtitle = dueSub,
                        icon = Icons.Rounded.Assignment,
                        shape = connectedHorizontalShape(1, 2),
                        onClick = { onOpenService(CampusServiceType.TASKS) },
                        modifier = Modifier.weight(1f).fillMaxHeight(),
                    )
                }
            }

            item(key = "campus_row_3") {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Max),
                ) {
                    BentoServiceTile(
                        title = "Faculty",
                        subtitle = "Directory & cabins",
                        icon = Icons.Rounded.Groups,
                        shape = connectedHorizontalShape(0, 2),
                        onClick = { onOpenService(CampusServiceType.FACULTY) },
                        modifier = Modifier.weight(1f).fillMaxHeight(),
                    )
                    BentoServiceTile(
                        title = "Mentor",
                        subtitle = campusData?.mentor?.name?.ifBlank { "Proctor details" } ?: "Proctor details",
                        icon = Icons.Rounded.PersonPin,
                        shape = connectedHorizontalShape(1, 2),
                        onClick = { onOpenService(CampusServiceType.MENTOR) },
                        modifier = Modifier.weight(1f).fillMaxHeight(),
                    )
                }
            }

            item(key = "calendar_wide") {
                WideServiceTile(
                    title = "Calendar",
                    subtitle = calendarSubtitle,
                    icon = Icons.Rounded.EventNote,
                    onClick = { onOpenService(CampusServiceType.CALENDAR) },
                )
            }
            }

            item(key = "account_label") {
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "ACCOUNT & APPEARANCE",
                    style = MaterialTheme.typography.labelMedium,
                    color = colors.onSurfaceVariant,
                )
            }

            item(key = "profile_appearance_row") {
                if (designStyle == DesignStyle.ONE_UI) {
                    OneUiServiceGroup(
                        rows = listOf(
                            Triple("Profile", "Student details, mentor & semester", Icons.Rounded.Person to onOpenProfile),
                            Triple("Appearance", "Material 3, One UI, Nothing OS & dark mode", Icons.Rounded.Palette to onOpenAppearance),
                        ),
                    )
                } else {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Max),
                    ) {
                        BentoServiceTile(
                            title = "Profile",
                            subtitle = "Account & mentor",
                            icon = Icons.Rounded.Person,
                            shape = connectedHorizontalShape(0, 2),
                            onClick = onOpenProfile,
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                        BentoServiceTile(
                            title = "Appearance",
                            subtitle = "Themes & style",
                            icon = Icons.Rounded.Palette,
                            shape = connectedHorizontalShape(1, 2),
                            onClick = onOpenAppearance,
                            modifier = Modifier.weight(1f).fillMaxHeight(),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun OneUiServiceGroup(
    rows: List<Triple<String, String, Pair<ImageVector, () -> Unit>>>,
) {
    val theme = AppTheme.current
    Surface(
        shape = theme.shapes.group,
        color = theme.colors.surfaceContainer,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.fillMaxWidth()) {
            rows.forEachIndexed { idx, (title, subtitle, actionPair) ->
                val (icon, onClick) = actionPair
                Surface(
                    onClick = onClick,
                    color = androidx.compose.ui.graphics.Color.Transparent,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .defaultMinSize(minHeight = 60.dp)
                            .padding(horizontal = 16.dp, vertical = 10.dp),
                    ) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(40.dp)
                                .clip(theme.shapes.iconContainer)
                                .background(theme.colors.secondaryContainer),
                        ) {
                            Icon(
                                icon,
                                contentDescription = null,
                                tint = theme.colors.onSecondaryContainer,
                                modifier = Modifier.size(20.dp),
                            )
                        }
                        Spacer(Modifier.width(14.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(text = title, style = MaterialTheme.typography.titleMedium)
                            Text(
                                text = subtitle,
                                style = MaterialTheme.typography.bodySmall,
                                color = theme.colors.onSurfaceVariant,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        Icon(
                            Icons.Rounded.ChevronRight,
                            contentDescription = null,
                            tint = theme.colors.onSurfaceVariant,
                            modifier = Modifier.size(18.dp),
                        )
                    }
                }
                if (idx < rows.lastIndex) {
                    HorizontalDivider(
                        modifier = Modifier.padding(start = 70.dp, end = 16.dp),
                        color = theme.colors.outlineVariant.copy(alpha = 0.35f),
                    )
                }
            }
        }
    }
}

@Composable
private fun WideServiceTile(
    title: String,
    subtitle: String,
    icon: ImageVector,
    onClick: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    Surface(
        onClick = onClick,
        shape = theme.shapes.group,
        color = colors.surfaceContainer,
        border = if (theme.borders.useOutlinesOnTiles || !theme.isDark) {
            BorderStroke(theme.borders.cardWidth.coerceAtLeast(0.75.dp), theme.borders.cardColor)
        } else null,
        modifier = Modifier.fillMaxWidth().pressableScale(),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.padding(16.dp),
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(44.dp)
                    .clip(theme.shapes.iconContainer)
                    .background(colors.secondaryContainer),
            ) {
                Icon(icon, contentDescription = null, tint = colors.onSecondaryContainer)
            }
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(text = title, style = MaterialTheme.typography.titleMedium)
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = colors.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

@Composable
private fun BentoServiceTile(
    title: String,
    subtitle: String,
    icon: ImageVector,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(22.dp),
) {
    val theme = AppTheme.current
    val colors = theme.colors
    Surface(
        onClick = onClick,
        shape = shape,
        color = colors.surfaceContainer,
        border = if (theme.borders.useOutlinesOnTiles || !theme.isDark) {
            BorderStroke(theme.borders.cardWidth.coerceAtLeast(0.75.dp), theme.borders.cardColor)
        } else null,
        modifier = modifier.pressableScale(),
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(44.dp)
                    .clip(theme.shapes.iconContainer)
                    .background(colors.secondaryContainer),
            ) {
                Icon(icon, contentDescription = null, tint = colors.onSecondaryContainer, modifier = Modifier.size(22.dp))
            }
            Spacer(Modifier.height(14.dp))
            Text(text = title, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                text = subtitle,
                style = MaterialTheme.typography.bodySmall,
                color = colors.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

private fun parseCalendarDateSafe(raw: String): LocalDate? {
    val trimmed = raw.trim()
    if (trimmed.isEmpty()) return null
    val normalized = Regex("\\b([A-Za-z]{3,})\\b").replace(trimmed) { m ->
        m.value.lowercase().replaceFirstChar { it.uppercase() }
    }
    for (fmt in listOf("dd-MMM-yyyy", "d-MMM-yyyy", "dd-MMM-yy", "d-MMM-yy", "yyyy-MM-dd", "dd/MM/yyyy")) {
        runCatching {
            return LocalDate.parse(normalized, DateTimeFormatter.ofPattern(fmt, Locale.US))
        }
    }
    return null
}

internal fun cleanCalendarTitle(raw: String, isHoliday: Boolean = false): String {
    var cleaned = raw
        .replace(Regex("^(?:Instructional Day|Holiday)\\s*-\\s*General\\s*\\(Semester\\)\\s*-\\s*", RegexOption.IGNORE_CASE), "")
        .replace(Regex("^(?:Instructional Day|Holiday)\\s*-\\s*", RegexOption.IGNORE_CASE), "")
        .trim()
    if (cleaned.startsWith("(") && cleaned.endsWith(")") && cleaned.length > 2) {
        cleaned = cleaned.substring(1, cleaned.length - 1).trim()
    }
    return cleaned.ifEmpty { if (isHoliday) "Holiday" else raw.trim() }
}

private fun nextUpcomingEventSubtitle(days: List<AcademicCalendarDay>): String {
    val today = LocalDate.now()
    var nextSpecial: Pair<LocalDate, AcademicCalendarDay>? = null
    var nextAny: Pair<LocalDate, AcademicCalendarDay>? = null

    for (d in days) {
        val dt = parseCalendarDateSafe(d.date) ?: continue
        if (dt.isBefore(today)) continue
        if (nextAny == null || dt.isBefore(nextAny.first)) nextAny = dt to d
        if (!d.isInstructionalDay && (nextSpecial == null || dt.isBefore(nextSpecial.first))) {
            nextSpecial = dt to d
        }
    }

    val chosen = nextSpecial ?: nextAny ?: return "No upcoming events"
    val diff = ChronoUnit.DAYS.between(today, chosen.first).toInt()
    val whenLabel = when (diff) {
        0 -> "today"
        1 -> "tomorrow"
        else -> "in $diff days"
    }
    val rawTitle = chosen.second.description.ifBlank { chosen.second.eventType }
    val title = cleanCalendarTitle(rawTitle, isHoliday = chosen.second.isHoliday)
    return "$title · $whenLabel"
}
