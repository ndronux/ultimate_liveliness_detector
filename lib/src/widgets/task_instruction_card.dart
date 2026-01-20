import 'package:flutter/material.dart';
import '../models/task_model.dart';

/// Widget displaying the active task instruction card with task indicators
class TaskInstructionCard extends StatelessWidget {
  final TaskModel task;
  final bool faceDetected;
  final double detectionProgress;
  final List<TaskModel> allTasks;

  const TaskInstructionCard({
    Key? key,
    required this.task,
    required this.faceDetected,
    required this.detectionProgress,
    required this.allTasks,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: faceDetected ? Colors.green : Colors.orange,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Task indicators row (small circles)
          _buildTaskIndicatorsRow(),
          const SizedBox(height: 8),
          // Active task instruction
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_getTaskIcon(task.label), color: Colors.white, size: 20),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  task.description,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: detectionProgress,
              minHeight: 5,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            faceDetected ? 'Hold the pose...' : 'Position your face in frame',
            style: TextStyle(
              color: faceDetected ? Colors.green : Colors.orange,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Build compact task indicators in a row
  Widget _buildTaskIndicatorsRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: allTasks.asMap().entries.map((entry) {
        final index = entry.key;
        final t = entry.value;
        final isActive = t.active && !t.completed;
        final isCompleted = t.completed;

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isCompleted
                ? Colors.green.withOpacity(0.8)
                : isActive
                ? Colors.teal.withOpacity(0.8)
                : Colors.grey.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Number or check icon
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: isCompleted
                      ? const Icon(Icons.check, color: Colors.white, size: 12)
                      : Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 4),
              // Task label
              Text(
                t.label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  IconData _getTaskIcon(String taskLabel) {
    switch (taskLabel) {
      case 'Smile':
        return Icons.sentiment_satisfied_alt;
      case 'Blink':
        return Icons.remove_red_eye;
      case 'Motion':
        return Icons.motion_photos_auto;
      default:
        return Icons.task_alt;
    }
  }
}
