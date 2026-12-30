package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import androidx.compose.runtime.Immutable
import com.vitap.pulse.vitap_pulse.core.storage.SecurePreferences
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.io.IOException

@Immutable
data class VtopOtpChallenge(
    val id: Long,
    val message: String,
    val issuedAtEpochSec: Long,
    val round: Int = 0,
    val forceExpired: Boolean = false,
)

@Immutable
data class VtopWebVerifyChallenge(
    val id: Long,
    val username: String,
    val message: String,
)

class VtopSessionService(
    private val appContext: Context,
    private val prefs: SecurePreferences = SecurePreferences(appContext),
) {

    private val loginMutex = Mutex()

    @Volatile
    private var activeUsername: String? = null

    @Volatile
    private var sessionCreatedAtMs: Long = 0L

    @Volatile
    private var otpDeferred: CompletableDeferred<Unit>? = null

    @Volatile
    private var webVerifyDeferred: CompletableDeferred<String>? = null

    private val _otpChallenge = MutableStateFlow<VtopOtpChallenge?>(null)
    val otpChallenge: StateFlow<VtopOtpChallenge?> = _otpChallenge.asStateFlow()

    private val _webVerifyChallenge = MutableStateFlow<VtopWebVerifyChallenge?>(null)
    val webVerifyChallenge: StateFlow<VtopWebVerifyChallenge?> = _webVerifyChallenge.asStateFlow()

    private val _otpRequired = MutableStateFlow(false)
    val otpRequired: StateFlow<Boolean> = _otpRequired.asStateFlow()

    private val _isAuthenticated = MutableStateFlow(false)
    val isAuthenticated: StateFlow<Boolean> = _isAuthenticated.asStateFlow()

    private fun isSessionNearExpiry(): Boolean {
        if (sessionCreatedAtMs == 0L) return true
        return System.currentTimeMillis() - sessionCreatedAtMs >= SESSION_REFRESH_THRESHOLD_MS
    }

    private fun persistRustSession() {
        runCatching {
            VtopCookies.flush()
            val exported = RustVtopBridge.nativeExportSession()
            val env = RustVtopBridge.json.decodeFromString(
                RustBridgeEnvelope.serializer(kotlinx.serialization.json.JsonElement.serializer()),
                exported,
            )
            if (env.ok && env.data != null) {
                prefs.saveVtopSession(env.data.toString())
            }
        }
    }

    suspend fun ensureAuthenticated(username: String, password: String) = loginMutex.withLock {
        val normUser = username.trim().uppercase()
        if (_isAuthenticated.value &&
            activeUsername.equals(normUser, ignoreCase = true) &&
            !isSessionNearExpiry()
        ) {
            return@withLock
        }

        // Try restoring persisted Rust session first to avoid unnecessary re-logins & OTP prompts.
        val savedSession = prefs.getVtopSession()
        if (!savedSession.isNullOrBlank()) {
            val restored = runCatching {
                val raw = withContext(Dispatchers.IO) {
                    RustVtopBridge.nativeRestoreSession(normUser, password, savedSession)
                }
                RustVtopBridge.decodeOrThrow<Boolean>(raw)
            }.getOrDefault(false)
            if (restored) {
                activeUsername = normUser
                sessionCreatedAtMs = System.currentTimeMillis()
                _isAuthenticated.value = true
                return@withLock
            }
        }

        try {
            val raw = withContext(Dispatchers.IO) {
                RustVtopBridge.init(appContext)
                RustVtopBridge.nativeLogin(normUser, password)
            }
            RustVtopBridge.decodeOrThrow<Boolean>(raw)
            activeUsername = normUser
            sessionCreatedAtMs = System.currentTimeMillis()
            _isAuthenticated.value = true
            persistRustSession()
        } catch (otpEx: VtopLoginOtpRequiredException) {
            val cleanMessage = otpEx.message
                ?.removePrefix("Verification code required:")
                ?.trim()
                ?.takeIf { it.isNotEmpty() }
                ?: DEFAULT_OTP_MESSAGE
            val deferred = CompletableDeferred<Unit>()
            otpDeferred = deferred
            _otpChallenge.value = VtopOtpChallenge(
                id = System.nanoTime(),
                message = cleanMessage,
                issuedAtEpochSec = System.currentTimeMillis() / 1000L,
            )
            _otpRequired.value = true
            try {
                deferred.await()
                activeUsername = normUser
            } finally {
                _otpChallenge.value = null
                _otpRequired.value = false
                otpDeferred = null
            }
        } catch (verifyEx: VtopHumanVerificationRequiredException) {
            val deferred = CompletableDeferred<String>()
            webVerifyDeferred = deferred
            _webVerifyChallenge.value = VtopWebVerifyChallenge(
                id = System.nanoTime(),
                username = normUser,
                message = verifyEx.message ?: "Complete human verification and sign in on VTOP.",
            )
            val sessionJson = try {
                deferred.await()
            } finally {
                _webVerifyChallenge.value = null
                webVerifyDeferred = null
            }
            val restoreRaw = withContext(Dispatchers.IO) {
                RustVtopBridge.nativeRestoreSession(normUser, password, sessionJson)
            }
            RustVtopBridge.decodeOrThrow<Boolean>(restoreRaw)
            prefs.saveVtopSession(sessionJson)
            activeUsername = normUser
            sessionCreatedAtMs = System.currentTimeMillis()
            _isAuthenticated.value = true
        }
    }

    suspend fun adoptBrowserSession(username: String, password: String, sessionJson: String) =
        loginMutex.withLock {
            val normUser = username.trim().uppercase()
            val safePass = password.ifBlank { "browser-session" }
            val restoreRaw = withContext(Dispatchers.IO) {
                RustVtopBridge.nativeRestoreSession(normUser, safePass, sessionJson)
            }
            RustVtopBridge.decodeOrThrow<Boolean>(restoreRaw)
            prefs.saveVtopSession(sessionJson)
            activeUsername = normUser
            sessionCreatedAtMs = System.currentTimeMillis()
            _isAuthenticated.value = true
        }

    fun completeWebVerification(sessionJson: String) {
        _webVerifyChallenge.value = null
        webVerifyDeferred?.complete(sessionJson)
        webVerifyDeferred = null
    }

    fun cancelWebVerification() {
        _webVerifyChallenge.value = null
        webVerifyDeferred?.completeExceptionally(
            VtopAuthenticationException("Human verification cancelled."),
        )
        webVerifyDeferred = null
    }

    suspend fun submitLoginOtp(otpCode: String) {
        val cleaned = filterOtpInput(otpCode)
        if (!isOtpCodeValid(cleaned)) {
            throw VtopAuthenticationException("Enter a valid verification code (4 to 64 characters).")
        }
        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeSubmitOtp(cleaned)
        }
        try {
            RustVtopBridge.decodeOrThrow<Boolean>(raw)
        } catch (expired: VtopOtpExpiredException) {
            _otpChallenge.update { it?.copy(forceExpired = true) }
            throw expired
        }
        sessionCreatedAtMs = System.currentTimeMillis()
        _otpChallenge.value = null
        _otpRequired.value = false
        _isAuthenticated.value = true
        persistRustSession()
        otpDeferred?.complete(Unit)
        otpDeferred = null
    }

    suspend fun resendLoginOtp(): Long {
        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeResendOtp()
        }
        val issuedAt = RustVtopBridge.decodeOrThrow<Long>(raw)
        _otpChallenge.update { cur ->
            cur?.copy(
                issuedAtEpochSec = issuedAt.takeIf { it > 0L } ?: (System.currentTimeMillis() / 1000L),
                round = cur.round + 1,
                forceExpired = false,
                message = RESENT_OTP_MESSAGE,
            )
        }
        return issuedAt
    }

    fun cancelOtp() {
        _otpChallenge.value = null
        _otpRequired.value = false
        otpDeferred?.completeExceptionally(VtopAuthenticationException("OTP verification cancelled."))
        otpDeferred = null
        reset()
    }

    fun reset() {
        RustVtopBridge.nativeReset()
        VtopCookies.clear()
        activeUsername = null
        sessionCreatedAtMs = 0L
        _isAuthenticated.value = false
        _otpChallenge.value = null
        _otpRequired.value = false
        _webVerifyChallenge.value = null
    }

    suspend fun <T> executeRust(
        username: String,
        password: String,
        block: suspend () -> T,
    ): T {
        var lastError: Throwable? = null
        for (attempt in 0..2) {
            try {
                ensureAuthenticated(username, password)
                return block()
            } catch (e: VtopSessionExpiredException) {
                lastError = e
                prefs.clearVtopSession()
                if (!_otpRequired.value) reset()
                delay(400)
            } catch (e: VtopNetworkException) {
                lastError = e
                delay(500)
            } catch (e: IOException) {
                lastError = VtopNetworkException(e.message ?: "Network error")
                delay(500)
            }
        }
        throw lastError ?: VtopNetworkException("Failed to communicate with VTOP.")
    }

    suspend inline fun <reified R> fetchRustPage(
        page: String,
        semesterId: String = "",
        arg1: String = "",
        arg2: String = "",
    ): R {
        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeFetchPage(page, semesterId, arg1, arg2)
        }
        return RustVtopBridge.decodeOrThrow(raw)
    }

    suspend fun <T> executeKotlinFallback(
        username: String,
        password: String,
        block: suspend (VtopClient) -> T,
    ): T {
        val cookieHeader = RustVtopBridge.nativeCookieHeader()
        if (cookieHeader.isBlank()) throw VtopSessionExpiredException("No active VTOP session.")
        val fallbackClient = VtopClient(appContext, username, password)
        fallbackClient.adoptRustSession(cookieHeader, username)
        return block(fallbackClient)
    }

    companion object {
        private const val SESSION_REFRESH_THRESHOLD_MS = 14L * 60L * 1000L
        const val OTP_LIFETIME_SECS = 180
        const val OTP_MIN_LEN = 4
        const val OTP_MAX_LEN = 64
        const val DEFAULT_OTP_MESSAGE = "VTOP sent a verification code to your registered email."
        const val RESENT_OTP_MESSAGE = "VTOP sent a new code to your registered email."

        fun filterOtpInput(raw: String): String =
            raw.filter { it.code in 0x21..0x7E }.take(OTP_MAX_LEN)

        fun isOtpCodeValid(code: String): Boolean {
            val cleaned = filterOtpInput(code)
            return cleaned.length in OTP_MIN_LEN..OTP_MAX_LEN
        }
    }
}
