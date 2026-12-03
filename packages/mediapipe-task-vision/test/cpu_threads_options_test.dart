import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:mediapipe_core/platform_interface.dart'
    show CpuThreadProfile, defaultCpuNumThreads;
import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:mediapipe_vision/src/io/native_face_detector.dart';
import 'package:mediapipe_vision/src/io/native_gesture_recognizer.dart';
import 'package:mediapipe_vision/src/io/native_hand_landmarker.dart';
import 'package:mediapipe_vision/src/io/native_holistic_landmarker.dart';
import 'package:mediapipe_vision/src/third_party/mediapipe/vision_bindings.dart'
    as mp;
import 'package:test/test.dart';

// Each task's options reach Google's base_options.cpu_num_threads: the
// task's measured profile when the app leaves cpuNumThreads null, the app's
// value otherwise, and 0 on the GPU.
final _model = Uint8List.fromList([1, 2, 3]);

int _policy(CpuThreadProfile profile) =>
    defaultCpuNumThreads(profile, processors: Platform.numberOfProcessors);

int _faceDetector({int? threads, Delegate delegate = Delegate.cpu}) =>
    using((arena) {
      final native = arena<mp.MpFaceDetectorOptions>();
      fillFaceDetectorOptions(
        arena,
        native.ref,
        FaceDetectorOptions(
          modelBytes: _model,
          cpuNumThreads: threads,
          delegate: delegate,
        ),
      );
      return native.ref.base_options.cpu_num_threads;
    });

int _handLandmarker({int? threads}) => using((arena) {
  final native = arena<mp.MpHandLandmarkerOptions>();
  fillHandLandmarkerOptions(
    arena,
    native.ref,
    HandLandmarkerOptions(modelBytes: _model, cpuNumThreads: threads),
  );
  return native.ref.base_options.cpu_num_threads;
});

int _gestureRecognizer({int? threads}) => using((arena) {
  final native = arena<mp.MpGestureRecognizerOptions>();
  fillGestureRecognizerOptions(
    arena,
    native.ref,
    GestureRecognizerOptions(modelBytes: _model, cpuNumThreads: threads),
  );
  return native.ref.base_options.cpu_num_threads;
});

int _holisticLandmarker({int? threads}) => using((arena) {
  final native = arena<mp.MpHolisticLandmarkerOptions>();
  fillHolisticLandmarkerOptions(
    arena,
    native.ref,
    HolisticLandmarkerOptions(modelBytes: _model, cpuNumThreads: threads),
  );
  return native.ref.base_options.cpu_num_threads;
});

void main() {
  test('null sends the task profile of this machine '
      '(${Platform.numberOfProcessors} processors)', () {
    expect(_faceDetector(), _policy(CpuThreadProfile.small));
    expect(_handLandmarker(), _policy(CpuThreadProfile.large));
    expect(_gestureRecognizer(), _policy(CpuThreadProfile.large));
    expect(_holisticLandmarker(), _policy(CpuThreadProfile.large));
    // Never more than the cap, never fewer than one.
    expect(_faceDetector(), inInclusiveRange(1, 2));
    expect(_handLandmarker(), inInclusiveRange(1, 4));
  });

  test('an app value is sent as is', () {
    for (final threads in [0, 1, 3, 8]) {
      expect(_faceDetector(threads: threads), threads);
      expect(_handLandmarker(threads: threads), threads);
      expect(_gestureRecognizer(threads: threads), threads);
      expect(_holisticLandmarker(threads: threads), threads);
    }
  });

  test(
    'the GPU delegate sends 0, whatever the app asked',
    () {
      expect(_faceDetector(delegate: Delegate.gpu), 0);
      expect(_faceDetector(threads: 4, delegate: Delegate.gpu), 0);
    },
    skip: Platform.isMacOS || Platform.isLinux
        ? false
        : 'GPU vision options are refused on this system',
  );

  test('a negative count is refused before any native call', () {
    expect(
      () => FaceDetectorOptions(modelBytes: _model, cpuNumThreads: -1),
      throwsArgumentError,
    );
  });
}
