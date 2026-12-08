import 'dart:typed_data';

import 'package:mediapipe_vision/mediapipe_vision.dart';

typedef Frame = ({
  Uint8List rgba,
  int width,
  int height,
  int timestampMs,
  int rotationDegrees,
});

Future<void> analyzeCameraStream(Stream<Frame> cameraFrames) async {
  final handLandmarker = await HandLandmarker.create(
    HandLandmarkerOptions(
      model: VisionModels.handLandmarker,
      runningMode: RunningMode.liveStream,
    ),
  );
  final subscription = handLandmarker.results.listen((result) {
    final hands = result.handLandmarks.length;
    print('${result.timestampMilliseconds} ms: $hands hands');
  });
  try {
    // cameraFrames comes from your camera plugin. VisionImage.deferred builds a
    // VisionImage (for example, converting YUV to RGBA) only if the task runs it.
    await for (final frame in cameraFrames) {
      handLandmarker.detectAsync(
        VisionImage.deferred(
          () => VisionImage.fromPixels(
            pixels: frame.rgba,
            width: frame.width,
            height: frame.height,
            format: VisionPixelFormat.rgba,
          ),
        ),
        timestampMilliseconds: frame.timestampMs,
        rotationDegrees: frame.rotationDegrees,
      );
    }
  } finally {
    // Runs the frame in flight and the waiting one, then closes results.
    await handLandmarker.dispose();
    await subscription.cancel();
  }
}
