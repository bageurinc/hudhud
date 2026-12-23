package com.gintekno.hudhud

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Data widget yang dikirim Flutter (lihat lib/core/widget/home_widget_sync.dart). */
object HudhudWidget {
    const val ACTION_REFRESH = "com.gintekno.hudhud.WIDGET_REFRESH"
    private const val PREFS = "hudhud_widget"
    private const val KEY = "payload"
    private const val PER_DAY = 5

    private val providers = listOf(
        HudhudNextWidget::class.java,
        HudhudScheduleWidget::class.java,
    )

    fun save(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY, json).apply()
        updateAll(context)
    }

    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        var nextAt = Long.MAX_VALUE
        for (cls in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isEmpty()) continue
            val schedule = cls == HudhudScheduleWidget::class.java
            val views = render(context, schedule)
            for (id in ids) manager.updateAppWidget(id, views)
            nextAt = minOf(nextAt, nextTime(context) ?: Long.MAX_VALUE)
        }
        if (nextAt != Long.MAX_VALUE) scheduleRefresh(context, nextAt)
    }

    private fun payload(context: Context): JSONObject? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null) ?: return null
        return try { JSONObject(raw) } catch (e: Exception) { null }
    }

    private fun nextIndex(times: org.json.JSONArray, now: Long): Int {
        for (i in 0 until times.length()) {
            if (times.getJSONObject(i).getLong("t") > now) return i
        }
        return -1
    }

    private fun nextTime(context: Context): Long? {
        val times = payload(context)?.optJSONArray("times") ?: return null
        val i = nextIndex(times, System.currentTimeMillis())
        return if (i < 0) null else times.getJSONObject(i).getLong("t")
    }

    /** Bangunkan widget tepat saat waktu sholat berikutnya masuk. */
    private fun scheduleRefresh(context: Context, at: Long) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, HudhudNextWidget::class.java).setAction(ACTION_REFRESH)
        val pending = PendingIntent.getBroadcast(
            context, 7, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC, at + 1000, pending)
        } catch (e: Exception) {
            // Tanpa alarm, widget tetap diperbarui tiap 30 menit oleh sistem.
        }
    }

    private fun isDark(context: Context, mode: String): Boolean = when (mode) {
        "dark" -> true
        "light" -> false
        else -> (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES
    }

    private class Palette(val dark: Boolean) {
        val sfx = if (dark) "dark" else "light"
        val ink = if (dark) 0xFFF1DFDA.toInt() else 0xFF201A18.toInt()
        val muted = if (dark) 0xFFA08C87.toInt() else 0xFF56423D.toInt()
        val accent = if (dark) 0xFFFF8A65.toInt() else 0xFF9D3E21.toInt()
        val primary = if (dark) 0xFFFF8A65.toInt() else 0xFFBD5537.toInt()
    }

    private fun drawable(context: Context, name: String): Int =
        context.resources.getIdentifier(name, "drawable", context.packageName)

    /** Maskot Hudhud mengikuti waktu hari, sama seperti Beranda. */
    private fun mascotFor(context: Context): Int {
        val hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
        val name = when (hour) {
            in 4..9 -> "morning"
            in 10..14 -> "midday"
            in 15..17 -> "dusk"
            else -> "night"
        }
        return drawable(context, "widget_mascot_$name")
    }

    private fun render(context: Context, schedule: Boolean): RemoteViews {
        val layout = if (schedule) R.layout.widget_schedule else R.layout.widget_next
        val views = RemoteViews(context.packageName, layout)

        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        if (launch != null) {
            views.setOnClickPendingIntent(
                R.id.w_root,
                PendingIntent.getActivity(
                    context, 0, launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
        }

        val data = payload(context)
        val times = data?.optJSONArray("times")
        val mode = data?.optString("mode", "system") ?: "system"
        val pal = Palette(isDark(context, mode))
        applyTheme(context, views, pal, schedule)
        views.setImageViewResource(R.id.w_mascot, mascotFor(context))

        if (data == null || times == null || times.length() == 0) {
            showEmpty(context, views, data?.optString("open") ?: "")
            return views
        }

        val now = System.currentTimeMillis()
        val idx = nextIndex(times, now)
        if (idx < 0) {
            showEmpty(context, views, data.optString("open"))
            return views
        }
        val next = times.getJSONObject(idx)
        val at = next.getLong("t")
        val hm = SimpleDateFormat("HH:mm", Locale.getDefault())

        views.setTextViewText(R.id.w_pill, "●  " + data.optString("next"))
        views.setTextViewText(R.id.w_name, next.getString("n"))
        views.setTextViewText(R.id.w_time, hm.format(Date(at)))
        views.setTextViewText(R.id.w_until, data.optString("until"))
        views.setViewVisibility(R.id.w_tile, View.VISIBLE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            views.setChronometerCountDown(R.id.w_count, true)
            views.setChronometer(R.id.w_count, SystemClock.elapsedRealtime() + (at - now), null, true)
        } else {
            views.setViewVisibility(R.id.w_tile, View.GONE)
        }

        if (schedule) {
            val group = idx / PER_DAY
            for (c in 0 until PER_DAY) {
                val pos = group * PER_DAY + c
                val item = times.getJSONObject(pos)
                val i = c + 1
                val circle = resId(context, "w_c$i")
                views.setTextViewText(resId(context, "w_n$i"), item.getString("n"))
                views.setTextViewText(resId(context, "w_t$i"), hm.format(Date(item.getLong("t"))))
                val n = resId(context, "w_n$i")
                val t = resId(context, "w_t$i")
                val tertiary = if (pal.dark) 0xFF74D8C5.toInt() else 0xFF00685B.toInt()
                val dot = if (pal.dark) 0xFF53433F.toInt() else 0xFFDDC0B9.toInt()
                when {
                    pos < idx -> { // sudah lewat: lingkaran teal bercentang
                        views.setInt(circle, "setBackgroundResource", drawable(context, "sched_done_${pal.sfx}"))
                        views.setTextViewText(circle, "✓")
                        views.setTextViewTextSize(circle, TypedValue.COMPLEX_UNIT_SP, 18f)
                        views.setTextColor(circle, 0xFFFFFFFF.toInt())
                        views.setTextColor(n, tertiary)
                        views.setTextColor(t, pal.muted)
                    }
                    pos == idx -> { // berikutnya: lingkaran terracotta
                        views.setInt(circle, "setBackgroundResource", drawable(context, "sched_next_${pal.sfx}"))
                        views.setTextViewText(circle, "●")
                        views.setTextViewTextSize(circle, TypedValue.COMPLEX_UNIT_SP, 12f)
                        views.setTextColor(circle, pal.accent)
                        views.setTextColor(n, pal.accent)
                        views.setTextColor(t, pal.accent)
                    }
                    else -> {
                        views.setInt(circle, "setBackgroundResource", drawable(context, "sched_idle_${pal.sfx}"))
                        views.setTextViewText(circle, "●")
                        views.setTextViewTextSize(circle, TypedValue.COMPLEX_UNIT_SP, 9f)
                        views.setTextColor(circle, dot)
                        views.setTextColor(n, pal.muted)
                        views.setTextColor(t, pal.muted)
                    }
                }
            }
        }
        return views
    }

    private fun showEmpty(context: Context, views: RemoteViews, open: String) {
        val text = if (open.isEmpty()) context.getString(R.string.widget_empty) else open
        views.setTextViewText(R.id.w_pill, "●  Hudhud")
        views.setTextViewText(R.id.w_name, text)
        views.setTextViewText(R.id.w_time, "")
        views.setViewVisibility(R.id.w_tile, View.GONE)
    }

    private fun resId(context: Context, name: String): Int =
        context.resources.getIdentifier(name, "id", context.packageName)

    /** Warna sesuai tema (terang/gelap/ikuti sistem), padanan token HudhudPlay. */
    private fun applyTheme(context: Context, views: RemoteViews, pal: Palette, schedule: Boolean) {
        val p = if (schedule) "sched" else "widget"
        views.setInt(R.id.w_root, "setBackgroundResource", drawable(context, "${p}_card_${pal.sfx}"))
        views.setInt(R.id.w_pill, "setBackgroundResource", drawable(context, "${p}_pill_${pal.sfx}"))
        views.setInt(R.id.w_tile, "setBackgroundResource", drawable(context, "${p}_tile_${pal.sfx}"))
        if (schedule) views.setInt(R.id.w_mascot, "setBackgroundResource", drawable(context, "sched_gold_${pal.sfx}"))
        views.setTextColor(R.id.w_pill, if (schedule && !pal.dark) 0xFF80290E.toInt() else pal.accent)
        views.setTextColor(R.id.w_count, if (schedule && !pal.dark) 0xFF9D3E21.toInt() else pal.accent)
        views.setTextColor(R.id.w_until, pal.muted)
        views.setTextColor(R.id.w_name, pal.ink)
        views.setTextColor(R.id.w_time, if (!schedule) pal.muted else if (pal.dark) pal.primary else 0xFF9D3E21.toInt())
    }
}
