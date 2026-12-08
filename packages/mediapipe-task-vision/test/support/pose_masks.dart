import 'dart:io';
import 'dart:typed_data';

import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:test/test.dart';

const _fixtures = 'test/fixtures/landmark_tasks';

/// Checks the one segmentation mask of a pose found in pose.jpg, without a
/// reference and on any delegate, as the gallery's device suite checks the
/// CPU's: the image's size, confidences from 0 to 1, the body under the
/// shoulder and hip landmarks, and background in the image's corners, which
/// the person in pose.jpg stands clear of.
void expectPoseMask(PoseLandmarkerResult result, {String? reason}) {
  final mask = result.segmentationMasks!.single;
  final pose = result.poseLandmarks.single;
  final width = mask.width;
  final height = mask.height;
  expect((width, height), (result.imageWidth, result.imageHeight));
  final values = mask.confidence;
  // False for a NaN too.
  expect(
    values.every((value) => value >= 0 && value <= 1),
    isTrue,
    reason: '${reason ?? 'mask'}: confidences from 0 to 1',
  );
  // Shoulders and hips.
  for (final index in [11, 12, 23, 24]) {
    final x = (pose[index].x * width).floor();
    final y = (pose[index].y * height).floor();
    expect(
      values[y * width + x],
      greaterThan(0.5),
      reason: '${reason ?? 'mask'}: landmark $index',
    );
  }
  for (final corner in [
    0,
    width - 1,
    (height - 1) * width,
    values.length - 1,
  ]) {
    expect(
      values[corner],
      lessThan(0.5),
      reason: '${reason ?? 'mask'}: corner $corner',
    );
  }
}

/// Runs Pose Landmarker with segmentation masks in VIDEO mode on [delegate],
/// over pose.jpg's pixels, a blank frame and the pixels twice more: a mask
/// for the pose in the first frame, none for the blank one, and a mask again
/// in the third frame, which detects the pose anew, and in the fourth, which
/// tracks it from the third.
Future<void> expectPoseMasksInVideo(String model, Delegate delegate) async {
  final pixels = File('$_fixtures/pose.rgb').readAsBytesSync();
  VisionImage frame(Uint8List pixels) => VisionImage.fromPixels(
    pixels: pixels,
    width: 1000,
    height: 667,
    format: VisionPixelFormat.rgb,
  );
  final task = await PoseLandmarker.create(
    PoseLandmarkerOptions(
      modelPath: model,
      runningMode: RunningMode.video,
      delegate: delegate,
      outputSegmentationMasks: true,
    ),
  );
  try {
    final first = await task.detectForVideo(
      frame(pixels),
      timestampMilliseconds: 0,
    );
    expectPoseMask(first, reason: 'first frame');
    final blank = await task.detectForVideo(
      frame(Uint8List(pixels.length)),
      timestampMilliseconds: 33,
    );
    expect(blank.poseLandmarks, isEmpty);
    expect(blank.segmentationMasks, isNull);
    final third = await task.detectForVideo(
      frame(pixels),
      timestampMilliseconds: 66,
    );
    expectPoseMask(third, reason: 'third frame');
    final fourth = await task.detectForVideo(
      frame(pixels),
      timestampMilliseconds: 99,
    );
    expectPoseMask(fourth, reason: 'fourth frame');
  } finally {
    await task.dispose();
  }
}
