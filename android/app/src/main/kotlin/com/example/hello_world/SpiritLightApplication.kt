package com.example.hello_world

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build

class SpiritLightApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "calendar_events",
                "Събития от календара",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Напомняния за предстоящи събития от духовния календар."
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
}
