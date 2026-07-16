import 'package:flutter/material.dart';
import 'src/screens/emotion_detection_page.dart';


/// The main application widget with theme configuration
class EmotionDetectionApp extends StatelessWidget {
  const EmotionDetectionApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Emotion Detection',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: true),
      home: const EmotionDetectionPage(),
    );
  }
}
