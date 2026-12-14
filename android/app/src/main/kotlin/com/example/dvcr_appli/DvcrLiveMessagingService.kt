package com.example.dvcr_appli

import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * Met à jour / retire la carte score même si le process Flutter est tué.
 * Les messages `dvcr_live` sont data-only : sinon Android n’appelle pas
 * ce service quand l’app est en arrière-plan.
 *
 * Hérite du service Flutter pour que `onNewToken` continue d’arriver
 * (FCM ne démarre qu’un seul FirebaseMessagingService).
 */
class DvcrLiveMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val data = message.data
        if (data.isNotEmpty()) {
            val end = data["endLive"] == "1" || data["type"] == "live_end"
            if (end || (shouldSync(data) && !DvcrLiveScoreNotifier.isEnabled(this))) {
                DvcrLiveScoreNotifier.dismiss(this)
            } else if (shouldSync(data)) {
                val payload = HashMap<String, Any?>()
                data.forEach { (k, v) -> payload[k] = v }
                DvcrLiveScoreNotifier.show(this, payload)
            }
        }
        super.onMessageReceived(message)
    }

    private fun shouldSync(data: Map<String, String>): Boolean {
        if (data["syncLiveActivity"] == "1") return true
        return data["type"] in SYNC_TYPES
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
