import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'app_usage_service.dart';

class WorkoutOverlayService extends ChangeNotifier {
  static final WorkoutOverlayService _instance = WorkoutOverlayService._internal();
  factory WorkoutOverlayService() => _instance;
  WorkoutOverlayService._internal();

  final AppUsageService _usageService = AppUsageService();
  
  bool _isOverlayVisible = false;
  String? _currentBlockedApp;
  int _currentReps = 0;
  int _targetReps = 10;
  Timer? _appCheckTimer;
  OverlayEntry? _overlayEntry;

  bool get isOverlayVisible => _isOverlayVisible;
  String? get currentBlockedApp => _currentBlockedApp;
  int get currentReps => _currentReps;
  int get targetReps => _targetReps;

  /// Initialize the overlay service
  void initialize() {
    _startAppMonitoring();
  }

  /// Start monitoring for apps that exceed usage limits
  void _startAppMonitoring() {
    _appCheckTimer?.cancel();
    _appCheckTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      _checkForExceededApps();
    });
  }

  /// Check if any apps have exceeded their usage limits
  void _checkForExceededApps() {
    if (_isOverlayVisible) return; // Don't check if overlay is already showing

    List<AppUsageInfo> exceededApps = _usageService.getAppsNeedingWorkout();
    
    if (exceededApps.isNotEmpty) {
      // For demo purposes, we'll show overlay for the first exceeded app
      // In a real app, you might want to detect which app is currently in foreground
      AppUsageInfo exceededApp = exceededApps.first;
      _showWorkoutOverlay(exceededApp);
    }
  }

  /// Show the workout overlay for a specific app
  void _showWorkoutOverlay(AppUsageInfo app) {
    if (_isOverlayVisible) return;

    _isOverlayVisible = true;
    _currentBlockedApp = app.appName;
    _currentReps = 0;
    _targetReps = app.workoutRepsForCurrentUsage.clamp(5, 20); // Min 5, max 20 reps
    
    notifyListeners();
  }

  /// Manually trigger overlay (for testing purposes)
  void showOverlayForApp(String appName) {
    try {
      AppUsageInfo app = _usageService.trackedApps
          .firstWhere((app) => app.appName == appName);
      
      if (app.needsWorkout) {
        _showWorkoutOverlay(app);
      } else {
        // For testing, show overlay even if workout not needed
        _showWorkoutOverlay(app);
      }
    } catch (e) {
      // App not found, ignore
    }
  }

  /// Perform a workout rep
  void performRep() {
    if (!_isOverlayVisible) return;

    _currentReps++;
    
    if (_currentReps >= _targetReps) {
      _completeWorkout();
    }
    
    notifyListeners();
  }

  /// Complete the workout and hide overlay
  void _completeWorkout() async {
    if (_currentBlockedApp != null) {
      // Find the app and mark workout as completed
      try {
        AppUsageInfo app = _usageService.trackedApps
            .firstWhere((app) => app.appName == _currentBlockedApp);
        
        await _usageService.markWorkoutCompleted(app.packageName);
      } catch (e) {
        // App not found, continue anyway
      }
    }

    _hideOverlay();
  }

  /// Hide the overlay
  void _hideOverlay() {
    _isOverlayVisible = false;
    _currentBlockedApp = null;
    _currentReps = 0;
    _targetReps = 10;
    
    notifyListeners();
  }

  /// Reset workout progress (for testing)
  void resetWorkout() {
    _currentReps = 0;
    notifyListeners();
  }

  /// Force hide overlay (for testing)
  void forceHideOverlay() {
    _hideOverlay();
  }

  /// Get progress percentage
  double get progressPercentage {
    if (_targetReps == 0) return 0.0;
    return (_currentReps / _targetReps).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _appCheckTimer?.cancel();
    _overlayEntry?.remove();
    super.dispose();
  }
}