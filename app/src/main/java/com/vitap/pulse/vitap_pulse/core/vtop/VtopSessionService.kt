package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import com.vitap.pulse.vitap_pulse.core.model.*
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

class VtopSessionService(private val appContext: Context) {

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

    suspend fun ensureAuthenticated(username: String, password: String) = loginMutex.withLock {
        if (_isAuthenticated.value &&
            activeUsername.equals(username.trim(), ignoreCase = true) &&
            !isSessionNearExpiry()
        ) {
            return@withLock
        }

        val raw = withContext(Dispatchers.IO) {
            RustVtopBridge.nativeLogin(username.trim().uppercase(), password)
        }
        try {
            RustVtopBridge.decodeOrThrow<Boolean>(raw)
            activeUsername = username.trim().uppercase()
            sessionCreatedAtMs = System.currentTimeMillis()
            _isAuthenticated.value = true
        } catch (_: VtopLoginOtpRequiredException) {
            val deferred = CompletableDeferred<Unit>()
            otpDeferred = deferred
            _otpRequired.value = true
            deferred.await()
            activeUsername = username.trim().uppercase()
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
        val fallbackClient = VtopClient(appContext, username, password)
        fallbackClient.login()
        return block(fallbackClient)
    }

    companion object {
        private const val SESSION_REFRESH_THRESHOLD_MS = 14L * 60L * 1000L
    }
}
