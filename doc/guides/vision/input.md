# Preparing input for vision tasks

Every vision task takes a `VisionImage`, in each running mode it offers.
MediaPipe does the model-specific resizing, rotation and normalization; your
code hands over the frame. These samples are the Flutter tab of Google's
[Prepare input data](https://ai.google.dev/edge/mediapipe/solutions/prepare_data)
guide, with the Hand Landmarker as the example; any other vision task takes the
same `VisionImage` and timestamps.

## Image

`RunningMode.image`: decode a file with `VisionImage.fromFile()`, or wrap 8-bit
RGB, RGBA or BGRA pixels with `VisionImage.fromPixels()`.

<!-- sample: samples/vision/hand_landmarker/input_image.dart -->
```dart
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
```

## Video

`RunningMode.video`: decode frames with your video decoder, wrap each with
`VisionImage.fromPixels()`, and pass strictly increasing millisecond timestamps
and the video's rotation.

<!-- sample: samples/vision/hand_landmarker/input_video.dart -->
```dart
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
```

## Live stream

`RunningMode.liveStream`: wrap each camera frame in `VisionImage.deferred()` so
the conversion (for example, YUV to RGBA) runs only for frames the task
processes, and pass the sensor rotation.

<!-- sample: samples/vision/hand_landmarker/input_live_stream.dart -->
```dart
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
```
