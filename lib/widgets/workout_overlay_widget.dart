import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../services/workout_overlay_service.dart';

class WorkoutOverlayWidget extends StatefulWidget {
  const WorkoutOverlayWidget({super.key});

  @override
  State<WorkoutOverlayWidget> createState() => _WorkoutOverlayWidgetState();
}

class _WorkoutOverlayWidgetState extends State<WorkoutOverlayWidget>
    with TickerProviderStateMixin {
  final WorkoutOverlayService _overlayService = WorkoutOverlayService();
  late AnimationController _pulseController;
  late AnimationController _repController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    )..repeat(reverse: true);
    
    _repController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _repController,
      curve: Curves.elasticOut,
    ));

    _overlayService.addListener(_onOverlayStateChanged);
  }

  void _onOverlayStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _performRep() {
    _overlayService.performRep();
    _repController.forward().then((_) {
      _repController.reverse();
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _repController.dispose();
    _overlayService.removeListener(_onOverlayStateChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_overlayService.isOverlayVisible) {
      return const SizedBox.shrink();
    }

    return Material(
      color: Colors.black.withOpacity(0.8),
      child: Container(
        width: double.infinity,
        height: double.infinity,
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Warning Icon
              AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _pulseAnimation.value,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.2),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.red, width: 3),
                      ),
                      child: const Icon(
                        Icons.block,
                        size: 60,
                        color: Colors.red,
                      ),
                    ),
                  );
                },
              ),
              
              const SizedBox(height: 30),
              
              // Warning Message
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      '⚠️ App Usage Exceeded',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.red[700],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Complete workout to restore access to ${_overlayService.currentBlockedApp}',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Workout Progress
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      'Workout Progress',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Progress Bar
                    Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: LinearProgressIndicator(
                        value: _overlayService.progressPercentage,
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _overlayService.progressPercentage == 1.0
                              ? Colors.green
                              : Colors.blue,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Rep Counter
                    AnimatedBuilder(
                      animation: _scaleAnimation,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _scaleAnimation.value,
                          child: Text(
                            '${_overlayService.currentReps} / ${_overlayService.targetReps}',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: _overlayService.progressPercentage == 1.0
                                  ? Colors.green
                                  : Colors.blue,
                            ),
                          ),
                        );
                      },
                    ),
                    
                    const SizedBox(height: 8),
                    
                    Text(
                      'Push-ups completed',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Workout Button
              if (_overlayService.progressPercentage < 1.0) ...[
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 60),
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _performRep,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 5,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.fitness_center, size: 24),
                        SizedBox(width: 12),
                        Text(
                          'Do Push-up',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                // Completion Message
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green, width: 2),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 48,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Workout Complete!',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Access restored. Overlay will disappear shortly.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.green,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
              
              const SizedBox(height: 30),
              
              // Debug buttons (for testing)
              if (kDebugMode) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton(
                      onPressed: () => _overlayService.resetWorkout(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Reset'),
                    ),
                    ElevatedButton(
                      onPressed: () => _overlayService.forceHideOverlay(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Hide'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}