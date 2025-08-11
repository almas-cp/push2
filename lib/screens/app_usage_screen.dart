import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../services/app_usage_service.dart';
import '../services/app_monitor_service.dart';
import '../services/system_overlay_service.dart';

class AppUsageScreen extends StatefulWidget {
  const AppUsageScreen({super.key});

  @override
  State<AppUsageScreen> createState() => _AppUsageScreenState();
}

class _AppUsageScreenState extends State<AppUsageScreen> {
  final AppUsageService _usageService = AppUsageService();
  final AppMonitorService _monitorService = AppMonitorService();
  final SystemOverlayService _overlayService = SystemOverlayService();
  bool _isLoading = true;
  bool _permissionGranted = false;
  bool _overlayPermissionGranted = false;
  bool _accessibilityPermissionGranted = false;

  @override
  void initState() {
    super.initState();
    _initializeUsageTracking();
  }

  Future<void> _initializeUsageTracking() async {
    setState(() => _isLoading = true);
    
    bool initialized = await _usageService.initialize();
    bool overlayPermission = await _monitorService.checkOverlayPermission();
    bool accessibilityPermission = await _monitorService.checkAccessibilityPermission();
    
    setState(() {
      _permissionGranted = initialized;
      _overlayPermissionGranted = overlayPermission;
      _accessibilityPermissionGranted = accessibilityPermission;
      _isLoading = false;
    });

    if (initialized) {
      // Listen to usage service updates
      _usageService.addListener(() {
        if (mounted) setState(() {});
      });
      
      // Listen to monitor service updates
      _monitorService.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _requestPermission() async {
    bool granted = await _usageService.requestPermission();
    setState(() => _permissionGranted = granted);
    
    if (granted) {
      await _usageService.updateUsageStats();
    }
  }

  Future<void> _showUsageLimitDialog(AppUsageInfo app) async {
    final TextEditingController controller = TextEditingController(
      text: app.usageLimit.toString(),
    );

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Set Usage Limit for ${app.appName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Current usage: ${app.usageInMinutes.toStringAsFixed(1)} minutes'),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Usage limit (minutes)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              int? limit = int.tryParse(controller.text);
              if (limit != null && limit > 0) {
                await _usageService.setUsageLimit(app.packageName, limit);
                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text('Set Limit'),
          ),
        ],
      ),
    );
  }

  String _formatDuration(double minutes) {
    if (minutes < 60) {
      return '${minutes.toStringAsFixed(0)}m';
    } else {
      int hours = (minutes / 60).floor();
      int remainingMinutes = (minutes % 60).floor();
      return '${hours}h ${remainingMinutes}m';
    }
  }

  Color _getUsageColor(AppUsageInfo app) {
    double percentage = app.usagePercentage;
    if (percentage >= 100) return Colors.red;
    if (percentage >= 80) return Colors.orange;
    if (percentage >= 60) return Colors.yellow[700]!;
    return Colors.green;
  }

  Widget _buildPermissionScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.security,
              size: 80,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 24),
            const Text(
              'Usage Access Permission Required',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text(
              'To track app usage, this app needs access to usage statistics. '
              'This permission allows monitoring which apps you use and for how long.',
              style: TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _requestPermission,
              icon: const Icon(Icons.settings),
              label: const Text('Grant Permission'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppUsageCard(AppUsageInfo app) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.phone_android,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.appName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Used ${_formatDuration(app.usageInMinutes)} of ${app.usageLimit}m limit',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showUsageLimitDialog(app),
                  icon: const Icon(Icons.edit),
                  tooltip: 'Edit limit',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: (app.usagePercentage / 100).clamp(0.0, 1.0),
                    backgroundColor: Colors.grey[300],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _getUsageColor(app),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${app.usagePercentage.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _getUsageColor(app),
                  ),
                ),
              ],
            ),
            if (app.isLimitExceeded) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning, color: Colors.red, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      'Limit exceeded',
                      style: TextStyle(color: Colors.red, fontSize: 12),
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _testOverlayForApp(app),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'Test Overlay',
                            style: TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatsOverview() {
    double totalUsage = _usageService.getTotalUsageMinutes();
    List<AppUsageInfo> exceededApps = _usageService.getAppsExceedingLimit();

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Today\'s Overview',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Total Usage',
                    _formatDuration(totalUsage),
                    Icons.access_time,
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    'Apps Over Limit',
                    '${exceededApps.length}',
                    Icons.warning,
                    Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (!_permissionGranted) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('App Usage Tracker'),
        ),
        body: _buildPermissionScreen(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('App Usage Tracker'),
        actions: [
          IconButton(
            onPressed: () async {
              await _usageService.updateUsageStats();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _usageService.updateUsageStats();
        },
        child: ListView(
          children: [
            _buildStatsOverview(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Tracked Apps',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ..._usageService.trackedApps.map(_buildAppUsageCard),
            if (kDebugMode) _buildDebugSection(),
            if (kDebugMode) _buildForegroundAppSection(),
            const SizedBox(height: 80), // Extra space at bottom
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          // Show dialog to add custom app
          _showAddAppDialog();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add App'),
      ),
    );
  }

  Future<void> _showAddAppDialog() async {
    final packageController = TextEditingController();
    final nameController = TextEditingController();
    final limitController = TextEditingController(text: '60');

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Custom App'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: packageController,
              decoration: const InputDecoration(
                labelText: 'Package Name (e.g., com.example.app)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'App Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: limitController,
              decoration: const InputDecoration(
                labelText: 'Usage limit (minutes)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (packageController.text.isNotEmpty && nameController.text.isNotEmpty) {
                int limit = int.tryParse(limitController.text) ?? 60;
                await _usageService.addCustomApp(
                  packageController.text,
                  nameController.text,
                  limitMinutes: limit,
                );
                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildDebugSection() {
    return Card(
      margin: const EdgeInsets.all(16),
      color: Colors.orange.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bug_report, color: Colors.orange[700]),
                const SizedBox(width: 8),
                Text(
                  'Debug Controls',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[700],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Test the workout overlay system:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    if (!_overlayPermissionGranted) {
                      await _requestOverlayPermission();
                      return;
                    }
                    
                    // Find first app that exceeds limit or simulate one
                    List<AppUsageInfo> exceededApps = _usageService.getAppsExceedingLimit();
                    if (exceededApps.isNotEmpty) {
                      await _overlayService.showOverlayForApp(exceededApps.first);
                    } else {
                      // Show overlay for Instagram as demo
                      AppUsageInfo? instagramApp = _usageService.trackedApps
                          .where((app) => app.appName == 'Instagram')
                          .firstOrNull;
                      if (instagramApp != null) {
                        await _overlayService.showOverlayForApp(instagramApp);
                      }
                    }
                  },
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: Text(_overlayPermissionGranted ? 'Show Overlay' : 'Grant Overlay'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _overlayPermissionGranted ? Colors.green : Colors.orange,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (!_accessibilityPermissionGranted) {
                      await _requestAccessibilityPermission();
                      return;
                    }
                  },
                  icon: const Icon(Icons.accessibility, size: 16),
                  label: Text(_accessibilityPermissionGranted ? 'Accessibility ✓' : 'Grant Access'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accessibilityPermissionGranted ? Colors.green : Colors.red,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    await _usageService.resetWorkoutCompletions();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Workout completions reset')),
                    );
                  },
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Reset Workouts'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    await _overlayService.hideOverlay();
                  },
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Hide Overlay'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (_monitorService.isMonitoring) {
                      _monitorService.stopMonitoring();
                    } else {
                      await _monitorService.startMonitoring();
                    }
                    setState(() {});
                  },
                  icon: Icon(_monitorService.isMonitoring ? Icons.stop : Icons.play_arrow, size: 16),
                  label: Text(_monitorService.isMonitoring ? 'Stop Monitor' : 'Start Monitor'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _monitorService.isMonitoring ? Colors.red : Colors.blue,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Instructions:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '1. Grant overlay permission',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    '2. Grant accessibility permission',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    '3. Start monitoring',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    '4. Set app limits to 1 minute for testing',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    '5. Open exceeded apps to see system overlay',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Monitor: ${_monitorService.isMonitoring ? "Active" : "Stopped"} | Accessibility: ${_accessibilityPermissionGranted ? "✓" : "✗"}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _monitorService.isMonitoring && _accessibilityPermissionGranted ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _testOverlayForApp(AppUsageInfo app) async {
    if (!_overlayPermissionGranted) {
      await _requestOverlayPermission();
      return;
    }
    
    await _overlayService.showOverlayForApp(app);
  }

  Widget _buildForegroundAppSection() {
    return Card(
      margin: const EdgeInsets.all(16),
      color: Colors.blue.withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.smartphone, color: Colors.blue[700]),
                const SizedBox(width: 8),
                Text(
                  'Foreground App Detection',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[700],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current App:',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _monitorService.currentAppName ?? 'No app detected',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (_monitorService.currentForegroundApp != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Package: ${_monitorService.currentForegroundApp}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This shows the actual app currently in the foreground. When you switch apps, it should update immediately.',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestOverlayPermission() async {
    bool granted = await _monitorService.requestOverlayPermission();
    setState(() {
      _overlayPermissionGranted = granted;
    });
    
    if (granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Overlay permission granted!')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please grant overlay permission in settings')),
      );
    }
  }

  Future<void> _requestAccessibilityPermission() async {
    await _monitorService.requestAccessibilityPermission();
    
    // Check again after a delay
    Future.delayed(const Duration(seconds: 2), () async {
      bool granted = await _monitorService.checkAccessibilityPermission();
      setState(() {
        _accessibilityPermissionGranted = granted;
      });
      
      if (granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Accessibility permission granted!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enable accessibility service in settings')),
        );
      }
    });
  }

  @override
  void dispose() {
    _usageService.removeListener(() {});
    super.dispose();
  }
}