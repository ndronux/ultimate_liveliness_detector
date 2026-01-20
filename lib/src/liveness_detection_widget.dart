import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';

import 'liveness_config.dart';
import 'models/task_model.dart';
import 'services/emotion_detection_service.dart';
import 'widgets/face_status_badge.dart';
import 'widgets/task_instruction_card.dart';
import 'screens/success_screen.dart';

/// Main Liveness Detection widget that can be used as a package component
class LivenessDetection extends StatefulWidget {
  /// Configuration for the liveness detection
  final LivenessConfig config;

  const LivenessDetection({Key? key, required this.config}) : super(key: key);

  @override
  State<LivenessDetection> createState() => _LivenessDetectionState();
}

class _LivenessDetectionState extends State<LivenessDetection> {
  final EmotionDetectionService _detectionService = EmotionDetectionService();

  StreamSubscription? _subscription;
  bool isDetecting = false;
  bool hasPermission = false;
  bool _isNavigating = false;
  Map<String, dynamic> emotionData = {};

  late List<TaskModel> tasks;
  late int _requiredDetections;
  late int _requiredBlinks;

  int _detectionCounter = 0;
  int _blinkCounter = 0;

  @override
  void initState() {
    super.initState();
    _initializeFromConfig();
    _setupEmotionStream();
    _startDetection();
  }

  void _initializeFromConfig() {
    tasks = TaskModel.getDefaultTasks(
      isSmile: widget.config.enableSmile,
      isBlink: widget.config.enableBlink,
      isMotion: widget.config.enableMotion,
    );
    _requiredDetections = widget.config.requiredDetections;
    _requiredBlinks = widget.config.requiredBlinks;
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
        debugPrint('Liveness Detection Error: $error');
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

      if (task.label == 'Blink') {
        if (taskConditionMet) {
          _blinkCounter++;
          if (_blinkCounter >= _requiredBlinks) {
            _completeTask(i);
          }
        }
      } else {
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

  void _onAllTasksCompleted() async {
    if (_isNavigating) return;
    _isNavigating = true;

    // Capture image before stopping detection
    String? imagePath;
    try {
      imagePath = await _detectionService.captureImage();
    } catch (e) {
      debugPrint("Error capturing image: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Capture Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    _stopDetection();

    // Call the onSuccess callback
    widget.config.onSuccess?.call(imagePath);

    // Show default success screen if enabled
    if (widget.config.showDefaultSuccessScreen) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SuccessScreen()),
      ).then((_) {
        _isNavigating = false;
      });
    } else {
      _isNavigating = false;
    }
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

  void _handleCancel() {
    _stopDetection();
    widget.config.onCancel?.call();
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
    if (tasks.isEmpty) return 0.0;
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
    if (!widget.config.hasAnyTask) {
      return const Center(
        child: Text(
          'No tasks configured',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    final faceDetected = emotionData['faceDetected'] ?? false;
    final activeTask = _getActiveTask();
    final progress = _getOverallProgress();
    final detectionProgress = _requiredDetections > 0
        ? (_detectionCounter / _requiredDetections).clamp(0.0, 1.0)
        : 0.0;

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
