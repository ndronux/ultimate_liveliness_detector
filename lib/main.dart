import 'package:flutter/material.dart';
import 'package:ultimate_liveliness_detector/liveness_detection.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExampleApp());
}

/// Example app showing how to use the liveness_detection package
class ExampleApp extends StatelessWidget {
  const ExampleApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Liveness Detection Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: true),
      home: const LivenessDetectionDemo(),
    );
  }
}

class LivenessDetectionDemo extends StatelessWidget {
  const LivenessDetectionDemo({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Using the package directly as a full-screen widget
    return LivenessDetection(
      config: LivenessConfig(
        enableSmile: true,
        enableBlink: true,
        enableMotion: true,
        requiredDetections: 10,
        requiredBlinks: 3,
        showDefaultSuccessScreen: true,
        onSuccess: (imagePath) {
          debugPrint('Liveness verification successful! Image: $imagePath');
        },
        onCancel: () {
          debugPrint('User cancelled verification');
        },
      ),
    );
  }
}
