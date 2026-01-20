import 'package:flutter/material.dart';

/// Badge widget showing face detection status
class FaceStatusBadge extends StatelessWidget {
  final bool faceDetected;

  const FaceStatusBadge({Key? key, required this.faceDetected})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: faceDetected
            ? Colors.green.withOpacity(0.8)
            : Colors.red.withOpacity(0.8),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            faceDetected ? Icons.face : Icons.face_retouching_off,
            color: Colors.white,
            size: 20,
          ),
          const SizedBox(width: 6),
          Text(
            faceDetected ? 'Face Detected' : 'No Face',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
