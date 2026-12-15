package com.example.dvcr_appli

import android.app.ActivityManager
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.example.live_activities.LiveActivityManagerHolder
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Galaxy Tab (orientation naturelle = paysage) : Samsung ignore souvent
 * SENSOR_PORTRAIT et letterboxe l’activité paysage quand on tient la tablette
 * à la verticale. On cherche une orientation qui donne vraiment une fenêtre
 * haute (heightDp > widthDp), puis on la verrouille — de préférence un mode
 * SENSOR_* pour garder le flip 180°.
 *
 * Ne jamais basculer en SENSOR_LANDSCAPE sans vérifier height > width
 * (sinon « paysage de travers »).
 */
class MainActivity : AudioServiceActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())

    /** Orientation qui a déjà produit une fenêtre haute ; null = encore en recherche. */
    private var lockedTallOrientation: Int? = null

    /** Index courant dans [TALL_CANDIDATES] pendant une recherche. */
    private var searchIndex: Int = 0

    /** Token pour annuler les checks retardés d’une recherche précédente. */
    private var searchGeneration: Int = 0

    private var searchInProgress: Boolean = false

    /**
     * Valeur renvoyée à Flutter / Android via [setRequestedOrientation].
     * Tant qu’aucune fenêtre haute n’est trouvée, on force SENSOR_PORTRAIT
     * pour éviter que Flutter impose USER_PORTRAIT (= paysage naturel Tab).
     */
    private val enforcedOrientation: Int
        get() = lockedTallOrientation
            ?: ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT

    @Suppress("UNUSED_PARAMETER")
    override fun setRequestedOrientation(requestedOrientation: Int) {
        // Flutter envoie USER_PORTRAIT → Samsung mappe vers le paysage naturel.
        super.setRequestedOrientation(enforcedOrientation)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.setRequestedOrientation(enforcedOrientation)
        super.onCreate(savedInstanceState)
        ensureTallWindow("onCreate")
    }

    override fun onResume() {
        super.onResume()
        ensureTallWindow("onResume")
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        ensureTallWindow("config")
    }

    override fun onDestroy() {
        searchGeneration++
        mainHandler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private fun ensureTallWindow(reason: String) {
        if (isFinishing || isDestroyed) return

        if (isWindowTall()) {
            if (lockedTallOrientation == null) {
                // Fenêtre déjà haute sous le mode courant : verrouiller.
                lockedTallOrientation = requestedOrientation.takeIf {
                    it != ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED &&
                        it != ActivityInfo.SCREEN_ORIENTATION_USER &&
                        it != ActivityInfo.SCREEN_ORIENTATION_BEHIND
                } ?: ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT
                Log.i(
                    TAG,
                    "DVCR: fenêtre haute OK ($reason) → lock=${orientName(lockedTallOrientation!!)}",
                )
            }
            super.setRequestedOrientation(enforcedOrientation)
            searchInProgress = false
            return
        }

        // Fenêtre large (letterbox paysage) : relancer la recherche.
        Log.w(
            TAG,
            "DVCR: fenêtre large ($reason) " +
                "${resources.configuration.screenWidthDp}x${resources.configuration.screenHeightDp} — recherche",
        )
        lockedTallOrientation = null
        startTallSearch(reason)
    }

    private fun startTallSearch(reason: String) {
        if (searchInProgress) {
            // Recherche déjà en cours ; on laisse les checks retardés finir.
            Log.i(TAG, "DVCR: recherche déjà en cours ($reason)")
            return
        }
        searchInProgress = true
        searchIndex = 0
        searchGeneration++
        val gen = searchGeneration
        tryCandidate(gen, reason)
    }

    private fun tryCandidate(gen: Int, reason: String) {
        if (gen != searchGeneration || isFinishing || isDestroyed) {
            searchInProgress = false
            return
        }
        if (searchIndex >= TALL_CANDIDATES.size) {
            Log.e(TAG, "DVCR: aucun candidat n’a donné une fenêtre haute ($reason)")
            searchInProgress = false
            // Revenir au meilleur pari et réessayer plus tard.
            lockedTallOrientation = null
            super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT)
            mainHandler.postDelayed({
                if (!isFinishing && !isDestroyed) ensureTallWindow("retry")
            }, RETRY_MS)
            return
        }

        val candidate = TALL_CANDIDATES[searchIndex]
        Log.i(
            TAG,
            "DVCR: essai ${searchIndex + 1}/${TALL_CANDIDATES.size} " +
                "${orientName(candidate)} ($reason)",
        )
        super.setRequestedOrientation(candidate)

        mainHandler.postDelayed({
            if (gen != searchGeneration || isFinishing || isDestroyed) {
                searchInProgress = false
                return@postDelayed
            }
            if (isWindowTall()) {
                searchInProgress = false
                lockWorkingOrientation(candidate, gen)
                return@postDelayed
            }
            searchIndex++
            tryCandidate(gen, reason)
        }, CHECK_DELAY_MS)
    }

    /**
     * Verrouille le mode qui a produit une fenêtre haute. Si c’est un angle
     * fixe, on tente d’abord le SENSOR_* correspondant (flip 180°) puis on
     * re-vérifie — sinon on garde le mode fixe qui marchait vraiment.
     */
    private fun lockWorkingOrientation(working: Int, gen: Int) {
        val preferred = preferSensorVariant(working)
        if (preferred == working) {
            lockedTallOrientation = working
            super.setRequestedOrientation(working)
            Log.i(TAG, "DVCR: lock=${orientName(working)}")
            return
        }
        Log.i(
            TAG,
            "DVCR: ${orientName(working)} OK — essai ${orientName(preferred)} pour flip 180°",
        )
        super.setRequestedOrientation(preferred)
        mainHandler.postDelayed({
            if (gen != searchGeneration || isFinishing || isDestroyed) return@postDelayed
            if (isWindowTall()) {
                lockedTallOrientation = preferred
                super.setRequestedOrientation(preferred)
                Log.i(TAG, "DVCR: lock=${orientName(preferred)} (sensor)")
            } else {
                lockedTallOrientation = working
                super.setRequestedOrientation(working)
                Log.w(
                    TAG,
                    "DVCR: ${orientName(preferred)} a cassé la fenêtre haute — " +
                        "lock fixe ${orientName(working)}",
                )
            }
        }, CHECK_DELAY_MS)
    }

    private fun isWindowTall(): Boolean {
        val c = resources.configuration
        if (c.screenWidthDp <= 0 || c.screenHeightDp <= 0) {
            // Dimensions pas encore dispo : ne pas conclure « large ».
            return false
        }
        return c.screenHeightDp > c.screenWidthDp
    }

    /**
     * Si un mode fixe (PORTRAIT / LANDSCAPE) a marché, préférer le SENSOR_*
     * correspondant pour garder le flip 180°.
     */
    private fun preferSensorVariant(working: Int): Int = when (working) {
        ActivityInfo.SCREEN_ORIENTATION_PORTRAIT,
        ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT,
        ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT,
        -> ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT

        ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
        ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
        ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE,
        -> ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE

        else -> working
    }

    private fun orientName(o: Int): String = when (o) {
        ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT -> "SENSOR_PORTRAIT"
        ActivityInfo.SCREEN_ORIENTATION_PORTRAIT -> "PORTRAIT"
        ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT -> "REVERSE_PORTRAIT"
        ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE -> "SENSOR_LANDSCAPE"
        ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE -> "LANDSCAPE"
        ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE -> "REVERSE_LANDSCAPE"
        else -> "ORIENT_$o"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        val liveManager = DvcrLiveActivityManager(this)
        liveManager.ensureNotificationChannel()
        LiveActivityManagerHolder.instance = liveManager
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "fr.dvcr.app/live_score_card",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    @Suppress("UNCHECKED_CAST")
                    val data = call.arguments as? Map<String, Any?>
                    if (data == null) {
                        result.success(false)
                    } else {
                        result.success(DvcrLiveScoreNotifier.show(this, data))
                    }
                }
                "dismiss" -> {
                    DvcrLiveScoreNotifier.dismiss(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dvcr/device",
        ).setMethodCallHandler { call, result ->
            if (call.method == "runtimeProfile") {
                val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
                val info = ActivityManager.MemoryInfo()
                am.getMemoryInfo(info)
                val low = am.isLowRamDevice || am.memoryClass <= 192
                result.success(
                    hashMapOf(
                        "lowRam" to low,
                        "memoryClass" to am.memoryClass,
                        "availMem" to info.availMem,
                        "totalMem" to info.totalMem,
                    ),
                )
            } else {
                result.notImplemented()
            }
        }
    }

    private companion object {
        const val TAG = "DVCR"
        /** Délai après chaque essai pour laisser Samsung appliquer l’orientation. */
        const val CHECK_DELAY_MS = 500L
        /** Reprise si aucun candidat n’a marché. */
        const val RETRY_MS = 1200L

        val TALL_CANDIDATES = intArrayOf(
            ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT,
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT,
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT,
            ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE,
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
        )
    }
}
