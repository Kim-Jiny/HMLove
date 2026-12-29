package com.jiny.hmlove

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.widget.Toast
import es.antonborri.home_widget.HomeWidgetPlugin
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

/** 위젯의 하트를 누르면 앱을 열지 않고 바로 '보고싶어' 콕을 보낸다. */
class PokeReceiver : BroadcastReceiver() {

    companion object {
        private const val ACTION = "com.jiny.hmlove.ACTION_POKE"
        private const val ACTION_REFRESH = "com.jiny.hmlove.ACTION_POKE_REFRESH"
        private const val KEY_SENT_AT = "widgetPokeSentAt"
        /** 한 번 보내면 이 시간 동안은 다시 보내지 않는다. */
        const val COOLDOWN_MS = 60_000L

        fun isCoolingDown(context: Context): Boolean {
            val sentAt = HomeWidgetPlugin.getData(context).getLong(KEY_SENT_AT, 0L)
            return System.currentTimeMillis() - sentAt in 0 until COOLDOWN_MS
        }

        /** 버튼 글자를 바꾸려고 중간 위젯을 다시 그린다. */
        private fun redraw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, HMLoveWidgetProvider::class.java))
            if (ids.isNotEmpty()) HMLoveWidgetProvider().onUpdate(context, manager, ids)
        }

        /** 쿨타임이 끝나면 버튼을 되돌린다. 프로세스가 죽어도 알람이 늦게나마 되돌린다. */
        private fun scheduleRestore(context: Context) {
            Handler(Looper.getMainLooper()).postDelayed({ redraw(context) }, COOLDOWN_MS + 200)
            val intent = Intent(context, PokeReceiver::class.java).apply { action = ACTION_REFRESH }
            val pending = PendingIntent.getBroadcast(
                context, 7002, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            context.getSystemService(AlarmManager::class.java)
                ?.set(AlarmManager.RTC, System.currentTimeMillis() + COOLDOWN_MS + 500, pending)
        }

        fun pendingIntent(context: Context): PendingIntent {
            val intent = Intent(context, PokeReceiver::class.java).apply { action = ACTION }
            return PendingIntent.getBroadcast(
                context, 7001, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        if (intent.action == ACTION_REFRESH) {
            redraw(app)
            return
        }
        if (intent.action != ACTION) return
        if (isCoolingDown(app)) return
        val pending = goAsync()
        val prefs = HomeWidgetPlugin.getData(app)
        val token = prefs.getString("authToken", null)
        val base = prefs.getString("apiBaseUrl", null)
        val ui = Handler(Looper.getMainLooper())

        if (token.isNullOrEmpty() || base.isNullOrEmpty()) {
            Toast.makeText(app, "앱을 한 번 열어 로그인해 주세요", Toast.LENGTH_SHORT).show()
            pending.finish()
            return
        }

        // 누르자마자 반응: 짧은 진동과 '보냈어요' 표시. 실패하면 되돌린다.
        buzz(app, longArrayOf(0, 25))
        prefs.edit().putLong(KEY_SENT_AT, System.currentTimeMillis()).commit()
        redraw(app)

        thread {
            var message = "콕을 보내지 못했어요"
            var sent = false
            try {
                var code = post(base, token)
                // access token 은 1시간이면 만료되므로 한 번 갱신하고 다시 보낸다.
                if (code == 401 || code == 403) {
                    WidgetTokenRefresher.refresh(prefs)?.let { code = post(base, it) }
                }
                when (code) {
                    201, 200 -> {
                        sent = true
                        message = "보고싶어 콕을 보냈어요"
                        buzz(app, longArrayOf(0, 40, 60, 40))
                    }
                    429 -> message = "조금만 천천히 보내주세요"
                    400 -> message = "상대방이 연결되면 보낼 수 있어요"
                    401, 403 -> message = "앱을 한 번 열어 다시 로그인해 주세요"
                }
            } catch (_: Exception) {
            }
            ui.post {
                if (sent) {
                    scheduleRestore(app)
                } else {
                    prefs.edit().remove(KEY_SENT_AT).commit()
                    redraw(app)
                }
                Toast.makeText(app, message, Toast.LENGTH_SHORT).show()
                pending.finish()
            }
        }
    }

    /** 콕을 보내고 응답 코드를 돌려준다. */
    private fun post(base: String, token: String): Int {
        val conn = (URL("$base/poke").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 8000
            readTimeout = 8000
            doOutput = true
            setRequestProperty("Authorization", "Bearer $token")
            setRequestProperty("Content-Type", "application/json")
        }
        return try {
            conn.outputStream.use { it.write("""{"kind":"miss"}""".toByteArray()) }
            conn.responseCode
        } finally {
            conn.disconnect()
        }
    }

    @Suppress("DEPRECATION")
    private fun buzz(context: Context, pattern: LongArray) {
        runCatching {
            val v = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            v.vibrate(VibrationEffect.createWaveform(pattern, -1))
        }
    }
}
