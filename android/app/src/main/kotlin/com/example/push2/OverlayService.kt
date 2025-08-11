package com.example.push2

import android.app.Service
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.ProgressBar
import android.widget.TextView
import android.animation.ObjectAnimator
import android.view.animation.AccelerateDecelerateInterpolator

class OverlayService : Service() {
    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var currentReps = 0
    private var targetReps = 10
    private var appName = ""

    companion object {
        const val ACTION_SHOW_OVERLAY = "com.example.push2.SHOW_OVERLAY"
        const val ACTION_HIDE_OVERLAY = "com.example.push2.HIDE_OVERLAY"
        const val ACTION_UPDATE_REPS = "com.example.push2.UPDATE_REPS"
        const val ACTION_SHOW_COMPLETION = "com.example.push2.SHOW_COMPLETION"
        
        const val EXTRA_APP_NAME = "app_name"
        const val EXTRA_TARGET_REPS = "target_reps"
        const val EXTRA_CURRENT_REPS = "current_reps"
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.let {
            when (it.action) {
                ACTION_SHOW_OVERLAY -> {
                    appName = it.getStringExtra(EXTRA_APP_NAME) ?: ""
                    targetReps = it.getIntExtra(EXTRA_TARGET_REPS, 10)
                    showOverlay()
                }
                ACTION_HIDE_OVERLAY -> {
                    hideOverlay()
                    stopSelf()
                }
                ACTION_UPDATE_REPS -> {
                    currentReps = it.getIntExtra(EXTRA_CURRENT_REPS, 0)
                    targetReps = it.getIntExtra(EXTRA_TARGET_REPS, 10)
                    updateRepsDisplay()
                }
                ACTION_SHOW_COMPLETION -> {
                    showCompletion()
                }
            }
        }
        return START_NOT_STICKY
    }

    private fun showOverlay() {
        if (overlayView != null) return

        // Check overlay permission
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            return
        }

        val layoutInflater = LayoutInflater.from(this)
        overlayView = layoutInflater.inflate(R.layout.overlay_workout, null)

        val layoutParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED,
            PixelFormat.TRANSLUCENT
        )

        layoutParams.gravity = Gravity.CENTER

        overlayView?.let { view ->
            setupOverlayViews(view)
            windowManager?.addView(view, layoutParams)
        }

        // Animate entry
        overlayView?.alpha = 0f
        overlayView?.animate()?.alpha(1f)?.setDuration(300)?.start()
    }

    private fun setupOverlayViews(view: View) {
        val titleText = view.findViewById<TextView>(R.id.tv_warning_title)
        val messageText = view.findViewById<TextView>(R.id.tv_warning_message)
        val repsText = view.findViewById<TextView>(R.id.tv_reps_counter)
        val progressBar = view.findViewById<ProgressBar>(R.id.progress_workout)
        val workoutButton = view.findViewById<Button>(R.id.btn_workout)

        titleText.text = "⚠️ App Usage Exceeded"
        messageText.text = "Complete workout to restore access to $appName"
        
        updateRepsDisplay()

        workoutButton.setOnClickListener {
            performRep()
            // Animate button press
            val scaleX = ObjectAnimator.ofFloat(workoutButton, "scaleX", 1f, 1.2f, 1f)
            val scaleY = ObjectAnimator.ofFloat(workoutButton, "scaleY", 1f, 1.2f, 1f)
            scaleX.duration = 200
            scaleY.duration = 200
            scaleX.interpolator = AccelerateDecelerateInterpolator()
            scaleY.interpolator = AccelerateDecelerateInterpolator()
            scaleX.start()
            scaleY.start()
        }
    }

    private fun updateRepsDisplay() {
        overlayView?.let { view ->
            val repsText = view.findViewById<TextView>(R.id.tv_reps_counter)
            val progressBar = view.findViewById<ProgressBar>(R.id.progress_workout)
            val workoutButton = view.findViewById<Button>(R.id.btn_workout)

            repsText.text = "$currentReps / $targetReps"
            progressBar.max = targetReps
            progressBar.progress = currentReps

            if (currentReps >= targetReps) {
                workoutButton.isEnabled = false
                workoutButton.text = "Workout Complete!"
            }
        }
    }

    private fun performRep() {
        // This will be called from Flutter via method channel
        val intent = Intent().apply {
            setClassName(packageName, "com.example.push2.MainActivity")
            putExtra("method", "onRepPerformed")
        }
        try {
            // Send back to Flutter
            MainActivity.instance?.onRepPerformed()
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun showCompletion() {
        overlayView?.let { view ->
            val titleText = view.findViewById<TextView>(R.id.tv_warning_title)
            val messageText = view.findViewById<TextView>(R.id.tv_warning_message)
            val workoutButton = view.findViewById<Button>(R.id.btn_workout)

            titleText.text = "✅ Workout Complete!"
            messageText.text = "Access restored. Well done!"
            workoutButton.text = "Access Granted"
            workoutButton.isEnabled = false
        }
    }

    private fun hideOverlay() {
        overlayView?.let { view ->
            view.animate()
                .alpha(0f)
                .setDuration(300)
                .withEndAction {
                    windowManager?.removeView(view)
                    overlayView = null
                }
                .start()
        }
    }

    override fun onDestroy() {
        hideOverlay()
        super.onDestroy()
    }
}