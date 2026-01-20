/// Configuration for the Liveness Detection widget
class LivenessConfig {
  /// Enable smile detection task
  final bool enableSmile;

  /// Enable blink detection task
  final bool enableBlink;

  /// Enable motion detection task
  final bool enableMotion;

  /// Number of consecutive detections required for smile/motion
  final int requiredDetections;

  /// Number of blinks required (accumulative)
  final int requiredBlinks;

  /// Callback when all tasks are completed successfully
  final void Function(String? imagePath)? onSuccess;

  /// Callback when user cancels the verification
  final void Function()? onCancel;

  /// Custom success screen widget (optional)
  final bool showDefaultSuccessScreen;

  const LivenessConfig({
    this.enableSmile = true,
    this.enableBlink = true,
    this.enableMotion = true,
    this.requiredDetections = 10,
    this.requiredBlinks = 3,
    this.onSuccess,
    this.onCancel,
    this.showDefaultSuccessScreen = true,
  });

  /// Check if at least one task is enabled
  bool get hasAnyTask => enableSmile || enableBlink || enableMotion;
}
