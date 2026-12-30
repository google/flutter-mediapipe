// Copyright 2026 The MediaPipe Authors. Licensed under Apache 2.0.

@TestOn('browser')
library;

import 'package:mediapipe_core/platform_interface.dart';
import 'package:test/test.dart';

void main() {
  test('a GPU read that answers null is kept for the page', () async {
    var calls = 0;
    taskPlatformGpuReader = () async {
      calls++;
      return null;
    };
    addTearDown(() => taskPlatformGpuReader = null);

    final first = await currentTaskPlatform();
    expect(first.gpu, isNull);
    expect(hasHardwareWebGpu(first), isFalse);
    expect(identical(await currentTaskPlatform(), first), isTrue);
    expect(calls, 1, reason: 'no WebGPU adapter is an answer, not a failure');
  });
}
