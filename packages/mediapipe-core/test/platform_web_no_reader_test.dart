// Copyright 2026 The MediaPipe Authors. Licensed under Apache 2.0.

@TestOn('browser')
library;

import 'package:mediapipe_core/platform_interface.dart';
import 'package:test/test.dart';

void main() {
  test('a page without a GPU reader reads the platform once', () async {
    taskPlatformGpuReader = null;
    final first = await currentTaskPlatform();
    expect(first.gpu, isNull);

    var calls = 0;
    taskPlatformGpuReader = () async {
      calls++;
      return 'WebGPU apple metal-3 Apple M5 Pro';
    };
    addTearDown(() => taskPlatformGpuReader = null);

    expect(identical(await currentTaskPlatform(), first), isTrue);
    expect(calls, 0, reason: 'the platform read without a reader is kept');
  });
}
