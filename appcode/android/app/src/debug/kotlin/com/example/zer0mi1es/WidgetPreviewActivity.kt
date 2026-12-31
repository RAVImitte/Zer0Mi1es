package com.example.zer0mi1es

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextClock
import androidx.annotation.RequiresApi
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * adb shell am start -n com.example.zer0mi1es/.WidgetPreviewActivity --es send "Hug|sent"
 *
 * Uses its own made-up data and never sends anything.
 */
class WidgetPreviewActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val folder = File(cacheDir, "widget_preview").apply { mkdirs() }
        for ((name, id) in listOf(
            "partner_happy" to R.drawable.sample_partner_happy,
            "partner_asleep" to R.drawable.sample_partner_asleep,
            "me" to R.drawable.sample_me,
            "hug" to R.drawable.sample_hug,
        )) {
            resources.openRawResource(id).use { from ->
                File(folder, "$name.png").outputStream().use { from.copyTo(it) }
            }
        }
        // Runs the real background code once. It only reads.
        if (intent.getBooleanExtra("refresh", false)) WidgetWorker.refresh(this)
        val now = System.currentTimeMillis()
        fun day(add: Int) = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            .apply { timeZone = TimeZone.getTimeZone("UTC") }
            .format(Date(now + add * 86_400_000L))
        val data = getSharedPreferences("widget_preview", MODE_PRIVATE)
        data.edit().clear()
            .putString("w_state", intent.getStringExtra("state") ?: "ready")
            .putString("w_name", intent.getStringExtra("name") ?: "Mira")
            .putString("w_zone", intent.getStringExtra("zone") ?: "America/New_York")
            .putString("w_mood", "Happy")
            .putString("w_face", "happy")
            .putString("w_asleep_until", if (intent.getBooleanExtra("asleep", false)) "${now + 60_000}" else "0")
            .putString("w_my_mood", intent.getStringExtra("mood") ?: "Excited")
            .putString("w_visit", if (intent.getBooleanExtra("visit", true)) day(23) else "")
            .putString("w_day", day(0))
            .putString("w_question", "Your turn")
            .putString("w_photo", "Waiting")
            .putString("w_art", folder.path)
            .putString("w_send", intent.getStringExtra("send")?.let { "$it|$now" } ?: "")
            .commit()

        val density = resources.displayMetrics.density
        fun px(dp: Int) = (dp * density).toInt()
        val page = FrameLayout(this).apply { setBackgroundColor(Color.rgb(120, 134, 150)) }
        val views = WidgetViews(this, data)
        fun put(x: Int, y: Int, w: Int, h: Int, kind: WidgetViews.Kind) {
            val holder = FrameLayout(this).apply { clipChildren = true }
            holder.addView((if (kind == WidgetViews.Kind.LARGE && data.getString("w_state", "") != "ready")
                views.build(Bundle()) else views.kind(kind)).apply(this, holder))
            // The home screen rounds the corners. This page has to do it itself.
            holder.findViewById<View>(android.R.id.background)?.clipToOutline = true
            page.addView(holder, FrameLayout.LayoutParams(px(w), px(h)).apply {
                leftMargin = px(x)
                topMargin = px(y)
            })
        }
        put(20, 50, 328, 168, WidgetViews.Kind.WIDE_TALL)
        put(370, 50, 328, 110, WidgetViews.Kind.WIDE)
        put(20, 236, 328, 262, WidgetViews.Kind.LARGE)
        put(370, 180, 154, 168, WidgetViews.Kind.SMALL_TALL)
        put(544, 180, 120, 110, WidgetViews.Kind.SMALL)
        put(370, 366, 328, 300, WidgetViews.Kind.LARGE)
        put(20, 516, 270, 150, WidgetViews.Kind.WIDE_TALL)
        // Also saved as a picture, so it can be checked with the screen off:
        // adb exec-out run-as com.example.zer0mi1es cat files/widget_preview.png
        val w = px(718)
        val h = px(686)
        page.measure(
            View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY),
        )
        page.layout(0, 0, w, h)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) startClocks(page)
        page.background = null
        val picture = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        page.draw(Canvas(picture))
        File(filesDir, "widget_preview.png").outputStream().use {
            picture.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
        page.setBackgroundColor(Color.rgb(120, 134, 150))
        setContentView(page)
    }

    /** A clock stays blank until it is on screen, unless told. */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun startClocks(view: View) {
        if (view is TextClock) view.refreshTime()
        if (view is ViewGroup) for (i in 0 until view.childCount) startClocks(view.getChildAt(i))
    }
}
