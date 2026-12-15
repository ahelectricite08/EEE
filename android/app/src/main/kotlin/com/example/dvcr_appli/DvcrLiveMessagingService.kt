package com.example.dvcr_appli

import android.content.Context
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * Met à jour / retire la carte score même si le process Flutter est tué.
 * Les messages `dvcr_live` sont data-only : sinon Android n’appelle pas
 * ce service quand l’app est en arrière-plan.
 *
 * Hérite de [FlutterFirebaseMessagingService] (donc [FirebaseMessagingService])
 * pour que `onNewToken` continue d’arriver
 * (FCM ne démarre qu’un seul FirebaseMessagingService).
 */
class DvcrLiveMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val app: Context = applicationContext
        val data = message.data
        if (data.isNotEmpty()) {
            val type = data["type"].orEmpty().trim()
            val end = data["endLive"].orEmpty().trim() == "1" || type == "live_end"
            if (end || (shouldSync(data) && !DvcrLiveScoreNotifier.isEnabled(app))) {
                DvcrLiveScoreNotifier.dismiss(app)
            } else if (shouldSync(data)) {
                val payload = HashMap<String, Any?>(data.size)
                for ((key, value) in data) {
                    payload[key] = value.trim()
                }
                DvcrLiveScoreNotifier.show(app, payload)
            }
        }
        super.onMessageReceived(message)
    }

    private fun shouldSync(data: Map<String, String>): Boolean {
        if (data["syncLiveActivity"].orEmpty().trim() == "1") return true
        return data["type"].orEmpty().trim() in SYNC_TYPES
    }

    companion object {
        private val SYNC_TYPES = setOf(
            "live_sync",
            "goal",
            "yellow",
            "red",
            "substitution",
            "kickoff",
            "live_start",
            "halftime",
            "fulltime",
            "extra_time",
            "extra_halftime",
            "extra_fulltime",
            "goal_cancelled",
            "goal_disallowed",
            "offside",
            "yellow_card",
            "red_card",
        )
    }
}
