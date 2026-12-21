package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import com.vitap.pulse.vitap_pulse.core.model.*
import com.vitap.pulse.vitap_pulse.core.storage.SecurePreferences
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.io.IOException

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

        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeLogin(normUser, password)
        }
        try {
            RustVtopBridge.decodeOrThrow<Boolean>(raw)
            activeUsername = normUser
            sessionCreatedAtMs = System.currentTimeMillis()
            _isAuthenticated.value = true
            persistRustSession()
        } catch (_: VtopLoginOtpRequiredException) {
            val deferred = CompletableDeferred<Unit>()
            otpDeferred = deferred
            _otpRequired.value = true
            deferred.await()
            activeUsername = normUser
        }
    }

    suspend fun submitLoginOtp(otpCode: String) {
        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeSubmitOtp(otpCode.trim())
        }
        RustVtopBridge.decodeOrThrow<Boolean>(raw)
        sessionCreatedAtMs = System.currentTimeMillis()
        _otpRequired.value = false
        _isAuthenticated.value = true
        persistRustSession()
        otpDeferred?.complete(Unit)
        otpDeferred = null
    }

    suspend fun resendLoginOtp() {
        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeResendOtp()
        }
        RustVtopBridge.decodeOrThrow<Long>(raw)
    }

    fun cancelOtp() {
        _otpRequired.value = false
        otpDeferred?.completeExceptionally(VtopAuthenticationException("OTP verification cancelled."))
        otpDeferred = null
        reset()
    }

    fun reset() {
        RustVtopBridge.nativeReset()
        activeUsername = null
        sessionCreatedAtMs = 0L
        _isAuthenticated.value = false
        _otpRequired.value = false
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
    }
}
