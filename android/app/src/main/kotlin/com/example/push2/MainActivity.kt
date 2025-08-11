package com.example.push2

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.push2/overlay"
    private val FOREGROUND_CHANNEL = "com.example.push2/foreground"
    private var methodChannel: MethodChannel? = null
    private var foregroundChannel: MethodChannel? = null

    companion object {
        var instance: MainActivity? = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        instance = this
        
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        foregroundChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FOREGROUND_CHANNEL)
        
        // Set up the foreground detection service
        ForegroundAppService.setMethodChannel(foregroundChannel!!)
        
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkOverlayPermission" -> {
                    val hasPermission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(hasPermission)
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        if (!Settings.canDrawOverlays(this)) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                        }
                        result.success(true)
                    } else {
                        result.success(true)
                    }
                }
                "showOverlay" -> {
                    val appName = call.argument<String>("appName") ?: ""
                    val targetReps = call.argument<Int>("targetReps") ?: 10
                    showOverlay(appName, targetReps)
                    result.success(null)
                }
                "hideOverlay" -> {
                    hideOverlay()
                    result.success(null)
                }
                "updateReps" -> {
                    val currentReps = call.argument<Int>("currentReps") ?: 0
                    val targetReps = call.argument<Int>("targetReps") ?: 10
                    updateReps(currentReps, targetReps)
                    result.success(null)
                }
                "showCompletion" -> {
                    showCompletion()
                    result.success(null)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }

        foregroundChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkAccessibilityPermission" -> {
                    val hasPermission = isAccessibilityServiceEnabled()
                    result.success(hasPermission)
                }
                "requestAccessibilityPermission" -> {
                    requestAccessibilityPermission()
                    result.success(null)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun showOverlay(appName: String, targetReps: Int) {
        val intent = Intent(this, OverlayService::class.java).apply {
            action = OverlayService.ACTION_SHOW_OVERLAY
            putExtra(OverlayService.EXTRA_APP_NAME, appName)
            putExtra(OverlayService.EXTRA_TARGET_REPS, targetReps)
        }
        startService(intent)
    }

    private fun hideOverlay() {
        val intent = Intent(this, OverlayService::class.java).apply {
            action = OverlayService.ACTION_HIDE_OVERLAY
        }
        startService(intent)
    }

    private fun updateReps(currentReps: Int, targetReps: Int) {
        val intent = Intent(this, OverlayService::class.java).apply {
            action = OverlayService.ACTION_UPDATE_REPS
            putExtra(OverlayService.EXTRA_CURRENT_REPS, currentReps)
            putExtra(OverlayService.EXTRA_TARGET_REPS, targetReps)
        }
        startService(intent)
    }

    private fun showCompletion() {
        val intent = Intent(this, OverlayService::class.java).apply {
            action = OverlayService.ACTION_SHOW_COMPLETION
        }
        startService(intent)
    }

    fun onRepPerformed() {
        methodChannel?.invokeMethod("onRepPerformed", null)
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val service = "${packageName}/${ForegroundAppService::class.java.name}"
        val enabledServices = android.provider.Settings.Secure.getString(
            contentResolver,
            android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        )
        return enabledServices?.contains(service) ?: false
    }

    private fun requestAccessibilityPermission() {
        val intent = Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS)
        startActivity(intent)
    }

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }
}
