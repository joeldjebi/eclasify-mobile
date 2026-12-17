package com.eclesify.eclesify

import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.os.Build
import android.provider.Settings
import android.util.Rational
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

// AudioServiceActivity : nécessaire pour la lecture en arrière-plan
class MainActivity : AudioServiceActivity() {
    private var pipChannel: MethodChannel? = null

    // Vidéo en lecture à l'écran : l'activité peut passer d'elle-même en image dans l'image
    private var pipArmed = false
    private var pipPlaying = true
    private var inPip = false
    private var receiverRegistered = false

    private val pipReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == ACTION_TOGGLE) pipChannel?.invokeMethod("pipToggle", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Ouvre les réglages de notifications d'Eclesify (autorisation refusée dans l'app)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.eclesify/system").setMethodCallHandler { call, result ->
            if (call.method == "openNotificationSettings") {
                try {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(true)
                } catch (e: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }
        // Image dans l'image (vidéo)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "eclesify/pip")
        pipChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(pipSupported())
                "start" -> result.success(enterPip())
                "setArmed" -> {
                    pipArmed = call.argument<Boolean>("armed") ?: false
                    pipPlaying = call.argument<Boolean>("playing") ?: true
                    updatePipParams()
                    result.success(null)
                }
                "stop" -> result.success(null)
                else -> result.notImplemented()
            }
        }
    }

    private fun pipSupported(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun pipParams(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder().setAspectRatio(Rational(16, 9))
        val fr = Locale.getDefault().language == "fr"
        val title = if (pipPlaying) (if (fr) "Pause" else "Pause") else (if (fr) "Lecture" else "Play")
        val icon = Icon.createWithResource(
            this,
            if (pipPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
        )
        val intent = PendingIntent.getBroadcast(
            this, 0, Intent(ACTION_TOGGLE).setPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        builder.setActions(listOf(RemoteAction(icon, title, title, intent)))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Android 12+ : entrée automatique en quittant l'app pendant la lecture
            builder.setAutoEnterEnabled(pipArmed)
            builder.setSeamlessResizeEnabled(false)
        }
        return builder.build()
    }

    private fun updatePipParams() {
        if (!pipSupported()) return
        try {
            setPictureInPictureParams(pipParams())
        } catch (e: Exception) {
            // Activité en cours de fermeture : rien
        }
    }

    private fun enterPip(): Boolean {
        if (!pipSupported()) return false
        return try {
            enterPictureInPictureMode(pipParams())
        } catch (e: Exception) {
            false
        }
    }

    // Android 8 à 11 : entrée en PiP quand l'utilisateur quitte l'app pendant la lecture
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (pipArmed && Build.VERSION.SDK_INT in Build.VERSION_CODES.O until Build.VERSION_CODES.S) enterPip()
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        inPip = isInPictureInPictureMode
        if (isInPictureInPictureMode) {
            if (!receiverRegistered) {
                val filter = IntentFilter(ACTION_TOGGLE)
                if (Build.VERSION.SDK_INT >= 33) {
                    registerReceiver(pipReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
                } else {
                    registerReceiver(pipReceiver, filter)
                }
                receiverRegistered = true
            }
        } else if (receiverRegistered) {
            unregisterReceiver(pipReceiver)
            receiverRegistered = false
        }
        pipChannel?.invokeMethod("pipMode", mapOf("active" to isInPictureInPictureMode))
    }

    // Arrêt de l'activité pendant le PiP : la fenêtre flottante a été fermée avec la croix
    override fun onStop() {
        if (inPip) {
            inPip = false
            pipChannel?.invokeMethod("pipClosed", null)
        }
        super.onStop()
    }

    override fun onDestroy() {
        if (receiverRegistered) {
            unregisterReceiver(pipReceiver)
            receiverRegistered = false
        }
        super.onDestroy()
    }

    companion object {
        private const val ACTION_TOGGLE = "com.eclesify.eclesify.PIP_TOGGLE"
    }
}
