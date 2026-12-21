package com.vitap.pulse.vitap_pulse.feature.profile

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.Logout
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.AppShapes
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.Scallop9Shape
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.designCardBorder
import com.vitap.pulse.vitap_pulse.ui.components.heroWatermark
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle

@Composable
fun ProfileScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
    onChangeSemester: () -> Unit,
    onSignedOut: () -> Unit,
) {
    val dashboardState by repo.dashboard.collectAsState()
    val selectedSemester by repo.selectedSemester.collectAsState()
    val themeMode by repo.themeMode.collectAsState()
    val designStyle by repo.designStyle.collectAsState()
    val profile = (dashboardState as? UiState.Data)?.value?.profile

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

        LazyColumn(
            contentPadding = PaddingValues(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.fillMaxSize(),
        ) {
            item(key = "student_card") {
                val studentName = profile?.studentName?.ifBlank { "VIT-AP Student" } ?: "VIT-AP Student"
                val initials = studentName.split(" ").filter { it.isNotBlank() }.take(2).joinToString("") { it.take(1).uppercase() }.ifBlank { "VP" }
                Surface(
                    shape = AppShapes.card,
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
                                .clip(AppShapes.expressiveBadge(9, 0.10f))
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
                                    label = profile!!.registrationNumber,
                                    containerColor = MaterialTheme.colorScheme.primary,
                                    contentColor = MaterialTheme.colorScheme.onPrimary,
                                )
                            }
                            if (!profile?.email.isNullOrBlank()) {
                                Text(
                                    text = profile!!.email,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.78f),
                                )
                            }
                        }
                    }
                }
            }

            item(key = "semester") {
                Surface(
                    onClick = onChangeSemester,
                    shape = AppShapes.card,
                    color = MaterialTheme.colorScheme.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(18.dp),
                    ) {
                        Icon(Icons.Rounded.CalendarToday, contentDescription = null, tint = MaterialTheme.colorScheme.primary)
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text("Active Semester", style = MaterialTheme.typography.titleSmall)
                            Text(
                                text = selectedSemester?.name ?: "Select semester",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }
                }
            }

            item(key = "theme") {
                Surface(
                    shape = AppShapes.card,
                    color = MaterialTheme.colorScheme.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("Design Style", style = MaterialTheme.typography.titleSmall)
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
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f))
                        Text("Appearance", style = MaterialTheme.typography.titleSmall)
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

            item(key = "sign_out") {
                Button(
                    onClick = {
                        repo.signOut()
                        onSignedOut()
                    },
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
}
