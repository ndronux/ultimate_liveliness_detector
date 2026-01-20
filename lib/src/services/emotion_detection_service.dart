import 'dart:async';
import 'package:flutter/services.dart';

/// Service for handling platform channel communication for emotion detection
class EmotionDetectionService {
  static const _methodChannel = MethodChannel('emotion_detection');
  static const _eventChannel = EventChannel('emotion_detection/stream');

  /// Stream of emotion detection data from the native platform
  Stream<Map<String, dynamic>> get emotionStream {
    return _eventChannel.receiveBroadcastStream().map(
      (data) => Map<String, dynamic>.from(data),
    );
  }

  /// Start the emotion detection on the native side
  Future<void> startDetection() async {
    await _methodChannel.invokeMethod('startDetection');
  }

  /// Stop the emotion detection on the native side
  Future<void> stopDetection() async {
    await _methodChannel.invokeMethod('stopDetection');
  }

  /// Safely stop detection (ignores errors)
  Future<void> safeStopDetection() async {
    try {
      await stopDetection();
    } catch (_) {
      // Ignore errors during cleanup
    }
  }

  /// Capture image from the camera
  /// Returns the path to the captured image
  Future<String?> captureImage() async {
    try {
      final String? path = await _methodChannel.invokeMethod<String>(
        'captureImage',
      );
      return path;
    } on PlatformException catch (_) {
      return null;
    }
  }
}
