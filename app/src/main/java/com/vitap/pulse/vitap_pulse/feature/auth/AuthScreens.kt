package com.vitap.pulse.vitap_pulse.feature.auth

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.model.SemesterInfo
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.ui.components.PulseLogoMark
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.designCardBorder
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.launch

@Composable
fun LoginScreen(
    repo: PulseRepository,
    onLoginSuccess: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val scope = rememberCoroutineScope()
    var username by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var showPassword by remember { mutableStateOf(false) }
    var isLoading by remember { mutableStateOf(false) }
    var showBrowserLogin by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    fun submit() {
        if (username.isBlank() || password.isBlank() || isLoading) return
        isLoading = true
        errorMessage = null
        scope.launch {
            runCatching { repo.loginAndBootstrap(username, password) }
                .onSuccess {
                    isLoading = false
                    onLoginSuccess()
                }
                .onFailure { err ->
                    isLoading = false
                    errorMessage = err.message ?: "Failed to sign in to VTOP"
                }
        }
    }

    Scaffold(containerColor = colors.background) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .padding(horizontal = 24.dp),
            verticalArrangement = Arrangement.Center,
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (theme.style != DesignStyle.ONE_UI) {
                    PulseLogoMark(
                        color = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary,
                        size = 15.dp,
                    )
                    Spacer(Modifier.width(7.dp))
                }
                Text(
                    text = if (theme.style == DesignStyle.NOTHING_OS) "// VIT-AP PULSE" else "VIT-AP PULSE",
                    style = MaterialTheme.typography.labelLarge.copy(
                        fontFamily = theme.typography.monoFont,
                        letterSpacing = theme.typography.overlineTracking,
                    ),
                    color = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary,
                )
            }
            Spacer(Modifier.height(6.dp))
            Text(
                text = if (theme.style == DesignStyle.NOTHING_OS) "SIGN IN" else "Sign in with VTOP",
                style = MaterialTheme.typography.headlineLarge.copy(
                    fontFamily = theme.typography.displayFont,
                    fontWeight = FontWeight.SemiBold,
                ),
                color = colors.onSurface,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "Credentials are encrypted on this device and used only to sync VTOP.",
                style = MaterialTheme.typography.bodyMedium,
                color = colors.onSurfaceVariant,
            )
            Spacer(Modifier.height(28.dp))

            OutlinedTextField(
                value = username,
                onValueChange = { username = it },
                label = { Text("Registration Number") },
                leadingIcon = { Icon(Icons.Rounded.Badge, contentDescription = null) },
                singleLine = true,
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier.fillMaxWidth(),
            )
            Spacer(Modifier.height(14.dp))

            OutlinedTextField(
                value = password,
                onValueChange = { password = it },
                label = { Text("VTOP Password") },
                leadingIcon = { Icon(Icons.Rounded.Lock, contentDescription = null) },
                trailingIcon = {
                    IconButton(onClick = { showPassword = !showPassword }) {
                        Icon(
                            if (showPassword) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                            contentDescription = if (showPassword) "Hide password" else "Show password",
                        )
                    }
                },
                visualTransformation = if (showPassword) VisualTransformation.None else PasswordVisualTransformation(),
                singleLine = true,
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(onDone = { submit() }),
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier.fillMaxWidth(),
            )

            if (errorMessage != null) {
                Spacer(Modifier.height(14.dp))
                Surface(
                    shape = theme.shapes.group,
                    color = colors.dangerContainer,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = errorMessage!!,
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.onDangerContainer,
                        modifier = Modifier.padding(14.dp),
                    )
                }
            }

            Spacer(Modifier.height(24.dp))

            Button(
                onClick = { submit() },
                enabled = !isLoading && username.isNotBlank() && password.isNotBlank(),
                shape = theme.shapes.button,
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else colors.primary,
                    contentColor = if (theme.style == DesignStyle.NOTHING_OS) colors.surface else colors.onPrimary,
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(52.dp),
            ) {
                if (isLoading) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(20.dp),
                        strokeWidth = 2.2.dp,
                        color = if (theme.style == DesignStyle.NOTHING_OS) colors.surface else colors.onPrimary,
                    )
                    Spacer(Modifier.width(10.dp))
                    Text("Signing in...")
                } else {
                    Text("Sign in", fontWeight = FontWeight.SemiBold)
                }
            }

            Spacer(Modifier.height(10.dp))

            OutlinedButton(
                onClick = {
                    errorMessage = null
                    showBrowserLogin = true
                },
                enabled = !isLoading,
                shape = theme.shapes.button,
                border = BorderStroke(1.dp, colors.outlineVariant),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(48.dp),
            ) {
                Icon(Icons.Rounded.Public, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text("Verify & sign in via VTOP Browser")
            }
        }
    }

    if (showBrowserLogin) {
        VtopBrowserLoginDialog(
            title = "Sign in to VTOP",
            subtitle = "Complete Cloudflare human check, credentials, CAPTCHA, and OTP below.",
            onDismiss = { showBrowserLogin = false },
            onAuthenticated = { regNo, sessionJson ->
                showBrowserLogin = false
                isLoading = true
                errorMessage = null
                scope.launch {
                    runCatching {
                        repo.loginWithBrowserSession(
                            usernameHint = username,
                            passwordHint = password,
                            resolvedRegNo = regNo,
                            sessionJson = sessionJson,
                        )
                    }.onSuccess {
                        isLoading = false
                        onLoginSuccess()
                    }.onFailure { err ->
                        isLoading = false
                        errorMessage = err.message ?: "Failed to restore VTOP browser session"
                    }
                }
            },
        )
    }
}

@Composable
fun SemesterSelectionScreen(
    semesters: List<SemesterInfo>,
    selectedSemester: SemesterInfo?,
    onSelectSemester: (SemesterInfo) -> Unit,
    onBack: (() -> Unit)? = null,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    Scaffold(containerColor = colors.background) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding),
        ) {
            ScreenHeader(
                overline = "ACADEMIC TERM",
                title = "Select Semester",
                leading = onBack?.let { back ->
                    {
                        RoundedIconButton(
                            icon = Icons.Rounded.ArrowBack,
                            contentDescription = "Back",
                            onClick = back,
                        )
                    }
                },
            )
            LazyColumn(
                contentPadding = PaddingValues(
                    horizontal = theme.spacing.screenHorizontal,
                    vertical = 12.dp,
                ),
                verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
            ) {
                items(semesters, key = { it.id }) { sem ->
                    val isSelected = sem.id == selectedSemester?.id
                    val isNothing = theme.style == DesignStyle.NOTHING_OS
                    Surface(
                        onClick = { onSelectSemester(sem) },
                        shape = theme.shapes.group,
                        color = when {
                            isSelected && isNothing -> colors.onSurface
                            isSelected -> colors.primaryContainer
                            else -> colors.surfaceContainer
                        },
                        border = when {
                            !isSelected && theme.borders.cardWidth > 0.dp ->
                                BorderStroke(theme.borders.cardWidth, theme.borders.cardColor)
                            isSelected && isNothing -> BorderStroke(1.dp, colors.onSurface)
                            else -> null
                        },
                        modifier = Modifier.fillMaxWidth().designCardBorder(highlighted = isSelected && !isNothing),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(horizontal = 18.dp, vertical = 16.dp),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = sem.name,
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                    color = when {
                                        isSelected && isNothing -> colors.surface
                                        isSelected -> colors.onPrimaryContainer
                                        else -> colors.onSurface
                                    },
                                )
                                Text(
                                    text = sem.id,
                                    style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                    color = when {
                                        isSelected && isNothing -> colors.surface.copy(alpha = 0.78f)
                                        isSelected -> colors.onPrimaryContainer.copy(alpha = 0.8f)
                                        else -> colors.onSurfaceVariant
                                    },
                                )
                            }
                            Icon(
                                if (isSelected) Icons.Rounded.CheckCircle else Icons.Rounded.ChevronRight,
                                contentDescription = null,
                                tint = when {
                                    isSelected && isNothing -> colors.surface
                                    isSelected -> colors.onPrimaryContainer
                                    else -> colors.onSurfaceVariant
                                },
                            )
                        }
                    }
                }
            }
        }
    }
}
