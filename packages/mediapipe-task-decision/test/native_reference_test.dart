@TestOn('vm')
@Tags(['native-assets'])
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:mediapipe_core/src/native_assets/reference_wheels.dart'
    show releaseReferenceWheel;
import 'package:mediapipe_decision/mediapipe_decision.dart';
import 'package:test/test.dart';

/// Google's Laya model; `make models_decision` downloads it.
final _laya =
    Platform.environment['MEDIAPIPE_DECISION_MODEL'] ?? 'models/laya_s256.task';

/// Google's text and vision EmbeddingGemma 2 (388 MB) and its text-only
/// one (165 MB): the two share a text encoder, so the same cases check both
/// against Google's Python answers. CI downloads Laya and EmbeddingGemma 2
/// text+vision; the text-only variant runs when set.
final _eg2 =
    Platform.environment['MEDIAPIPE_DECISION_EG2_MODEL'] ??
    'models/embeddinggemma-2-text-vision-440m.litertlm';
final _eg2Text = Platform.environment['MEDIAPIPE_DECISION_EG2_TEXT_MODEL'];

/// The models CI downloads for this runner, which their tests must not skip
/// without: family.yaml names them.
final _requiredModels =
    (Platform.environment['MEDIAPIPE_REQUIRED_MODELS'] ?? '').split(' ');

final _host =
    '${Platform.operatingSystem}/${Abi.current().toString().split('_').last}';

String? _missing(String model, String name, String requiredKey) {
  if (File(model).existsSync()) return null;
  if (_requiredModels.contains(requiredKey)) {
    throw StateError('Missing required $name model at $model.');
  }
  return 'No $name model at $model.';
}

void main() {
  final laya = _missing(_laya, 'Laya', 'laya_s256');
  _suite('Laya', _laya, 'laya_s256_reference.json', laya);
  final eg2 = _missing(
    _eg2,
    'EmbeddingGemma 2',
    'embedding_gemma_2_text_vision',
  );
  _suite(
    'EmbeddingGemma 2',
    _eg2,
    'embedding_gemma_2_text_vision_reference.json',
    eg2,
  );
  if (_eg2Text case final gemma?) {
    _suite(
      'EmbeddingGemma 2 text',
      gemma,
      'embedding_gemma_2_text_vision_reference.json',
      _missing(gemma, 'EmbeddingGemma 2 text', 'embedding_gemma_2_text'),
    );
  }

  test('a disposed task refuses requests', skip: laya, () async {
    final other = await DecisionMaker.create(
      DecisionMakerOptions(modelPath: _laya),
    );
    await other.dispose();
    await other.dispose();
    expect(
      () => other.evaluateBoolean('text', BooleanQuestion('A condition.')),
      throwsStateError,
    );
    expect(
      () => other.prewarmBoolean(BooleanQuestion('A condition.')),
      throwsStateError,
    );
  });

  test('Google\'s failures are TaskExceptions', () async {
    await expectLater(
      DecisionMaker.create(
        DecisionMakerOptions(modelPath: '/nonexistent/laya_s256.task'),
      ),
      throwsA(isA<TaskException>()),
    );
  });
}

/// Loads Google's answers on this host when CI prepared them with
/// `tool/prepare_decision_reference.py` into `MEDIAPIPE_DECISION_REFERENCE_DIR`,
/// or the checked-in macOS baseline `test/fixtures/`[fixture]. Returns both the
/// parsed reference and whether it came from this host.
(Map<String, Object?>, bool) _loadReference(String fixture, {String? absent}) {
  final baselineBytes = File('test/fixtures/$fixture').readAsBytesSync();
  final baseline =
      jsonDecode(utf8.decode(baselineBytes)) as Map<String, Object?>;
  final directory = Platform.environment['MEDIAPIPE_DECISION_REFERENCE_DIR'];
  if (directory == null) return (baseline, false);
  final root = Directory(directory).absolute.uri;
  final file = File.fromUri(root.resolve(fixture));
  if (!file.existsSync()) {
    if (absent != null) return (baseline, false);
    throw StateError(
      'MEDIAPIPE_DECISION_REFERENCE_DIR is set but missing $fixture.',
    );
  }
  final bytes = file.readAsBytesSync();
  final reference = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
  final receipt =
      jsonDecode(
            File.fromUri(root.resolve('provenance.json')).readAsStringSync(),
          )
          as Map<String, Object?>;
  final pin = releaseReferenceWheel(
    Abi.current().toString().replaceFirst('_', '/'),
  );
  final runtime = 'mediapipe==${pin?.version}';
  final files = receipt['files'] as Map<String, Object?>?;
  final entry = files?[fixture] as Map<String, Object?>?;
  final refCases = (reference['cases'] as List?)
      ?.map((e) => (e as Map)['name'])
      .toList();
  final baseCases = (baseline['cases'] as List?)
      ?.map((e) => (e as Map)['name'])
      .toList();
  if (pin == null ||
      receipt['source'] != 'official-python-api' ||
      receipt['runtime'] != runtime ||
      receipt['library_sha256'] != pin.librarySha256 ||
      receipt['wheel_sha256'] != pin.wheelSha256 ||
      entry?['reference_sha256'] != sha256.convert(bytes).toString() ||
      entry?['baseline_sha256'] != sha256.convert(baselineBytes).toString() ||
      reference['mediapipe'] != pin.version ||
      reference['librarySha256'] != pin.librarySha256 ||
      reference['modelSha256'] != baseline['modelSha256'] ||
      jsonEncode(refCases) != jsonEncode(baseCases)) {
    throw StateError('Invalid same-host official decision reference: $fixture');
  }
  return (reference, true);
}

/// Every reference case on [model] against Google's answers from its own
/// Python API in `test/fixtures/`[fixture] (tool/generate_reference.py), or
/// the same-host reference from `tool/prepare_decision_reference.py`.
void _suite(String label, String model, String fixture, String? absent) {
  final (answers, sameHost) = _loadReference(fixture, absent: absent);
  // On macOS arm64 or with a same-host reference, Google's per-family library
  // matches Python to float32 precision; comparing another host against the
  // checked-in macOS baseline allows small numeric drift.
  final tolerance = sameHost || _host == 'macos/arm64' ? 1e-6 : 0.02;
  late DecisionMaker task;
  // A second task on which each question is prewarmed before it is first
  // evaluated: Google's prewarm only prepares work its evaluation would do.
  late DecisionMaker prewarmed;

  setUpAll(() async {
    if (absent != null) return;
    task = await DecisionMaker.create(DecisionMakerOptions(modelPath: model));
    prewarmed = await DecisionMaker.create(
      DecisionMakerOptions(modelPath: model),
    );
  });
  tearDownAll(() async {
    if (absent != null) return;
    await task.dispose();
    await prewarmed.dispose();
  });

  for (final raw in answers['cases']! as List) {
    final reference = raw as Map<String, Object?>;
    final name = reference['name']! as String;
    test('$label: $name matches Google\'s Python API', skip: absent, () async {
      await _expectCase(task, reference, tolerance);
    });
    test(
      '$label: $name matches Google\'s Python API after a prewarm',
      skip: absent,
      () async {
        await _expectCase(prewarmed, reference, tolerance, prewarm: true);
      },
    );
    // Google's guide defaults temperature to 0.0, which its header reads as
    // the model's calibrated temperature: the same answers as leaving it null.
    test(
      '$label: $name with temperature 0 matches Google\'s Python API',
      skip: absent,
      () async {
        await _expectCase(task, reference, tolerance, temperature: 0);
      },
    );
  }
}

/// Asks [reference]'s question about each of its texts, one by one and as a
/// batch, and compares the answers with Google's; [prewarm] prewarms the
/// question first.
Future<void> _expectCase(
  DecisionMaker task,
  Map<String, Object?> reference,
  double tolerance, {
  bool prewarm = false,
  double? temperature,
}) async {
  final texts = (reference['texts']! as List).cast<String>();
  final expected = (reference['results']! as List).cast<Map<String, Object?>>();
  final json = reference['question']! as Map<String, Object?>;
  switch (reference['kind']) {
    case 'boolean':
      final question = BooleanQuestion(
        json['condition']! as String,
        threshold: (json['threshold']! as num).toDouble(),
        temperature: temperature,
        normalizePrior: json['normalizePrior']! as bool,
      );
      if (prewarm) await task.prewarmBoolean(question);
      final batch = await task.evaluateBooleanBatch(texts, question);
      for (var i = 0; i < texts.length; i++) {
        for (final result in [
          await task.evaluateBoolean(texts[i], question),
          batch[i],
        ]) {
          expect(result.value, expected[i]['value']);
          _near(
            result.probabilityTrue,
            expected[i]['probabilityTrue'],
            tolerance,
          );
          _near(result.confidence, expected[i]['confidence'], tolerance);
        }
      }
    case 'choice':
      final question = ChoiceQuestion(
        (json['criteria']! as Map).cast<String, String>(),
        instructions: json['instructions'] as String?,
        temperature: temperature,
      );
      if (prewarm) await task.prewarmChoice(question);
      final batch = await task.evaluateChoiceBatch(texts, question);
      for (var i = 0; i < texts.length; i++) {
        for (final result in [
          await task.evaluateChoice(texts[i], question),
          batch[i],
        ]) {
          final want = expected[i];
          expect(result.selectedKey, want['selectedKey']);
          expect(
            result.probabilities.keys,
            question.criteria.keys,
            reason: 'probabilities come in the question\'s order',
          );
          final probabilities = want['probabilities']! as Map;
          for (final key in question.criteria.keys) {
            _near(result.probabilities[key]!, probabilities[key], tolerance);
          }
          _near(result.confidence, want['confidence'], tolerance);
          expect(result.predictionSet, want['predictionSet']);
        }
      }
    case 'score':
      final question = ScoreQuestion(
        (json['rubric']! as List).cast<String>(),
        instructions: json['instructions'] as String?,
        temperature: temperature,
      );
      if (prewarm) await task.prewarmScore(question);
      final batch = await task.evaluateScoreBatch(texts, question);
      for (var i = 0; i < texts.length; i++) {
        for (final result in [
          await task.evaluateScore(texts[i], question),
          batch[i],
        ]) {
          final want = expected[i];
          _near(result.expectedScore, want['expectedScore'], tolerance);
          final probabilities = want['probabilities']! as List;
          expect(result.probabilities, hasLength(probabilities.length));
          for (var j = 0; j < probabilities.length; j++) {
            _near(result.probabilities[j], probabilities[j], tolerance);
          }
          _near(result.confidence, want['confidence'], tolerance);
          expect(result.selectedKey, want['selectedKey']);
        }
      }
    default:
      fail('Unknown kind ${reference['kind']}');
  }
}

void _near(double actual, Object? expected, double tolerance) =>
    expect(actual, closeTo((expected! as num).toDouble(), tolerance));
