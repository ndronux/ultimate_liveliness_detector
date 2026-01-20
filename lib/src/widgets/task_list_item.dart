import 'package:flutter/material.dart';
import '../models/task_model.dart';

/// Widget displaying a single task item in the task list
class TaskListItem extends StatelessWidget {
  final TaskModel task;
  final int index;

  const TaskListItem({Key? key, required this.task, required this.index})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isActive = task.active;
    final isCompleted = task.completed;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isCompleted
            ? Colors.green.withOpacity(0.3)
            : isActive
            ? Colors.teal.withOpacity(0.4)
            : Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isCompleted
              ? Colors.green
              : isActive
              ? Colors.teal
              : Colors.white.withOpacity(0.4),
          width: isActive ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          _buildNumberBadge(isActive, isCompleted),
          const SizedBox(width: 12),
          _buildLabel(isCompleted),
          if (isActive && !isCompleted) _buildLoadingIndicator(),
        ],
      ),
    );
  }

  Widget _buildNumberBadge(bool isActive, bool isCompleted) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isCompleted
            ? Colors.green
            : isActive
            ? Colors.teal
            : Colors.grey,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: isCompleted
            ? const Icon(Icons.check, color: Colors.white, size: 20)
            : Text(
                '${index + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Widget _buildLabel(bool isCompleted) {
    return Expanded(
      child: Text(
        task.label,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.white,
          decoration: isCompleted ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(Colors.teal),
      ),
    );
  }
}
