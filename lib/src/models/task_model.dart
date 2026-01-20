/// Model representing a verification task (Smile, Blink, Motion)
class TaskModel {
  final String label;
  final String description;
  bool active;
  bool completed;

  TaskModel({
    required this.label,
    required this.description,
    this.active = true,
    this.completed = false,
  });

  /// Reset the task to its initial state
  void reset() {
    active = true;
    completed = false;
  }

  /// Mark the task as completed
  void complete() {
    completed = true;
    active = false;
  }

  /// Get the default list of verification tasks
  static List<TaskModel> getDefaultTasks({
    required bool isSmile,
    required bool isBlink,
    required bool isMotion,
  }) {
    return [
      if (isSmile)
        TaskModel(label: 'Smile', description: 'Please smile at the camera'),
      if (isBlink)
        TaskModel(label: 'Blink', description: 'Please blink your eyes'),
      if (isMotion)
        TaskModel(
          label: 'Motion',
          description: 'Move your head left and right',
        ),
    ];
  }
}
