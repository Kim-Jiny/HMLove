package com.jiny.hmlove

import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.widget.RemoteViews

/** 라이트/다크 한 쌍. 앱에서 화면 모드를 고정했으면 두 값이 같다. */
data class Tone(val light: Int, val night: Int) {
    fun alpha(a: Int) = Tone(withAlpha(light, a), withAlpha(night, a))
}

private fun withAlpha(color: Int, alpha: Int): Int =
    (alpha.coerceIn(0, 255) shl 24) or (color and 0x00FFFFFF)

/**
 * 위젯 색. 기본 테마는 앱에서 고른 두 사람의 색과 화면 모드를 따르고,
 * 위젯 설정에서 다른 테마를 고르면 그 테마 색을 쓴다(사람의 색은 유지).
 */
class WidgetStyle(context: Context, prefs: SharedPreferences) {
    private val systemNight = (context.resources.configuration.uiMode and
        Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    private val mode = prefs.getString("widgetThemeMode", "system")
    private val theme = selectedWidgetTheme(prefs)
    private val themed = !isDefaultWidgetTheme(theme)
    private val darkTheme = themed && Color.luminance(theme.bgRgb) < 0.4f

    private fun parse(hex: String?, fallback: String): Int =
        runCatching { Color.parseColor("#" + (hex ?: fallback)) }
            .getOrElse { Color.parseColor("#$fallback") }

    private fun tone(light: Int, night: Int): Tone = when {
        themed -> if (darkTheme) Tone(night, night) else Tone(light, light)
        mode == "light" -> Tone(light, light)
        mode == "dark" -> Tone(night, night)
        else -> Tone(light, night)
    }

    private fun person(prefs: SharedPreferences, name: String, light: String, dark: String) = tone(
        parse(prefs.getString("widget${name}Light", null), light),
        parse(prefs.getString("widget${name}Dark", null), dark)
    )

    private fun fixed(color: Int) = Tone(color, color)

    val me = person(prefs, "Me", "3D5FD9", "7C97FF")
    val you = person(prefs, "You", "D93F5C", "FF7F95")
    val us = person(prefs, "Us", "7B4DB0", "B58BE8")
    val holiday = tone(0xFFD32F2F.toInt(), 0xFFFF6B6B.toInt())

    val textPrimary = if (themed) fixed(theme.textPrimary) else tone(0xFF18171D.toInt(), 0xFFF3F2F6.toInt())
    val textSecondary = if (themed) fixed(theme.textSecondary) else tone(0xFF6D6B76.toInt(), 0xFFA3A1AD.toInt())
    val background = if (themed) fixed(theme.bgRgb) else tone(0xFFFFFFFF.toInt(), 0xFF17161B.toInt())
    val card = if (themed) fixed(withAlpha(theme.textPrimary, 18)) else tone(0xFFF3F3F6.toInt(), 0xFF232229.toInt())
    val onPrimary = if (themed) fixed(theme.bgRgb) else tone(0xFFFFFFFF.toInt(), 0xFF17161B.toInt())
    val primary = if (themed) fixed(theme.primary) else me
    val anniversary = if (themed) fixed(theme.primary) else us

    /** 위젯 설정의 배경 투명도. */
    private val backgroundAlpha = Color.alpha(
        prefs.getInt(CalendarWidgetSettingsActivity.PREF_KEY_BG_ARGB, 0xFFFFFFFF.toInt())
    )

    private fun pick(t: Tone) = if (systemNight) t.night else t.light

    fun text(views: RemoteViews, id: Int, t: Tone) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorInt(id, "setTextColor", t.light, t.night)
        } else {
            views.setTextColor(id, pick(t))
        }
    }

    /** 흰 원(ImageView)을 [t] 색으로. [alpha] 를 낮추면 옅은 면이 된다. */
    fun circle(views: RemoteViews, id: Int, t: Tone, alpha: Int = 255) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorInt(id, "setColorFilter", t.light, t.night)
        } else {
            views.setInt(id, "setColorFilter", pick(t))
        }
        views.setInt(id, "setImageAlpha", alpha)
    }

    /** 배경 도형의 색. Android 11 이하는 리소스의 기본색(시스템 모드)을 그대로 쓴다. */
    fun backgroundTint(views: RemoteViews, id: Int, t: Tone) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorStateList(
                id, "setBackgroundTintList",
                ColorStateList.valueOf(t.light), ColorStateList.valueOf(t.night)
            )
        }
    }

    /**
     * 면 전체를 [t] 색으로. Android 11 이하는 배경 tint 를 바꿀 수 없어 색을 직접 칠한다
     * (모서리 둥글림은 없어진다).
     */
    fun fill(views: RemoteViews, id: Int, t: Tone) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            backgroundTint(views, id, t)
        } else {
            views.setInt(id, "setBackgroundColor", pick(t))
        }
    }

    fun card(views: RemoteViews) {
        // 기본 설정이면 Android 11 이하에서도 둥근 리소스 배경이 글자색과 맞는다.
        val asResource = !themed && backgroundAlpha == 255 && mode != "light" && mode != "dark"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && asResource) {
            // 런처가 기존 뷰를 다시 쓰면 앞서 칠한 색이 남으므로 리소스로 되돌린다.
            views.setInt(R.id.widget_card, "setBackgroundResource", R.drawable.widget_card_bg)
            return
        }
        fill(views, R.id.widget_card, background.alpha(backgroundAlpha))
    }
}
