package com.example.zer0mi1es

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import es.antonborri.home_widget.HomeWidgetPlugin

/** A tap on Kiss or Hug. Only this app can call it. */
class WidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val type = intent.getStringExtra(TYPE)?.takeIf { it == "Kiss" || it == "Hug" } ?: return
        val data = HomeWidgetPlugin.getData(context)
        // One at a time, so an impatient second tap is not a second kiss.
        if (WidgetSend.busy(data)) return
        WidgetSend.set(data, type, "sending")
        PartnerWidgetProvider.redraw(context)
        WidgetWorker.send(context, type)
    }

    companion object {
        const val TYPE = "type"
    }
}

/** What the last tap is doing, kept as "Kiss|sending|1735600000000". */
object WidgetSend {
    private const val KEY = "w_send"

    fun set(data: SharedPreferences, type: String, state: String) {
        data.edit().putString(KEY, "$type|$state|${System.currentTimeMillis()}").commit()
    }

    fun clear(data: SharedPreferences) {
        data.edit().putString(KEY, "").commit()
    }

    fun busy(data: SharedPreferences): Boolean {
        val now = System.currentTimeMillis()
        return listOf("Kiss", "Hug").any { state(data, it, now) == "sending" }
    }

    /** Old news is no news, so a widget that missed an update never lies. */
    fun state(data: SharedPreferences, type: String, now: Long): String? {
        val parts = data.getString(KEY, null).orEmpty().split("|")
        if (parts.size != 3 || parts[0] != type) return null
        val age = now - (parts[2].toLongOrNull() ?: return null)
        val lasts = when (parts[1]) {
            "sending" -> 60_000L
            "sent" -> 20_000L
            else -> 10 * 60_000L
        }
        return parts[1].takeIf { age in 0..lasts }
    }
}
