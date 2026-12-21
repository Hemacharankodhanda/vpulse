package com.vitap.pulse.vitap_pulse.ui.navigation

import androidx.compose.animation.Crossfade
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CalendarToday
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.GridView
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import kotlinx.coroutines.launch

enum class PulseTab(val label: String) {
    TIMETABLE("Timetable"),
    ATTENDANCE("Attendance"),
    SERVICES("Services"),
}

@Composable
fun PulseShell(
    repo: PulseRepository,
    selectedTab: PulseTab,
    onSelectTab: (PulseTab) -> Unit,
    timetableContent: @Composable () -> Unit,
    attendanceContent: @Composable () -> Unit,
    servicesContent: @Composable () -> Unit,
) {
    val otpRequired by repo.vtop.otpRequired.collectAsState()
    val scope = rememberCoroutineScope()
    var otpCode by remember { mutableStateOf("") }
    var otpError by remember { mutableStateOf<String?>(null) }
    var otpLoading by remember { mutableStateOf(false) }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        bottomBar = {
            FloatingPillNavBar(
                selectedTab = selectedTab,
                onSelectTab = onSelectTab,
            )
        },
    ) { innerPadding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = innerPadding.calculateTopPadding()),
        ) {
            Crossfade(targetState = selectedTab, label = "tabCrossfade") { tab ->
                when (tab) {
                    PulseTab.TIMETABLE -> timetableContent()
                    PulseTab.ATTENDANCE -> attendanceContent()
                    PulseTab.SERVICES -> servicesContent()
                }
            }
        }
    }

    if (otpRequired) {
        AlertDialog(
            onDismissRequest = { repo.vtop.cancelOtp() },
            title = { Text("VTOP 2FA Verification") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        "Enter the security OTP sent to your registered VIT-AP email.",
                        style = MaterialTheme.typography.bodySmall,
                    )
                    OutlinedTextField(
                        value = otpCode,
                        onValueChange = { otpCode = it },
                        label = { Text("Security OTP") },
                        singleLine = true,
                        isError = otpError != null,
                    )
                    if (otpError != null) {
                        Text(
                            text = otpError!!,
                            color = MaterialTheme.colorScheme.error,
                            style = MaterialTheme.typography.bodySmall,
                        )
                    }
                }
            },
            confirmButton = {
                Button(
                    enabled = !otpLoading && otpCode.isNotBlank(),
                    onClick = {
                        otpLoading = true
                        otpError = null
                        scope.launch {
                            runCatching { repo.vtop.submitLoginOtp(otpCode) }
                                .onFailure { otpError = it.message ?: "Invalid OTP" }
                            otpLoading = false
                        }
                    },
                ) {
                    Text(if (otpLoading) "Verifying..." else "Verify")
                }
            },
            dismissButton = {
                Row {
                    TextButton(
                        enabled = !otpLoading,
                        onClick = {
                            scope.launch { runCatching { repo.vtop.resendLoginOtp() } }
                        },
                    ) {
                        Text("Resend")
                    }
                    TextButton(onClick = { repo.vtop.cancelOtp() }) {
                        Text("Cancel")
                    }
                }
            },
        )
    }
}

@Composable
private fun FloatingPillNavBar(
    selectedTab: PulseTab,
    onSelectTab: (PulseTab) -> Unit,
) {
    val colors = MaterialTheme.colorScheme
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 36.dp, vertical = 10.dp),
    ) {
        Surface(
            shape = RoundedCornerShape(50),
            color = colors.surfaceContainerHigh,
            tonalElevation = 6.dp,
            shadowElevation = 8.dp,
            border = BorderStroke(0.8.dp, colors.outlineVariant.copy(alpha = 0.35f)),
        ) {
            NavigationBar(
                containerColor = Color.Transparent,
                tonalElevation = 0.dp,
                windowInsets = WindowInsets(0, 0, 0, 0),
                modifier = Modifier.height(62.dp),
            ) {
                PulseTab.entries.forEach { tab ->
                    val selected = tab == selectedTab
                    val icon = when (tab) {
                        PulseTab.TIMETABLE -> if (selected) Icons.Rounded.CalendarToday else Icons.Outlined.CalendarToday
                        PulseTab.ATTENDANCE -> if (selected) Icons.Rounded.CheckCircle else Icons.Outlined.CheckCircle
                        PulseTab.SERVICES -> if (selected) Icons.Rounded.GridView else Icons.Outlined.GridView
                    }
                    NavigationBarItem(
                        selected = selected,
                        onClick = { onSelectTab(tab) },
                        icon = { Icon(icon, contentDescription = tab.label, modifier = Modifier.size(20.dp)) },
                        label = {
                            Text(
                                text = tab.label,
                                fontSize = 11.sp,
                                maxLines = 1,
                            )
                        },
                        alwaysShowLabel = true,
                    )
                }
            }
        }
    }
}
