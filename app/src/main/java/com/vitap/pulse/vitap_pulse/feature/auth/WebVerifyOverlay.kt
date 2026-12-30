package com.vitap.pulse.vitap_pulse.feature.auth

import android.annotation.SuppressLint
import android.graphics.Bitmap
import android.net.http.SslError
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.vtop.VtopCookies
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.delay
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import org.json.JSONObject

private const val VTOP_START_URL = "https://vtop.vitap.ac.in/vtop/open/page"
private const val VTOP_ORIGIN_URL = "https://vtop.vitap.ac.in"

private const val READ_SIGNED_IN_FIELDS_JS = """
(function() {
  try {
    var csrfEl = document.querySelector('input[name="_csrf"]');
    var idEl = document.querySelector('input[name="authorizedIDX"]');
    var csrf = (csrfEl && csrfEl.value) ? csrfEl.value : (typeof csrfValue === 'string' ? csrfValue : '');
    var reg = (idEl && idEl.value) ? idEl.value : (typeof id === 'string' ? id : '');
    csrf = (csrf || '').trim();
    reg = (reg || '').trim().toUpperCase();
    if (!csrf || !reg) return '';
    return JSON.stringify({ csrf: csrf, reg: reg });
  } catch (e) {
    return '';
  }
})();
"""

@Serializable
private data class PersistedVtopSessionPayload(
    val username: String,
    @SerialName("saved_at_epoch_ms") val savedAtEpochMs: Long,
    val cookies: String? = null,
    @SerialName("csrf_token") val csrfToken: String? = null,
    @SerialName("registration_number") val registrationNumber: String? = null,
    @SerialName("logged_in_at") val loggedInAt: Long? = null,
)

internal fun buildPersistedSessionJson(
    registrationNumber: String,
    csrfToken: String,
    cookies: String,
    nowEpochMs: Long = System.currentTimeMillis(),
): String {
    val cleanReg = registrationNumber.trim().uppercase()
    val payload = PersistedVtopSessionPayload(
        username = cleanReg,
        savedAtEpochMs = nowEpochMs,
        cookies = cookies.trim().takeIf { it.isNotEmpty() },
        csrfToken = csrfToken.trim().takeIf { it.isNotEmpty() },
        registrationNumber = cleanReg.takeIf { it.isNotEmpty() },
        loggedInAt = nowEpochMs / 1000L,
    )
    return Json.encodeToString(payload)
}

internal fun mergeVtopCookieHeaders(vararg headers: String?): String {
    val map = linkedMapOf<String, String>()
    for (raw in headers) {
        if (raw.isNullOrBlank()) continue
        raw.split(";").forEach { part ->
            val idx = part.indexOf('=')
            if (idx > 0) {
                val name = part.substring(0, idx).trim()
                val value = part.substring(idx + 1).trim()
                if (name.isNotEmpty()) map[name] = value
            }
        }
    }
    return map.entries.joinToString("; ") { "${it.key}=${it.value}" }
}

@Composable
fun WebVerifyOverlay(
    repo: PulseRepository,
) {
    val challenge by repo.vtop.webVerifyChallenge.collectAsState()
    val active = challenge ?: return

    VtopBrowserLoginDialog(
        title = "Verify you are human",
        subtitle = active.message.ifBlank {
            "Complete Cloudflare check and sign in to VTOP below. Closes automatically once signed in."
        },
        onDismiss = { repo.vtop.cancelWebVerification() },
        onAuthenticated = { _, sessionJson ->
            repo.vtop.completeWebVerification(sessionJson)
        },
    )
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun VtopBrowserLoginDialog(
    title: String,
    subtitle: String,
    onDismiss: () -> Unit,
    onAuthenticated: (regNo: String, sessionJson: String) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    var progress by remember { mutableIntStateOf(0) }
    var isLoading by remember { mutableStateOf(true) }
    var statusError by remember { mutableStateOf<String?>(null) }
    var completed by remember { mutableStateOf(false) }
    var webViewRef by remember { mutableStateOf<WebView?>(null) }

    fun inspectSignedInSession(view: WebView?, manualTrigger: Boolean = false) {
        val activeView = view ?: return
        if (completed) return
        activeView.evaluateJavascript(READ_SIGNED_IN_FIELDS_JS) { rawResult ->
            if (completed) return@evaluateJavascript
            val decoded = runCatching {
                val cleaned = rawResult
                    ?.trim()
                    ?.removeSurrounding("\"")
                    ?.replace("\\\"", "\"")
                    ?.replace("\\\\", "\\")
                    .orEmpty()
                if (cleaned.isBlank() || cleaned == "null") null else JSONObject(cleaned)
            }.getOrNull()

            val csrf = decoded?.optString("csrf").orEmpty().trim()
            val reg = decoded?.optString("reg").orEmpty().trim().uppercase()
            if (csrf.isNotEmpty() && reg.isNotEmpty()) {
                val cm = CookieManager.getInstance()
                cm.flush()
                VtopCookies.syncFromWebView(VTOP_ORIGIN_URL)
                val cookieHeader = mergeVtopCookieHeaders(
                    cm.getCookie(VTOP_ORIGIN_URL),
                    cm.getCookie("$VTOP_ORIGIN_URL/vtop"),
                    cm.getCookie("$VTOP_ORIGIN_URL/vtop/content"),
                    VtopCookies.cookie(VTOP_ORIGIN_URL),
                )
                if (cookieHeader.isNotBlank()) {
                    completed = true
                    val sessionJson = buildPersistedSessionJson(
                        registrationNumber = reg,
                        csrfToken = csrf,
                        cookies = cookieHeader,
                    )
                    onAuthenticated(reg, sessionJson)
                } else if (manualTrigger) {
                    statusError = "Signed-in session detected, but cookies weren't ready yet. Tap Use Session again."
                }
            } else if (manualTrigger) {
                statusError = "Not signed into VTOP home yet. Finish Cloudflare check, login, and OTP first."
            }
        }
    }

    LaunchedEffect(completed) {
        while (!completed) {
            delay(1500L)
            val currentUrl = webViewRef?.url.orEmpty()
            if (currentUrl.contains("vitap.ac.in", ignoreCase = true) &&
                !currentUrl.contains("/login", ignoreCase = true)
            ) {
                inspectSignedInSession(webViewRef, manualTrigger = false)
            }
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            webViewRef?.apply {
                stopLoading()
                destroy()
            }
            webViewRef = null
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false,
        ),
    ) {
        Surface(
            color = colors.background,
            contentColor = colors.onSurface,
            modifier = Modifier.fillMaxSize(),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 12.dp),
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(40.dp)
                            .clip(theme.shapes.iconContainer)
                            .background(colors.primaryContainer),
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.VerifiedUser,
                            contentDescription = null,
                            tint = colors.onPrimaryContainer,
                            modifier = Modifier.size(20.dp),
                        )
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = if (theme.style == DesignStyle.NOTHING_OS) "// HUMAN CHECK" else "VTOP BROWSER",
                            style = MaterialTheme.typography.labelSmall.copy(
                                fontFamily = theme.typography.monoFont,
                                letterSpacing = theme.typography.overlineTracking,
                            ),
                            color = if (theme.style == DesignStyle.NOTHING_OS) colors.danger else colors.primary,
                        )
                        Text(
                            text = title,
                            style = MaterialTheme.typography.titleMedium.copy(
                                fontFamily = theme.typography.displayFont,
                                fontWeight = FontWeight.Bold,
                            ),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                    FilledTonalButton(
                        onClick = { inspectSignedInSession(webViewRef, manualTrigger = true) },
                        shape = theme.shapes.button,
                        modifier = Modifier.height(36.dp),
                    ) {
                        Icon(Icons.Rounded.Check, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("Done", style = MaterialTheme.typography.labelMedium)
                    }
                    Spacer(Modifier.width(6.dp))
                    RoundedIconButton(
                        icon = Icons.Rounded.Refresh,
                        contentDescription = "Reload VTOP",
                        onClick = {
                            statusError = null
                            webViewRef?.reload()
                        },
                    )
                    Spacer(Modifier.width(6.dp))
                    RoundedIconButton(
                        icon = Icons.Rounded.Close,
                        contentDescription = "Close",
                        onClick = onDismiss,
                    )
                }

                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = colors.onSurfaceVariant,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .padding(bottom = 8.dp),
                )

                if (isLoading) {
                    if (progress in 1..99) {
                        LinearProgressIndicator(
                            progress = { progress / 100f },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    } else {
                        LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                    }
                }

                statusError?.let { msg ->
                    Surface(
                        color = colors.dangerContainer,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(
                            text = msg,
                            style = MaterialTheme.typography.bodySmall,
                            color = colors.onDangerContainer,
                            modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                        )
                    }
                }

                AndroidView(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(1f),
                    factory = { context ->
                        WebView(context).apply {
                            layoutParams = ViewGroup.LayoutParams(
                                ViewGroup.LayoutParams.MATCH_PARENT,
                                ViewGroup.LayoutParams.MATCH_PARENT,
                            )
                            val cm = CookieManager.getInstance()
                            cm.setAcceptCookie(true)
                            cm.setAcceptThirdPartyCookies(this, true)

                            settings.apply {
                                javaScriptEnabled = true
                                domStorageEnabled = true
                                useWideViewPort = true
                                loadWithOverviewMode = true
                                builtInZoomControls = true
                                displayZoomControls = false
                                cacheMode = WebSettings.LOAD_DEFAULT
                            }

                            webChromeClient = object : WebChromeClient() {
                                override fun onProgressChanged(view: WebView?, newProgress: Int) {
                                    progress = newProgress
                                    isLoading = newProgress < 100
                                }
                            }

                            webViewClient = object : WebViewClient() {
                                override fun shouldOverrideUrlLoading(
                                    view: WebView?,
                                    request: WebResourceRequest?,
                                ): Boolean = false

                                override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                                    isLoading = true
                                    statusError = null
                                }

                                override fun onPageFinished(view: WebView?, url: String?) {
                                    isLoading = false
                                    if (!url.isNullOrBlank() && url.contains("vitap.ac.in", ignoreCase = true)) {
                                        VtopCookies.syncFromWebView(url)
                                        inspectSignedInSession(view, manualTrigger = false)
                                    }
                                }

                                override fun onReceivedError(
                                    view: WebView?,
                                    request: WebResourceRequest?,
                                    error: WebResourceError?,
                                ) {
                                    if (request?.isForMainFrame == true) {
                                        statusError = "Could not load VTOP (${error?.description ?: "network error"})."
                                    }
                                }

                                override fun onReceivedSslError(
                                    view: WebView?,
                                    handler: SslErrorHandler?,
                                    error: SslError?,
                                ) {
                                    handler?.cancel()
                                    statusError = "TLS verification failed on VTOP connection."
                                }
                            }

                            webViewRef = this
                            VtopCookies.syncToWebView(VTOP_ORIGIN_URL)
                            loadUrl(VTOP_START_URL)
                        }
                    },
                )
            }
        }
    }
}
