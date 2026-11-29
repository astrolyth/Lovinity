package com.lovinity.lovinity

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.TimeUnit

/**
 * Home-screen widgets, one per feature, all reading the single JSON snapshot
 * the Flutter side writes (`lib/features/widget/data/widget_snapshot.dart`).
 *
 * They do no network or database work of their own: a widget update runs on a
 * tight budget and can be killed mid-flight, so everything is in the payload.
 * Each is drawn in the active app theme's colours, carried in `palette`.
 *
 * Class names must match `kWidgetKinds` in widget_providers.dart and the
 * receivers in AndroidManifest.xml.
 */
abstract class LovinityBaseWidget : HomeWidgetProvider() {
    abstract val layout: Int

    /** Where a tap on the widget opens, as an app route. */
    open fun route(json: JSONObject): String = "/home"

    abstract fun render(v: RemoteViews, json: JSONObject, p: Palette)

    open fun extraClicks(context: Context, v: RemoteViews) {}

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val raw = widgetData.getString("lovinity_snapshot", null)
        val json = raw?.let { runCatching { JSONObject(it) }.getOrNull() }

        appWidgetIds.forEach { id ->
            val v = RemoteViews(context.packageName, layout)
            val p = Palette(json?.optJSONObject("palette"))
            v.setInt(R.id.widget_bg, "setColorFilter", p.bg)
            v.setTextColor(R.id.widget_eyebrow, p.accent)
            var route = "/home"
            if (json == null) {
                // Before the first publish there is nothing true to show. Say
                // so, rather than zeros that read as "nothing prayed today".
                empty(v, p, "Open Lovinity to bring this to life.")
            } else {
                try {
                    v.setViewVisibility(R.id.widget_empty, View.GONE)
                    v.setViewVisibility(R.id.widget_content, View.VISIBLE)
                    render(v, json, p)
                    route = route(json)
                } catch (_: Exception) {
                    // A malformed payload must leave a usable widget, never a
                    // crash: an uncaught throw shows "problem loading widget".
                    empty(v, p, "Open Lovinity")
                }
            }
            v.setOnClickPendingIntent(R.id.widget_root, launch(context, route))
            extraClicks(context, v)
            appWidgetManager.updateAppWidget(id, v)
        }
    }

    /** Opens [route]; Dart reads it back in `widgetTapRoute`. */
    protected fun launch(context: Context, route: String) =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("lovinity://widget$route?homeWidget"),
        )

    private fun empty(v: RemoteViews, p: Palette, message: String) {
        v.setViewVisibility(R.id.widget_content, View.GONE)
        v.setViewVisibility(R.id.widget_empty, View.VISIBLE)
        v.setTextViewText(R.id.widget_empty, message)
        v.setTextColor(R.id.widget_empty, p.muted)
    }
}

/** The app theme's tokens; Midnight when the payload predates `palette`. */
class Palette(private val json: JSONObject?) {
    private fun c(key: String, fallback: Long) =
        (json?.optLong(key, fallback) ?: fallback).toInt()

    val bg = c("bg", 0xFF0A0A0A)
    val surface = c("surface", 0xFF1C1A16)
    val line = c("line", 0xFF2A2722)
    val text = c("text", 0xFFF5F1E8)
    val muted = c("muted", 0xFFA79E8E)
    val accent = c("accent", 0xFFF2C14E)
    val partner = c("partner", 0xFFE9A6A0)

    fun text(v: RemoteViews, color: Int, vararg ids: Int) = ids.forEach { v.setTextColor(it, color) }
    fun tiles(v: RemoteViews, vararg ids: Int) = ids.forEach { v.setInt(it, "setColorFilter", surface) }
}

// ── Prayer ──────────────────────────────────────────────────────────────────

/** Next prayer and both spouses' check-ins. Kept under its original class name. */
class LovinityWidgetProvider : LovinityBaseWidget() {
    override val layout = R.layout.lovinity_widget
    override fun route(json: JSONObject) = "/home/prayer"

    override fun render(v: RemoteViews, json: JSONObject, p: Palette) {
        val ownName = json.optString("ownName", "You")
        val spouseName = json.optString("spouseName", "Your spouse")
        val (name, eta) = nextPrayer(json)
        v.setTextViewText(R.id.prayer_name, name)
        v.setTextViewText(R.id.prayer_in, eta)
        v.setTextViewText(R.id.own_name, ownName)
        v.setTextViewText(R.id.spouse_name, spouseName)
        v.setTextViewText(R.id.own_dots, dots(json.optInt("ownCount", 0), p.accent, p.line))
        v.setTextViewText(R.id.spouse_dots, dots(json.optInt("spouseCount", 0), p.partner, p.line))
        // The line that stops "0/5" reading as neglect: only when the two of
        // you are genuinely on different calendar days.
        v.setTextViewText(
            R.id.prayer_days,
            dayAttribution(json.optString("ownTz", "UTC"), json.optString("spouseTz", "UTC"), spouseName),
        )
        p.text(v, p.text, R.id.prayer_name)
        p.text(v, p.muted, R.id.prayer_in, R.id.own_name, R.id.spouse_name, R.id.prayer_days)
        p.tiles(v, R.id.own_tile_bg, R.id.spouse_tile_bg)
    }

    /** ("Asr", "in 1h 12m"), or ("Asr", "now") once it has arrived. */
    private fun nextPrayer(json: JSONObject): Pair<String, String> {
        val name = json.optString("nextPrayerName", "")
        if (name.isEmpty()) return "Lovinity" to ""
        val at = parseIso(json.optString("nextPrayerAtIso", "")) ?: return name to ""
        val remaining = at.time - System.currentTimeMillis()
        if (remaining <= 0) return name to "now"
        val h = TimeUnit.MILLISECONDS.toHours(remaining)
        val m = TimeUnit.MILLISECONDS.toMinutes(remaining) % 60
        return name to (if (h == 0L) "in ${m}m" else "in ${h}h ${m}m")
    }

    /** Five dots, the first [count] lit in that spouse's colour, then "n/5". */
    private fun dots(count: Int, on: Int, off: Int): CharSequence {
        val lit = count.coerceIn(0, 5)
        val s = SpannableStringBuilder("●●●●●  $lit/5")
        s.setSpan(ForegroundColorSpan(on), 0, lit, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        s.setSpan(ForegroundColorSpan(off), lit, 5, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        s.setSpan(ForegroundColorSpan(on), 5, s.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        return s
    }

    /** Computed here, not in the payload: the day rolls over between publishes. */
    private fun dayAttribution(ownTz: String, spouseTz: String, spouseName: String): String {
        if (ownTz == spouseTz) return ""
        val now = Date()
        val ownDay = dayIn(ownTz, now)
        val spouseDay = dayIn(spouseTz, now)
        return if (ownDay == spouseDay) "" else "your $ownDay · $spouseName's $spouseDay"
    }

    private fun dayIn(tz: String, at: Date): String =
        SimpleDateFormat("EEE d MMM", Locale.getDefault())
            .apply { timeZone = TimeZone.getTimeZone(tz) }
            .format(at)
}

// ── Verse ───────────────────────────────────────────────────────────────────

class LovinityVerseWidget : LovinityBaseWidget() {
    override val layout = R.layout.lovinity_verse_widget
    override fun route(json: JSONObject) = "/home/verse"

    override fun render(v: RemoteViews, json: JSONObject, p: Palette) {
        val translation = json.optString("verseText", "")
        v.setTextViewText(R.id.verse_arabic, if (translation.isEmpty()) "" else json.optString("verseArabic", ""))
        v.setTextViewText(
            R.id.verse_translation,
            translation.ifEmpty { "Today's verse arrives when you next open Lovinity." },
        )
        v.setTextViewText(R.id.verse_ref, if (translation.isEmpty()) "" else json.optString("verseReference", ""))
        p.text(v, p.text, R.id.verse_arabic, R.id.verse_translation)
        p.text(v, p.accent, R.id.verse_ref)
    }
}

// ── Moments ─────────────────────────────────────────────────────────────────

class LovinityMomentsWidget : LovinityBaseWidget() {
    override val layout = R.layout.lovinity_moments_widget

    /** Straight into the camera until you've shared today, as the nudge does. */
    override fun route(json: JSONObject) =
        if (json.optBoolean("ownMomentToday", false)) "/moments" else "/moments/camera"

    override fun render(v: RemoteViews, json: JSONObject, p: Palette) {
        val spouse = json.optString("spouseName", "Your spouse")
        val mine = json.optBoolean("ownMomentToday", false)
        val theirs = json.optInt("spouseMomentsToday", 0)
        val at = parseIso(json.optString("spouseMomentAtIso", ""))

        v.setTextViewText(R.id.own_status, if (mine) "Shared ✓" else "Your turn")
        v.setTextViewText(R.id.own_hint, if (mine) "Tap to see today" else "Tap to capture")
        v.setTextViewText(R.id.spouse_label, spouse)
        when {
            theirs == 0 -> {
                v.setTextViewText(R.id.spouse_status, "Nothing yet")
                v.setTextViewText(R.id.spouse_hint, "today")
            }
            !mine -> {
                // Veiled, exactly as in the app: share yours to see theirs.
                v.setTextViewText(R.id.spouse_status, if (theirs == 1) "1 veiled" else "$theirs veiled")
                v.setTextViewText(R.id.spouse_hint, "Share yours to see · ${ago(at)}")
            }
            else -> {
                v.setTextViewText(R.id.spouse_status, if (theirs == 1) "1 moment" else "$theirs moments")
                val caption = json.optString("spouseMomentCaption", "")
                v.setTextViewText(R.id.spouse_hint, if (caption.isEmpty()) ago(at) else "“$caption”")
            }
        }
        p.text(v, p.muted, R.id.own_label, R.id.own_hint, R.id.spouse_label, R.id.spouse_hint)
        p.text(v, if (mine) p.text else p.accent, R.id.own_status)
        p.text(v, if (theirs > 0) p.partner else p.muted, R.id.spouse_status)
        p.tiles(v, R.id.own_tile_bg, R.id.spouse_tile_bg)
    }
}

// ── Plans: calendar, meals, groceries ───────────────────────────────────────

class LovinityPlansWidget : LovinityBaseWidget() {
    override val layout = R.layout.lovinity_plans_widget
    override fun route(json: JSONObject) = "/home/calendar"

    override fun extraClicks(context: Context, v: RemoteViews) {
        v.setOnClickPendingIntent(R.id.grocery_tile, launch(context, "/home/groceries"))
    }

    override fun render(v: RemoteViews, json: JSONObject, p: Palette) {
        val today = localDay()
        val events = json.optJSONArray("events")
        // Past dates drop out: the payload may be older than today.
        val upcoming = (0 until (events?.length() ?: 0))
            .mapNotNull { events?.optJSONObject(it) }
            .filter { it.optString("date") >= today }
        val rows = listOf(
            Triple(R.id.event_row_0, R.id.event_when_0, R.id.event_title_0),
            Triple(R.id.event_row_1, R.id.event_when_1, R.id.event_title_1),
            Triple(R.id.event_row_2, R.id.event_when_2, R.id.event_title_2),
        )
        rows.forEachIndexed { i, (row, whenId, title) ->
            val e = upcoming.getOrNull(i)
            v.setViewVisibility(row, if (e == null) View.GONE else View.VISIBLE)
            if (e != null) {
                v.setTextViewText(whenId, relativeDay(e.optString("date"), today))
                v.setTextViewText(title, e.optString("title"))
            }
            v.setTextColor(whenId, p.accent)
            v.setTextColor(title, p.text)
        }
        v.setViewVisibility(R.id.plans_none, if (upcoming.isEmpty()) View.VISIBLE else View.GONE)
        v.setTextViewText(R.id.plans_none, "Nothing on the calendar yet")

        // Meals belong to one day; once this device has left it, hide them.
        val meals = json.optJSONArray("meals")
        val mealLine = if (json.optString("mealsDay") != today || meals == null) "" else
            (0 until meals.length()).joinToString("  ·  ") {
                val m = meals.getJSONObject(it)
                "${m.optString("slot")} ${m.optString("dish")}"
            }
        v.setViewVisibility(R.id.plans_meals, if (mealLine.isEmpty()) View.GONE else View.VISIBLE)
        v.setTextViewText(R.id.plans_meals, mealLine)

        val left = json.optInt("groceryLeft", 0)
        val next = json.optJSONArray("groceryNext")
        v.setTextViewText(R.id.grocery_title, if (left == 0) "Shopping list is clear" else "Shopping · $left left")
        v.setTextViewText(
            R.id.grocery_items,
            (0 until (next?.length() ?: 0)).joinToString(", ") { next!!.optString(it) }
                .ifEmpty { "Tap to add something" },
        )
        p.text(v, p.muted, R.id.plans_none, R.id.grocery_items, R.id.plans_meals)
        p.text(v, p.text, R.id.grocery_title)
        p.tiles(v, R.id.grocery_tile_bg)
    }
}

// ── Letters ─────────────────────────────────────────────────────────────────

/** Metadata only: letter content is end-to-end encrypted and stays in the app. */
class LovinityLettersWidget : LovinityBaseWidget() {
    override val layout = R.layout.lovinity_letters_widget
    override fun route(json: JSONObject) = "/home/letters"

    override fun render(v: RemoteViews, json: JSONObject, p: Palette) {
        val spouse = json.optString("spouseName", "Your spouse")
        val sealed = json.optInt("lettersSealed", 0)
        val theirs = parseIso(json.optString("spouseLetterAtIso", ""))
        val mine = parseIso(json.optString("nextLetterAtIso", ""))
        val now = System.currentTimeMillis()

        when {
            theirs != null && now - theirs.time in 0..TimeUnit.DAYS.toMillis(7) -> {
                v.setTextViewText(R.id.letters_title, "A letter from $spouse opened")
                v.setTextViewText(R.id.letters_big, ago(theirs))
            }
            mine != null && mine.time > now -> {
                v.setTextViewText(R.id.letters_title, "Your next letter opens")
                v.setTextViewText(R.id.letters_big, until(mine))
            }
            else -> {
                v.setTextViewText(R.id.letters_title, "Write to $spouse")
                v.setTextViewText(R.id.letters_big, "for later")
            }
        }
        v.setTextViewText(R.id.letters_sub, if (sealed == 0) "No letters sealed" else "$sealed sealed by you")
        p.text(v, p.text, R.id.letters_title)
        p.text(v, p.partner, R.id.letters_big)
        p.text(v, p.muted, R.id.letters_sub)
    }
}

// ── Shared formatting ───────────────────────────────────────────────────────

/** Today on this device, in the payload's yyyy-MM-dd day-key form. */
internal fun localDay(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

internal fun relativeDay(day: String, today: String): String {
    val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    val d = runCatching { fmt.parse(day) }.getOrNull() ?: return day
    val t = fmt.parse(today) ?: return day
    return when (val n = Math.round((d.time - t.time) / 86_400_000.0).toInt()) {
        0 -> "Today"
        1 -> "Tomorrow"
        in 2..6 -> "In $n days"
        else -> SimpleDateFormat("EEE d MMM", Locale.getDefault()).format(d)
    }
}

internal fun ago(at: Date?): String {
    if (at == null) return ""
    val mins = TimeUnit.MILLISECONDS.toMinutes(System.currentTimeMillis() - at.time).coerceAtLeast(0)
    return when {
        mins < 1 -> "just now"
        mins < 60 -> "${mins}m ago"
        mins < 60 * 24 -> "${mins / 60}h ago"
        else -> "${mins / (60 * 24)}d ago"
    }
}

internal fun until(at: Date): String {
    val ms = at.time - System.currentTimeMillis()
    val days = TimeUnit.MILLISECONDS.toDays(ms)
    return when {
        days == 1L -> "tomorrow"
        days > 1 -> "in $days days"
        else -> "in ${TimeUnit.MILLISECONDS.toHours(ms).coerceAtLeast(1)}h"
    }
}

/** Dart's UTC ISO-8601, with or without milliseconds. */
internal fun parseIso(iso: String): Date? {
    if (iso.isEmpty()) return null
    for (pattern in listOf("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", "yyyy-MM-dd'T'HH:mm:ss'Z'")) {
        runCatching {
            SimpleDateFormat(pattern, Locale.US)
                .apply { timeZone = TimeZone.getTimeZone("UTC") }
                .parse(iso)
        }.getOrNull()?.let { return it }
    }
    return null
}
