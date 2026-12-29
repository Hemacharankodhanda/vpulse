package com.vitap.pulse.vitap_pulse.feature.auth

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.MarkEmailRead
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.vtop.VtopOtpChallenge
import com.vitap.pulse.vitap_pulse.core.vtop.VtopOtpExpiredException
import com.vitap.pulse.vitap_pulse.core.vtop.VtopSessionService
import com.vitap.pulse.vitap_pulse.feature.timetable.ThemeProgressBar
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.Locale

private const val RESEND_COOLDOWN_SECS = 30L

@Composable
fun OtpPromptOverlay(
    repo: PulseRepository,
    modifier: Modifier = Modifier,
) {
    val challenge by repo.vtop.otpChallenge.collectAsState()
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current
    val keyboard = LocalSoftwareKeyboardController.current

    var otpCode by rememberSaveable(challenge?.id) { mutableStateOf("") }
    var errorMessage by remember(challenge?.id, challenge?.round) { mutableStateOf<String?>(null) }
    var isVerifying by remember { mutableStateOf(false) }
    var isResending by remember { mutableStateOf(false) }
    var minimized by rememberSaveable(challenge?.id) { mutableStateOf(false) }
    var nowEpochSec by remember { mutableLongStateOf(System.currentTimeMillis() / 1000L) }

    LaunchedEffect(challenge?.id, challenge?.round, challenge?.forceExpired) {
        if (challenge == null) return@LaunchedEffect
        nowEpochSec = System.currentTimeMillis() / 1000L
        while (true) {
            delay(1000L)
            nowEpochSec = System.currentTimeMillis() / 1000L
        }
    }

    val active = challenge ?: return
    val elapsedSec = (nowEpochSec - active.issuedAtEpochSec).coerceAtLeast(0L)
    val remainingSec = if (active.forceExpired) {
        0
    } else {
        (VtopSessionService.OTP_LIFETIME_SECS - elapsedSec).toInt().coerceAtLeast(0)
    }
    val isExpired = active.forceExpired || remainingSec <= 0
    val canResend = isExpired || elapsedSec >= RESEND_COOLDOWN_SECS
    val resendWaitSec = (RESEND_COOLDOWN_SECS - elapsedSec).coerceAtLeast(0L).toInt()

    fun submitCurrentOtp() {
        val cleaned = VtopSessionService.filterOtpInput(otpCode)
        if (!VtopSessionService.isOtpCodeValid(cleaned) || isExpired || isVerifying || isResending) {
            return
        }
        keyboard?.hide()
        isVerifying = true
        errorMessage = null
        scope.launch {
            runCatching { repo.vtop.submitLoginOtp(cleaned) }
                .onSuccess {
                    haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                }
                .onFailure { err ->
                    errorMessage = when (err) {
                        is VtopOtpExpiredException ->
                            err.message ?: "Code expired. Request a new one."
                        else -> err.message?.takeIf { it.isNotBlank() }
                            ?: "Incorrect OTP. Please check your email and try again."
                    }
                }
            isVerifying = false
        }
    }

    fun triggerResend() {
        if (!canResend || isVerifying || isResending) return
        keyboard?.hide()
        isResending = true
        errorMessage = null
        scope.launch {
            runCatching { repo.vtop.resendLoginOtp() }
                .onSuccess {
                    otpCode = ""
                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                }
                .onFailure { err ->
                    errorMessage = err.message?.takeIf { it.isNotBlank() }
                        ?: "Could not resend OTP right now."
                }
            isResending = false
        }
    }

    Box(modifier = modifier) {
        AnimatedVisibility(
            visible = minimized,
            enter = fadeIn() + slideInVertically { -it },
            exit = fadeOut() + slideOutVertically { -it },
            modifier = Modifier
                .align(Alignment.TopCenter)
                .statusBarsPadding()
                .padding(top = 10.dp),
        ) {
            OtpPill(
                remainingSec = remainingSec,
                isExpired = isExpired,
                onClick = { minimized = false },
            )
        }

        if (!minimized) {
            OtpVerificationSheet(
                challenge = active,
                otpCode = otpCode,
                errorMessage = errorMessage,
                remainingSec = remainingSec,
                isExpired = isExpired,
                canResend = canResend,
                resendWaitSec = resendWaitSec,
                isVerifying = isVerifying,
                isResending = isResending,
                onOtpChange = { raw ->
                    otpCode = VtopSessionService.filterOtpInput(raw)
                    if (errorMessage != null) errorMessage = null
                },
                onClearOtp = {
                    otpCode = ""
                    errorMessage = null
                },
                onSubmit = ::submitCurrentOtp,
                onResend = ::triggerResend,
                onMinimize = { minimized = true },
                onCancel = {
                    if (!isVerifying && !isResending) {
                        keyboard?.hide()
                        repo.vtop.cancelOtp()
                    }
                },
            )
        }
    }
}

@Composable
private fun OtpPill(
    remainingSec: Int,
    isExpired: Boolean,
    onClick: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val statusColor = when {
        isExpired -> colors.danger
        remainingSec <= 30 -> colors.caution
        else -> colors.primary
    }

    Surface(
        shape = CircleShape,
        color = colors.surfaceContainerHigh,
        contentColor = colors.onSurface,
        shadowElevation = if (theme.style == DesignStyle.NOTHING_OS) 0.dp else 6.dp,
        border = BorderStroke(
            width = if (theme.style == DesignStyle.NOTHING_OS) 1.dp else 0.75.dp,
            color = statusColor.copy(alpha = if (theme.style == DesignStyle.NOTHING_OS) 0.8f else 0.45f),
        ),
        modifier = Modifier
            .clip(CircleShape)
            .clickable(onClick = onClick),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 9.dp),
        ) {
            Icon(
                imageVector = Icons.Rounded.Shield,
                contentDescription = null,
                tint = statusColor,
                modifier = Modifier.size(16.dp),
            )
            Text(
                text = if (isExpired) {
                    "OTP expired · Tap to resend"
                } else {
                    "OTP required · ${formatOtpSeconds(remainingSec)}"
                },
                style = MaterialTheme.typography.labelLarge.copy(
                    fontFamily = theme.typography.monoFont,
                    fontWeight = FontWeight.SemiBold,
                ),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun OtpVerificationSheet(
    challenge: VtopOtpChallenge,
    otpCode: String,
    errorMessage: String?,
    remainingSec: Int,
    isExpired: Boolean,
    canResend: Boolean,
    resendWaitSec: Int,
    isVerifying: Boolean,
    isResending: Boolean,
    onOtpChange: (String) -> Unit,
    onClearOtp: () -> Unit,
    onSubmit: () -> Unit,
    onResend: () -> Unit,
    onMinimize: () -> Unit,
    onCancel: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val valid = VtopSessionService.isOtpCodeValid(otpCode)
    val progress = remainingSec.toFloat() / VtopSessionService.OTP_LIFETIME_SECS.toFloat()
    val statusColor = when {
        isExpired -> colors.danger
        remainingSec <= 30 -> colors.caution
        else -> colors.primary
    }

    ModalBottomSheet(
        onDismissRequest = onMinimize,
        sheetState = sheetState,
        shape = theme.shapes.sheet,
        containerColor = colors.surfaceContainer,
        contentColor = colors.onSurface,
        dragHandle = {
            Box(
                modifier = Modifier
                    .padding(top = 12.dp, bottom = 4.dp)
                    .size(width = 36.dp, height = 4.dp)
                    .clip(CircleShape)
                    .background(colors.outlineVariant.copy(alpha = 0.65f)),
            )
        },
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp)
                .padding(bottom = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = if (theme.style == DesignStyle.NOTHING_OS) "// SECURITY CHECK" else "VTOP 2FA",
                    style = MaterialTheme.typography.labelMedium.copy(
                        fontFamily = theme.typography.monoFont,
                        letterSpacing = theme.typography.overlineTracking,
                    ),
                    color = if (theme.style == DesignStyle.NOTHING_OS) colors.danger else colors.primary,
                )
                TextButton(
                    onClick = onMinimize,
                    enabled = !isVerifying,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.KeyboardArrowDown,
                        contentDescription = "Minimize",
                        modifier = Modifier.size(18.dp),
                    )
                    Spacer(Modifier.size(4.dp))
                    Text("Minimize")
                }
            }

            Spacer(Modifier.height(6.dp))

            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(64.dp)
                    .clip(theme.shapes.badge)
                    .background(
                        if (isExpired) colors.dangerContainer else colors.primaryContainer,
                    ),
            ) {
                Icon(
                    imageVector = Icons.Rounded.MarkEmailRead,
                    contentDescription = null,
                    tint = if (isExpired) colors.onDangerContainer else colors.onPrimaryContainer,
                    modifier = Modifier.size(28.dp),
                )
            }

            Spacer(Modifier.height(14.dp))

            Text(
                text = "Enter verification OTP",
                style = MaterialTheme.typography.headlineSmall.copy(
                    fontFamily = theme.typography.displayFont,
                    fontWeight = FontWeight.Bold,
                ),
                textAlign = TextAlign.Center,
            )

            Spacer(Modifier.height(6.dp))

            Text(
                text = challenge.message.takeIf { it.isNotBlank() }
                    ?: "Check your registered VIT-AP email and enter the security code below.",
                style = MaterialTheme.typography.bodyMedium,
                color = colors.onSurfaceVariant,
                textAlign = TextAlign.Center,
            )

            Spacer(Modifier.height(18.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = if (isExpired) "Code expired" else "Expires in",
                    style = MaterialTheme.typography.labelMedium,
                    color = if (isExpired) colors.danger else colors.onSurfaceVariant,
                )
                Text(
                    text = if (isExpired) "0:00" else formatOtpSeconds(remainingSec),
                    style = MaterialTheme.typography.labelLarge.copy(
                        fontFamily = theme.typography.monoFont,
                        fontWeight = FontWeight.Bold,
                    ),
                    color = statusColor,
                )
            }

            Spacer(Modifier.height(8.dp))

            ThemeProgressBar(
                progress = progress,
                activeColor = statusColor,
                trackColor = colors.surfaceContainerHighest,
                modifier = Modifier.fillMaxWidth(),
            )

            Spacer(Modifier.height(18.dp))

            OutlinedTextField(
                value = otpCode,
                onValueChange = onOtpChange,
                singleLine = true,
                enabled = !isVerifying && !isResending,
                isError = errorMessage != null || isExpired,
                placeholder = {
                    Text(
                        text = "Paste or type OTP",
                        modifier = Modifier.fillMaxWidth(),
                        textAlign = TextAlign.Center,
                        color = colors.onSurfaceVariant.copy(alpha = 0.65f),
                    )
                },
                trailingIcon = if (otpCode.isNotEmpty()) {
                    {
                        IconButton(
                            onClick = onClearOtp,
                            enabled = !isVerifying && !isResending,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.Close,
                                contentDescription = "Clear OTP",
                                modifier = Modifier.size(18.dp),
                            )
                        }
                    }
                } else null,
                textStyle = MaterialTheme.typography.titleLarge.copy(
                    fontFamily = theme.typography.monoFont,
                    fontWeight = FontWeight.Bold,
                    fontSize = if (otpCode.length > 12) 17.sp else 22.sp,
                    letterSpacing = if (otpCode.length > 12) 1.sp else 2.5.sp,
                    textAlign = TextAlign.Center,
                ),
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Ascii,
                    capitalization = KeyboardCapitalization.None,
                    autoCorrectEnabled = false,
                    imeAction = ImeAction.Done,
                ),
                keyboardActions = KeyboardActions(onDone = { onSubmit() }),
                shape = if (theme.style == DesignStyle.NOTHING_OS) {
                    RoundedCornerShape(10.dp)
                } else {
                    RoundedCornerShape(16.dp)
                },
                colors = OutlinedTextFieldDefaults.colors(
                    focusedContainerColor = colors.surfaceContainerHigh,
                    unfocusedContainerColor = colors.surfaceContainerLow,
                    focusedBorderColor = statusColor,
                    unfocusedBorderColor = colors.outlineVariant,
                    errorBorderColor = colors.danger,
                ),
                modifier = Modifier.fillMaxWidth(),
            )

            if (errorMessage != null || isExpired) {
                Spacer(Modifier.height(8.dp))
                Text(
                    text = errorMessage ?: "This OTP has expired. Tap Resend code for a fresh email.",
                    style = MaterialTheme.typography.bodySmall,
                    color = colors.danger,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth(),
                )
            } else {
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "Spaces are stripped automatically when pasting from email.",
                    style = MaterialTheme.typography.bodySmall,
                    color = colors.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                )
            }

            Spacer(Modifier.height(20.dp))

            Button(
                onClick = onSubmit,
                enabled = valid && !isExpired && !isVerifying && !isResending,
                shape = theme.shapes.button,
                colors = ButtonDefaults.buttonColors(
                    containerColor = colors.primary,
                    contentColor = colors.onPrimary,
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(52.dp),
            ) {
                if (isVerifying) {
                    CircularProgressIndicator(
                        color = colors.onPrimary,
                        strokeWidth = 2.dp,
                        modifier = Modifier.size(18.dp),
                    )
                    Spacer(Modifier.size(10.dp))
                    Text("Verifying...")
                } else {
                    Text(
                        text = "Verify & continue",
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    )
                }
            }

            Spacer(Modifier.height(10.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                val resendModifier = Modifier
                    .weight(1f)
                    .height(46.dp)
                if (theme.style == DesignStyle.ONE_UI) {
                    FilledTonalButton(
                        onClick = onResend,
                        enabled = canResend && !isVerifying && !isResending,
                        shape = theme.shapes.button,
                        modifier = resendModifier,
                    ) {
                        ResendLabel(isResending, canResend, resendWaitSec)
                    }
                } else {
                    OutlinedButton(
                        onClick = onResend,
                        enabled = canResend && !isVerifying && !isResending,
                        shape = theme.shapes.button,
                        border = BorderStroke(1.dp, colors.outlineVariant),
                        modifier = resendModifier,
                    ) {
                        ResendLabel(isResending, canResend, resendWaitSec)
                    }
                }

                TextButton(
                    onClick = onCancel,
                    enabled = !isVerifying && !isResending,
                    shape = theme.shapes.button,
                    modifier = Modifier
                        .weight(1f)
                        .height(46.dp),
                ) {
                    Text("Cancel sign-in", color = colors.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
private fun ResendLabel(
    isResending: Boolean,
    canResend: Boolean,
    resendWaitSec: Int,
) {
    if (isResending) {
        CircularProgressIndicator(
            strokeWidth = 2.dp,
            modifier = Modifier.size(16.dp),
        )
        Spacer(Modifier.size(8.dp))
        Text("Sending...")
    } else {
        Icon(
            imageVector = Icons.Rounded.Refresh,
            contentDescription = null,
            modifier = Modifier.size(16.dp),
        )
        Spacer(Modifier.size(6.dp))
        Text(
            text = if (canResend) "Resend code" else "Resend (${resendWaitSec}s)",
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

private fun formatOtpSeconds(totalSeconds: Int): String {
    val safe = totalSeconds.coerceAtLeast(0)
    val mins = safe / 60
    val secs = safe % 60
    return String.format(Locale.US, "%d:%02d", mins, secs)
}
