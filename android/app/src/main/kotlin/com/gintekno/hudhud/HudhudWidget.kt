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
        applyTheme(context, views, mode, schedule)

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

        views.setTextViewText(R.id.w_title, data.optString("next"))
        views.setTextViewText(R.id.w_name, next.getString("n"))
        views.setTextViewText(R.id.w_time, hm.format(Date(at)))
        views.setTextViewText(R.id.w_loc, data.optString("location"))
        views.setViewVisibility(R.id.w_count, View.VISIBLE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            views.setChronometerCountDown(R.id.w_count, true)
            views.setChronometer(R.id.w_count, SystemClock.elapsedRealtime() + (at - now), null, true)
        } else {
            views.setViewVisibility(R.id.w_count, View.GONE)
        }

        if (schedule) {
            val group = idx / PER_DAY
            for (c in 0 until PER_DAY) {
                val item = times.getJSONObject(group * PER_DAY + c)
                val n = resId(context, "w_n${c + 1}")
                val t = resId(context, "w_t${c + 1}")
                val cell = resId(context, "w_cell${c + 1}")
                views.setTextViewText(n, item.getString("n"))
                views.setTextViewText(t, hm.format(Date(item.getLong("t"))))
                val active = group * PER_DAY + c == idx
                val dark = isDark(context, mode)
                val bg = when {
                    !active -> 0
                    mode == "system" -> R.drawable.widget_hl
                    dark -> R.drawable.widget_hl_dark
                    else -> R.drawable.widget_hl_light
                }
                views.setInt(cell, "setBackgroundResource", bg)
            }
        }
        return views
    }

    private fun showEmpty(context: Context, views: RemoteViews, open: String) {
        val text = if (open.isEmpty()) context.getString(R.string.widget_empty) else open
        views.setTextViewText(R.id.w_title, "Hudhud")
        views.setTextViewText(R.id.w_name, text)
        views.setTextViewText(R.id.w_time, "")
        views.setTextViewText(R.id.w_loc, "")
        views.setViewVisibility(R.id.w_count, View.GONE)
    }

    private fun resId(context: Context, name: String): Int =
        context.resources.getIdentifier(name, "id", context.packageName)

    /** Tema "ikuti sistem" memakai resource berawalan night; tema paksa menimpa warna. */
    private fun applyTheme(context: Context, views: RemoteViews, mode: String, schedule: Boolean) {
        if (mode != "light" && mode != "dark") return
        val dark = mode == "dark"
        val ink = if (dark) 0xFFF1DFDA.toInt() else 0xFF201A18.toInt()
        val muted = if (dark) 0xFFA08C87.toInt() else 0xFF8A726B.toInt()
        val primary = if (dark) 0xFFFF8A65.toInt() else 0xFFBD5537.toInt()
        views.setInt(
            R.id.w_root, "setBackgroundResource",
            if (dark) R.drawable.widget_bg_dark else R.drawable.widget_bg_light
        )
        views.setTextColor(R.id.w_title, primary)
        views.setTextColor(R.id.w_count, primary)
        views.setTextColor(R.id.w_name, ink)
        views.setTextColor(R.id.w_time, ink)
        views.setTextColor(R.id.w_loc, muted)
        if (schedule) {
            for (c in 1..PER_DAY) {
                views.setTextColor(resId(context, "w_n$c"), muted)
                views.setTextColor(resId(context, "w_t$c"), ink)
            }
        }
    }
}
