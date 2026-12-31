package com.example.zer0mi1es

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.TimeUnit

/**
 * Draws the widget from what the app last saved.
 *
 * The clocks, the skies, the days to go and "asleep" are worked out here, so
 * they stay right even when the app has not run for days.
 */
class WidgetViews(private val context: Context, private val data: SharedPreferences) {
    enum class Kind { SMALL, SMALL_TALL, WIDE, WIDE_TALL, LARGE }

    private enum class Scene(val sky: Int, val color: Int, val hills: Int, val dark: Boolean) {
        DAWN(R.drawable.widget_sky_dawn, R.color.widget_dawn, R.drawable.widget_hills_dawn, false),
        MORNING(R.drawable.widget_sky_morning, R.color.widget_morning, R.drawable.widget_hills_morning, false),
        AFTERNOON(R.drawable.widget_sky_afternoon, R.color.widget_afternoon, R.drawable.widget_hills_afternoon, false),
        EVENING(R.drawable.widget_sky_evening, R.color.widget_evening, R.drawable.widget_hills_evening, true),
        NIGHT(R.drawable.widget_sky_night, R.color.widget_night, R.drawable.widget_hills_night, true),
    }

    private val now = System.currentTimeMillis()
    private val pictures = HashMap<String, Bitmap?>()

    private fun text(key: String) = data.getString(key, null).orEmpty()

    private fun picture(name: String): Bitmap? = pictures.getOrPut(name) {
        val folder = text("w_art")
        if (folder.isEmpty()) null else BitmapFactory.decodeFile("$folder/$name.png")
    }

    fun build(options: Bundle): RemoteViews {
        if (text("w_state") != "ready") return empty()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return RemoteViews(
                mapOf(
                    SizeF(100f, 100f) to kind(Kind.SMALL),
                    SizeF(100f, 150f) to kind(Kind.SMALL_TALL),
                    SizeF(270f, 100f) to kind(Kind.WIDE),
                    SizeF(270f, 150f) to kind(Kind.WIDE_TALL),
                    SizeF(270f, 236f) to kind(Kind.LARGE),
                ),
            )
        }
        val wide = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 270) >= 270
        val tall = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 110)
        return kind(
            when {
                wide && tall >= 236 -> Kind.LARGE
                wide && tall >= 150 -> Kind.WIDE_TALL
                wide -> Kind.WIDE
                tall >= 150 -> Kind.SMALL_TALL
                else -> Kind.SMALL
            },
        )
    }

    private fun empty() = RemoteViews(context.packageName, R.layout.widget_empty).apply {
        setTextViewText(
            R.id.empty_text,
            context.getString(
                when (text("w_state")) {
                    "unpaired" -> R.string.widget_pair
                    "signed_out" -> R.string.widget_sign_in
                    else -> R.string.widget_open
                },
            ),
        )
        setOnClickPendingIntent(android.R.id.background, open(null))
    }

    fun kind(kind: Kind): RemoteViews = when (kind) {
        Kind.SMALL, Kind.SMALL_TALL -> small(tall = kind == Kind.SMALL_TALL)
        else -> wide(kind)
    }

    private fun small(tall: Boolean) =
        RemoteViews(context.packageName, R.layout.widget_small).apply {
            val state = sendState("Kiss")
            // Steps aside for the button.
            fill(R.id.left, partner(showMood = tall, aside = 40, status = state?.let { label(it) }))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setBoolean(R.id.left, "setClipToOutline", true)
            }
            setInt(
                R.id.round_kiss,
                "setBackgroundResource",
                when (state) {
                    "sent" -> R.drawable.widget_card_sent
                    "failed", "unsure" -> R.drawable.widget_card_failed
                    else -> R.drawable.widget_round
                },
            )
            setInt(R.id.round_kiss, "setImageAlpha", if (state == "sending") 90 else 255)
            setContentDescription(R.id.round_kiss, sendHint("Kiss"))
            setOnClickPendingIntent(R.id.round_kiss, send("Kiss", state))
        }

    private fun wide(kind: Kind) = RemoteViews(
        context.packageName,
        if (kind == Kind.LARGE) R.layout.widget_large else R.layout.widget_wide,
    ).apply {
        val tall = kind != Kind.WIDE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setBoolean(R.id.scene, "setClipToOutline", true)
        }
        // The short one has no room for it. Its button already says Sent.
        val sent = if (tall) listOf("Kiss", "Hug").firstOrNull { sendState(it) == "sent" } else null
        val visit = if (tall && sent == null) visitText() else null
        fill(R.id.left, me(showMood = tall, room = visit != null))
        fill(R.id.right, partner(showMood = tall, room = visit != null))
        setViewVisibility(R.id.visit, if (visit == null) View.GONE else View.VISIBLE)
        if (visit != null) {
            setTextViewText(R.id.visit, visit)
            setOnClickPendingIntent(R.id.visit, open("visit"))
        }

        setViewVisibility(R.id.sent, if (sent == null) View.GONE else View.VISIBLE)
        if (sent != null) {
            art(this, R.id.sent_art, sent)
            setTextViewText(
                R.id.sent_text,
                context.getString(R.string.widget_sent_long, context.getString(nameOf(sent))),
            )
        }

        fill(R.id.slot_kiss, sender("Kiss", tall))
        fill(R.id.slot_hug, sender("Hug", tall))
        if (kind == Kind.LARGE) {
            fill(R.id.slot_question, daily("question", R.string.widget_question, R.drawable.widget_question))
            fill(R.id.slot_photo, daily("photo", R.string.widget_photo, R.drawable.widget_photo))
        }
    }

    // People ---------------------------------------------------------------

    private fun partner(showMood: Boolean, room: Boolean = false, aside: Int = 0, status: String? = null): RemoteViews {
        val asleep = (text("w_asleep_until").toLongOrNull() ?: 0) > now
        val mood = if (asleep) "Asleep" else text("w_mood")
        val face = if (asleep) "asleep" else text("w_face").ifEmpty { "calm" }
        val zone = text("w_zone")
        return half(
            // The smallest one has only this line to say it on.
            name = status?.takeIf { !showMood } ?: text("w_name"),
            zone = zone.ifEmpty { null },
            mood = if (showMood) status ?: mood else null,
            figure = picture("partner_$face"),
            // The phone's own sky stands in when their time zone is unknown.
            scene = sceneIn(if (zone.isEmpty()) TimeZone.getDefault() else TimeZone.getTimeZone(zone)),
            showTime = zone.isNotEmpty(),
            below = if (room) 26 else 0,
            aside = aside,
            says = listOf(text("w_name"), mood).filter { it.isNotEmpty() }.joinToString(", "),
            opens = "partner",
        )
    }

    private fun me(showMood: Boolean, room: Boolean): RemoteViews {
        val you = context.getString(R.string.widget_you)
        val mood = text("w_my_mood").ifEmpty { context.getString(R.string.widget_set_mood) }
        return half(
            name = you,
            zone = null,
            mood = if (showMood) mood else null,
            figure = picture("me"),
            scene = sceneIn(TimeZone.getDefault()),
            showTime = true,
            below = if (room) 26 else 0,
            aside = 0,
            says = "$you, $mood",
            opens = "me",
        )
    }

    private fun half(
        name: String,
        zone: String?,
        mood: String?,
        figure: Bitmap?,
        scene: Scene,
        showTime: Boolean,
        below: Int,
        aside: Int,
        says: String,
        opens: String,
    ) = RemoteViews(context.packageName, R.layout.widget_half).apply {
        val ink = if (scene.dark) 0xFFFFFFFF.toInt() else context.getColor(R.color.widget_ink)
        setInt(R.id.half, "setBackgroundColor", context.getColor(scene.color))
        setImageViewResource(R.id.half_sky, scene.sky)
        setImageViewResource(R.id.half_hills, scene.hills)
        // Shrinks to fit. An ordinary hyphen would let it wrap instead.
        setTextViewText(R.id.half_name, name.replace('-', '\u2011'))
        setTextColor(R.id.half_name, ink)
        setTextColor(R.id.half_time, ink)
        setViewVisibility(R.id.half_time, if (showTime) View.VISIBLE else View.GONE)
        if (zone != null) setString(R.id.half_time, "setTimeZone", zone)
        setViewVisibility(R.id.half_mood, if (mood.isNullOrEmpty()) View.GONE else View.VISIBLE)
        setTextViewText(R.id.half_mood, mood.orEmpty())
        val size = if (mood.orEmpty().length > 8) 10f else 12f
        setTextViewTextSize(R.id.half_mood, TypedValue.COMPLEX_UNIT_SP, size)
        if (figure != null) setImageViewBitmap(R.id.half_figure, figure)
        // Keeps the person clear of the days to go and the round button.
        val density = context.resources.displayMetrics.density
        setViewPadding(R.id.half_figure, 0, 0, (aside * density).toInt(), (below * density).toInt())
        setContentDescription(R.id.half, says)
        setOnClickPendingIntent(R.id.half, open(opens))
    }

    // Cards ----------------------------------------------------------------

    /** With no room for both, it shows the drawing, and words only when there is news. */
    private fun sender(type: String, tall: Boolean): RemoteViews {
        val state = sendState(type)
        return RemoteViews(context.packageName, R.layout.widget_action).apply {
            art(this, R.id.action_art, type)
            setViewVisibility(R.id.action_art, if (tall || state == null) View.VISIBLE else View.GONE)
            setViewVisibility(R.id.action_label, if (tall || state != null) View.VISIBLE else View.GONE)
            setInt(R.id.action_art, "setImageAlpha", if (state == "sending") 110 else 255)
            setTextViewText(R.id.action_label, state?.let { label(it) } ?: context.getString(nameOf(type)))
            setInt(
                R.id.action,
                "setBackgroundResource",
                when (state) {
                    "sent" -> R.drawable.widget_card_sent
                    "failed", "unsure" -> R.drawable.widget_card_failed
                    else -> R.drawable.widget_card
                },
            )
            setContentDescription(
                R.id.action,
                listOfNotNull(state?.let { label(it) }, sendHint(type)).joinToString(". "),
            )
            setOnClickPendingIntent(R.id.action, send(type, state))
        }
    }

    private fun daily(what: String, name: Int, picture: Int): RemoteViews {
        // A new day starts for both at midnight UTC. Until the app has looked,
        // the one sure thing is that you have not added yours.
        val status = if (text("w_day") == sharedDay()) text("w_$what") else yourTurn
        return RemoteViews(context.packageName, R.layout.widget_action).apply {
            setImageViewResource(R.id.action_art, picture)
            setTextViewText(R.id.action_label, context.getString(name))
            setTextViewText(R.id.action_status, status)
            setViewVisibility(R.id.action_status, View.VISIBLE)
            setInt(
                R.id.action,
                "setBackgroundResource",
                when (status) {
                    yourTurn -> R.drawable.widget_card_turn
                    "Unlock it" -> R.drawable.widget_card_locked
                    "Waiting" -> R.drawable.widget_card_waiting
                    "Open it" -> R.drawable.widget_card_ready
                    "Done" -> R.drawable.widget_card_sent
                    else -> R.drawable.widget_card
                },
            )
            val ink = if (status == "Unlock it") Color.WHITE else context.getColor(R.color.widget_ink)
            setTextColor(R.id.action_label, ink)
            setTextColor(R.id.action_status, ink)
            setContentDescription(R.id.action, "${context.getString(name)}, $status")
            setOnClickPendingIntent(R.id.action, open(what))
        }
    }

    private val yourTurn get() = context.getString(R.string.widget_your_turn)

    private fun art(views: RemoteViews, id: Int, type: String) {
        val hug = if (type == "Hug") picture("hug") else null
        when {
            hug != null -> views.setImageViewBitmap(id, hug)
            type == "Hug" -> views.setImageViewResource(id, R.drawable.widget_hug)
            else -> views.setImageViewResource(id, R.drawable.widget_kiss)
        }
    }

    private fun nameOf(type: String) = if (type == "Hug") R.string.widget_hug else R.string.widget_kiss

    private fun label(state: String) = context.getString(
        when (state) {
            "sending" -> R.string.widget_sending
            "sent" -> R.string.widget_sent
            "unsure" -> R.string.widget_check
            else -> R.string.widget_not_sent
        },
    )

    private fun sendHint(type: String) = context.getString(
        R.string.widget_send_hint,
        context.getString(nameOf(type)).lowercase(),
        text("w_name"),
    )

    private fun sendState(type: String): String? = WidgetSend.state(data, type, now)

    // Taps -----------------------------------------------------------------

    private fun open(what: String?): PendingIntent = HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        what?.let { Uri.parse("zeromiles://widget/$it") },
    )

    private fun send(type: String, state: String?): PendingIntent {
        // It may have gone. Sending again could send it twice, so look first.
        if (state == "unsure") return open(null)
        return PendingIntent.getBroadcast(
            context,
            type.hashCode(),
            Intent(context, WidgetActionReceiver::class.java).putExtra(WidgetActionReceiver.TYPE, type),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    // Time -----------------------------------------------------------------

    /** The same hours as sceneForHour in partner_scene.dart. */
    private fun sceneIn(zone: TimeZone): Scene =
        when (Calendar.getInstance(zone).apply { timeInMillis = now }.get(Calendar.HOUR_OF_DAY)) {
            in 5..7 -> Scene.DAWN
            in 8..11 -> Scene.MORNING
            in 12..16 -> Scene.AFTERNOON
            in 17..20 -> Scene.EVENING
            else -> Scene.NIGHT
        }

    private fun day(zone: TimeZone): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = zone }.format(Date(now))

    private fun sharedDay() = day(TimeZone.getTimeZone("UTC"))

    private fun visitText(): String? {
        val parse = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        val visit = runCatching { parse.parse(text("w_visit")) }.getOrNull() ?: return null
        val today = parse.parse(day(TimeZone.getDefault())) ?: return null
        val days = TimeUnit.MILLISECONDS.toDays(visit.time - today.time).toInt()
        return when {
            days < 0 -> null
            days == 0 -> context.getString(R.string.widget_meet_today)
            else -> context.resources.getQuantityString(R.plurals.widget_days, days, days)
        }
    }

    private fun RemoteViews.fill(slot: Int, views: RemoteViews) {
        // Older phones reuse what is there, so it would pile up.
        removeAllViews(slot)
        addView(slot, views)
    }
}
