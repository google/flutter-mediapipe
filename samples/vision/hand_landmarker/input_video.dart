import 'dart:typed_data';

import 'package:mediapipe_vision/mediapipe_vision.dart';

typedef Frame = ({
  Uint8List rgba,
  int width,
  int height,
  int timestampMs,
  int rotationDegrees,
});

Future<void> analyzeVideo(Stream<Frame> decodedVideoFrames) async {
  final handLandmarker = await HandLandmarker.create(
    HandLandmarkerOptions(
      model: VisionModels.handLandmarker,
      runningMode: RunningMode.video,
    ),
  );
  try {
    // decodedVideoFrames comes from your video decoder. Timestamps must
    // strictly increase; pass the video's rotation so results match the display.
    await for (final frame in decodedVideoFrames) {
      final result = await handLandmarker.detectForVideo(
        VisionImage.fromPixels(
          pixels: frame.rgba,
          width: frame.width,
          height: frame.height,
          format: VisionPixelFormat.rgba,
        ),
        timestampMilliseconds: frame.timestampMs,
        rotationDegrees: frame.rotationDegrees, // clockwise, a multiple of 90
      );
      print('${frame.timestampMs} ms: ${result.handLandmarks.length} hands');
    }
  } finally {
    await handLandmarker.dispose();
  }
}
