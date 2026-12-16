@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:mediapipe_vision/mediapipe_vision_web.dart';

void main() {
  test('browser frames are accepted in browsers', () {
    final image = VisionImage.fromBrowserFrame(Object(), width: 4, height: 3);
    expect(image.width, 4);
    expect(image.height, 3);
    expect(image.browserFrame, isNotNull);
    expect(
      () => VisionImage.fromBrowserFrame(Object(), width: 0, height: 3),
      throwsArgumentError,
    );
  });

  test('a browser frame keeps its region of interest', () {
    final frame = Object();
    final region = VisionRegionOfInterest(
      left: 0.125,
      top: 0.25,
      right: 0.5,
      bottom: 0.75,
    );
    final input = WebVisionTask.detectInput(
      VisionImage.fromBrowserFrame(frame, width: 4, height: 3),
      90,
      5,
      region,
    );
    expect(input['bitmap'], same(frame));
    expect([input['rotation'], input['timestamp']], [90, 5]);
    expect(input['region'], [0.125, 0.25, 0.5, 0.75]);
    expect(
      WebVisionTask.detectInput(
        VisionImage.fromBrowserFrame(frame, width: 4, height: 3),
        0,
        null,
        null,
      )['region'],
      isNull,
    );
  });
}
