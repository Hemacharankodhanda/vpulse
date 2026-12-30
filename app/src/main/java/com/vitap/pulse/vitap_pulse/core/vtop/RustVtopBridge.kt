package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.serializer

object RustVtopBridge {
    @Volatile
    private var initialized = false

    init {
        System.loadLibrary("vpulse_rust")
    }

    val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
    }

    fun init(context: Context) {
        if (initialized) return
        synchronized(this) {
            if (initialized) return
            VtopCookies.init(context.filesDir)
            val caPem = runCatching { nativeIntermediateCaPem() }.getOrDefault("")
            AndroidPlatformHttp.init(context.applicationContext, caPem)
            nativeInit(AndroidPlatformHttp)
            initialized = true
        }
    }

    @JvmStatic external fun nativeInit(host: Any)
    @JvmStatic external fun nativeIntermediateCaPem(): String
    @JvmStatic external fun nativeLogin(username: String, password: String): String
    @JvmStatic external fun nativeRestoreSession(username: String, password: String, sessionJson: String): String
    @JvmStatic external fun nativeExportSession(): String
    @JvmStatic external fun nativeSubmitOtp(otpCode: String): String
    @JvmStatic external fun nativeResendOtp(): String
    @JvmStatic external fun nativeReset()
    @JvmStatic external fun nativeCookieHeader(): String
    @JvmStatic external fun nativeFetchPage(page: String, semesterId: String, arg1: String, arg2: String): String
    @JvmStatic external fun nativeApplyWeekendOuting(
        place: String,
        purpose: String,
        dateStr: String,
        timeSlot: String,
        contact: String,
    ): String

    @JvmStatic external fun nativeApplyGeneralOuting(
        place: String,
        purpose: String,
        outDate: String,
        outHr: Byte,
        outMin: Byte,
        inDate: String,
        inHr: Byte,
        inMin: Byte,
    ): String

    @JvmStatic external fun nativeDownloadCourseFile(path: String): ByteArray
    @JvmStatic external fun nativeDownloadCoursePlan(semesterId: String, classId: String): ByteArray
    @JvmStatic external fun nativeDownloadOutingPass(kind: String, passId: String): ByteArray

    suspend inline fun <reified T> decodeOrThrow(raw: String): T = withContext(Dispatchers.Default) {
        val env = json.decodeFromString(RustBridgeEnvelope.serializer(serializer<T>()), raw)
        if (env.ok && env.data != null) return@withContext env.data
        val msg = env.error ?: "Unknown Rust VTOP error"
        when (env.errorKind) {
            "OTP_REQUIRED" -> throw VtopLoginOtpRequiredException(msg)
            "INVALID_CREDENTIALS" -> throw VtopInvalidCredentialsException(msg)
            "SESSION_EXPIRED" -> throw VtopSessionExpiredException(msg)
            "OTP_EXPIRED" -> throw VtopOtpExpiredException(msg)
            "NETWORK" -> throw VtopNetworkException(msg)
            else -> {
                val lower = msg.lowercase()
                if (lower.contains("captcha") ||
                    lower.contains("human") ||
                    lower.contains("cloudflare") ||
                    lower.contains("sign-in page didn't load")
                ) {
                    throw VtopHumanVerificationRequiredException(msg)
                }
                throw VtopAuthenticationException(msg)
            }
        }
    }
}
