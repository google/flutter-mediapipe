import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:test/test.dart';

import 'support/pose_masks.dart';

// Hand Landmarker, Gesture Recognizer, Pose Landmarker and Face Detector on
// Linux's GPU, which Google's 1.3.0 Linux library runs on its statically
// linked LiteRT GPU accelerator (OpenGL ES). Google's reference wheel does not
// run these four on the Linux GPU, so each delegate is compared with Google's
// own output from its C API on the same host, library and decoder
// (tool/android_gpu_reference/android_gpu_reference.c, built for this host by
// tool/prepare_gpu_reference.py --c-api-tasks), as on Android
// (gallery/integration_test/sdk_android_gpu_test.dart).
//
// Holistic Landmarker and Image Embedder are compared the same way. Google's
// reference wheel predates the 1.3.0 library that runs them on LiteRT's GPU
// accelerator; Google's 1.0.1 Linux wheel failed to open Holistic's
// blendshapes model on the GPU and aborted the embedder
// (VISION_TASKS_STATUS.md, [e] and [f]). Holistic is
// checked on a portrait, whose off-frame pose landmarks are far apart between
// the two delegates as Pose Landmarker's are, and on a full body with hands.
//
// Pose Landmarker's segmentation masks are compared the same way. On this
// GPU Google's library computes the mask in 8 bits and returns it as floats,
// 256 levels, and it differs from the CPU mask along the silhouette's edge, so
// the two delegates' masks differ by far more than the package differs from
// Google's output for either (VISION_TASKS_STATUS.md, [d]).

/// Google's outputs on this host: `cpu.json` and `gpu.json`.
final _referenceDir = Platform.environment['MEDIAPIPE_C_API_REFERENCE_DIR'];

/// The same library on the same host decodes the same file into the same
/// tensor, so the package must reproduce Google's numbers to within float
/// noise, far below the CPU-to-GPU differences.
const _sameHost = 1e-4;

/// Box edges, in pixels.
const _boxPixels = 1;

const _fixtures = 'test/fixtures';

void main() {
  final skip = !Platform.isLinux
      ? 'Linux only'
      : _referenceDir == null
      ? "Compares with Google's C API output on this host "
            '(MEDIAPIPE_C_API_REFERENCE_DIR, from tool/prepare_gpu_reference.py '
            '--c-api-tasks).'
      : null;
  Map<String, dynamic> reference(String delegate) =>
      jsonDecode(File('$_referenceDir/$delegate.json').readAsStringSync())
          as Map<String, dynamic>;

  for (final subject in _subjects) {
    test(
      "Linux ${subject.name}: Google's C API output, CPU and GPU",
      skip: skip,
      () async {
        final cpuReference = subject.read(reference('cpu')[subject.name]);
        final gpuReference = subject.read(reference('gpu')[subject.name]);
        // Google's two delegates differ here, or the GPU check proves nothing.
        final split = _distance(cpuReference, gpuReference);
        expect(split, greaterThan(_sameHost), reason: 'CPU against GPU');
        final record = <String, Object?>{
          'task': subject.name,
          'reference_cpu_gpu': split,
        };
        for (final delegate in [Delegate.cpu, Delegate.gpu]) {
          final values = await subject.run(delegate);
          final own = delegate == Delegate.cpu ? cpuReference : gpuReference;
          final other = delegate == Delegate.cpu ? gpuReference : cpuReference;
          final error = _distance(own, values);
          record['${delegate.name}_error'] = error;
          record['${delegate.name}_to_other'] = _distance(other, values);
          expect(values.labels, own.labels, reason: delegate.name);
          expect(values.boxes.length, own.boxes.length);
          for (var i = 0; i < values.boxes.length; i++) {
            expect(
              (values.boxes[i] - own.boxes[i]).abs(),
              lessThanOrEqualTo(_boxPixels),
              reason: '${delegate.name} box value $i',
            );
          }
          expect(error, lessThan(_sameHost), reason: delegate.name);
          // Closer to Google's output for this delegate than the other's.
          expect(error, lessThan(_distance(other, values)));
        }
        // One machine-readable line per task, for the CI receipt.
        print('MEDIAPIPE_LINUX_C_API ${jsonEncode(record)}');
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }

  // The C API reference holds one image. VIDEO mode, which LIVE_STREAM runs
  // on too, is checked without a reference.
  test(
    'Linux pose masks on the GPU in VIDEO mode',
    skip: skip,
    () => expectPoseMasksInVideo(
      'models/pose_landmarker_lite.task',
      Delegate.gpu,
    ),
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

/// One task's comparable output: numbers (landmarks, keypoints, scores),
/// whole-pixel box edges and labels.
final class _Values {
  _Values(this.numbers, this.boxes, this.labels);
  final List<double> numbers;
  final List<int> boxes;
  final List<String> labels;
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

final class _Subject {
  const _Subject({required this.name, required this.read, required this.run});
  final String name;
  final _Values Function(Object? json) read;
  final Future<_Values> Function(Delegate delegate) run;
}

List<double> _landmarkNumbers(Object? list) => [
  for (final point in list! as List)
    for (final value in point as List) (value as num).toDouble(),
];

List<double> _points(List<NormalizedLandmark> points) => [
  for (final p in points) ...[p.x, p.y, p.z],
];

/// A mask as the C program prints it: minimum, maximum, mean, then every
/// 17th row's every 19th value.
List<double> _maskNumbers(ConfidenceMask mask) {
  final values = mask.confidence;
  var minimum = double.infinity;
  var maximum = double.negativeInfinity;
  var sum = 0.0;
  for (final value in values) {
    minimum = math.min(minimum, value);
    maximum = math.max(maximum, value);
    sum += value;
  }
  return [
    minimum,
    maximum,
    sum / values.length,
    for (var y = 0; y < mask.height; y += 17)
      for (var x = 0; x < mask.width; x += 19) values[y * mask.width + x],
  ];
}

final _subjects = [
  _Subject(
    name: 'hand',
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
    run: (delegate) async {
      final task = await HandLandmarker.create(
        HandLandmarkerOptions(
          modelPath: 'models/hand_landmarker.task',
          delegate: delegate,
        ),
      );
      try {
        final r = await task.detect(
          VisionImage.fromFile('$_fixtures/landmark_tasks/thumb_up.jpg'),
        );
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
      } finally {
        await task.dispose();
      }
    },
  ),
  _Subject(
    name: 'gesture',
    read: (json) {
      final hands = (json! as Map)['hands'] as List;
      return _Values(
        [
          for (final hand in hands) ...[
            ((((hand as Map)['gestures'] as List).first as Map)['score'] as num)
                .toDouble(),
            for (final c in hand['handedness'] as List)
              ((c as Map)['score'] as num).toDouble(),
            ..._landmarkNumbers(hand['landmarks']),
          ],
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
    run: (delegate) async {
      final task = await GestureRecognizer.create(
        GestureRecognizerOptions(
          modelPath: 'models/gesture_recognizer.task',
          delegate: delegate,
        ),
      );
      try {
        final r = await task.recognize(
          VisionImage.fromFile('$_fixtures/landmark_tasks/thumb_up.jpg'),
        );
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
      } finally {
        await task.dispose();
      }
    },
  ),
  _Subject(
    name: 'pose',
    read: (json) => _Values(
      [
        for (final pose in (json! as Map)['poses'] as List)
          ..._landmarkNumbers(pose),
      ],
      const [],
      const [],
    ),
    run: (delegate) async {
      final task = await PoseLandmarker.create(
        PoseLandmarkerOptions(
          modelPath: 'models/pose_landmarker_lite.task',
          delegate: delegate,
        ),
      );
      try {
        final r = await task.detect(
          VisionImage.fromFile('$_fixtures/landmark_tasks/pose.jpg'),
        );
        return _Values(
          [for (final pose in r.poseLandmarks) ..._points(pose)],
          const [],
          const [],
        );
      } finally {
        await task.dispose();
      }
    },
  ),
  _Subject(
    name: 'pose_masks',
    read: (json) {
      final output = json! as Map;
      final masks = (output['masks'] as List).cast<Map>();
      return _Values(
        [
          for (final pose in output['poses'] as List) ..._landmarkNumbers(pose),
          for (final mask in masks) ...[
            for (final name in ['minimum', 'maximum', 'mean'])
              (mask[name] as num).toDouble(),
            for (final sample in mask['samples'] as List)
              (sample as num).toDouble(),
          ],
        ],
        const [],
        // A mask's size is exact.
        [for (final mask in masks) '${mask['width']}x${mask['height']}'],
      );
    },
    run: (delegate) async {
      final task = await PoseLandmarker.create(
        PoseLandmarkerOptions(
          modelPath: 'models/pose_landmarker_lite.task',
          delegate: delegate,
          outputSegmentationMasks: true,
        ),
      );
      try {
        final r = await task.detect(
          VisionImage.fromFile('$_fixtures/landmark_tasks/pose.jpg'),
        );
        expectPoseMask(r, reason: delegate.name);
        final masks = r.segmentationMasks!;
        return _Values(
          [
            for (final pose in r.poseLandmarks) ..._points(pose),
            for (final mask in masks) ..._maskNumbers(mask),
          ],
          const [],
          [for (final mask in masks) '${mask.width}x${mask.height}'],
        );
      } finally {
        await task.dispose();
      }
    },
  ),
  _Subject(
    name: 'face',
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
    run: (delegate) async {
      final task = await FaceDetector.create(
        FaceDetectorOptions(
          modelPath: 'models/blaze_face_short_range.tflite',
          delegate: delegate,
        ),
      );
      try {
        final r = await task.detect(
          VisionImage.fromFile('$_fixtures/face_detection/landmark-ex1.jpg'),
        );
        return _Values(
          [
            for (final d in r.detections) ...[
              d.categories.first.score,
              for (final k in d.keypoints) ...[k.x, k.y],
            ],
          ],
          [
            for (final d in r.detections) ...[
              d.boundingBox.left,
              d.boundingBox.top,
              d.boundingBox.right,
              d.boundingBox.bottom,
            ],
          ],
          const [],
        );
      } finally {
        await task.dispose();
      }
    },
  ),
  _holistic('holistic', 'face_detection/landmark-ex1.jpg'),
  _holistic('holistic_pose', 'landmark_tasks/pose.jpg'),
  _embedder('embedder', quantize: false),
  _embedder('embedder_quantized', quantize: true),
];

/// Holistic Landmarker with the package's defaults, its face blendshapes and
/// its pose mask, a new task for each image as in the C program (Google's
/// IMAGE mode carried state between calls in 1.0.0 and 1.0.1, upstream-issues
/// UP-013). Its labels pin each part's size
/// and the blendshapes' names, so a part that goes missing on one delegate
/// fails as a shape difference, not a number.
_Subject _holistic(String name, String fixture) => _Subject(
  name: name,
  read: (json) {
    final output = json! as Map;
    final mask = output['mask'] as Map?;
    final blendshapes = (output['blendshapes'] as List).cast<Map>();
    return _Values(
      [
        for (final part in ['face', 'pose', 'left_hand', 'right_hand'])
          ..._landmarkNumbers(output[part]),
        for (final c in blendshapes) (c['score'] as num).toDouble(),
        if (mask != null) ...[
          for (final key in ['minimum', 'maximum', 'mean'])
            (mask[key] as num).toDouble(),
          for (final sample in mask['samples'] as List)
            (sample as num).toDouble(),
        ],
      ],
      const [],
      [
        for (final part in ['face', 'pose', 'left_hand', 'right_hand'])
          '$part:${(output[part] as List).length}',
        for (final c in blendshapes) c['name'] as String,
        mask == null ? 'no mask' : '${mask['width']}x${mask['height']}',
      ],
    );
  },
  run: (delegate) async {
    final task = await HolisticLandmarker.create(
      HolisticLandmarkerOptions(
        modelPath: 'models/holistic_landmarker.task',
        delegate: delegate,
        outputFaceBlendshapes: true,
        outputPoseSegmentationMask: true,
      ),
    );
    try {
      final r = await task.detect(VisionImage.fromFile('$_fixtures/$fixture'));
      final mask = r.poseSegmentationMask;
      final parts = {
        'face': r.faceLandmarks,
        'pose': r.poseLandmarks,
        'left_hand': r.leftHandLandmarks,
        'right_hand': r.rightHandLandmarks,
      };
      final blendshapes = r.faceBlendshapes ?? const [];
      return _Values(
        [
          for (final points in parts.values) ..._points(points),
          for (final c in blendshapes) c.score,
          if (mask != null) ..._maskNumbers(mask),
        ],
        const [],
        [
          for (final MapEntry(:key, :value) in parts.entries)
            '$key:${value.length}',
          for (final c in blendshapes) c.categoryName ?? '',
          mask == null ? 'no mask' : '${mask.width}x${mask.height}',
        ],
      );
    } finally {
      await task.dispose();
    }
  },
);

/// Image Embedder on the portrait: the model's floats, or L2-normalized
/// bytes, which must match Google's exactly (the same library on the same
/// host rounds them the same way).
_Subject _embedder(String name, {required bool quantize}) => _Subject(
  name: name,
  read: (json) {
    final embeddings = (json! as Map)['embeddings'] as List;
    return _Values(
      [
        for (final e in embeddings)
          for (final value in e as List) (value as num).toDouble(),
      ],
      const [],
      [for (final e in embeddings) '${(e as List).length} values'],
    );
  },
  run: (delegate) async {
    final task = await ImageEmbedder.create(
      ImageEmbedderOptions(
        modelPath: 'models/mobilenet_v3_small.tflite',
        delegate: delegate,
        l2Normalize: quantize,
        quantize: quantize,
      ),
    );
    try {
      final r = await task.embed(
        VisionImage.fromFile('$_fixtures/face_detection/landmark-ex1.jpg'),
      );
      final vectors = [
        for (final e in r.embeddings)
          quantize
              ? [for (final b in e.quantizedEmbedding!) b.toDouble()]
              : [for (final f in e.floatEmbedding!) f.toDouble()],
      ];
      return _Values(
        [for (final v in vectors) ...v],
        const [],
        [for (final v in vectors) '${v.length} values'],
      );
    } finally {
      await task.dispose();
    }
  },
);
