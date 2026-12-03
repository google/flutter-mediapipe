import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:test/test.dart';

import 'support/face_reference.dart';
import 'support/vision_fixture.dart';

const _model = 'models/efficientdet_lite0_float32.tflite';
const _scoreThreshold = 0.3;
const _maxResults = 5;

void main() {
  for (final delegate in Delegate.values) {
    group(
      delegate.name,
      () => _testDelegate(delegate),
      skip: delegate == Delegate.cpu
          ? cpuReferenceSkipReason
          : delegate == Delegate.gpu && Platform.isMacOS
          ? null
          : delegate == Delegate.gpu &&
                !(Platform.isLinux &&
                    Platform.environment['MEDIAPIPE_GPU_REFERENCE_DIR'] != null)
          ? 'GPU object inference is validated on Linux against same-host '
                'references (MEDIAPIPE_GPU_REFERENCE_DIR).'
          : null,
    );
  }

  test('CPU is the default delegate', () {
    expect(ObjectDetectorOptions(modelPath: _model).delegate, Delegate.cpu);
  });

  // The hook bundles Google's vision library for this package's tests, so
  // the CPU path passes the capability gate and reaches Google's own model
  // loader.
  if (Platform.isMacOS) {
    test("macOS CPU runs on Google's vision library", () async {
      await expectLater(
        ObjectDetector.create(
          ObjectDetectorOptions(modelPath: 'missing-model.tflite'),
        ),
        throwsA(
          isA<TaskException>().having(
            (e) => e.message,
            'message',
            contains('missing-model.tflite'),
          ),
        ),
      );
    });
  }

  test('rejects a zero result limit', () {
    expect(
      () => ObjectDetectorOptions(modelPath: _model, maxResults: 0),
      throwsArgumentError,
    );
  });

  test('rejects an allowlist and a denylist together', () {
    expect(
      () => ObjectDetectorOptions(
        modelPath: _model,
        categoryAllowlist: const ['person'],
        categoryDenylist: const ['car'],
      ),
      throwsArgumentError,
    );
  });

  test('rejects two model sources', () {
    expect(
      () => ObjectDetectorOptions(
        modelPath: _model,
        modelBytes: Uint8List.fromList(const [1, 2, 3]),
      ),
      throwsArgumentError,
    );
  });
}

void _testDelegate(Delegate delegate) {
  final suffix = delegate == Delegate.gpu ? '_gpu' : '';
  final reference = loadFaceReference(
    'object_detection',
    'official${suffix}_reference.json',
  );
  final videoReference = loadFaceReference(
    'object_detection',
    'official${suffix}_video_reference.json',
  );
  final cases = (reference['cases'] as List).cast<Map<String, dynamic>>();
  late ObjectDetector detector;

  setUpAll(() async {
    expect(
      sha256.convert(File(_model).readAsBytesSync()).toString(),
      VisionModels.objectDetector.sha256,
    );
    expect(reference['model_sha256'], VisionModels.objectDetector.sha256);
    expect(reference['delegate'], delegate.name.toUpperCase());
    expect(reference['score_threshold'], _scoreThreshold);
    expect(reference['max_results'], _maxResults);
    detector = await ObjectDetector.create(
      ObjectDetectorOptions(
        delegate: delegate,
        modelPath: _model,
        scoreThreshold: _scoreThreshold,
        maxResults: _maxResults,
      ),
    );
  });
  tearDownAll(() async {
    await detector.dispose();
    reportReferenceDeltas('object_detector');
  });

  test('task exposes the selected delegate', () {
    expect(detector.delegate, delegate);
    expect(detector.runningMode, RunningMode.image);
  });

  test('queued requests complete before idempotent disposal', () async {
    final task = await ObjectDetector.create(
      ObjectDetectorOptions(
        delegate: delegate,
        modelPath: _model,
        scoreThreshold: _scoreThreshold,
        maxResults: _maxResults,
      ),
    );
    final expected = cases.where((c) => c['name'] == 'rgb').single;
    final requests = [
      for (var i = 0; i < 6; i++) task.detect(fixtureImage(expected)),
    ];
    final closing = task.dispose();
    expect(identical(closing, task.dispose()), isTrue);
    await expectLater(task.detect(fixtureImage(expected)), throwsStateError);
    final results = await Future.wait(requests);
    await closing;
    for (final result in results) {
      _expectMatches(result, expected, delegate);
      expect(() => result.detections.clear(), throwsUnsupportedError);
      expect(
        () => result.detections.first.categories.clear(),
        throwsUnsupportedError,
      );
    }
  });

  test('native input errors leave the detector usable', () async {
    await expectLater(
      detector.detect(VisionImage.fromFile('missing-image.jpg')),
      throwsA(isA<TaskException>()),
    );
    _expectMatches(
      await detector.detect(fixtureImage(cases.first)),
      cases.first,
      delegate,
    );
  });

  test(
    'invalid model initialization fails without poisoning later tasks',
    () async {
      for (final options in [
        ObjectDetectorOptions(
          delegate: delegate,
          modelPath: 'missing-model.tflite',
        ),
        ObjectDetectorOptions(delegate: delegate, modelBytes: Uint8List(32)),
      ]) {
        await expectLater(
          ObjectDetector.create(options).timeout(const Duration(seconds: 10)),
          throwsA(isA<TaskException>()),
        );
      }
      final task = await ObjectDetector.create(
        ObjectDetectorOptions(delegate: delegate, modelPath: _model),
      );
      await task.dispose();
    },
  );

  for (final expected in cases) {
    test('matches the official result for ${expected['name']}', () async {
      final result = await detector.detect(
        fixtureImage(expected),
        rotationDegrees: expected['rotation_degrees'] as int,
      );
      _expectMatches(result, expected, delegate);
    });
  }

  test('video mode reproduces the official frame sequence', () async {
    final frames = (videoReference['cases'] as List)
        .cast<Map<String, dynamic>>();
    final video = await ObjectDetector.create(
      ObjectDetectorOptions(
        delegate: delegate,
        modelPath: _model,
        runningMode: RunningMode.video,
        scoreThreshold: _scoreThreshold,
        maxResults: _maxResults,
      ),
    );
    try {
      for (final expected in frames) {
        final result = await video.detectForVideo(
          fixtureImage(expected),
          timestampMilliseconds: expected['timestamp_ms'] as int,
          rotationDegrees: expected['rotation_degrees'] as int,
        );
        expect(result.timestampMilliseconds, expected['timestamp_ms']);
        _expectMatches(result, expected, delegate);
      }
    } finally {
      await video.dispose();
    }
  });

  test('image mode rejects a video call', () async {
    expect(
      () => detector.detectForVideo(
        fixtureImage(cases.first),
        timestampMilliseconds: 0,
      ),
      throwsStateError,
    );
  });
}

void _expectMatches(
  ObjectDetectorResult result,
  Map<String, dynamic> expected,
  Delegate delegate,
) {
  void close(
    num measured,
    num official,
    num tolerance,
    String group,
    String at,
  ) {
    recordReferenceDelta(
      'object_detector',
      delegate.name,
      group,
      at,
      measured,
      official,
    );
    final bound = gpuTolerance(
      'object_detector',
      delegate.name,
      group,
      tolerance,
    );
    expect(
      measured,
      closeTo(official, bound),
      reason:
          '$at; returned ${[for (final d in result.detections) '${d.categories.first.categoryName} ${d.categories.first.score} ${d.boundingBox.left},${d.boundingBox.top},${d.boundingBox.width},${d.boundingBox.height}']}',
    );
  }

  expect(result.imageWidth, expected['width']);
  expect(result.imageHeight, expected['height']);
  final detections = (expected['detections'] as List)
      .cast<Map<String, dynamic>>();
  expect(result.detections, hasLength(detections.length));
  for (var i = 0; i < detections.length; i++) {
    final object = result.detections[i];
    final box = detections[i]['bounding_box'] as Map<String, dynamic>;
    // MediaPipe's C API reports edges; the Python API reports an origin
    // and a size. Compare the same rectangle in both spellings.
    final name = expected['name'];
    const boxGroup = 'bounding_box';
    if (_tradedCandidate(object, detections[i], delegate)) {
      // ignore: avoid_print
      print(
        'MEDIAPIPE_CANDIDATE_TIE object_detector $name[$i]: official '
        '${detections[i]['categories'][0]['score']} $box, returned '
        '${object.categories.first.score} ${object.boundingBox.left},'
        '${object.boundingBox.top},${object.boundingBox.width},'
        '${object.boundingBox.height}',
      );
    } else {
      _expectBox(object, box, close, boxGroup, '$name[$i]');
    }
    final categories = (detections[i]['categories'] as List)
        .cast<Map<String, dynamic>>();
    expect(object.categories, hasLength(categories.length));
    for (var j = 0; j < categories.length; j++) {
      final category = object.categories[j];
      final expectedCategory = categories[j];
      // The official Python API leaves an unspecified index as None; the C API
      // spells the same absence as -1.
      expect(category.index, expectedCategory['index'] ?? -1);
      close(
        category.score,
        expectedCategory['score'] as num,
        0.00001,
        'categories',
        '$name[$i][$j].score',
      );
      expect(category.categoryName, expectedCategory['category_name']);
      expect(category.displayName, expectedCategory['display_name']);
    }
  }
}

void _expectBox(
  Detection object,
  Map<String, dynamic> box,
  void Function(num, num, num, String, String) close,
  String group,
  String at,
) {
  close(object.boundingBox.left, box['origin_x'] as num, 1, group, '$at.left');
  close(object.boundingBox.top, box['origin_y'] as num, 1, group, '$at.top');
  close(object.boundingBox.width, box['width'] as num, 1, group, '$at.width');
  close(
    object.boundingBox.height,
    box['height'] as num,
    1,
    group,
    '$at.height',
  );
}

/// Whether [object] is another candidate box for the object [official]
/// names, on Linux's GPU: the same category with a score within the GPU's
/// score bound, and a box that is not the official one within the box bound
/// but covers it or lies inside it (nine tenths of the smaller box).
///
/// The model proposes several overlapping boxes for one object and
/// non-maximum suppression keeps the best scored. When two of them score
/// closer than the two GPU runtimes agree (the 1.3.0 library's LiteRT
/// accelerator computes in half precision; the reference wheel uses
/// TensorFlow Lite's delegate), each runtime may keep a different one. On
/// GitHub's x64 runner, landmark-ex1.jpg's tie (0.32, next to the 0.3
/// threshold) came back as 307,639 662x212 where the wheel kept 469,675
/// 409x174 inside it; another x64 host kept the wheel's box.
bool _tradedCandidate(
  Detection object,
  Map<String, dynamic> official,
  Delegate delegate,
) {
  if (delegate != Delegate.gpu || !Platform.isLinux) return false;
  final box = official['bounding_box'] as Map<String, dynamic>;
  final left = box['origin_x'] as num;
  final top = box['origin_y'] as num;
  final width = box['width'] as num;
  final height = box['height'] as num;
  final returned = object.boundingBox;
  final boxBound = gpuTolerance('object_detector', 'gpu', 'bounding_box', 1);
  if ((returned.left - left).abs() <= boxBound &&
      (returned.top - top).abs() <= boxBound &&
      (returned.width - width).abs() <= boxBound &&
      (returned.height - height).abs() <= boxBound) {
    return false;
  }
  final category = (official['categories'] as List).first as Map;
  final scoreBound = gpuTolerance(
    'object_detector',
    'gpu',
    'categories',
    0.00001,
  );
  if (object.categories.first.categoryName != category['category_name'] ||
      (object.categories.first.score - (category['score'] as num)).abs() >
          scoreBound) {
    return false;
  }
  final overlapWidth =
      min(returned.left + returned.width, left + width) -
      max(returned.left, left);
  final overlapHeight =
      min(returned.top + returned.height, top + height) -
      max(returned.top, top);
  if (overlapWidth <= 0 || overlapHeight <= 0) return false;
  final smaller = min(returned.width * returned.height, width * height);
  return overlapWidth * overlapHeight >= 0.9 * smaller;
}
