import 'dart:typed_data';

import 'package:mediapipe_vision/mediapipe_vision.dart';

Future<List<HandLandmarkerResult>> detectImages(
  String path,
  Uint8List rgba,
  int width,
  int height,
) async {
  final handLandmarker = await HandLandmarker.create(
    HandLandmarkerOptions(
      model: VisionModels.handLandmarker,
      runningMode: RunningMode.image,
    ),
  );
  try {
    // Let MediaPipe decode a file (a path on native platforms, a URL on the
    // web), or wrap 8-bit RGB, RGBA, or BGRA pixels that you already have.
    final fromFile = VisionImage.fromFile(path);
    final fromPixels = VisionImage.fromPixels(
      pixels: rgba, // exactly height * bytesPerRow bytes
      width: width,
      height: height,
      format: VisionPixelFormat.rgba,
    );
    return [
      await handLandmarker.detect(fromFile),
      await handLandmarker.detect(fromPixels),
    ];
  } finally {
    await handLandmarker.dispose();
  }
}
