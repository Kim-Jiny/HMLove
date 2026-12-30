package com.jiny.hmlove

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.text.SpannableString
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import android.graphics.Color
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit

internal fun widgetHasSession(prefs: SharedPreferences): Boolean {
    if (prefs.getBoolean("isConnected", false)) return true
    val authToken = prefs.getString("authToken", "") ?: ""
    val myName = prefs.getString("myName", "") ?: ""
    val partnerName = prefs.getString("partnerName", "") ?: ""
    val startDate = prefs.getString("startDate", "") ?: ""
    return authToken.isNotEmpty() ||
        myName.isNotEmpty() ||
        partnerName.isNotEmpty() ||
        startDate.isNotEmpty()
}

internal fun widgetSettingsPendingIntent(context: Context): PendingIntent {
    val intent = Intent(context, CalendarWidgetSettingsActivity::class.java).apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    return PendingIntent.getActivity(
        context, 10, intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
}

internal fun selectedWidgetTheme(prefs: SharedPreferences): CalendarWidgetThemeOption {
    val bgArgb = prefs.getInt(
        CalendarWidgetSettingsActivity.PREF_KEY_BG_ARGB,
        0xFFFFFFFF.toInt()
    )
    val savedThemeId = prefs.getString(CalendarWidgetSettingsActivity.PREF_KEY_THEME_ID, null)
    if (!savedThemeId.isNullOrEmpty()) {
        return CalendarWidgetSettingsActivity.themeFor(savedThemeId)
    }
    val bgRgb = (bgArgb and 0x00FFFFFF) or 0xFF000000.toInt()
    return CalendarWidgetSettingsActivity.THEMES.minByOrNull {
        val dr = Color.red(bgRgb) - Color.red(it.bgRgb)
        val dg = Color.green(bgRgb) - Color.green(it.bgRgb)
        val db = Color.blue(bgRgb) - Color.blue(it.bgRgb)
        dr * dr + dg * dg + db * db
    } ?: CalendarWidgetSettingsActivity.THEMES.first()
}

internal fun isDefaultWidgetTheme(theme: CalendarWidgetThemeOption): Boolean =
    theme.id == CalendarWidgetSettingsActivity.THEMES.first().id

private val LEGACY_MOOD_EMOJI_TO_KEY = mapOf(
    "\uD83D\uDE0A" to "happy",
    "\uD83E\uDD70" to "love",
    "\uD83E\uDD29" to "excited",
    "\uD83D\uDE4F" to "grateful",
    "\uD83D\uDE0C" to "peaceful",
    "\uD83D\uDE0E" to "proud",
    "\uD83E\uDD7A" to "missing",
    "\uD83D\uDE10" to "bored",
    "\uD83D\uDE22" to "sad",
    "\uD83D\uDE24" to "angry",
    "\uD83D\uDE34" to "tired",
    "\uD83D\uDE29" to "stressed"
)

/** 기분 키(우선) 또는 레거시 이모지 → 얼굴 벡터 드로어블. 없으면 neutral. */
internal fun moodFaceResFor(moodKey: String?, legacyEmoji: String?): Int {
    var key = moodKey?.trim().orEmpty()
    if (key.isEmpty()) {
        val emoji = legacyEmoji?.replace("\uFE0F", "")?.trim().orEmpty()
        key = LEGACY_MOOD_EMOJI_TO_KEY[emoji] ?: ""
    }
    return when (key) {
        "happy" -> R.drawable.mood_face_happy
        "love" -> R.drawable.mood_face_love
        "excited" -> R.drawable.mood_face_excited
        "grateful" -> R.drawable.mood_face_grateful
        "peaceful" -> R.drawable.mood_face_peaceful
        "proud" -> R.drawable.mood_face_proud
        "missing" -> R.drawable.mood_face_missing
        "bored" -> R.drawable.mood_face_bored
        "sad" -> R.drawable.mood_face_sad
        "angry" -> R.drawable.mood_face_angry
        "tired" -> R.drawable.mood_face_tired
        "stressed" -> R.drawable.mood_face_stressed
        else -> R.drawable.mood_face_neutral
    }
}

internal fun buildNotConnectedWidgetViews(
    context: Context,
    prefs: SharedPreferences,
    launchIntent: PendingIntent
): RemoteViews {
    val views = RemoteViews(context.packageName, R.layout.widget_not_connected)
    views.setOnClickPendingIntent(R.id.widget_root, launchIntent)

    runCatching {
        val style = WidgetStyle(context, prefs)
        style.card(views)
        style.circle(views, R.id.mark_me, style.me, 230)
        style.circle(views, R.id.mark_you, style.you, 210)
        style.text(views, R.id.widget_not_connected_title, style.textPrimary)
        style.text(views, R.id.widget_not_connected_message, style.textSecondary)
    }

    return views
}

/** 두 원(기분 얼굴)과 일수·다음 기념일. 두 크기의 위젯이 함께 쓴다. */
internal fun applyCoupleContent(
    context: Context,
    views: RemoteViews,
    prefs: SharedPreferences
) {
    val style = WidgetStyle(context, prefs)
    val startDate = prefs.getString("startDate", "") ?: ""
    val parsed = parseStartDate(startDate)
    val daysTogether = if (parsed != null) {
        ChronoUnit.DAYS.between(parsed, LocalDate.now()) + 1
    } else {
        prefs.getSafeLong("daysTogether", 0)
    }

    val anniversary = if (parsed != null) calcNextAnniversary(parsed) else null
    val name = anniversary?.first ?: prefs.getString("nextAnniversaryName", null)
    val daysLeft = anniversary?.second ?: if (prefs.contains("nextAnniversaryDaysLeft")) {
        prefs.getSafeLong("nextAnniversaryDaysLeft", 0)
    } else null

    style.circle(views, R.id.orb_my, style.me)
    style.circle(views, R.id.orb_partner, style.you)
    views.setImageViewResource(
        R.id.mood_my_face,
        moodFaceResFor(prefs.getString("myMoodKey", null), prefs.getString("myMoodEmoji", null))
    )
    views.setImageViewResource(
        R.id.mood_partner_face,
        moodFaceResFor(prefs.getString("partnerMoodKey", null), prefs.getString("partnerMoodEmoji", null))
    )

    views.setTextViewText(R.id.days_together, "${daysTogether}일")

    if (name != null && daysLeft != null) {
        views.setTextViewText(R.id.next_anniversary, "${name}까지 D-$daysLeft")
    } else {
        views.setTextViewText(R.id.next_anniversary, if (startDate.isEmpty()) "" else "${startDate}부터")
    }
}

class HMLoveWidgetProvider : AppWidgetProvider() {
    private fun launchAppIntent(context: Context): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        return PendingIntent.getActivity(
            context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun buildMediumWidgetViews(
        context: Context,
        prefs: SharedPreferences
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_couple)

        views.setOnClickPendingIntent(R.id.widget_root, launchAppIntent(context))
        views.setOnClickPendingIntent(R.id.widget_poke_btn, PokeReceiver.pendingIntent(context))

        runCatching { applyCoupleContent(context, views, prefs) }

        runCatching {
            val myName = prefs.getString("myName", "나") ?: "나"
            val partnerName = prefs.getString("partnerName", "상대방") ?: "상대방"
            views.setTextViewText(R.id.couple_names, "$myName · $partnerName")
            views.setTextViewText(R.id.today_schedule, prefs.getString("todaySchedule", "") ?: "")

            val sent = PokeReceiver.isCoolingDown(context)
            val poke = SpannableString(if (sent) "✓ 보냈어요" else "♥ 보고 싶어")
            poke.setSpan(
                ForegroundColorSpan(WidgetStyle(context, prefs).you.light),
                0, 1, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
            )
            views.setTextViewText(R.id.widget_poke_btn, poke)
            views.setInt(
                R.id.widget_poke_btn, "setBackgroundResource",
                if (sent) R.drawable.widget_poke_sent_bg else R.drawable.widget_white_pill
            )
        }

        return views
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        // 크기가 바뀌면(폴더블을 펼치는 경우 포함) 사진을 다시 자른다.
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            val prefs = HomeWidgetPlugin.getData(context)
            val isConnected = widgetHasSession(prefs)

            if (!isConnected) {
                val views = buildNotConnectedWidgetViews(context, prefs, launchAppIntent(context))
                appWidgetManager.updateAppWidget(appWidgetId, views)
                continue
            }

            val views = buildMediumWidgetViews(context, prefs)
            runCatching {
                applyWidgetPhoto(context, views, prefs, appWidgetManager.getAppWidgetOptions(appWidgetId))
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}

fun SharedPreferences.getSafeLong(key: String, defaultValue: Long): Long {
    return try {
        getLong(key, defaultValue)
    } catch (e: ClassCastException) {
        try {
            getInt(key, defaultValue.toInt()).toLong()
        } catch (e2: ClassCastException) {
            getString(key, null)?.toLongOrNull() ?: defaultValue
        }
    }
}

fun parseStartDate(dateStr: String): LocalDate? {
    return try {
        LocalDate.parse(dateStr, DateTimeFormatter.ofPattern("yyyy.MM.dd"))
    } catch (e: Exception) {
        null
    }
}

fun calcNextAnniversary(startDate: LocalDate): Pair<String, Long>? {
    val today = LocalDate.now()
    val milestones = listOf(100, 200, 300, 365, 500, 700, 730, 1000, 1095, 1461)
    for (days in milestones) {
        val date = startDate.plusDays((days - 1).toLong())
        if (date.isAfter(today)) {
            val daysLeft = ChronoUnit.DAYS.between(today, date)
            return Pair("${days}일", daysLeft)
        }
    }
    // Fall back to annual anniversary
    var year = today.year - startDate.year
    val thisYearAnniv = startDate.withYear(today.year)
    if (!thisYearAnniv.isAfter(today)) year++
    val nextAnniv = startDate.withYear(startDate.year + year)
    val daysLeft = ChronoUnit.DAYS.between(today, nextAnniv)
    return Pair("${year}주년", daysLeft)
}
