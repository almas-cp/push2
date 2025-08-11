package com.example.push2

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Intent
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import io.flutter.plugin.common.MethodChannel

class ForegroundAppService : AccessibilityService() {
    
    companion object {
        private const val TAG = "ForegroundAppService"
        private var instance: ForegroundAppService? = null
        private var methodChannel: MethodChannel? = null
        
        fun setMethodChannel(channel: MethodChannel) {
            methodChannel = channel
        }
        
        fun getInstance(): ForegroundAppService? = instance
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        
        Log.d(TAG, "Accessibility service connected")
        
        // Configure the service
        val info = AccessibilityServiceInfo().apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            flags = AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS
            notificationTimeout = 100
        }
        
        serviceInfo = info
        
        // Notify Flutter that service is ready
        methodChannel?.invokeMethod("onAccessibilityServiceConnected", null)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            val packageName = event.packageName?.toString()
            val className = event.className?.toString()
            
            if (packageName != null && className != null) {
                // Filter out system UI and non-app packages
                if (isUserApp(packageName)) {
                    Log.d(TAG, "Foreground app changed: $packageName ($className)")
                    
                    // Send to Flutter
                    val data = mapOf(
                        "packageName" to packageName,
                        "className" to className,
                        "timestamp" to System.currentTimeMillis()
                    )
                    
                    methodChannel?.invokeMethod("onForegroundAppChanged", data)
                }
            }
        }
    }
    
    private fun isUserApp(packageName: String): Boolean {
        // Filter out system apps and services
        val systemPackages = setOf(
            "com.android.systemui",
            "com.android.launcher",
            "com.android.launcher3",
            "com.google.android.gms",
            "com.google.android.gsf",
            "com.oplus.safecenter",
            "com.oplus.vdc",
            "com.oplus.romupdate",
            "com.android.settings",
            "com.android.inputmethod",
            "android",
            "com.example.push2" // Our own app
        )
        
        // Check if it's a system package or our own app
        if (systemPackages.any { packageName.startsWith(it) }) {
            return false
        }
        
        // Additional filtering for common system patterns
        if (packageName.startsWith("com.android.") && 
            !packageName.contains("chrome") && 
            !packageName.contains("youtube")) {
            return false
        }
        
        if (packageName.startsWith("com.google.android.") &&
            !packageName.contains("youtube") &&
            !packageName.contains("chrome") &&
            !packageName.contains("maps")) {
            return false
        }
        
        return true
    }

    override fun onInterrupt() {
        Log.d(TAG, "Accessibility service interrupted")
    }
    
    override fun onDestroy() {
        super.onDestroy()
        instance = null
        Log.d(TAG, "Accessibility service destroyed")
    }
}