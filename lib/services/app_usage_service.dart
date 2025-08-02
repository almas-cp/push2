import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:usage_stats/usage_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppUsageInfo {
  final String packageName;
  final String appName;
  final int totalTimeInForeground;
  final DateTime firstTimeStamp;
  final DateTime lastTimeStamp;
  final int usageLimit; // in minutes
  final bool isBlocked;

  AppUsageInfo({
    required this.packageName,
    required this.appName,
    required this.totalTimeInForeground,
    required this.firstTimeStamp,
    required this.lastTimeStamp,
    required this.usageLimit,
    required this.isBlocked,
  });

  double get usageInMinutes => totalTimeInForeground / (1000 * 60);
  double get usageInHours => usageInMinutes / 60;
  bool get isLimitExceeded => usageInMinutes > usageLimit;
  double get usagePercentage => usageLimit > 0 ? (usageInMinutes / usageLimit) * 100 : 0;
}

class AppUsageService extends ChangeNotifier {
  static final AppUsageService _instance = AppUsageService._internal();
  factory AppUsageService() => _instance;
  AppUsageService._internal();

  List<AppUsageInfo> _trackedApps = [];
  bool _isPermissionGranted = false;
  Timer? _usageCheckTimer;

  // Default apps to track with their common package names
  final Map<String, String> _defaultTrackedApps = {
    'com.instagram.android': 'Instagram',
    'com.zhiliaoapp.musically': 'TikTok',
    'com.facebook.katana': 'Facebook',
    'com.twitter.android': 'Twitter',
    'com.snapchat.android': 'Snapchat',
    'com.youtube.android': 'YouTube',
    'com.whatsapp': 'WhatsApp',
  };

  List<AppUsageInfo> get trackedApps => _trackedApps;
  bool get isPermissionGranted => _isPermissionGranted;

  /// Initialize the service and start monitoring
  Future<bool> initialize() async {
    await _checkPermissions();
    if (_isPermissionGranted) {
      await _loadUsageLimits();
      await updateUsageStats();
      _startPeriodicCheck();
      return true;
    }
    return false;
  }

  /// Check and request usage access permissions
  Future<void> _checkPermissions() async {
    try {
      // Check if usage access permission is granted
      _isPermissionGranted = await UsageStats.checkUsagePermission() ?? false;
      
      if (!_isPermissionGranted) {
        // Request permission - this will open the usage access settings
        await UsageStats.grantUsagePermission();
        // Check again after user returns from settings
        _isPermissionGranted = await UsageStats.checkUsagePermission() ?? false;
      }
    } catch (e) {
      debugPrint('Error checking permissions: $e');
      _isPermissionGranted = false;
    }
    notifyListeners();
  }

  /// Request usage access permission
  Future<bool> requestPermission() async {
    await _checkPermissions();
    return _isPermissionGranted;
  }

  /// Update usage statistics for tracked apps
  Future<void> updateUsageStats() async {
    if (!_isPermissionGranted) return;

    try {
      // Get usage stats for today
      DateTime endDate = DateTime.now();
      DateTime startDate = DateTime(endDate.year, endDate.month, endDate.day);

      List<UsageInfo> usageStats = await UsageStats.queryUsageStats(startDate, endDate);
      
      List<AppUsageInfo> updatedApps = [];

      for (String packageName in _defaultTrackedApps.keys) {
        String appName = _defaultTrackedApps[packageName]!;
        
        // Find usage info for this app
        UsageInfo? appUsage;
        try {
          appUsage = usageStats.firstWhere(
            (usage) => usage.packageName == packageName,
          );
        } catch (e) {
          appUsage = UsageInfo(
            packageName: packageName,
            totalTimeInForeground: '0',
            firstTimeStamp: startDate.millisecondsSinceEpoch.toString(),
            lastTimeStamp: startDate.millisecondsSinceEpoch.toString(),
          );
        }

        // Get stored usage limit
        int usageLimit = await _getUsageLimit(packageName);
        
        AppUsageInfo appInfo = AppUsageInfo(
          packageName: packageName,
          appName: appName,
          totalTimeInForeground: int.tryParse(appUsage.totalTimeInForeground ?? '0') ?? 0,
          firstTimeStamp: DateTime.fromMillisecondsSinceEpoch(int.tryParse(appUsage.firstTimeStamp ?? '0') ?? 0),
          lastTimeStamp: DateTime.fromMillisecondsSinceEpoch(int.tryParse(appUsage.lastTimeStamp ?? '0') ?? 0),
          usageLimit: usageLimit,
          isBlocked: false, // Will be updated based on usage
        );

        updatedApps.add(appInfo);
      }

      _trackedApps = updatedApps;
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating usage stats: $e');
    }
  }

  /// Set usage limit for a specific app (in minutes)
  Future<void> setUsageLimit(String packageName, int limitMinutes) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt('usage_limit_$packageName', limitMinutes);
    
    // Update the app info in the list
    int index = _trackedApps.indexWhere((app) => app.packageName == packageName);
    if (index != -1) {
      AppUsageInfo oldApp = _trackedApps[index];
      _trackedApps[index] = AppUsageInfo(
        packageName: oldApp.packageName,
        appName: oldApp.appName,
        totalTimeInForeground: oldApp.totalTimeInForeground,
        firstTimeStamp: oldApp.firstTimeStamp,
        lastTimeStamp: oldApp.lastTimeStamp,
        usageLimit: limitMinutes,
        isBlocked: oldApp.isBlocked,
      );
      notifyListeners();
    }
  }

  /// Get usage limit for a specific app
  Future<int> _getUsageLimit(String packageName) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getInt('usage_limit_$packageName') ?? 60; // Default 60 minutes
  }

  /// Load usage limits for all tracked apps
  Future<void> _loadUsageLimits() async {
    // This will be called during initialization to load stored limits
    for (String packageName in _defaultTrackedApps.keys) {
      await _getUsageLimit(packageName);
    }
  }

  /// Check if any app has exceeded its usage limit
  List<AppUsageInfo> getAppsExceedingLimit() {
    return _trackedApps.where((app) => app.isLimitExceeded).toList();
  }

  /// Get total usage across all tracked apps (in minutes)
  double getTotalUsageMinutes() {
    return _trackedApps.fold(0.0, (sum, app) => sum + app.usageInMinutes);
  }

  /// Start periodic usage checking (every 5 minutes)
  void _startPeriodicCheck() {
    _usageCheckTimer?.cancel();
    _usageCheckTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      updateUsageStats();
    });
  }

  /// Stop periodic checking
  void stopMonitoring() {
    _usageCheckTimer?.cancel();
  }

  /// Add a custom app to track
  Future<void> addCustomApp(String packageName, String appName, {int limitMinutes = 60}) async {
    if (!_defaultTrackedApps.containsKey(packageName)) {
      _defaultTrackedApps[packageName] = appName;
      await setUsageLimit(packageName, limitMinutes);
      await updateUsageStats();
    }
  }

  /// Remove an app from tracking
  void removeApp(String packageName) {
    _defaultTrackedApps.remove(packageName);
    _trackedApps.removeWhere((app) => app.packageName == packageName);
    notifyListeners();
  }

  /// Get usage stats for the last 7 days
  Future<Map<DateTime, List<AppUsageInfo>>> getWeeklyUsageStats() async {
    if (!_isPermissionGranted) return {};

    Map<DateTime, List<AppUsageInfo>> weeklyStats = {};
    
    for (int i = 0; i < 7; i++) {
      DateTime date = DateTime.now().subtract(Duration(days: i));
      DateTime startDate = DateTime(date.year, date.month, date.day);
      DateTime endDate = startDate.add(const Duration(days: 1));

      try {
        List<UsageInfo> usageStats = await UsageStats.queryUsageStats(startDate, endDate);
        
        List<AppUsageInfo> dayStats = [];
        for (String packageName in _defaultTrackedApps.keys) {
          String appName = _defaultTrackedApps[packageName]!;
          
          UsageInfo? appUsage;
          try {
            appUsage = usageStats.firstWhere(
              (usage) => usage.packageName == packageName,
            );
          } catch (e) {
            appUsage = UsageInfo(
              packageName: packageName,
              totalTimeInForeground: '0',
              firstTimeStamp: startDate.millisecondsSinceEpoch.toString(),
              lastTimeStamp: startDate.millisecondsSinceEpoch.toString(),
            );
          }

          int usageLimit = await _getUsageLimit(packageName);
          
          AppUsageInfo appInfo = AppUsageInfo(
            packageName: packageName,
            appName: appName,
            totalTimeInForeground: int.tryParse(appUsage.totalTimeInForeground ?? '0') ?? 0,
            firstTimeStamp: DateTime.fromMillisecondsSinceEpoch(int.tryParse(appUsage.firstTimeStamp ?? '0') ?? 0),
            lastTimeStamp: DateTime.fromMillisecondsSinceEpoch(int.tryParse(appUsage.lastTimeStamp ?? '0') ?? 0),
            usageLimit: usageLimit,
            isBlocked: false,
          );

          dayStats.add(appInfo);
        }
        
        weeklyStats[startDate] = dayStats;
      } catch (e) {
        debugPrint('Error getting usage stats for $date: $e');
      }
    }

    return weeklyStats;
  }

  @override
  void dispose() {
    _usageCheckTimer?.cancel();
    super.dispose();
  }
}