package com.vitap.pulse.vitap_pulse.ui.navigation

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.ui.components.pressableScale
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.LocalDesignStyle
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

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
    var navBarVisible by remember { mutableStateOf(true) }
    LaunchedEffect(selectedTab) { navBarVisible = true }

    val navScrollConnection = remember {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (available.y < -12f) navBarVisible = false
                else if (available.y > 12f) navBarVisible = true
                return Offset.Zero
            }
        }
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        modifier = Modifier.nestedScroll(navScrollConnection),
        bottomBar = {
            AnimatedVisibility(
                visible = navBarVisible,
                enter = slideInVertically(tween(220)) { it } + fadeIn(tween(180)),
                exit = slideOutVertically(tween(200)) { it } + fadeOut(tween(150)),
            ) {
                SlidingPillFloatingNavBar(
                    selectedTab = selectedTab,
                    onSelectTab = onSelectTab,
                )
            }
        },
    ) { innerPadding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = innerPadding.calculateTopPadding()),
        ) {
            AnimatedContent(
                targetState = selectedTab,
                transitionSpec = {
                    val forward = targetState.ordinal > initialState.ordinal
                    val slideOffset = { width: Int -> if (forward) width / 8 else -width / 8 }
                    val exitOffset = { width: Int -> if (forward) -width / 10 else width / 10 }
                    (slideInHorizontally(tween(240), slideOffset) + fadeIn(tween(220)))
                        .togetherWith(slideOutHorizontally(tween(200), exitOffset) + fadeOut(tween(180)))
                },
                label = "sharedAxisTabTransition",
            ) { tab ->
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

private val PillLeadSpring = spring<Float>(dampingRatio = 0.8f, stiffness = 850f)
private val PillTrailSpring = spring<Float>(dampingRatio = 0.9f, stiffness = 360f)

@Composable
private fun SlidingPillFloatingNavBar(
    selectedTab: PulseTab,
    onSelectTab: (PulseTab) -> Unit,
) {
    val colors = MaterialTheme.colorScheme
    val style = LocalDesignStyle.current
    val tabs = PulseTab.entries
    val targetIdx = selectedTab.ordinal.toFloat()

    val pillLeft = remember { Animatable(targetIdx) }
    val pillRight = remember { Animatable(targetIdx + 1f) }

    LaunchedEffect(targetIdx) {
        val forward = targetIdx > pillLeft.value
        launch { pillLeft.animateTo(targetIdx, if (forward) PillTrailSpring else PillLeadSpring) }
        launch { pillRight.animateTo(targetIdx + 1f, if (forward) PillLeadSpring else PillTrailSpring) }
    }

    var trackWidthPx by remember { mutableIntStateOf(0) }
    val density = LocalDensity.current

    val outerModifier = when (style) {
        DesignStyle.ONE_UI -> Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
        DesignStyle.NOTHING_OS -> Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 20.dp, vertical = 10.dp)
        DesignStyle.MATERIAL3 -> Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 28.dp, vertical = 10.dp)
    }

    val barShape = when (style) {
        DesignStyle.ONE_UI -> RoundedCornerShape(topStart = 26.dp, topEnd = 26.dp)
        DesignStyle.NOTHING_OS -> RoundedCornerShape(18.dp)
        DesignStyle.MATERIAL3 -> RoundedCornerShape(50)
    }

    val barColor = when (style) {
        DesignStyle.ONE_UI -> colors.surfaceContainer
        DesignStyle.NOTHING_OS -> colors.surfaceContainer
        DesignStyle.MATERIAL3 -> colors.surfaceContainerHigh
    }

    val barBorder = when (style) {
        DesignStyle.ONE_UI -> BorderStroke(0.6.dp, colors.outlineVariant.copy(alpha = 0.5f))
        DesignStyle.NOTHING_OS -> BorderStroke(1.dp, colors.outlineVariant)
        DesignStyle.MATERIAL3 -> BorderStroke(0.8.dp, colors.outlineVariant.copy(alpha = 0.38f))
    }

    Box(
        contentAlignment = Alignment.Center,
        modifier = outerModifier,
    ) {
        Surface(
            shape = barShape,
            color = barColor,
            tonalElevation = if (style == DesignStyle.MATERIAL3) 6.dp else 0.dp,
            shadowElevation = if (style == DesignStyle.MATERIAL3) 10.dp else 0.dp,
            border = barBorder,
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(if (style == DesignStyle.ONE_UI) 64.dp else 62.dp)
                    .padding(if (style == DesignStyle.ONE_UI) 6.dp else 5.dp)
                    .onSizeChanged { trackWidthPx = it.width },
            ) {
                if (trackWidthPx > 0 && style != DesignStyle.NOTHING_OS) {
                    val slotWidth = trackWidthPx.toFloat() / tabs.size
                    val leftPx = (pillLeft.value * slotWidth).roundToInt()
                    val rightPx = (pillRight.value * slotWidth).roundToInt()
                    val pillWidthDp = with(density) { (rightPx - leftPx).coerceAtLeast(1).toDp() }

                    Box(
                        modifier = Modifier
                            .offset { IntOffset(leftPx, 0) }
                            .width(pillWidthDp)
                            .fillMaxHeight()
                            .clip(if (style == DesignStyle.ONE_UI) RoundedCornerShape(18.dp) else RoundedCornerShape(50))
                            .background(
                                if (style == DesignStyle.ONE_UI) colors.primaryContainer.copy(alpha = 0.7f)
                                else colors.secondaryContainer,
                            ),
                    )
                }

                Row(modifier = Modifier.fillMaxSize()) {
                    tabs.forEach { tab ->
                        val selected = tab == selectedTab
                        val icon = when (tab) {
                            PulseTab.TIMETABLE -> if (selected) Icons.Rounded.CalendarToday else Icons.Outlined.CalendarToday
                            PulseTab.ATTENDANCE -> if (selected) Icons.Rounded.CheckCircle else Icons.Outlined.CheckCircle
                            PulseTab.SERVICES -> if (selected) Icons.Rounded.GridView else Icons.Outlined.GridView
                        }
                        val activeTint = when (style) {
                            DesignStyle.ONE_UI -> colors.primary
                            DesignStyle.NOTHING_OS -> colors.onSurface
                            DesignStyle.MATERIAL3 -> colors.onSecondaryContainer
                        }
                        val tint by animateColorAsState(
                            targetValue = if (selected) activeTint else colors.onSurfaceVariant,
                            animationSpec = tween(180),
                            label = "navTint",
                        )

                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center,
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxHeight()
                                .clip(RoundedCornerShape(18.dp))
                                .pressableScale(0.94f)
                                .clickable(
                                    interactionSource = remember { MutableInteractionSource() },
                                    indication = null,
                                ) { onSelectTab(tab) },
                        ) {
                            Icon(
                                imageVector = icon,
                                contentDescription = tab.label,
                                tint = tint,
                                modifier = Modifier.size(20.dp),
                            )
                            Spacer(Modifier.height(2.dp))
                            Text(
                                text = if (style == DesignStyle.NOTHING_OS) tab.label.uppercase() else tab.label,
                                fontSize = if (style == DesignStyle.NOTHING_OS) 10.sp else 11.sp,
                                fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium,
                                color = tint,
                                maxLines = 1,
                            )
                            if (style == DesignStyle.NOTHING_OS && selected) {
                                Spacer(Modifier.height(3.dp))
                                Box(
                                    modifier = Modifier
                                        .size(4.dp)
                                        .clip(RoundedCornerShape(50))
                                        .background(colors.secondary),
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
