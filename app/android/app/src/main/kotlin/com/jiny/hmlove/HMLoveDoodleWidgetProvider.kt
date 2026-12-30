package com.jiny.hmlove

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/// 디버그 빌드에서만 출력. release 에서는 logcat 노이즈 / 정보 노출 둘 다 방지.
private inline fun devLogW(tag: String, msg: String) {
    if (BuildConfig.DEBUG) Log.w(tag, msg)
}

private inline fun devLogI(tag: String, msg: String) {
    if (BuildConfig.DEBUG) Log.i(tag, msg)
}

/**
 * 2x2 그림 위젯 — 상대방이 보낸 마지막 그림을 표시.
 *
 * 데이터 흐름:
 *  1) 캐시된 SharedPreferences 의 doodleImageUrl 로 즉시 1차 렌더 (오프라인/즉답)
 *  2) 백그라운드 스레드에서 /api/doodle/latest 호출 → 새 URL/이미지 받아오기
 *  3) prefs 갱신 + 이미지 다운로드 + 위젯 재렌더
 *
 * Dart background isolate 에서는 home_widget plugin method channel 이 동작하지 않아
 * authToken/apiBaseUrl 을 못 읽는다. Kotlin 은 동일 프로세스의 SharedPreferences 에
 * 직접 접근 가능하므로 여기서 fetch 하는 게 가장 robust.
 */
class HMLoveDoodleWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val TAG = "HMLoveDoodle"

        // Fetch 실패 시 cooldown — 토큰 만료/네트워크 장애 같은 영구 실패에서
        // 30분 주기 update 마다 폭주하지 않도록.
        private const val FETCH_FAIL_COOLDOWN_MS = 15 * 60 * 1000L
        private const val PREF_KEY_FETCH_FAIL = "doodleFetchFail"

        // 성공 후 짧은 cooldown — 한 번의 푸시로 broadcast 가 연달아 fire 돼도
        // 같은 latest 를 반복 fetch 하지 않도록. 길게 두면 5분 안에 온 두 번째
        // 그림이 위젯에 안 뜨므로 중복 방지용으로만 짧게 유지한다.
        private const val FETCH_SUCCESS_COOLDOWN_MS = 15 * 1000L
        private const val PREF_KEY_FETCH_SUCCESS = "doodleFetchSuccess"

        // AppWidgetProvider 는 broadcast 마다 새 인스턴스로 생성되므로, executor 를
        // 인스턴스에 두면 update 사이클마다 non-daemon 스레드가 누수된다.
        // 프로세스 전역 단일 executor 로 공유해 누수를 방지.
        private val ioExecutor by lazy { Executors.newSingleThreadExecutor() }
    }

    private fun isOnFetchCooldown(prefs: android.content.SharedPreferences): Boolean {
        val now = System.currentTimeMillis()
        val lastFail = prefs.getLong(PREF_KEY_FETCH_FAIL, 0L)
        if (lastFail != 0L && now - lastFail < FETCH_FAIL_COOLDOWN_MS) return true
        val lastSuccess = prefs.getLong(PREF_KEY_FETCH_SUCCESS, 0L)
        if (lastSuccess != 0L && now - lastSuccess < FETCH_SUCCESS_COOLDOWN_MS) return true
        return false
    }

    /// 위젯 탭 → 앱의 /doodle 라우트로 이동. 단순 launcher intent 가 아니라
    /// HomeWidgetLaunchIntent 로 URI 를 같이 넘겨야 main.dart 의 widgetClicked
    /// 스트림이 받아서 _widgetUriToRoute → /doodle 로 보낸다.
    private fun launchAppIntent(context: Context): PendingIntent {
        return HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("hmlove://doodle"),
        )
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val isConnected = widgetHasSession(prefs)

        // 1) 일단 캐시된 URL 로 즉시 렌더 (없으면 empty)
        for (appWidgetId in appWidgetIds) {
            if (!isConnected) {
                val views =
                    buildNotConnectedWidgetViews(context, prefs, launchAppIntent(context))
                appWidgetManager.updateAppWidget(appWidgetId, views)
                continue
            }
            renderFromCache(context, appWidgetManager, appWidgetId, prefs)
        }

        if (!isConnected) return

        // 2) 백그라운드에서 latest fetch (cooldown 적용)
        if (isOnFetchCooldown(prefs)) return
        ioExecutor.execute {
            fetchLatestAndRefresh(context, appWidgetManager, appWidgetIds, prefs)
        }
    }

    /// prefs 의 doodleImageUrl + 디스크 캐시로 위젯 한 번 그림.
    private fun renderFromCache(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        prefs: android.content.SharedPreferences,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_doodle)
        views.setOnClickPendingIntent(R.id.widget_doodle_root, launchAppIntent(context))
        runCatching {
            applyWidgetPhoto(context, views, prefs, appWidgetManager.getAppWidgetOptions(appWidgetId), small = true)
            WidgetStyle(context, prefs).circle(views, R.id.orb_partner, WidgetStyle(context, prefs).you)
            views.setImageViewResource(
                R.id.mood_partner_face,
                moodFaceResFor(prefs.getString("partnerMoodKey", null), prefs.getString("partnerMoodEmoji", null))
            )
        }

        val imageUrl = prefs.getString("doodleImageUrl", null)
        if (imageUrl.isNullOrEmpty()) {
            showEmpty(views)
        } else {
            val cached = cacheFileFor(context, imageUrl)
            if (cached.exists() && cached.length() > 0) {
                if (showImage(views, cached)) showCaption(views, prefs)
            } else {
                showEmpty(views)
            }
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    /// 서버에서 latest doodle 받아 prefs/캐시 업데이트하고 위젯 재렌더.
    /// Dart BG isolate 가 token/baseUrl 을 못 받아도 여기서 직접 읽고 호출함.
    private fun fetchLatestAndRefresh(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        prefs: android.content.SharedPreferences,
    ) {
        var token = prefs.getString("authToken", "") ?: ""
        // 방어적으로 trailing slash 제거 — apiBaseUrl 이 / 로 끝나면 //doodle/latest 가 됨.
        val baseUrl = (prefs.getString("apiBaseUrl", "") ?: "").trimEnd('/')
        if (token.isEmpty() || baseUrl.isEmpty()) {
            devLogW(TAG,"fetchLatest: missing token/baseUrl in prefs — skipping")
            return
        }

        var latest = fetchDoodleLatest("$baseUrl/doodle/latest", token)
        // 401 등으로 실패하면 한 번 refresh 시도 후 재시도. 앱 안 열어도 위젯이 stale
        // 안 되도록 — Dart 측 Dio interceptor 와 동등한 self-refresh.
        if (latest == null) {
            val newToken = WidgetTokenRefresher.refresh(prefs)
            if (newToken != null) {
                token = newToken
                latest = fetchDoodleLatest("$baseUrl/doodle/latest", token)
            }
        }
        if (latest == null) {
            devLogW(TAG,"fetchLatest: failed or no doodle")
            // 실패 stamp → cooldown 발동
            prefs.edit()
                .putLong(PREF_KEY_FETCH_FAIL, System.currentTimeMillis())
                .apply()
            return
        }

        val (imageUrl, createdAt, senderName) = latest
        devLogI(TAG,"fetchLatest: imageUrl=$imageUrl @ $createdAt")

        // prefs 갱신 + 성공 timestamp + fail stamp 해제
        prefs.edit()
            .putString("doodleImageUrl", imageUrl)
            .putString("doodleReceivedAt", createdAt)
            .putString("doodleSenderName", senderName)
            .putLong(PREF_KEY_FETCH_SUCCESS, System.currentTimeMillis())
            .remove(PREF_KEY_FETCH_FAIL)
            .apply()

        if (imageUrl.isNullOrEmpty()) {
            // 받은 그림 없음 — empty 상태로 재렌더
            for (id in appWidgetIds) renderFromCache(context, appWidgetManager, id, prefs)
            return
        }

        // 이미지 캐시 확인/다운로드
        val cached = cacheFileFor(context, imageUrl)
        if (!cached.exists() || cached.length() == 0L) {
            // 토큰은 API 와 같은 호스트일 때만 보낸다(이미지가 다른 도메인이면 토큰이 새지 않게).
            val ok = downloadToCache(
                imageUrl,
                cached,
                if (isSameHost(imageUrl, baseUrl)) token else null,
            )
            if (!ok) {
                devLogW(TAG,"fetchLatest: image download failed for $imageUrl")
            }
        }

        // 위젯 재렌더
        for (id in appWidgetIds) {
            renderFromCache(context, appWidgetManager, id, prefs)
        }
    }

    /// /doodle/latest 호출 → (imageUrl, createdAt, senderName) Triple 반환 또는 null.
    private fun fetchDoodleLatest(
        urlString: String,
        token: String,
    ): Triple<String?, String?, String?>? {
        return try {
            val url = URL(urlString)
            val conn = (url.openConnection() as HttpURLConnection).apply {
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Accept", "application/json")
                connectTimeout = 10_000
                readTimeout = 15_000
            }
            try {
                if (conn.responseCode !in 200..299) {
                    devLogW(TAG,"fetchDoodleLatest: HTTP ${conn.responseCode}")
                    return null
                }
                val body = conn.inputStream.bufferedReader().use { it.readText() }
                val root = JSONObject(body)
                if (root.isNull("doodle")) {
                    // 받은 그림 자체가 없음
                    return Triple(null, null, null)
                }
                val doodle = root.getJSONObject("doodle")
                val imageUrl = doodle.optString("imageUrl").ifEmpty { null }
                val createdAt = doodle.optString("createdAt").ifEmpty { null }
                val sender = doodle.optJSONObject("sender")
                val senderName = sender?.optString("nickname")?.ifEmpty { null }
                Triple(imageUrl, createdAt, senderName)
            } finally {
                conn.disconnect()
            }
        } catch (e: Throwable) {
            devLogW(TAG,"fetchDoodleLatest error: ${e.message}")
            null
        }
    }

    private fun showEmpty(views: RemoteViews) {
        views.setViewVisibility(R.id.widget_doodle_image, View.GONE)
        views.setViewVisibility(R.id.widget_doodle_empty, View.VISIBLE)
        views.setViewVisibility(R.id.widget_doodle_caption, View.GONE)
    }

    /// 폴라로이드 하단 캡션: "{보낸 사람}의 그림" + MM/dd. 값이 없으면 숨김.
    private fun showCaption(views: RemoteViews, prefs: android.content.SharedPreferences) {
        val sender = prefs.getString("doodleSenderName", null)
        val receivedAt = prefs.getString("doodleReceivedAt", null)
        val dateText = formatReceivedDate(receivedAt)
        if (sender.isNullOrEmpty() && dateText.isEmpty()) return
        views.setTextViewText(
            R.id.widget_doodle_sender,
            if (sender.isNullOrEmpty()) "받은 그림" else "${sender}의 그림"
        )
        views.setTextViewText(R.id.widget_doodle_date, dateText)
        views.setViewVisibility(R.id.widget_doodle_caption, View.VISIBLE)
    }

    private fun formatReceivedDate(iso: String?): String {
        if (iso.isNullOrEmpty()) return ""
        return try {
            val zoned = java.time.OffsetDateTime.parse(iso)
                .atZoneSameInstant(java.time.ZoneId.systemDefault())
            "%02d/%02d".format(zoned.monthValue, zoned.dayOfMonth)
        } catch (_: Throwable) {
            if (iso.length >= 10 && iso[4] == '-' && iso[7] == '-') {
                "${iso.substring(5, 7)}/${iso.substring(8, 10)}"
            } else {
                ""
            }
        }
    }

    private fun showImage(views: RemoteViews, file: File): Boolean {
        // RemoteViews IPC 한도(~1MB)를 피하려고 적절히 다운샘플링.
        val sizeOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        try {
            BitmapFactory.decodeFile(file.absolutePath, sizeOpts)
        } catch (_: Throwable) {
            showEmpty(views)
            return false
        }
        val target = 512
        var sample = 1
        while (sizeOpts.outWidth / (sample * 2) >= target &&
            sizeOpts.outHeight / (sample * 2) >= target
        ) {
            sample *= 2
        }
        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = android.graphics.Bitmap.Config.RGB_565
        }
        val bitmap = try {
            BitmapFactory.decodeFile(file.absolutePath, decodeOpts)
        } catch (_: Throwable) {
            null
        }

        if (bitmap == null) {
            showEmpty(views)
            return false
        }

        views.setImageViewBitmap(R.id.widget_doodle_image, bitmap)
        views.setViewVisibility(R.id.widget_doodle_image, View.VISIBLE)
        views.setViewVisibility(R.id.widget_doodle_empty, View.GONE)
        return true
    }

    private fun cacheFileFor(context: Context, urlString: String): File {
        val dir = File(context.cacheDir, "doodle").also { it.mkdirs() }
        val name = urlString.hashCode().toString() + ".png"
        return File(dir, name)
    }

    private fun isSameHost(a: String, b: String): Boolean = try {
        URL(a).host == URL(b).host
    } catch (_: Throwable) {
        false
    }

    private fun downloadToCache(urlString: String, target: File, token: String?): Boolean {
        return try {
            val url = URL(urlString)
            val conn = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = 10_000
                readTimeout = 15_000
                if (!token.isNullOrEmpty()) {
                    setRequestProperty("Authorization", "Bearer $token")
                }
            }
            try {
                if (conn.responseCode in 200..299) {
                    conn.inputStream.use { input ->
                        target.outputStream().use { output -> input.copyTo(output) }
                    }
                    true
                } else {
                    false
                }
            } finally {
                conn.disconnect()
            }
        } catch (_: Throwable) {
            false
        }
    }
}
