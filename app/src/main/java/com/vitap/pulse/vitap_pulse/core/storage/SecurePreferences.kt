package com.vitap.pulse.vitap_pulse.core.storage

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import com.vitap.pulse.vitap_pulse.core.model.CampusHubData
import com.vitap.pulse.vitap_pulse.core.model.DashboardData
import com.vitap.pulse.vitap_pulse.core.model.SemesterInfo
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

class SecurePreferences(context: Context) {

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    private val prefs: SharedPreferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private val securePrefs: SharedPreferences by lazy {
        runCatching {
            val masterKey = MasterKey.Builder(context)
                .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
                .build()
            EncryptedSharedPreferences.create(
                context,
                SECURE_PREFS_NAME,
                masterKey,
                EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
            )
        }.getOrElse {
            prefs
        }
    }

    fun saveCredentials(username: String, password: String) {
        securePrefs.edit()
            .putString(KEY_USERNAME, username.trim().uppercase())
            .putString(KEY_PASSWORD, password)
            .apply()
    }

    fun getCredentials(): Pair<String, String>? {
        val u = securePrefs.getString(KEY_USERNAME, null)?.trim()
        val p = securePrefs.getString(KEY_PASSWORD, null)
        return if (!u.isNullOrEmpty() && !p.isNullOrEmpty()) u to p else null
    }

    fun saveVtopSession(sessionJson: String) {
        securePrefs.edit().putString(KEY_VTOP_SESSION, sessionJson).apply()
    }

    fun getVtopSession(): String? = securePrefs.getString(KEY_VTOP_SESSION, null)

    fun clearVtopSession() {
        securePrefs.edit().remove(KEY_VTOP_SESSION).apply()
    }

    fun clearAll() {
        securePrefs.edit().clear().apply()
        prefs.edit().clear().apply()
    }

    fun saveSelectedSemester(sem: SemesterInfo) {
        prefs.edit().putString(KEY_SELECTED_SEMESTER, json.encodeToString(sem)).apply()
    }

    fun getSelectedSemester(): SemesterInfo? {
        val raw = prefs.getString(KEY_SELECTED_SEMESTER, null) ?: return null
        return runCatching { json.decodeFromString<SemesterInfo>(raw) }.getOrNull()
    }

    fun saveSemesters(list: List<SemesterInfo>) {
        prefs.edit().putString(KEY_SEMESTERS, json.encodeToString(list)).apply()
    }

    fun getSemesters(): List<SemesterInfo> {
        val raw = prefs.getString(KEY_SEMESTERS, null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<SemesterInfo>>(raw) }.getOrDefault(emptyList())
    }

    fun saveDashboardCache(semesterId: String, data: DashboardData) {
        prefs.edit().putString("${KEY_DASHBOARD_PREFIX}_$semesterId", json.encodeToString(data)).apply()
    }

    fun getDashboardCache(semesterId: String): DashboardData? {
        val raw = prefs.getString("${KEY_DASHBOARD_PREFIX}_$semesterId", null) ?: return null
        return runCatching { json.decodeFromString<DashboardData>(raw) }.getOrNull()
    }

    fun saveCampusCache(semesterId: String, data: CampusHubData) {
        prefs.edit().putString("${KEY_CAMPUS_PREFIX}_$semesterId", json.encodeToString(data)).apply()
    }

    fun getCampusCache(semesterId: String): CampusHubData? {
        val raw = prefs.getString("${KEY_CAMPUS_PREFIX}_$semesterId", null) ?: return null
        return runCatching { json.decodeFromString<CampusHubData>(raw) }.getOrNull()
    }

    fun setLastCalendarSyncMs(ms: Long) {
        prefs.edit().putLong(KEY_LAST_CALENDAR_SYNC_MS, ms).apply()
    }

    fun getLastCalendarSyncMs(): Long = prefs.getLong(KEY_LAST_CALENDAR_SYNC_MS, 0L)

    fun setDarkThemeMode(mode: Int) {
        prefs.edit().putInt(KEY_THEME_MODE, mode).apply()
    }

    /** 0 = System, 1 = Dark, 2 = Light */
    fun getDarkThemeMode(): Int = prefs.getInt(KEY_THEME_MODE, 1)

    fun setDesignStyle(style: Int) {
        prefs.edit().putInt(KEY_DESIGN_STYLE, style).apply()
    }

    /** 0 = Material 3, 1 = One UI, 2 = Nothing OS */
    fun getDesignStyle(): Int = prefs.getInt(KEY_DESIGN_STYLE, 0)

    fun setColorPalette(palette: Int) {
        prefs.edit().putInt(KEY_COLOR_PALETTE, palette).apply()
    }

    /** 0 = Dynamic/Default, 1 = Cobalt, 2 = Emerald, 3 = Amethyst, 4 = Sunset, 5 = Crimson */
    fun getColorPalette(): Int = prefs.getInt(KEY_COLOR_PALETTE, 0)

    companion object {
        private const val PREFS_NAME = "vitap_pulse_prefs"
        private const val SECURE_PREFS_NAME = "vitap_pulse_secure_prefs"
        private const val KEY_USERNAME = "vtop_username"
        private const val KEY_PASSWORD = "vtop_password"
        private const val KEY_VTOP_SESSION = "vtop_rust_session"
        private const val KEY_SELECTED_SEMESTER = "selected_semester"
        private const val KEY_SEMESTERS = "cached_semesters"
        private const val KEY_DASHBOARD_PREFIX = "dashboard_cache"
        private const val KEY_CAMPUS_PREFIX = "campus_cache"
        private const val KEY_LAST_CALENDAR_SYNC_MS = "last_calendar_sync_ms"
        private const val KEY_THEME_MODE = "theme_mode"
        private const val KEY_DESIGN_STYLE = "design_style"
        private const val KEY_COLOR_PALETTE = "color_palette"
    }
}
