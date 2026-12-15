package com.example.dvcr_appli

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.atomic.AtomicInteger

/**
 * Carte score ongoing (ivoire / vert / or).
 * Une seule notif : mise à jour par le moteur Flutter ou par FCM data
 * quand l’app est en arrière-plan / tuée.
 *
 * La minute ne défile pas seconde par seconde une fois le process mort
 * (pas d’équivalent TimelineView). Elle est recalculée à chaque FCM
 * et toutes les ~15 s tant que le process vit.
 */
object DvcrLiveScoreNotifier {
    const val CHANNEL_ID = "dvcr_live_score"
    const val NOTIFICATION_ID = 88021
    private const val LEGACY_STICKY_ID = 88001
    private const val LEGACY_PLUGIN_CHANNEL = "Live Activities"

    private var cachedTeam1: Bitmap? = null
    private var cachedTeam2: Bitmap? = null
    private var cachedUrl1: String? = null
    private var cachedUrl2: String? = null
    private val generation = AtomicInteger(0)

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val app = context.applicationContext
        val nm = app.getSystemService(NotificationManager::class.java) ?: return
        val existing = nm.getNotificationChannel(CHANNEL_ID)
        if (existing != null && existing.importance < NotificationManager.IMPORTANCE_HIGH) {
            nm.deleteNotificationChannel(CHANNEL_ID)
        }
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "DVCR · Score du direct",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Score, minute et statut du match sur l’écran de verrouillage"
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setShowBadge(false)
            enableVibration(false)
            setSound(null, null)
        }
        nm.createNotificationChannel(channel)
    }

    fun isEnabled(context: Context): Boolean {
        val prefs = context.applicationContext.getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE,
        )
        if (prefs.contains("flutter.notif_live_sticky_score")) {
            return prefs.getBoolean("flutter.notif_live_sticky_score", true)
        }
        if (prefs.contains("flutter.notif_live")) {
            return prefs.getBoolean("flutter.notif_live", true)
        }
        return true
    }

    fun notificationsAllowed(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 33) {
            return ActivityCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    fun show(context: Context, data: Map<String, Any?>): Boolean {
        val app = context.applicationContext
        if (!isEnabled(app) || !notificationsAllowed(app)) return false
        ensureChannel(app)
        val gen = generation.incrementAndGet()
        val notification = buildNotification(app, data)
        NotificationManagerCompat.from(app).notify(NOTIFICATION_ID, notification)
        cancelLegacy(app)
        prefetchLogos(app, data, gen)
        return true
    }

    fun dismiss(context: Context) {
        val app = context.applicationContext
        val nm = NotificationManagerCompat.from(app)
        nm.cancel(NOTIFICATION_ID)
        nm.cancel(LEGACY_STICKY_ID)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val mgr = app.getSystemService(NotificationManager::class.java)
            for (sbn in mgr.activeNotifications) {
                val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    sbn.notification.channelId
                } else {
                    null
                }
                if (channel == CHANNEL_ID ||
                    sbn.id == NOTIFICATION_ID ||
                    sbn.id == LEGACY_STICKY_ID
                ) {
                    mgr.cancel(sbn.tag, sbn.id)
                }
            }
        }
        cancelLegacy(app)
        cachedTeam1 = null
        cachedTeam2 = null
        cachedUrl1 = null
        cachedUrl2 = null
        generation.incrementAndGet()
    }

    fun buildNotification(context: Context, data: Map<String, Any?>): Notification {
        val app = context.applicationContext
        ensureChannel(app)
        val model = ScoreModel.from(data)
        val views = RemoteViews(app.packageName, R.layout.live_activity)
        bind(views, model)

        val pendingIntent = PendingIntent.getActivity(
            app,
            8801,
            Intent(app, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP
                setData(Uri.parse("dvcr://live"))
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val title = "${shortName(model.team1, 12)} ${model.score1} – ${model.score2} ${shortName(model.team2, 12)}"
        val text = buildString {
            append(model.status)
            if (model.clock.isNotEmpty() && model.status == "DIRECT") {
                append(" · ")
                append(model.clock)
            }
            if (model.eventLine.isNotEmpty()) {
                append(" · ")
                append(model.eventLine)
            }
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(app, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(app)
        }

        builder
            .setSmallIcon(R.drawable.ic_launcher_foreground)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(pendingIntent)
            .setCustomContentView(views)
            .setCustomBigContentView(views)
            .setCategory(Notification.CATEGORY_STATUS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setColor(0xFFBA203C.toInt())

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder.setColorized(false)
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setPriority(Notification.PRIORITY_MAX)
        }

        return builder.build()
    }

    private fun bind(views: RemoteViews, model: ScoreModel) {
        val bmp1 = cachedBitmap(model.logo1, 1)
        val bmp2 = cachedBitmap(model.logo2, 2)
        val playing = model.status == "DIRECT" || model.status == "PROL."
        val pause = model.status.startsWith("MI-TEMPS") || model.status.startsWith("MT")
        val pill = if (model.status == "DIRECT") "LIVE" else model.status
        val pillBg = when {
            model.status.startsWith("FIN") -> R.drawable.live_status_end
            pause -> R.drawable.live_status_pause
            else -> R.drawable.live_status_direct
        }
        val pillInk = if (pause) 0xFF0A1C18.toInt() else 0xFFFFFFFF.toInt()

        views.setTextViewText(R.id.center_score, "${model.score1} – ${model.score2}")
        views.setTextViewText(R.id.team1_name, shortName(model.team1, 12))
        views.setTextViewText(R.id.team2_name, shortName(model.team2, 12))
        views.setTextViewText(R.id.match_status, pill)
        views.setTextColor(R.id.match_status, pillInk)
        views.setInt(R.id.match_status, "setBackgroundResource", pillBg)

        if (model.clock.isNotEmpty() && playing) {
            views.setViewVisibility(R.id.match_minute, View.VISIBLE)
            views.setTextViewText(R.id.match_minute, model.clock)
        } else {
            views.setViewVisibility(R.id.match_minute, View.GONE)
        }

        views.setInt(
            R.id.team1_logo_frame,
            "setBackgroundResource",
            if (isSedan(model.team1)) R.drawable.live_crest_home else R.drawable.live_crest_away,
        )
        views.setInt(
            R.id.team2_logo_frame,
            "setBackgroundResource",
            if (isSedan(model.team2)) R.drawable.live_crest_home else R.drawable.live_crest_away,
        )
        views.setTextColor(
            R.id.team1_monogram,
            if (isSedan(model.team1)) 0xFF0A4438.toInt() else 0xFF0A1C18.toInt(),
        )
        views.setTextColor(
            R.id.team2_monogram,
            if (isSedan(model.team2)) 0xFF0A4438.toInt() else 0xFF0A1C18.toInt(),
        )
        applyLogo(views, R.id.team1_image, R.id.team1_monogram, model.team1, bmp1)
        applyLogo(views, R.id.team2_image, R.id.team2_monogram, model.team2, bmp2)

        if (model.eventLine.isNotEmpty()) {
            views.setViewVisibility(R.id.last_event, View.VISIBLE)
            views.setTextViewText(R.id.last_event, model.eventLine)
        } else {
            views.setViewVisibility(R.id.last_event, View.GONE)
        }
    }

    private fun isSedan(name: String): Boolean {
        val u = name.uppercase()
        return u.contains("SEDAN") || u.contains("CSSA") || u.contains("ARDENNES")
    }

    private fun applyLogo(
        views: RemoteViews,
        imageId: Int,
        monogramId: Int,
        name: String,
        bitmap: Bitmap?,
    ) {
        if (bitmap != null) {
            views.setImageViewBitmap(imageId, bitmap)
            views.setViewVisibility(imageId, View.VISIBLE)
            views.setViewVisibility(monogramId, View.GONE)
        } else {
            views.setViewVisibility(imageId, View.GONE)
            views.setViewVisibility(monogramId, View.VISIBLE)
            views.setTextViewText(
                monogramId,
                if (isSedan(name)) "CSSA" else initials(name),
            )
        }
    }

    private fun cachedBitmap(url: String, side: Int): Bitmap? {
        val trimmed = url.trim()
        if (trimmed.isEmpty()) return null
        val cachedUrl = if (side == 1) cachedUrl1 else cachedUrl2
        val cachedBmp = if (side == 1) cachedTeam1 else cachedTeam2
        return if (trimmed == cachedUrl) cachedBmp else null
    }

    private fun prefetchLogos(context: Context, data: Map<String, Any?>, gen: Int) {
        val model = ScoreModel.from(data)
        val need1 = model.logo1.isNotBlank() && cachedBitmap(model.logo1, 1) == null
        val need2 = model.logo2.isNotBlank() && cachedBitmap(model.logo2, 2) == null
        if (!need1 && !need2) return
        Thread {
            var changed = false
            if (need1) {
                val bmp = loadBitmap(context, model.logo1)
                if (bmp != null && gen == generation.get()) {
                    cachedUrl1 = model.logo1.trim()
                    cachedTeam1 = bmp
                    changed = true
                }
            }
            if (need2) {
                val bmp = loadBitmap(context, model.logo2)
                if (bmp != null && gen == generation.get()) {
                    cachedUrl2 = model.logo2.trim()
                    cachedTeam2 = bmp
                    changed = true
                }
            }
            if (changed && gen == generation.get()) {
                NotificationManagerCompat.from(context).notify(
                    NOTIFICATION_ID,
                    buildNotification(context, data),
                )
            }
        }.start()
    }

    private fun loadBitmap(context: Context, imageUrl: String): Bitmap? {
        return try {
            val connection = URL(imageUrl).openConnection() as HttpURLConnection
            connection.doInput = true
            connection.connectTimeout = 4000
            connection.readTimeout = 4000
            connection.instanceFollowRedirects = true
            connection.setRequestProperty("User-Agent", "DVCR-Android-LiveActivity/2.0")
            connection.connect()
            if (connection.responseCode !in 200..299) return null
            connection.inputStream.use { stream ->
                val original = BitmapFactory.decodeStream(stream) ?: return null
                val dp = context.resources.displayMetrics.density
                val target = (44 * dp).toInt().coerceAtLeast(64)
                val aspect = original.width.toFloat() / original.height.coerceAtLeast(1).toFloat()
                val (w, h) = if (aspect > 1f) {
                    target to (target / aspect).toInt().coerceAtLeast(1)
                } else {
                    (target * aspect).toInt().coerceAtLeast(1) to target
                }
                Bitmap.createScaledBitmap(original, w, h, true)
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun cancelLegacy(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        nm.cancel(LEGACY_STICKY_ID)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        for (sbn in nm.activeNotifications) {
            val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                sbn.notification.channelId
            } else {
                null
            }
            val legacy = sbn.id == LEGACY_STICKY_ID || channel == LEGACY_PLUGIN_CHANNEL
            if (legacy && sbn.id != NOTIFICATION_ID) {
                nm.cancel(sbn.tag, sbn.id)
            }
        }
    }

    private fun shortName(raw: String, max: Int): String {
        val t = raw.trim()
        if (t.isEmpty()) return "—"
        val upper = t.uppercase()
        if (upper.length <= max) return upper
        return upper.take(max - 1) + "…"
    }

    private fun initials(name: String): String {
        val parts = name.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
        return when {
            parts.size >= 2 -> "${parts[0].first()}${parts[1].first()}".uppercase()
            name.isNotEmpty() -> name.take(2).uppercase()
            else -> "—"
        }
    }

    data class ScoreModel(
        val team1: String,
        val team2: String,
        val score1: Int,
        val score2: Int,
        val status: String,
        val clock: String,
        val eventLine: String,
        val eventIsHome: Boolean,
        val logo1: String,
        val logo2: String,
    ) {
        companion object {
            fun from(data: Map<String, Any?>): ScoreModel {
                val lastEvent = str(data, "lastEvent")
                val chronoRunning = bool(data, "chronoRunning")
                val base = int(data, "chronoBaseSeconds")
                val started = long(data, "chronoStartedAtMs")
                val minute = int(data, "liveMinute").let { if (it != 0) it else int(data, "minute") }
                val elapsed = elapsedSeconds(chronoRunning, base, started, minute)
                val extra = lastEvent == "extra_time" ||
                    lastEvent == "extra_halftime" ||
                    lastEvent == "extra_fulltime" ||
                    bool(data, "isExtraTimePlaying")
                val status = statusWord(lastEvent, data)
                val clock = when (status) {
                    "DIRECT", "PROL." -> clockMinute(elapsed, minute, status == "PROL." || extra && status == "DIRECT")
                    else -> ""
                }
                val event = str(data, "lastEventLine").ifEmpty { str(data, "lastGoalLine") }
                return ScoreModel(
                    team1 = str(data, "teamAName").ifEmpty { str(data, "team1") }.ifEmpty { "—" },
                    team2 = str(data, "teamBName").ifEmpty { str(data, "team2") }.ifEmpty { "—" },
                    score1 = int(data, "teamAScore", "scoreHome"),
                    score2 = int(data, "teamBScore", "scoreAway"),
                    status = status,
                    clock = if (clock == "LIVE") "" else clock,
                    eventLine = compact(event),
                    eventIsHome = bool(data, "lastEventIsHome", default = true),
                    logo1 = str(data, "teamAImageUrl").ifEmpty { str(data, "logo1") },
                    logo2 = str(data, "teamBImageUrl").ifEmpty { str(data, "logo2") },
                )
            }

            private fun statusWord(lastEvent: String, data: Map<String, Any?>): String {
                if (bool(data, "isFulltime") || lastEvent == "fulltime") return "FIN"
                if (bool(data, "isExtraFulltime") || lastEvent == "extra_fulltime") return "FIN PROL."
                if (bool(data, "isHalftime") || lastEvent == "halftime") return "MI-TEMPS"
                if (bool(data, "isExtraHalftime") || lastEvent == "extra_halftime") return "MT PROL."
                if (bool(data, "isExtraTimePlaying") || lastEvent == "extra_time") return "PROL."
                val raw = str(data, "matchMinute").uppercase()
                if (raw.startsWith("FIN PROL")) return "FIN PROL."
                if (raw == "FIN" || raw == "TERMINE" || raw == "TERMINÉ") return "FIN"
                if (raw.contains("MI-TEMPS") || raw == "MT") return "MI-TEMPS"
                if (raw.contains("MT PROL")) return "MT PROL."
                return "DIRECT"
            }

            private fun clockMinute(elapsed: Int, storedMinute: Int, extra: Boolean): String {
                if (elapsed > 0) {
                    val m = elapsed / 60
                    return if (extra) "P$m'" else "$m'"
                }
                if (storedMinute > 0) return if (extra) "P$storedMinute'" else "$storedMinute'"
                return ""
            }

            private fun elapsedSeconds(
                running: Boolean,
                base: Int,
                startedAt: Long,
                minute: Int,
            ): Int {
                if (running && startedAt > 0L) {
                    val delta = ((System.currentTimeMillis() - startedAt) / 1000L).toInt()
                    return base + delta.coerceAtLeast(0)
                }
                if (base > 0) return base
                if (minute > 0) return minute * 60
                return 0
            }

            private fun compact(raw: String): String {
                val line = raw.trim()
                if (line.isEmpty()) return ""
                return if (line.length <= 36) line else line.take(34) + "…"
            }

            private fun str(data: Map<String, Any?>, key: String): String {
                val v = data[key] ?: return ""
                return v.toString().trim()
            }

            private fun int(data: Map<String, Any?>, vararg keys: String): Int {
                for (key in keys) {
                    val v = data[key] ?: continue
                    when (v) {
                        is Int -> return v
                        is Long -> return v.toInt()
                        is Double -> return v.toInt()
                        is Float -> return v.toInt()
                        is String -> return v.trim().toIntOrNull() ?: continue
                        is Boolean -> return if (v) 1 else 0
                    }
                }
                return 0
            }

            private fun long(data: Map<String, Any?>, key: String): Long {
                val v = data[key] ?: return 0L
                return when (v) {
                    is Long -> v
                    is Int -> v.toLong()
                    is Double -> v.toLong()
                    is Float -> v.toLong()
                    is String -> v.trim().toLongOrNull() ?: 0L
                    else -> 0L
                }
            }

            private fun bool(data: Map<String, Any?>, key: String, default: Boolean = false): Boolean {
                val v = data[key] ?: return default
                return when (v) {
                    is Boolean -> v
                    is Number -> v.toInt() != 0
                    is String -> {
                        val t = v.trim().lowercase()
                        when (t) {
                            "1", "true", "yes", "home" -> true
                            "0", "false", "no", "away" -> false
                            else -> default
                        }
                    }
                    else -> default
                }
            }
        }
    }
}
