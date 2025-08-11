import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'app_usage_service.dart';

class SystemOverlayService extends ChangeNotifier {
  static final SystemOverlayService _instance = SystemOverlayService._internal();
  factory SystemOverlayService() => _instance;
  SystemOverlayService._internal();

  static const MethodChannel _channel = MethodChannel('com.example.push2/overlay');
  
  final AppUsageService _usageService = AppUsageService();
  
  bool _isOverlayVisible = false;
  AppUsageInfo? _currentBlockedApp;
  int _currentReps = 0;
  int _targetReps = 10;

  bool get isOverlayVisible => _isOverlayVisible;
  AppUsageInfo? get currentBlockedApp => _currentBlockedApp;
  int get currentReps => _currentReps;
  int get targetReps => _targetReps;
  double get progressPercentage => _targetReps > 0 ? (_currentReps / _targetReps).clamp(0.0, 1.0) : 0.0;

  /// Check if overlay permission is granted
  Future<bool> checkOverlayPermission() async {
    try {
      final bool result = await _channel.invokeMethod('checkOverlayPermission');
      return result;
    } on PlatformException catch (e) {
      debugPrint('Error checking overlay permission: $e');
      return false;
    }
  }

  /// Request overlay permission
  Future<bool> requestOverlayPermission() async {
    try {
      final bool result = await _channel.invokeMethod('requestOverlayPermission');
      return result;
    } on PlatformException catch (e) {
      debugPrint('Error requesting overlay permission: $e');
      return false;
    }
  }

  /// Show overlay for a specific app
  Future<void> showOverlayForApp(AppUsageInfo app) async {
    if (_isOverlayVisible) return;

    _isOverlayVisible = true;
    _currentBlockedApp = app;
    _currentReps = 0;
    _targetReps = app.workoutRepsForCurrentUsage.clamp(5, 20);

    try {
      await _channel.invokeMethod('showOverlay', {
        'appName': app.appName,
        'targetReps': _targetReps,
      });
    } on PlatformException catch (e) {
      debugPrint('Error showing overlay: $e');
    }

    notifyListeners();
  }

  /// Hide the overlay
  Future<void> hideOverlay() async {
    if (!_isOverlayVisible) return;

    _isOverlayVisible = false;
    _currentBlockedApp = null;
    _currentReps = 0;
    _targetReps = 10;

    try {
      await _channel.invokeMethod('hideOverlay');
    } on PlatformException catch (e) {
      debugPrint('Error hiding overlay: $e');
    }

    notifyListeners();
  }

  /// Perform a workout rep
  Future<void> performRep() async {
    if (!_isOverlayVisible) return;

    _currentReps++;
    
    try {
      await _channel.invokeMethod('updateReps', {
        'currentReps': _currentReps,
        'targetReps': _targetReps,
      });
    } on PlatformException catch (e) {
      debugPrint('Error updating reps: $e');
    }

    if (_currentReps >= _targetReps) {
      await _completeWorkout();
    }

    notifyListeners();
  }

  /// Complete the workout
  Future<void> _completeWorkout() async {
    if (_currentBlockedApp != null) {
      await _usageService.markWorkoutCompleted(_currentBlockedApp!.packageName);
    }

    // Show completion for 2 seconds then hide
    try {
      await _channel.invokeMethod('showCompletion');
    } on PlatformException catch (e) {
      debugPrint('Error showing completion: $e');
    }

    Timer(const Duration(seconds: 2), () {
      hideOverlay();
    });
  }

  /// Initialize the service and set up method channel handler
  void initialize() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  /// Handle method calls from native side
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onRepPerformed':
        await performRep();
        break;
      case 'onOverlayClosed':
        await hideOverlay();
        break;
      default:
        throw MissingPluginException('Unknown method ${call.method}');
    }
  }
}