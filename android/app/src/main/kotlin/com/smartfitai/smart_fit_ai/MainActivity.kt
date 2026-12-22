package com.smartfitai.smart_fit_ai

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.speech.RecognizerIntent
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private val recognizer = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        val text = if (it.resultCode == Activity.RESULT_OK)
            it.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull() else null
        pending?.success(text)
        pending = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "trackerfit/dictation")
            .setMethodCallHandler { call, result ->
                if (call.method != "listen") {
                    result.notImplemented()
                } else if (pending != null) {
                    result.error("busy", "El dictado ya está activo.", null)
                } else {
                    pending = result
                    val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-PE")
                        putExtra(RecognizerIntent.EXTRA_PROMPT, "Dicta tu consulta para TrackerFit")
                    }
                    try {
                        recognizer.launch(intent)
                    } catch (e: ActivityNotFoundException) {
                        pending = null
                        result.error("unavailable", "Activa el reconocimiento de voz de Android o escribe tu consulta.", null)
                    }
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "trackerfit/links")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("invalid_args", "URL vacía.", null)
                        } else {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                                startActivity(intent)
                                result.success(true)
                            } catch (e: ActivityNotFoundException) {
                                result.error("unavailable", "No se encontró una app para abrir el enlace.", null)
                            }
                        }
                    }
                    "openApp" -> {
                        val packageName = call.argument<String>("packageName")
                        if (packageName.isNullOrBlank()) {
                            result.error("invalid_args", "Nombre de paquete vacío.", null)
                        } else {
                            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
                            if (launchIntent != null) {
                                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(launchIntent)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        }
                    }
                    "openHealthConnectSettings" -> {
                        try {
                            val intent = Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS").apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            val fallback = packageManager.getLaunchIntentForPackage("com.google.android.apps.healthdata")
                            if (fallback != null) {
                                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(fallback)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
