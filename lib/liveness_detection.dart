/// Liveness Detection Package
///
/// A Flutter package for face liveness detection with configurable tasks.
///
/// Usage:
/// ```dart
/// import 'package:liveness_detection/liveness_detection.dart';
///
/// LivenessDetection(
///   config: LivenessConfig(
///     enableSmile: true,
///     enableBlink: true,
///     enableMotion: false,
///     onSuccess: () => print('Verified!'),
///   ),
/// )
/// ```
library liveness_detection;

export 'src/liveness_detection_widget.dart';
export 'src/liveness_config.dart';
