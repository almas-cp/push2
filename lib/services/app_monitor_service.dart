import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'app_usage_service.dart';
import 'system_overlay_service.dart';

class AppMonitorService extends ChangeNotifier {
  static final AppMonitorService _instance = AppMonitorService._internal();
  factory AppMonitorService() => _instance;
  AppMonitorService._internal();

  static const MethodChannel _channel = MethodChannel('com.example.push2/foreground');
  
  final AppUsageService _usageService = AppUsageService();
  final SystemOverlayService _overlayService = SystemOverlayService();
  
  String? _currentForegroundApp;
  String? _currentAppName;
  bool _isMonitoring = false;
  bool _accessibilityServiceEnabled = false;

  bool get isMonitoring => _isMonitoring;
  String? get currentForegroundApp => _currentForegroundApp;
  String? get currentAppName => _currentAppName;
  bool get accessibilityServiceEnabled => _accessibilityServiceEnabled;

  /// Initialize the service
  Future<void> initialize() async {
    _channel.setMethodCallHandler(_handleMethodCall);
    await _checkAccessibilityPermission();
  }

  /// Start monitoring app launches
  Future<void> startMonitoring() async {
    if (_isMonitoring) return;

    // Check permissions
    bool hasOverlayPermission = await _overlayService.checkOverlayPermission();
    bool hasAccessibilityPermission = await checkAccessibilityPermission();
    
    if (!hasOverlayPermission) {
      debugPrint('Overlay permission not granted');
      return;
    }
    
    if (!hasAccessibilityPermission) {
      debugPrint('Accessibility permission not granted');
      return;
    }

    _isMonitoring = true;
    debugPrint('App monitoring started');
    notifyListeners();
  }

  /// Stop monitoring app launches
  void stopMonitoring() {
    _isMonitoring = false;
    debugPrint('App monitoring stopped');
    notifyListeners();
  }

  /// Handle method calls from native accessibility service
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onAccessibilityServiceConnected':
        _accessibilityServiceEnabled = true;
        debugPrint('Accessibility service connected');
        notifyListeners();
        break;
      case 'onForegroundAppChanged':
        if (_isMonitoring) {
          final data = Map<String, dynamic>.from(call.arguments);
          final packageName = data['packageName'] as String?;
          final className = data['className'] as String?;
          
          if (packageName != null) {
            await _handleAppLaunch(packageName, className);
          }
        }
        break;
    }
  }

  /// Check accessibility permission
  Future<bool> checkAccessibilityPermission() async {
    try {
      final bool result = await _channel.invokeMethod('checkAccessibilityPermission');
      _accessibilityServiceEnabled = result;
      return result;
    } on PlatformException catch (e) {
      debugPrint('Error checking accessibility permission: $e');
      return false;
    }
  }

  /// Request accessibility permission
  Future<void> requestAccessibilityPermission() async {
    try {
      await _channel.invokeMethod('requestAccessibilityPermission');
    } on PlatformException catch (e) {
      debugPrint('Error requesting accessibility permission: $e');
    }
  }

  /// Check accessibility permission internally
  Future<void> _checkAccessibilityPermission() async {
    _accessibilityServiceEnabled = await checkAccessibilityPermission();
    notifyListeners();
  }

  /// Handle when an app is launched
  Future<void> _handleAppLaunch(String packageName, String? className) async {
    // Skip our own app
    if (packageName.contains('push2') || packageName.contains('com.example.push2')) {
      return;
    }

    // Update current foreground app
    _currentForegroundApp = packageName;
    
    // Find app name from our tracked apps
    AppUsageInfo? trackedApp = _usageService.trackedApps
        .where((app) => app.packageName == packageName)
        .firstOrNull;
    
    _currentAppName = trackedApp?.appName ?? _getAppNameFromPackage(packageName);

    debugPrint('Foreground app changed: $packageName ($_currentAppName)');

    // Check if this app has exceeded its limit and needs workout
    if (trackedApp != null && trackedApp.needsWorkout) {
      debugPrint('App ${trackedApp.appName} needs workout - showing overlay');
      await _overlayService.showOverlayForApp(trackedApp);
    }
    
    notifyListeners();
  }

  /// Get user-friendly app name from package name
  String _getAppNameFromPackage(String packageName) {
    // Common app mappings
    const appNames = {
      'com.whatsapp': 'WhatsApp',
      'com.instagram.android': 'Instagram',
      'com.zhiliaoapp.musically': 'TikTok',
      'com.facebook.katana': 'Facebook',
      'com.twitter.android': 'Twitter',
      'com.snapchat.android': 'Snapchat',
      'com.youtube.android': 'YouTube',
      'com.chrome.android': 'Chrome',
      'com.android.chrome': 'Chrome',
      'com.netflix.mediaclient': 'Netflix',
      'com.spotify.music': 'Spotify',
      'com.tencent.mm': 'WeChat',
      'com.discord': 'Discord',
      'com.reddit.frontpage': 'Reddit',
      'com.linkedin.android': 'LinkedIn',
      'com.pinterest': 'Pinterest',
      'com.amazon.mShop.android.shopping': 'Amazon',
      'com.ubercab': 'Uber',
      'com.airbnb.android': 'Airbnb',
    };
    
    return appNames[packageName] ?? packageName.split('.').last.capitalize();
  }

  /// Request overlay permission
  Future<bool> requestOverlayPermission() async {
    return await _overlayService.requestOverlayPermission();
  }

  /// Check if overlay permission is granted
  Future<bool> checkOverlayPermission() async {
    return await _overlayService.checkOverlayPermission();
  }

  @override
  void dispose() {
    stopMonitoring();
    super.dispose();
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return this[0].toUpperCase() + substring(1);
  }
}