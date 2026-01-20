import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/task_model.dart';
import '../services/emotion_detection_service.dart';
import '../widgets/face_status_badge.dart';
import '../widgets/task_instruction_card.dart';
import '../widgets/task_list_item.dart';
import 'success_screen.dart';

/// Main emotion detection page with camera preview and task management
class EmotionDetectionPage extends StatefulWidget {
  const EmotionDetectionPage({Key? key}) : super(key: key);

  @override
  State<EmotionDetectionPage> createState() => _EmotionDetectionPageState();
}

class _EmotionDetectionPageState extends State<EmotionDetectionPage> {
  final EmotionDetectionService _detectionService = EmotionDetectionService();

  StreamSubscription? _subscription;
  bool isDetecting = false;
  bool hasPermission = false;
  bool _isNavigating = false; // Guard to prevent multiple navigations
  Map<String, dynamic> emotionData = {};

  List<TaskModel> tasks = TaskModel.getDefaultTasks(
    isSmile: true,
    isBlink: true,
    isMotion: true,
  );

  int _detectionCounter = 0;
  int _blinkCounter = 0; // Separate counter for blinks (accumulative)
  static const int _requiredDetections = 10;
  static const int _requiredBlinks =
      3; // Blinks needed (doesn't need to be consecutive)

  @override
  void initState() {
    super.initState();
    _setupEmotionStream();
  }

  void _setupEmotionStream() {
    _subscription = _detectionService.emotionStream.listen(
      (data) {
        setState(() {
          emotionData = data;
        });
        _checkActiveTasks();
      },
      onError: (error) {
        print('Error: $error');
        _showError(error.toString());
      },
    );
  }

  void _checkActiveTasks() {
    if (!isDetecting) return;

    final faceDetected = emotionData['faceDetected'] ?? false;
    if (!faceDetected) {
      _detectionCounter = 0;
      return;
    }

    for (int i = 0; i < tasks.length; i++) {
      final task = tasks[i];

      if (!task.active || task.completed) {
        continue;
      }

      bool taskConditionMet = _checkTaskCondition(task.label);

      // Special handling for Blink - accumulates instead of requiring consecutive
      if (task.label == 'Blink') {
        if (taskConditionMet) {
          _blinkCounter++;
          if (_blinkCounter >= _requiredBlinks) {
            _completeTask(i);
          }
        }
        // Don't reset blink counter on non-blink frame
      } else {
        // For Smile and Motion - require consecutive detections
        if (taskConditionMet) {
          _detectionCounter++;
          if (_detectionCounter >= _requiredDetections) {
            _completeTask(i);
          }
        } else {
          _detectionCounter = 0;
        }
      }

      break;
    }
  }

  bool _checkTaskCondition(String taskLabel) {
    switch (taskLabel) {
      case 'Smile':
        return emotionData['isSmiling'] ?? false;
      case 'Blink':
        return emotionData['isBlinking'] ?? false;
      case 'Motion':
        final headY = (emotionData['headRotationY'] ?? 0.0).abs();
        final headX = (emotionData['headRotationX'] ?? 0.0).abs();
        final headZ = (emotionData['headRotationZ'] ?? 0.0).abs();
        return headY > 1.5 || headX > 1.5 || headZ > 1.5;
      default:
        return false;
    }
  }

  void _completeTask(int taskIndex) {
    setState(() {
      tasks[taskIndex].complete();
      _detectionCounter = 0;
    });

    _showSuccess('✓ ${tasks[taskIndex].label} completed!');

    Future.delayed(const Duration(milliseconds: 800), () {
      if (_checkAllTasksCompleted()) {
        _onAllTasksCompleted();
      }
    });
  }

  bool _checkAllTasksCompleted() {
    return tasks.every((task) => task.completed);
  }

  void _onAllTasksCompleted() {
    // Prevent multiple navigations
    if (_isNavigating) return;
    _isNavigating = true;

    _stopDetection();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SuccessScreen()),
    ).then((_) {
      // Reset flag when returning from success screen
      _isNavigating = false;
    });
  }

  Future<void> _startDetection() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      try {
        await _detectionService.startDetection();
        setState(() {
          isDetecting = true;
          hasPermission = true;
          _detectionCounter = 0;
          _blinkCounter = 0;
          // Reset tasks
          for (var task in tasks) {
            task.reset();
          }
        });
      } on PlatformException catch (e) {
        _showError("Failed to start: ${e.message}");
      }
    } else {
      _showError("Camera permission is required");
    }
  }

  Future<void> _stopDetection() async {
    try {
      await _detectionService.stopDetection();
      setState(() {
        isDetecting = false;
        emotionData = {};
      });
    } on PlatformException catch (e) {
      _showError("Failed to stop: ${e.message}");
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(milliseconds: 800),
      ),
    );
  }

  TaskModel? _getActiveTask() {
    try {
      return tasks.firstWhere((task) => task.active);
    } catch (e) {
      return null;
    }
  }

  double _getOverallProgress() {
    final completedCount = tasks.where((task) => task.completed).length;
    return (completedCount / tasks.length).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _detectionService.safeStopDetection();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faceDetected = emotionData['faceDetected'] ?? false;
    final activeTask = _getActiveTask();
    final progress = _getOverallProgress();
    final detectionProgress = (_detectionCounter / _requiredDetections).clamp(
      0.0,
      1.0,
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildCameraPreview(),
          if (isDetecting) ...[
            _buildTopBar(progress, faceDetected),
            if (activeTask != null)
              _buildTaskInstruction(
                activeTask,
                faceDetected,
                detectionProgress,
              ),
            //remove for now
            //_buildBottomTaskList(context),
          ],
          if (!isDetecting) _buildStartButton(),
        ],
      ),
    );
  }

  Widget _buildCameraPreview() {
    if (isDetecting) {
      return AndroidView(
        viewType: 'camera_preview',
        layoutDirection: TextDirection.ltr,
        hitTestBehavior: PlatformViewHitTestBehavior.translucent,
      );
    }
    return const Center(
      child: Icon(Icons.camera_alt, size: 80, color: Colors.white54),
    );
  }

  Widget _buildTopBar(double progress, bool faceDetected) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black.withOpacity(0.85), Colors.transparent],
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Liveness Detection',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FaceStatusBadge(faceDetected: faceDetected),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.teal),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskInstruction(
    TaskModel task,
    bool faceDetected,
    double detectionProgress,
  ) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 80,
      left: 20,
      right: 20,
      child: TaskInstructionCard(
        task: task,
        faceDetected: faceDetected,
        detectionProgress: detectionProgress,
        allTasks: tasks,
      ),
    );
  }

  Widget _buildBottomTaskList(BuildContext context) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).padding.bottom + 20,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...tasks.asMap().entries.map((entry) {
              return TaskListItem(task: entry.value, index: entry.key);
            }).toList(),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _stopDetection,
              icon: const Icon(Icons.stop),
              label: const Text('Cancel'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartButton() {
    return Positioned(
      bottom: 40,
      left: 20,
      right: 20,
      child: ElevatedButton.icon(
        onPressed: _startDetection,
        icon: const Icon(Icons.play_arrow),
        label: const Text('Start Verification'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
