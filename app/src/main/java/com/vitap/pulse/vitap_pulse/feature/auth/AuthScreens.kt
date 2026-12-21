package com.vitap.pulse.vitap_pulse.feature.auth

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Lock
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
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import kotlinx.coroutines.launch

@Composable
fun LoginScreen(
    repo: PulseRepository,
    onLoginSuccess: () -> Unit,
) {
    val colors = MaterialTheme.colorScheme
    val scope = rememberCoroutineScope()
    var username by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var showPassword by remember { mutableStateOf(false) }
    var isLoading by remember { mutableStateOf(false) }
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
            Text(
                text = "VIT-AP PULSE",
                style = MaterialTheme.typography.labelLarge,
                color = colors.primary,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = "Sign in with VTOP",
                style = MaterialTheme.typography.headlineLarge.copy(fontWeight = FontWeight.SemiBold),
                color = colors.onBackground,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "Credentials are stored encrypted on this device and used only to sync your VTOP data.",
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
                    shape = RoundedCornerShape(14.dp),
                    color = colors.errorContainer,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = errorMessage!!,
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.onErrorContainer,
                        modifier = Modifier.padding(14.dp),
                    )
                }
            }

            Spacer(Modifier.height(24.dp))

            Button(
                onClick = { submit() },
                enabled = !isLoading && username.isNotBlank() && password.isNotBlank(),
                shape = RoundedCornerShape(50),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(52.dp),
            ) {
                if (isLoading) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(20.dp),
                        strokeWidth = 2.2.dp,
                        color = colors.onPrimary,
                    )
                    Spacer(Modifier.width(10.dp))
                    Text("Signing in & solving CAPTCHA...")
                } else {
                    Text("Sign in")
                }
            }
        }
    }
}

@Composable
fun SemesterSelectionScreen(
    semesters: List<SemesterInfo>,
    selectedSemester: SemesterInfo?,
    onSelectSemester: (SemesterInfo) -> Unit,
    onBack: (() -> Unit)? = null,
) {
    val colors = MaterialTheme.colorScheme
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
                        FilledTonalIconButton(onClick = back) {
                            Icon(Icons.Rounded.ChevronRight, contentDescription = "Back")
                        }
                    }
                },
            )
            LazyColumn(
                contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                items(semesters, key = { it.id }) { sem ->
                    val isSelected = sem.id == selectedSemester?.id
                    Surface(
                        onClick = { onSelectSemester(sem) },
                        shape = RoundedCornerShape(20.dp),
                        color = if (isSelected) colors.primaryContainer else colors.surfaceContainer,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(horizontal = 18.dp, vertical = 16.dp),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = sem.name,
                                    style = MaterialTheme.typography.titleMedium,
                                    color = if (isSelected) colors.onPrimaryContainer else colors.onSurface,
                                )
                                Text(
                                    text = sem.id,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = if (isSelected) colors.onPrimaryContainer.copy(alpha = 0.8f) else colors.onSurfaceVariant,
                                )
                            }
                            Icon(
                                Icons.Rounded.ChevronRight,
                                contentDescription = null,
                                tint = if (isSelected) colors.onPrimaryContainer else colors.onSurfaceVariant,
                            )
                        }
                    }
                }
            }
        }
    }
}
