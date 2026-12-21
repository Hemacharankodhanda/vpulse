package com.vitap.pulse.vitap_pulse

import android.app.Application

class VitapPulseApp : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
    }
}
