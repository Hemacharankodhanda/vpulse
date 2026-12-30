package com.vitap.pulse.vitap_pulse

import android.content.Context
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.storage.DownloadsRepository
import com.vitap.pulse.vitap_pulse.core.storage.SecurePreferences
import com.vitap.pulse.vitap_pulse.core.vtop.RustVtopBridge
import com.vitap.pulse.vitap_pulse.core.vtop.VtopSessionService

class AppContainer(context: Context) {
    val appContext: Context = context.applicationContext.also {
        RustVtopBridge.init(it)
    }
    val prefs: SecurePreferences by lazy { SecurePreferences(appContext) }
    val vtopSession: VtopSessionService by lazy { VtopSessionService(appContext) }
    val downloads: DownloadsRepository by lazy { DownloadsRepository(appContext) }
    val repository: PulseRepository by lazy {
        PulseRepository(
            appContext = appContext,
            prefs = prefs,
            vtop = vtopSession,
            downloads = downloads,
        )
    }
}
