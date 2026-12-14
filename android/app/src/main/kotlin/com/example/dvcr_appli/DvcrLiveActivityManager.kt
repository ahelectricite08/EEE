package com.example.dvcr_appli

import android.app.Notification
import android.content.Context
import com.example.live_activities.LiveActivityManager

/**
 * Adaptateur plugin `live_activities`. La carte affichée est celle de
 * [DvcrLiveScoreNotifier] (même layout). Le flux Flutter Android ne passe
 * plus par createActivity : il appelle le MethodChannel, et FCM met à jour
 * la carte quand l’app est tuée.
 */
class DvcrLiveActivityManager(context: Context) : LiveActivityManager(context) {
    private val appContext = context.applicationContext

    fun ensureNotificationChannel() {
        DvcrLiveScoreNotifier.ensureChannel(appContext)
    }

    override suspend fun buildNotification(
        notification: Notification.Builder,
        event: String,
        data: Map<String, Any>,
    ): Notification {
        return DvcrLiveScoreNotifier.buildNotification(appContext, data)
    }
}
