import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';
// The emulator's GPU is not one the package offers (see below), so this test
// opens Google's task the way `create` does after its capability check.
// ignore: implementation_imports
import 'package:mediapipe_vision/src/runner/native_interface.dart';
// ignore: implementation_imports
import 'package:mediapipe_vision/src/runner/native_tasks.dart';
import 'package:mediapipe_gallery/bundled_model_assets.dart';
import 'package:mediapipe_gallery/main.dart';

import 'support/device_log.dart';

/// Google's own outputs on this device, CPU and GPU, from
/// `packages/mediapipe-task-vision/tool/android_gpu_reference/`: base64 of
/// `{"cpu": cpu.json, "gpu": gpu.json}`. They come from Google's C API with
/// no package code, on the same device, library and decoder, as
/// prepare_gpu_reference.py makes same-host references on Linux and macOS.
const _referenceDefine = String.fromEnvironment('ANDROID_GPU_REFERENCE');

/// The same library on the same device decodes the same file into the same
/// tensor, so the package must reproduce Google's numbers to within float
/// noise. This is far below the CPU-to-GPU differences (0.01 to 0.05), so a
/// run that fell back to the CPU cannot pass as a GPU run.
const _sameDevice = 1e-4;

/// Box edges, in pixels.
const _boxPixels = 1;

// Hand Landmarker, Gesture Recognizer, Pose Landmarker and Face Detector on
// Android's GPU, which Google's 1.3.0 Android library runs on its statically
// linked LiteRT GPU accelerator (OpenGL ES 3.1). The package offers that GPU
// on arm64 phones; an emulator keeps the CPU (its OpenGL ES is SwiftShader,
// 3 to 50 times slower than its CPU here), and the x86_64 emulator CI runs
// has no GPU target at all. So this test, for an emulator started with
// `-gpu guest` (OpenGL ES 3.1), opens Google's task directly, past the
// capability check, and compares each delegate with Google's own output on
// the same device.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final references = _referenceDefine.isEmpty
      ? null
      : jsonDecode(utf8.decode(base64Decode(_referenceDefine)))
            as Map<String, dynamic>;

  for (final subject in _subjects) {
    testWidgets('Android GPU ${subject.name}: Google\'s output, CPU and GPU', (
      tester,
    ) async {
      await tester.runAsync(() async {
        expect(Platform.isAndroid, isTrue);
        expect(references, isNotNull, reason: 'Set ANDROID_GPU_REFERENCE');
        final platform = (await queryHandLandmarkerCapabilities()).platform;
        final assets = await GalleryAssets.unpack();
        final model = await loadBundledModel(subject.model);
        final cpuReference = subject.read(references!['cpu'][subject.name]);
        final gpuReference = subject.read(references['gpu'][subject.name]);
        // Google's two delegates differ here, or the GPU check proves nothing.
        final split = _distance(cpuReference, gpuReference);
        expect(split, greaterThan(_sameDevice), reason: 'CPU against GPU');
        final record = <String, Object?>{
          'task': subject.name,
          'gpu_name': platform.gpu,
          'reference_cpu_gpu': split,
        };
        for (final delegate in [Delegate.cpu, Delegate.gpu]) {
          final opened = Stopwatch()..start();
          final runner = await subject.open(model, delegate);
          record['${delegate.name}_create_ms'] = opened.elapsedMilliseconds;
          try {
            final timer = Stopwatch()..start();
            final result = await runner.processImage(
              VisionImage.fromFile(assets.path(subject.sample)),
              0,
              null,
            );
            record['${delegate.name}_detect_ms'] = timer.elapsedMilliseconds;
            final values = subject.values(result);
            final own = delegate == Delegate.cpu ? cpuReference : gpuReference;
            final other = delegate == Delegate.cpu
                ? gpuReference
                : cpuReference;
            final error = _distance(own, values);
            record['${delegate.name}_error'] = error;
            record['${delegate.name}_to_other'] = _distance(other, values);
            record['${delegate.name}_values'] = values.toJson();
            expect(values.labels, own.labels, reason: delegate.name);
            expect(values.boxes.length, own.boxes.length);
            for (var i = 0; i < values.boxes.length; i++) {
              expect(
                (values.boxes[i] - own.boxes[i]).abs(),
                lessThanOrEqualTo(_boxPixels),
                reason: '${delegate.name} box value $i',
              );
            }
            expect(error, lessThan(_sameDevice), reason: delegate.name);
            // Closer to Google's output for this delegate than the other's.
            expect(error, lessThan(_distance(other, values)));
          } finally {
            await runner.dispose();
          }
        }
        logRecord('ANDROID_GPU', record);
      });
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}

/// One task's comparable output: numbers (landmarks, keypoints, scores),
/// whole-pixel box edges and labels.
final class _Values {
  _Values(this.numbers, this.boxes, this.labels);
  final List<double> numbers;
  final List<int> boxes;
  final List<String> labels;

  Map<String, Object?> toJson() => {
    'numbers': numbers.length,
    'first': numbers.take(6).toList(),
    'boxes': boxes,
    'labels': labels,
  };
}

/// Largest difference between two outputs' numbers; infinite when their
/// shapes differ.
double _distance(_Values a, _Values b) {
  if (a.numbers.length != b.numbers.length) return double.infinity;
  var worst = 0.0;
  for (var i = 0; i < a.numbers.length; i++) {
    worst = math.max(worst, (a.numbers[i] - b.numbers[i]).abs());
  }
  return worst;
}

typedef _Runner = NativeTaskRunner<Object>;

final class _Subject {
  const _Subject({
    required this.name,
    required this.model,
    required this.sample,
    required this.open,
    required this.read,
    required this.values,
  });
  final String name;
  final String model;
  final String sample;
  final Future<_Runner> Function(Uint8List model, Delegate delegate) open;
  final _Values Function(Object? json) read;
  final _Values Function(Object result) values;
}

List<double> _landmarkNumbers(Object? list) => [
  for (final point in list! as List)
    for (final value in point as List) (value as num).toDouble(),
];

List<double> _points(List<NormalizedLandmark> points) => [
  for (final p in points) ...[p.x, p.y, p.z],
];

final _subjects = [
  _Subject(
    name: 'hand',
    model: 'hand_landmarker.task',
    sample: 'thumb_up.jpg',
    open: (model, delegate) => openNativeTask(
      HandLandmarkerOptions(modelBytes: model, delegate: delegate),
      nativeHandLandmarker,
      'HandLandmarker',
    ),
    read: (json) {
      final hands = (json! as Map)['hands'] as List;
      return _Values(
        [
          for (final hand in hands) ...[
            for (final c in (hand as Map)['handedness'] as List)
              ((c as Map)['score'] as num).toDouble(),
            ..._landmarkNumbers(hand['landmarks']),
          ],
        ],
        const [],
        [
          for (final hand in hands)
            for (final c in (hand as Map)['handedness'] as List)
              (c as Map)['name'] as String,
        ],
      );
    },
    values: (result) {
      final r = result as HandLandmarkerResult;
      return _Values(
        [
          for (var i = 0; i < r.handLandmarks.length; i++) ...[
            for (final c in r.handedness[i]) c.score,
            ..._points(r.handLandmarks[i]),
          ],
        ],
        const [],
        [
          for (final hand in r.handedness)
            for (final c in hand) c.categoryName ?? '',
        ],
      );
    },
  ),
  _Subject(
    name: 'gesture',
    model: 'gesture_recognizer.task',
    sample: 'thumb_up.jpg',
    open: (model, delegate) => openNativeTask(
      GestureRecognizerOptions(modelBytes: model, delegate: delegate),
      nativeGestureRecognizer,
      'GestureRecognizer',
    ),
    read: (json) {
      final hands = (json! as Map)['hands'] as List;
      return _Values(
        [
          for (final hand in hands)
            ...[
              (((hand as Map)['gestures'] as List).first as Map)['score']
                  as num,
              ...[
                for (final c in hand['handedness'] as List)
                  ((c as Map)['score'] as num),
              ],
              ..._landmarkNumbers(hand['landmarks']),
            ].map((v) => v.toDouble()),
        ],
        const [],
        [
          for (final hand in hands) ...[
            (((hand as Map)['gestures'] as List).first as Map)['name']
                as String,
            for (final c in hand['handedness'] as List)
              (c as Map)['name'] as String,
          ],
        ],
      );
    },
    values: (result) {
      final r = result as GestureRecognizerResult;
      return _Values(
        [
          for (var i = 0; i < r.handLandmarks.length; i++) ...[
            r.gestures[i].first.score,
            for (final c in r.handedness[i]) c.score,
            ..._points(r.handLandmarks[i]),
          ],
        ],
        const [],
        [
          for (var i = 0; i < r.handLandmarks.length; i++) ...[
            r.gestures[i].first.categoryName ?? '',
            for (final c in r.handedness[i]) c.categoryName ?? '',
          ],
        ],
      );
    },
  ),
  _Subject(
    name: 'pose',
    model: 'pose_landmarker_lite.task',
    sample: 'pose.jpg',
    open: (model, delegate) => openNativeTask(
      PoseLandmarkerOptions(modelBytes: model, delegate: delegate),
      nativePoseLandmarker,
      'PoseLandmarker',
    ),
    read: (json) => _Values(
      [
        for (final pose in (json! as Map)['poses'] as List)
          ..._landmarkNumbers(pose),
      ],
      const [],
      const [],
    ),
    values: (result) => _Values(
      [
        for (final pose in (result as PoseLandmarkerResult).poseLandmarks)
          ..._points(pose),
      ],
      const [],
      const [],
    ),
  ),
  _Subject(
    name: 'face',
    model: 'blaze_face_short_range.tflite',
    sample: 'portrait.jpg',
    open: (model, delegate) => openNativeTask(
      FaceDetectorOptions(modelBytes: model, delegate: delegate),
      nativeFaceDetector,
      'FaceDetector',
    ),
    read: (json) {
      final detections = (json! as Map)['detections'] as List;
      return _Values(
        [
          for (final d in detections) ...[
            ((d as Map)['score'] as num).toDouble(),
            ..._landmarkNumbers(d['keypoints']),
          ],
        ],
        [
          for (final d in detections)
            for (final edge in (d as Map)['box'] as List) edge as int,
        ],
        const [],
      );
    },
    values: (result) {
      final detections = (result as FaceDetectorResult).detections;
      return _Values(
        [
          for (final d in detections) ...[
            d.categories.first.score,
            for (final k in d.keypoints) ...[k.x, k.y],
          ],
        ],
        [
          for (final d in detections) ...[
            d.boundingBox.left,
            d.boundingBox.top,
            d.boundingBox.right,
            d.boundingBox.bottom,
          ],
        ],
        const [],
      );
    },
  ),
];
