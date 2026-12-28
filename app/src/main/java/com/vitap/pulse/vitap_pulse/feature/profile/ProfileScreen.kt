package com.vitap.pulse.vitap_pulse.feature.profile

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.model.MentorDetails
import com.vitap.pulse.vitap_pulse.core.model.StudentProfile
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.AppInsetDivider
import com.vitap.pulse.vitap_pulse.ui.components.AppInsetGroup
import com.vitap.pulse.vitap_pulse.ui.components.AppSectionLabel
import com.vitap.pulse.vitap_pulse.ui.components.AppSegmentedControl
import com.vitap.pulse.vitap_pulse.ui.components.EmptyStateCard
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.designCardBorder
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import com.vitap.pulse.vitap_pulse.ui.theme.ColorPalette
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
    val theme = AppTheme.current
    val dashboardState by repo.dashboard.collectAsState()
    val selectedSemester by repo.selectedSemester.collectAsState()
    val profile = (dashboardState as? UiState.Data)?.value?.profile
    val pagerState = rememberPagerState(pageCount = { ProfilePageTab.entries.size })
    val scope = rememberCoroutineScope()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(theme.colors.background)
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

        AppSegmentedControl(
            options = ProfilePageTab.entries.map { it.label },
            selectedIndex = pagerState.currentPage,
            onSelect = { idx -> scope.launch { pagerState.animateScrollToPage(idx) } },
            modifier = Modifier.padding(horizontal = theme.spacing.screenHorizontal),
        )

        Spacer(Modifier.height(10.dp))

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
        contentPadding = PaddingValues(theme.spacing.screenHorizontal),
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
        modifier = Modifier.fillMaxSize(),
    ) {
        item(key = "student_card") {
            val isNothing = theme.style == DesignStyle.NOTHING_OS
            Surface(
                shape = theme.shapes.card,
                color = theme.colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(theme.spacing.cardPadding),
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(62.dp)
                            .clip(theme.shapes.badge)
                            .background(if (isNothing) theme.colors.surfaceContainerHigh else theme.colors.primaryContainer)
                            .then(
                                if (isNothing) Modifier.border(1.dp, theme.colors.outlineVariant, theme.shapes.badge)
                                else Modifier,
                            ),
                    ) {
                        Text(
                            text = initials,
                            style = MaterialTheme.typography.titleLarge.copy(
                                fontFamily = theme.typography.displayFont,
                                fontWeight = FontWeight.Bold,
                            ),
                            color = if (isNothing) theme.colors.onSurface else theme.colors.onPrimaryContainer,
                        )
                    }
                    Spacer(Modifier.width(16.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(
                            text = studentName,
                            style = MaterialTheme.typography.titleLarge.copy(
                                fontFamily = theme.typography.displayFont,
                                fontWeight = FontWeight.Bold,
                            ),
                            color = theme.colors.onSurface,
                        )
                        if (!profile?.registrationNumber.isNullOrBlank()) {
                            StatusChip(
                                label = profile?.registrationNumber.orEmpty(),
                                containerColor = if (isNothing) Color.Transparent else theme.colors.secondaryContainer,
                                contentColor = if (isNothing) theme.colors.onSurface else theme.colors.onSecondaryContainer,
                                border = if (isNothing) BorderStroke(1.dp, theme.colors.outlineVariant) else null,
                            )
                        }
                        if (!profile?.email.isNullOrBlank()) {
                            Text(
                                text = profile?.email.orEmpty(),
                                style = MaterialTheme.typography.bodySmall,
                                color = theme.colors.onSurfaceVariant,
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
                AppInsetGroup {
                    detailRows.forEachIndexed { idx, (icon, label, value) ->
                        ProfileDetailRow(icon = icon, label = label, value = value)
                        if (idx < detailRows.lastIndex) {
                            AppInsetDivider(insetStart = 56.dp, modifier = Modifier.padding(end = 16.dp))
                        }
                    }
                }
            }
        }

        item(key = "semester") {
            Surface(
                onClick = onChangeSemester,
                shape = theme.shapes.group,
                color = theme.colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(theme.spacing.cardPadding),
                ) {
                    Icon(Icons.Rounded.CalendarToday, contentDescription = null, tint = theme.colors.primary, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(16.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Active Semester", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold), color = theme.colors.onSurface)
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
            Spacer(Modifier.height(4.dp))
            Button(
                onClick = onSignOut,
                colors = ButtonDefaults.buttonColors(
                    containerColor = theme.colors.dangerContainer,
                    contentColor = theme.colors.onDangerContainer,
                ),
                shape = theme.shapes.button,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(50.dp),
            ) {
                Icon(Icons.Rounded.Logout, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text("Sign Out", fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
private fun MentorInfoTab(mentor: MentorDetails?) {
    val theme = AppTheme.current
    if (mentor == null || mentor.facultyName.isBlank()) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = theme.spacing.screenHorizontal, vertical = 24.dp),
        ) {
            EmptyStateCard(
                icon = Icons.Rounded.PersonPin,
                title = "No mentor details yet",
                description = "Mentor information will appear once synced from VTOP.",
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
        contentPadding = PaddingValues(theme.spacing.screenHorizontal),
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
        modifier = Modifier.fillMaxSize(),
    ) {
        item(key = "mentor_hero") {
            Surface(
                shape = theme.shapes.card,
                color = theme.colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(theme.spacing.cardPadding),
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(50.dp)
                            .clip(theme.shapes.iconContainer)
                            .background(theme.colors.primaryContainer),
                    ) {
                        Icon(Icons.Rounded.PersonPin, contentDescription = null, tint = theme.colors.onPrimaryContainer)
                    }
                    Spacer(Modifier.width(14.dp))
                    Column {
                        Text(mentor.facultyName, style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = theme.colors.onSurface)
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
                AppInsetGroup {
                    rows.forEachIndexed { idx, (icon, label, value) ->
                        ProfileDetailRow(icon = icon, label = label, value = value)
                        if (idx < rows.lastIndex) {
                            AppInsetDivider(insetStart = 56.dp, modifier = Modifier.padding(end = 16.dp))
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
        Spacer(Modifier.width(20.dp))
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
    val colorPalette by repo.colorPalette.collectAsState()
    val theme = AppTheme.current
    val haptics = LocalHapticFeedback.current
    val activePalette = ColorPalette.fromId(colorPalette)
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(theme.colors.background)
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
            contentPadding = PaddingValues(
                start = theme.spacing.screenHorizontal,
                end = theme.spacing.screenHorizontal,
                top = 6.dp,
                bottom = bottomInset,
            ),
            verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
            modifier = Modifier.fillMaxSize(),
        ) {
            item(key = "style_label") {
                AppSectionLabel(text = "Design Language")
            }

            item(key = "design_style") {
                AppInsetGroup {
                    DesignStyle.entries.forEachIndexed { idx, style ->
                        val selected = designStyle == style.id
                        val accentSwatch = when (style) {
                            DesignStyle.MATERIAL3 -> Color(0xFFA8C8FF)
                            DesignStyle.ONE_UI -> Color(0xFF3E91FF)
                            DesignStyle.NOTHING_OS -> Color(0xFFD71921)
                        }
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    repo.setDesignStyle(style.id)
                                }
                                .padding(horizontal = 16.dp, vertical = 14.dp),
                        ) {
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .size(38.dp)
                                    .clip(
                                        when (style) {
                                            DesignStyle.MATERIAL3 -> RoundedCornerShape(14.dp)
                                            DesignStyle.ONE_UI -> CircleShape
                                            DesignStyle.NOTHING_OS -> RoundedCornerShape(10.dp)
                                        },
                                    )
                                    .background(accentSwatch.copy(alpha = 0.18f))
                                    .border(1.2.dp, accentSwatch, when (style) {
                                        DesignStyle.MATERIAL3 -> RoundedCornerShape(14.dp)
                                        DesignStyle.ONE_UI -> CircleShape
                                        DesignStyle.NOTHING_OS -> RoundedCornerShape(10.dp)
                                    }),
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(10.dp)
                                        .clip(CircleShape)
                                        .background(accentSwatch),
                                )
                            }
                            Spacer(Modifier.width(14.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = style.label,
                                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                    color = theme.colors.onSurface,
                                )
                                Text(
                                    text = style.subtitle,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = theme.colors.onSurfaceVariant,
                                )
                            }
                            RadioButton(
                                selected = selected,
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    repo.setDesignStyle(style.id)
                                },
                            )
                        }
                        if (idx < DesignStyle.entries.lastIndex) {
                            AppInsetDivider(insetStart = 68.dp, modifier = Modifier.padding(end = 16.dp))
                        }
                    }
                }
            }

            item(key = "palette_label") {
                Spacer(Modifier.height(6.dp))
                AppSectionLabel(text = "Color Palette")
            }

            item(key = "color_palette") {
                Surface(
                    shape = theme.shapes.group,
                    color = theme.colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(
                        modifier = Modifier.padding(theme.spacing.cardPadding),
                        verticalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = activePalette.label,
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                    color = theme.colors.onSurface,
                                )
                                Text(
                                    text = if (theme.style == DesignStyle.NOTHING_OS && activePalette == ColorPalette.DYNAMIC) {
                                        "Classic Nothing Red LED"
                                    } else {
                                        activePalette.subtitle
                                    },
                                    style = MaterialTheme.typography.bodySmall,
                                    color = theme.colors.onSurfaceVariant,
                                )
                            }
                        }

                        Row(
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            ColorPalette.entries.forEach { pal ->
                                val selected = colorPalette == pal.id
                                val isNothingDefault = theme.style == DesignStyle.NOTHING_OS && pal == ColorPalette.DYNAMIC
                                val primaryDot = when {
                                    isNothingDefault -> Color(0xFFD71921)
                                    theme.isDark -> pal.darkPrimary
                                    else -> pal.lightPrimary
                                }
                                val containerFill = when {
                                    isNothingDefault -> if (theme.isDark) Color(0xFF3A0A0D) else Color(0xFFFFDAD8)
                                    theme.isDark -> pal.darkContainer
                                    else -> pal.lightContainer
                                }
                                val swatchShape = if (theme.style == DesignStyle.NOTHING_OS) RoundedCornerShape(14.dp) else CircleShape

                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(5.dp),
                                ) {
                                    Box(
                                        contentAlignment = Alignment.Center,
                                        modifier = Modifier
                                            .size(46.dp)
                                            .clip(swatchShape)
                                            .then(
                                                if (selected) {
                                                    Modifier.border(2.2.dp, primaryDot, swatchShape)
                                                } else {
                                                    Modifier.border(1.dp, theme.colors.outlineVariant.copy(alpha = 0.55f), swatchShape)
                                                },
                                            )
                                            .clickable {
                                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                                repo.setColorPalette(pal.id)
                                            }
                                            .padding(4.dp)
                                            .clip(swatchShape)
                                            .background(containerFill),
                                    ) {
                                        Box(
                                            contentAlignment = Alignment.Center,
                                            modifier = Modifier
                                                .size(22.dp)
                                                .clip(if (theme.style == DesignStyle.NOTHING_OS) RoundedCornerShape(7.dp) else CircleShape)
                                                .background(primaryDot),
                                        ) {
                                            if (selected) {
                                                Icon(
                                                    imageVector = Icons.Rounded.Check,
                                                    contentDescription = pal.label,
                                                    tint = if (theme.isDark && !isNothingDefault) pal.darkOnPrimary else Color.White,
                                                    modifier = Modifier.size(14.dp),
                                                )
                                            }
                                        }
                                    }
                                    Text(
                                        text = pal.label,
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontSize = 10.sp,
                                            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                            fontFamily = if (theme.style == DesignStyle.NOTHING_OS) theme.typography.monoFont else theme.typography.bodyFont,
                                        ),
                                        color = if (selected) theme.colors.onSurface else theme.colors.onSurfaceVariant,
                                        maxLines = 1,
                                    )
                                }
                            }
                        }
                    }
                }
            }

            item(key = "mode_label") {
                Spacer(Modifier.height(6.dp))
                AppSectionLabel(text = "Color Brightness")
            }

            item(key = "color_mode") {
                Surface(
                    shape = theme.shapes.group,
                    color = theme.colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(modifier = Modifier.padding(theme.spacing.cardPadding)) {
                        AppSegmentedControl(
                            options = listOf("System", "Dark", "Light"),
                            selectedIndex = themeMode.coerceIn(0, 2),
                            onSelect = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                repo.setThemeMode(it)
                            },
                        )
                    }
                }
            }
        }
    }
}
