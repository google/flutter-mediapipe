import 'dart:io';

import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:test/test.dart';

// The CPU thread default (null: Google's own, which is one thread on
// desktops, since 0.6.1; 0.6.0 sent half the processors, at most the task's
// 2 or 4, or 0 for the runtime profile) and the most threads the measurements
// suggest for any task (4)
// give the results of one thread. Three tasks are bit identical at any
// thread count on
// MediaPipe 1.3.0; the landmark tasks and the Object Detector change in the
// low bits with more than one thread, so they keep CPU tolerances of the
// reference tests: object_detector_test's (boxes within 1 pixel, scores
// within 1e-5) and face_landmarker_test's (landmarks within 1e-4,
// blendshapes 0.002, matrices 0.005), its 1e-4 also for the other landmark
// tasks.
// landmark_tasks_test's 1e-5 is too tight here: 4 threads move a hand
// landmark's z by 1.01e-5 on macOS arm64.

const _faces = 'test/fixtures/face_detection';
const _landmarks = 'test/fixtures/landmark_tasks';
const _cats = 'test/fixtures/interactive_segmentation/cats_and_dogs.jpg';

/// One value of a result, flattened: a path, the value, and how far a thread
/// count may move it (0 for bit identical).
typedef _Value = (String path, Object? value, double tolerance);

final class _Case {
  const _Case(this.name, this.run, {required this.exact});

  final String name;

  /// Creates the task with `threads`, runs it once on its image, and
  /// flattens the result.
  final Future<List<_Value>> Function(int? threads) run;

  /// Whether every value must be bit identical.
  final bool exact;
}

List<_Value> _category(String at, MediaPipeCategory c, double tolerance) => [
  ('$at.index', c.index, 0),
  ('$at.score', c.score, tolerance),
  ('$at.categoryName', c.categoryName, 0),
];

List<_Value> _normalized(
  String at,
  List<NormalizedLandmark> points,
  double t,
) => [
  for (final (i, p) in points.indexed) ...[
    ('$at[$i].x', p.x, t),
    ('$at[$i].y', p.y, t),
    ('$at[$i].z', p.z, t),
    ('$at[$i].visibility', p.visibility, t),
    ('$at[$i].presence', p.presence, t),
  ],
];

List<_Value> _world(String at, List<Landmark> points, double t) => [
  for (final (i, p) in points.indexed) ...[
    ('$at[$i].x', p.x, t),
    ('$at[$i].y', p.y, t),
    ('$at[$i].z', p.z, t),
    ('$at[$i].visibility', p.visibility, t),
    ('$at[$i].presence', p.presence, t),
  ],
];

/// [box] is the pixel tolerance of a bounding box edge; [t] of the rest.
List<_Value> _detections(List<Detection> detections, double box, double t) => [
  ('detections', detections.length, 0),
  for (final (i, d) in detections.indexed) ...[
    ('[$i].left', d.boundingBox.left, box),
    ('[$i].top', d.boundingBox.top, box),
    ('[$i].right', d.boundingBox.right, box),
    ('[$i].bottom', d.boundingBox.bottom, box),
    for (final (j, c) in d.categories.indexed)
      ..._category('[$i].categories[$j]', c, t),
    for (final (j, k) in d.keypoints.indexed) ...[
      ('[$i].keypoints[$j].x', k.x, t),
      ('[$i].keypoints[$j].y', k.y, t),
      ('[$i].keypoints[$j].score', k.score, t),
    ],
  ],
];

List<_Value> _hands(
  List<List<MediaPipeCategory>> handedness,
  List<List<NormalizedLandmark>> landmarks,
  List<List<Landmark>> world,
  double t,
) => [
  ('hands', landmarks.length, 0),
  for (final (i, h) in handedness.indexed)
    for (final (j, c) in h.indexed) ..._category('handedness[$i][$j]', c, t),
  for (final (i, l) in landmarks.indexed) ..._normalized('hand[$i]', l, t),
  for (final (i, w) in world.indexed) ..._world('world[$i]', w, t),
];

final _cases = [
  _Case('image_classifier', exact: true, (threads) async {
    final task = await ImageClassifier.create(
      ImageClassifierOptions(
        modelPath: 'models/efficientnet_lite0_float32.tflite',
        maxResults: 5,
        cpuNumThreads: threads,
      ),
    );
    final result = await task.classify(VisionImage.fromFile(_cats));
    await task.dispose();
    return [
      for (final head in result.classifications)
        for (final (j, c) in head.categories.indexed)
          ..._category('head${head.headIndex}[$j]', c, 0),
    ];
  }),
  _Case('image_embedder', exact: true, (threads) async {
    final task = await ImageEmbedder.create(
      ImageEmbedderOptions(
        modelPath: 'models/mobilenet_v3_small.tflite',
        cpuNumThreads: threads,
      ),
    );
    final result = await task.embed(VisionImage.fromFile(_cats));
    await task.dispose();
    return [
      for (final e in result.embeddings)
        for (final (j, v) in (e.floatEmbedding ?? const <double>[]).indexed)
          ('head${e.headIndex}[$j]', v, 0),
    ];
  }),
  _Case('face_detector', exact: true, (threads) async {
    final task = await FaceDetector.create(
      FaceDetectorOptions(
        modelPath: 'models/blaze_face_short_range.tflite',
        cpuNumThreads: threads,
      ),
    );
    final result = await task.detect(
      VisionImage.fromFile('$_faces/face-landmarks-ex1.jpeg'),
    );
    await task.dispose();
    return _detections(result.detections, 0, 0);
  }),
  _Case('object_detector', exact: false, (threads) async {
    final task = await ObjectDetector.create(
      ObjectDetectorOptions(
        modelPath: 'models/efficientdet_lite0_float32.tflite',
        maxResults: 5,
        cpuNumThreads: threads,
      ),
    );
    final result = await task.detect(VisionImage.fromFile(_cats));
    await task.dispose();
    // object_detector_test: boxes within 1 pixel, scores within 1e-5.
    return _detections(result.detections, 1, 0.00001);
  }),
  _Case('face_landmarker', exact: false, (threads) async {
    final task = await FaceLandmarker.create(
      FaceLandmarkerOptions(
        modelPath: 'models/face_landmarker.task',
        outputFaceBlendshapes: true,
        outputFacialTransformationMatrixes: true,
        cpuNumThreads: threads,
      ),
    );
    final result = await task.detect(
      VisionImage.fromFile('$_faces/face-landmarks-ex1.jpeg'),
    );
    await task.dispose();
    // face_landmarker_test: CPU landmarks within 1e-4.
    const t = 0.0001;
    return [
      ('faces', result.faceLandmarks.length, 0),
      for (final (i, f) in result.faceLandmarks.indexed)
        ..._normalized('face[$i]', f, t),
      // face_landmarker_test: blendshape scores within 0.002, matrices
      // within 0.005.
      for (final (i, b) in result.faceBlendshapes.indexed)
        for (final (j, c) in b.indexed) ..._category('blend[$i][$j]', c, 0.002),
      for (final (i, m) in result.facialTransformationMatrixes.indexed)
        for (final (j, v) in m.data.indexed) ('matrix[$i][$j]', v, 0.005),
    ];
  }),
  _Case('hand_landmarker', exact: false, (threads) async {
    final task = await HandLandmarker.create(
      HandLandmarkerOptions(
        modelPath: 'models/hand_landmarker.task',
        cpuNumThreads: threads,
      ),
    );
    final result = await task.detect(
      VisionImage.fromFile('$_landmarks/thumb_up.jpg'),
    );
    await task.dispose();
    return _hands(
      result.handedness,
      result.handLandmarks,
      result.handWorldLandmarks,
      0.0001,
    );
  }),
  _Case('gesture_recognizer', exact: false, (threads) async {
    final task = await GestureRecognizer.create(
      GestureRecognizerOptions(
        modelPath: 'models/gesture_recognizer.task',
        cpuNumThreads: threads,
      ),
    );
    final result = await task.recognize(
      VisionImage.fromFile('$_landmarks/thumb_up.jpg'),
    );
    await task.dispose();
    const t = 0.0001;
    return [
      for (final (i, g) in result.gestures.indexed)
        for (final (j, c) in g.indexed) ..._category('gesture[$i][$j]', c, t),
      ..._hands(
        result.handedness,
        result.handLandmarks,
        result.handWorldLandmarks,
        t,
      ),
    ];
  }),
  _Case('pose_landmarker', exact: false, (threads) async {
    final task = await PoseLandmarker.create(
      PoseLandmarkerOptions(
        modelPath: 'models/pose_landmarker_lite.task',
        cpuNumThreads: threads,
      ),
    );
    final result = await task.detect(
      VisionImage.fromFile('$_landmarks/pose.jpg'),
    );
    await task.dispose();
    const t = 0.0001;
    return [
      ('poses', result.poseLandmarks.length, 0),
      for (final (i, p) in result.poseLandmarks.indexed)
        ..._normalized('pose[$i]', p, t),
      for (final (i, w) in result.poseWorldLandmarks.indexed)
        ..._world('world[$i]', w, t),
    ];
  }),
  _Case('holistic_landmarker', exact: false, (threads) async {
    final task = await HolisticLandmarker.create(
      HolisticLandmarkerOptions(
        modelPath: 'models/holistic_landmarker.task',
        cpuNumThreads: threads,
      ),
    );
    final result = await task.detect(
      VisionImage.fromFile('$_landmarks/pose.jpg'),
    );
    await task.dispose();
    const t = 0.0001;
    return [
      ..._normalized('face', result.faceLandmarks, t),
      ..._normalized('pose', result.poseLandmarks, t),
      ..._world('poseWorld', result.poseWorldLandmarks, t),
      ..._normalized('left', result.leftHandLandmarks, t),
      ..._normalized('right', result.rightHandLandmarks, t),
      ..._world('leftWorld', result.leftHandWorldLandmarks, t),
      ..._world('rightWorld', result.rightHandWorldLandmarks, t),
    ];
  }),
];

/// Compares [measured] with the one-thread [reference], value by value, and
/// returns the largest difference.
double _compare(List<_Value> reference, List<_Value> measured, bool exact) {
  expect(
    [for (final v in measured) v.$1],
    [for (final v in reference) v.$1],
    reason: 'the same values, in the same order',
  );
  var largest = 0.0;
  for (var i = 0; i < reference.length; i++) {
    final (path, want, tolerance) = reference[i];
    final got = measured[i].$2;
    if (want is num && got is num) {
      final difference = (got - want).abs().toDouble();
      if (difference > largest) largest = difference;
      if (exact || tolerance == 0) {
        expect(got, want, reason: path);
      } else {
        expect(got, closeTo(want, tolerance), reason: path);
      }
    } else {
      expect(got, want, reason: path);
    }
  }
  return largest;
}

void main() {
  final processors = Platform.numberOfProcessors;
  for (final c in _cases) {
    test('${c.name}: the default and 4 threads give the results of 1 thread '
        '(${c.exact ? 'bit identical' : 'within the CPU tolerances'}, '
        '$processors processors)', () async {
      final one = await c.run(1);
      expect(one, isNotEmpty);
      for (final threads in [null, 4]) {
        final largest = _compare(one, await c.run(threads), c.exact);
        // Recorded in the CI log for the README's table.
        print(
          'THREADS ${c.name} ${threads ?? 'default'} vs 1: '
          '${one.length} values, largest difference $largest',
        );
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
