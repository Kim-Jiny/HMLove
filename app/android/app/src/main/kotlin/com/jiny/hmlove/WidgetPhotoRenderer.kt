package com.jiny.hmlove

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.os.Bundle
import android.widget.RemoteViews

/**
 * 앱이 넣어 둔 배경 사진을 위젯 크기에 맞춰 자르고 모서리를 둥글려 올린다.
 * 사진이 없으면 레이아웃의 두 색 바탕이 그대로 보인다.
 */
internal fun applyWidgetPhoto(
    context: Context,
    views: RemoteViews,
    prefs: SharedPreferences,
    options: Bundle,
    small: Boolean = false,
    /** 사진이 위젯 일부(머리)만 덮을 때의 높이. 그때는 위쪽 모서리만 둥글게. */
    headerHeightDp: Int? = null
) {
    val path = (if (small) prefs.getString("widgetPhotoSmall", null) else null)
        ?: prefs.getString("widgetPhoto", null) ?: return
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(path, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return
    val source = BitmapFactory.decodeFile(path) ?: return

    // 세로 화면 기준 크기. 런처가 알려주지 않으면 4x2 로 본다.
    val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 320
    val heightDp = headerHeightDp
        ?: options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 160

    // RemoteViews 로 보낼 수 있는 크기에는 한도가 있어 긴 변을 720px 로 제한한다.
    val scale = minOf(
        context.resources.displayMetrics.density,
        720f / maxOf(widthDp, heightDp)
    )
    val width = (widthDp * scale).toInt().coerceAtLeast(1)
    val height = (heightDp * scale).toInt().coerceAtLeast(1)

    val aspect = width.toFloat() / height
    var cropW = source.width
    var cropH = (cropW / aspect).toInt()
    if (cropH > source.height) {
        cropH = source.height
        cropW = (cropH * aspect).toInt()
    }
    // home_widget 은 Double 을 raw long bits 로 저장한다.
    val alignY = runCatching {
        java.lang.Double.longBitsToDouble(prefs.getLong("widgetPhotoAlignY", 0L)).toFloat()
    }.getOrDefault(0f).coerceIn(-1f, 1f)
    val left = (source.width - cropW) / 2
    val top = ((source.height - cropH) * (alignY + 1f) / 2f).toInt()

    val output = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(output)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    val radius = 24f * scale
    val bottom = if (headerHeightDp != null) height + radius else height.toFloat()
    canvas.drawRoundRect(RectF(0f, 0f, width.toFloat(), bottom), radius, radius, paint)
    paint.xfermode = android.graphics.PorterDuffXfermode(android.graphics.PorterDuff.Mode.SRC_IN)
    canvas.drawBitmap(
        source,
        Rect(left, top, left + cropW, top + cropH),
        Rect(0, 0, width, height),
        paint
    )
    source.recycle()
    views.setImageViewBitmap(R.id.widget_photo, output)
}
