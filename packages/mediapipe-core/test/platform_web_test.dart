// Copyright 2026 The MediaPipe Authors. Licensed under Apache 2.0.

@TestOn('browser')
library;

import 'package:mediapipe_core/platform_interface.dart';
import 'package:test/test.dart';

void main() {
  test('a GPU read that throws is made again, then a name is kept', () async {
    var calls = 0;
    final answers = <Future<String?> Function()>[
      () => throw StateError('reader threw synchronously'),
      () async => throw StateError('requestAdapter rejected'),
      () async => 'WebGPU apple metal-3 Apple M5 Pro',
    ];
    taskPlatformGpuReader = () => answers[calls++]();
    addTearDown(() => taskPlatformGpuReader = null);

    for (var i = 0; i < 2; i++) {
      final platform = await currentTaskPlatform();
      expect(platform.gpu, isNull);
      expect(hasHardwareWebGpu(platform), isFalse);
    }

    final named = await currentTaskPlatform();
    expect(hasHardwareWebGpu(named), isTrue);
    expect(identical(await currentTaskPlatform(), named), isTrue);
    expect(calls, 3, reason: 'a read that names a GPU is kept for the page');
  });
}
