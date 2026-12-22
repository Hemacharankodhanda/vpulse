package com.vitap.pulse.vitap_pulse.feature.profile

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.model.MentorDetails
import com.vitap.pulse.vitap_pulse.core.model.StudentProfile
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.AppShapes
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.designCardBorder
import com.vitap.pulse.vitap_pulse.ui.components.heroWatermark
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.launch

private enum class ProfilePageTab(val label: String) {
    PROFILE("Profile"),
    MENTOR("Mentor"),
}

@Composable
fun ProfileScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
    onChangeSemester: () -> Unit,
    onSignedOut: () -> Unit,
) {
    val dashboardState by repo.dashboard.collectAsState()
    val selectedSemester by repo.selectedSemester.collectAsState()
    val profile = (dashboardState as? UiState.Data)?.value?.profile
    val pagerState = rememberPagerState(pageCount = { ProfilePageTab.entries.size })
    val scope = rememberCoroutineScope()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "STUDENT ACCOUNT",
            title = "Profile",
            leading = {
                RoundedIconButton(
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
        )

        SingleChoiceSegmentedButtonRow(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp),
        ) {
            ProfilePageTab.entries.forEachIndexed { idx, tab ->
                SegmentedButton(
                    selected = pagerState.currentPage == idx,
                    onClick = { scope.launch { pagerState.animateScrollToPage(idx) } },
                    shape = SegmentedButtonDefaults.itemShape(index = idx, count = ProfilePageTab.entries.size),
                    label = { Text(tab.label) },
                )
            }
        }

        Spacer(Modifier.height(8.dp))

        HorizontalPager(
            state = pagerState,
            modifier = Modifier.weight(1f),
        ) { pageIdx ->
            when (ProfilePageTab.entries[pageIdx]) {
                ProfilePageTab.PROFILE -> ProfileInfoTab(
                    profile = profile,
                    semesterName = selectedSemester?.name,
                    onChangeSemester = onChangeSemester,
                    onSignOut = {
                        repo.signOut()
                        onSignedOut()
                    },
                )
                ProfilePageTab.MENTOR -> MentorInfoTab(mentor = profile?.mentorDetails)
            }
        }
    }
}

@Composable
private fun ProfileInfoTab(
    profile: StudentProfile?,
    semesterName: String?,
    onChangeSemester: () -> Unit,
    onSignOut: () -> Unit,
) {
    val theme = AppTheme.current
    val studentName = profile?.studentName?.ifBlank { "VIT-AP Student" } ?: "VIT-AP Student"
    val initials = studentName
        .split(" ")
        .filter { it.isNotBlank() }
        .take(2)
        .joinToString("") { it.take(1).uppercase() }
        .ifBlank { "VP" }

    val detailRows = buildList {
        profile?.applicationNumber?.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Badge, "Application Number", it)) }
        profile?.dob?.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Cake, "Date of Birth", it)) }
        profile?.gender?.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Person, "Gender", it)) }
        profile?.bloodGroup?.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.WaterDrop, "Blood Group", it)) }
        profile?.email?.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Email, "VIT-AP Email", it)) }
    }

    LazyColumn(
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier.fillMaxSize(),
    ) {
        item(key = "student_card") {
            Surface(
                shape = theme.shapes.card,
                color = MaterialTheme.colorScheme.primaryContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .heroWatermark(MaterialTheme.colorScheme.primary.copy(alpha = 0.14f))
                        .padding(20.dp),
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(68.dp)
                            .clip(theme.shapes.badge)
                            .background(MaterialTheme.colorScheme.primary),
                    ) {
                        Text(
                            text = initials,
                            style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                            color = MaterialTheme.colorScheme.onPrimary,
                        )
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(
                            text = studentName,
                            style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                            color = MaterialTheme.colorScheme.onPrimaryContainer,
                        )
                        if (!profile?.registrationNumber.isNullOrBlank()) {
                            StatusChip(
                                label = profile?.registrationNumber.orEmpty(),
                                containerColor = MaterialTheme.colorScheme.primary,
                                contentColor = MaterialTheme.colorScheme.onPrimary,
                            )
                        }
                        if (!profile?.email.isNullOrBlank()) {
                            Text(
                                text = profile?.email.orEmpty(),
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.78f),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }
            }
        }

        if (detailRows.isNotEmpty()) {
            item(key = "details_group") {
                Surface(
                    shape = theme.shapes.group,
                    color = theme.colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        detailRows.forEachIndexed { idx, (icon, label, value) ->
                            ProfileDetailRow(icon = icon, label = label, value = value)
                            if (idx < detailRows.lastIndex) {
                                HorizontalDivider(
                                    modifier = Modifier.padding(start = 56.dp, end = 16.dp),
                                    color = theme.colors.outlineVariant.copy(alpha = 0.35f),
                                )
                            }
                        }
                    }
                }
            }
        }

        item(key = "semester") {
            Surface(
                onClick = onChangeSemester,
                shape = theme.shapes.card,
                color = theme.colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(18.dp),
                ) {
                    Icon(Icons.Rounded.CalendarToday, contentDescription = null, tint = theme.colors.primary)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Active Semester", style = MaterialTheme.typography.titleSmall)
                        Text(
                            text = semesterName ?: "Select semester",
                            style = MaterialTheme.typography.bodySmall,
                            color = theme.colors.onSurfaceVariant,
                        )
                    }
                    Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = theme.colors.onSurfaceVariant)
                }
            }
        }

        item(key = "sign_out") {
            Button(
                onClick = onSignOut,
                colors = ButtonDefaults.buttonColors(
                    containerColor = MaterialTheme.colorScheme.errorContainer,
                    contentColor = MaterialTheme.colorScheme.onErrorContainer,
                ),
                shape = RoundedCornerShape(50),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(50.dp),
            ) {
                Icon(Icons.Rounded.Logout, contentDescription = null)
                Spacer(Modifier.width(8.dp))
                Text("Sign Out")
            }
        }
    }
}

@Composable
private fun MentorInfoTab(mentor: MentorDetails?) {
    val theme = AppTheme.current
    if (mentor == null || mentor.facultyName.isBlank()) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.fillMaxSize().padding(24.dp),
        ) {
            Text(
                text = "No mentor details synced yet",
                style = MaterialTheme.typography.bodyMedium,
                color = theme.colors.onSurfaceVariant,
            )
        }
        return
    }

    val rows = buildList {
        mentor.facultyId.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Badge, "Faculty ID", it)) }
        mentor.facultyDesignation.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Work, "Designation", it)) }
        mentor.school.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.School, "School", it)) }
        mentor.cabin.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.LocationOn, "Cabin", it)) }
        mentor.facultyEmail.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Email, "Email", it)) }
        mentor.facultyMobileNumber.takeIf { it.isNotBlank() }?.let { add(Triple(Icons.Rounded.Phone, "Mobile", it)) }
    }

    LazyColumn(
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier.fillMaxSize(),
    ) {
        item(key = "mentor_hero") {
            Surface(
                shape = theme.shapes.card,
                color = theme.colors.surfaceContainerHigh,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(18.dp),
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(54.dp)
                            .clip(theme.shapes.iconContainer)
                            .background(theme.colors.primaryContainer),
                    ) {
                        Icon(Icons.Rounded.PersonPin, contentDescription = null, tint = theme.colors.onPrimaryContainer)
                    }
                    Spacer(Modifier.width(14.dp))
                    Column {
                        Text(mentor.facultyName, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        if (mentor.facultyDesignation.isNotBlank()) {
                            Text(
                                mentor.facultyDesignation,
                                style = MaterialTheme.typography.bodySmall,
                                color = theme.colors.onSurfaceVariant,
                            )
                        }
                    }
                }
            }
        }
        if (rows.isNotEmpty()) {
            item(key = "mentor_rows") {
                Surface(
                    shape = theme.shapes.group,
                    color = theme.colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(modifier = Modifier.fillMaxWidth()) {
                        rows.forEachIndexed { idx, (icon, label, value) ->
                            ProfileDetailRow(icon = icon, label = label, value = value)
                            if (idx < rows.lastIndex) {
                                HorizontalDivider(
                                    modifier = Modifier.padding(start = 56.dp, end = 16.dp),
                                    color = theme.colors.outlineVariant.copy(alpha = 0.35f),
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ProfileDetailRow(
    icon: ImageVector,
    label: String,
    value: String,
) {
    val theme = AppTheme.current
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 14.dp),
    ) {
        Icon(icon, contentDescription = null, tint = theme.colors.primary, modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(16.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(label, style = MaterialTheme.typography.labelMedium, color = theme.colors.onSurfaceVariant)
            Text(value, style = MaterialTheme.typography.bodyMedium, color = theme.colors.onSurface)
        }
    }
}

@Composable
fun AppearanceScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
) {
    val themeMode by repo.themeMode.collectAsState()
    val designStyle by repo.designStyle.collectAsState()
    val theme = AppTheme.current

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "PERSONALIZATION",
            title = "Appearance",
            leading = {
                RoundedIconButton(
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
        )

        LazyColumn(
            contentPadding = PaddingValues(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.fillMaxSize(),
        ) {
            item(key = "design_style") {
                Surface(
                    shape = theme.shapes.card,
                    color = theme.colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("Design Style", style = MaterialTheme.typography.titleMedium)
                        SingleChoiceSegmentedButtonRow(modifier = Modifier.fillMaxWidth()) {
                            DesignStyle.entries.forEachIndexed { idx, style ->
                                SegmentedButton(
                                    selected = designStyle == style.id,
                                    onClick = { repo.setDesignStyle(style.id) },
                                    shape = SegmentedButtonDefaults.itemShape(index = idx, count = DesignStyle.entries.size),
                                    label = { Text(style.label, maxLines = 1) },
                                )
                            }
                        }
                        Text(
                            text = DesignStyle.fromId(designStyle).subtitle,
                            style = MaterialTheme.typography.bodySmall,
                            color = theme.colors.onSurfaceVariant,
                        )
                    }
                }
            }

            item(key = "color_mode") {
                Surface(
                    shape = theme.shapes.card,
                    color = theme.colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("Color Mode", style = MaterialTheme.typography.titleMedium)
                        SingleChoiceSegmentedButtonRow(modifier = Modifier.fillMaxWidth()) {
                            listOf("System" to 0, "Dark" to 1, "Light" to 2).forEachIndexed { idx, (label, mode) ->
                                SegmentedButton(
                                    selected = themeMode == mode,
                                    onClick = { repo.setThemeMode(mode) },
                                    shape = SegmentedButtonDefaults.itemShape(index = idx, count = 3),
                                    label = { Text(label) },
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
