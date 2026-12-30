package com.jiny.hmlove

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // 뒤로 가기에서 앱을 끄지 않고 백그라운드로 보낸다.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hmlove/app")
            .setMethodCallHandler { call, result ->
                if (call.method == "moveToBack") {
                    moveTaskToBack(true)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return

            // 기본 채널 (소리 있음)
            val defaultChannel = NotificationChannel(
                "default",
                "기본 알림",
                NotificationManager.IMPORTANCE_HIGH
            )
            manager.createNotificationChannel(defaultChannel)

            // 무음 채널
            val silentChannel = NotificationChannel(
                "silent",
                "무음 알림",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                setSound(null, null)
                enableVibration(false)
            }
            manager.createNotificationChannel(silentChannel)

            // 콕 채널 (두근두근 진동)
            val pokeChannel = NotificationChannel(
                "poke",
                "콕 알림",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 120, 80, 120, 80, 260)
            }
            manager.createNotificationChannel(pokeChannel)
        }
    }
}
