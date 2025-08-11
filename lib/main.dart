import 'package:flutter/material.dart';
import 'screens/app_usage_screen.dart';
import 'services/app_monitor_service.dart';
import 'services/system_overlay_service.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppMonitorService _monitorService = AppMonitorService();
  final SystemOverlayService _overlayService = SystemOverlayService();

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    _overlayService.initialize();
    await _monitorService.initialize();
    
    // Start monitoring after a delay to ensure app is ready
    Future.delayed(const Duration(seconds: 2), () {
      _checkPermissionsAndStartMonitoring();
    });
  }

  Future<void> _checkPermissionsAndStartMonitoring() async {
    bool hasOverlayPermission = await _monitorService.checkOverlayPermission();
    bool hasAccessibilityPermission = await _monitorService.checkAccessibilityPermission();
    
    if (hasOverlayPermission && hasAccessibilityPermission) {
      await _monitorService.startMonitoring();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'App Usage Tracker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const AppUsageScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}




