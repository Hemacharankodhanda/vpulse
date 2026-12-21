package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.io.IOException

class VtopSessionService(private val appContext: Context) {

    private val loginMutex = Mutex()

    @Volatile
    private var client: VtopClient? = null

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

    suspend fun login(username: String, password: String): VtopClient = loginMutex.withLock {
        val current = client
        if (current != null &&
            current.isAuthenticated &&
            current.username.equals(username.trim(), ignoreCase = true) &&
            !isSessionNearExpiry()
        ) {
            return@withLock current
        }

        val nextClient = VtopClient(appContext, username, password)
        client = nextClient
        try {
            nextClient.login()
            sessionCreatedAtMs = System.currentTimeMillis()
            _isAuthenticated.value = true
            return@withLock nextClient
        } catch (_: VtopLoginOtpRequiredException) {
            val deferred = CompletableDeferred<Unit>()
            otpDeferred = deferred
            _otpRequired.value = true
            deferred.await()
            return@withLock nextClient
        }
    }

    suspend fun submitLoginOtp(otpCode: String) {
        val c = client ?: throw VtopAuthenticationException("No pending VTOP login.")
        c.verifyLoginOtp(otpCode)
        sessionCreatedAtMs = System.currentTimeMillis()
        _otpRequired.value = false
        _isAuthenticated.value = true
        otpDeferred?.complete(Unit)
        otpDeferred = null
    }

    suspend fun resendLoginOtp() {
        client?.resendLoginOtp()
    }

    fun cancelOtp() {
        _otpRequired.value = false
        otpDeferred?.completeExceptionally(VtopAuthenticationException("OTP verification cancelled."))
        otpDeferred = null
        reset()
    }

    fun reset() {
        client?.reset()
        client = null
        sessionCreatedAtMs = 0L
        _isAuthenticated.value = false
        _otpRequired.value = false
    }

    suspend fun <T> execute(
        username: String,
        password: String,
        block: suspend (VtopClient) -> T,
    ): T {
        var lastError: Throwable? = null
        for (attempt in 0..2) {
            try {
                val activeClient = login(username, password)
                return block(activeClient)
            } catch (e: VtopSessionExpiredException) {
                lastError = e
                if (!_otpRequired.value) reset()
                delay(400)
            } catch (e: IOException) {
                lastError = VtopNetworkException(e.message ?: "Network error")
                delay(500)
            }
        }
        throw lastError ?: VtopNetworkException("Failed to communicate with VTOP.")
    }

    companion object {
        private const val SESSION_REFRESH_THRESHOLD_MS = 14L * 60L * 1000L
    }
}
