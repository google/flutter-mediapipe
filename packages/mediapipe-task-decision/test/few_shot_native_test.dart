// MediaPipe 1.3.0's few-shot questions and fitted heads on Google's native
// library: examples fit a classifier on an embedding model, its head exports
// and loads back with the same answers, and a logit model refuses them.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:mediapipe_decision/mediapipe_decision.dart';
import 'package:test/test.dart';

/// Google's text and vision EmbeddingGemma 2; CI downloads it alongside Laya.
final _gemma =
    Platform.environment['MEDIAPIPE_DECISION_EG2_MODEL'] ??
    'models/embeddinggemma-2-text-vision-440m.litertlm';

/// Google's Laya model; `make models_decision` downloads it.
final _laya =
    Platform.environment['MEDIAPIPE_DECISION_MODEL'] ?? 'models/laya_s256.task';

final _requiredModels =
    (Platform.environment['MEDIAPIPE_REQUIRED_MODELS'] ?? '').split(' ');

const _refunds = [
  'I want my money back for this broken blender.',
  'Please refund my order, it never arrived.',
  'Can I return these shoes and get a refund?',
  'Charge me back, the jacket was the wrong size.',
];
const _others = [
  'What time do you open on Sunday?',
  'I love the new color options!',
  'How do I reset my password?',
  'Do you ship to Canada?',
];
const _topics = {
  'billing': [
    'I was charged twice this month.',
    'Why is there a fee on my invoice?',
    'Update the credit card on my account.',
  ],
  'shipping': [
    'Where is my package?',
    'The courier left the box at the wrong door.',
    'How long does delivery to Texas take?',
  ],
  'other': [
    'Do you have this sweater in blue?',
    'Your website looks great.',
    'What are your opening hours?',
  ],
};

BooleanQuestion _booleanExamples() =>
    BooleanQuestion('', positiveExamples: _refunds, negativeExamples: _others);

// Without criteria the examples' keys are the choices, as on the web.
ChoiceQuestion _choiceExamples() => ChoiceQuestion(const {}, examples: _topics);

void main() {
  String? missing(String path, String name, String requiredKey) {
    if (File(path).existsSync()) return null;
    if (_requiredModels.contains(requiredKey)) {
      throw StateError('Missing required $name model at $path.');
    }
    return 'No $name model at $path.';
  }

  final noGemma = missing(
    _gemma,
    'EmbeddingGemma 2',
    'embedding_gemma_2_text_vision',
  );
  final noLaya = missing(_laya, 'Laya', 'laya_s256');

  group('EmbeddingGemma 2', skip: noGemma, () {
    late DecisionMaker task;
    setUpAll(() async {
      task = await DecisionMaker.create(
        DecisionMakerOptions(modelPath: _gemma),
      );
    });
    tearDownAll(() => task.dispose());

    test('boolean examples separate the two classes', () async {
      final yes = await task.evaluateBoolean(
        'My toaster broke after a day, I would like a refund.',
        _booleanExamples(),
      );
      final no = await task.evaluateBoolean(
        'Are you open on public holidays?',
        _booleanExamples(),
      );
      expect(yes.value, isTrue);
      expect(no.value, isFalse);
      expect(yes.probabilityTrue, greaterThan(no.probabilityTrue));
    });

    test('a boolean fitted head answers as its examples do', () async {
      final head = await task.exportFittedHeadBoolean(_booleanExamples());
      expect(head, isNotEmpty);
      final loaded = BooleanQuestion('', fittedHead: head);
      for (final text in [
        'My toaster broke after a day, I would like a refund.',
        'Are you open on public holidays?',
      ]) {
        final fitted = await task.evaluateBoolean(text, _booleanExamples());
        final fromHead = await task.evaluateBoolean(text, loaded);
        expect(fromHead.value, fitted.value);
        expect(fromHead.probabilityTrue, closeTo(fitted.probabilityTrue, 1e-5));
      }
    });

    // Google's export is not byte for byte stable (two exports of the same
    // examples can differ in a few dozen bytes), so heads compare by answers.
    test('two exports of the same examples answer alike', () async {
      final a = await task.exportFittedHeadBoolean(_booleanExamples());
      final b = await task.exportFittedHeadBoolean(_booleanExamples());
      expect(a.length, b.length);
      const text = 'Please send my money back, the kettle leaks.';
      final fromA = await task.evaluateBoolean(
        text,
        BooleanQuestion('', fittedHead: a),
      );
      final fromB = await task.evaluateBoolean(
        text,
        BooleanQuestion('', fittedHead: b),
      );
      expect(fromA.probabilityTrue, closeTo(fromB.probabilityTrue, 1e-5));
    });

    test('choice examples pick the right topic, and their head too', () async {
      final head = await task.exportFittedHeadChoice(_choiceExamples());
      expect(head, isNotEmpty);
      final loaded = ChoiceQuestion(const {}, fittedHead: head);
      for (final (text, topic) in [
        ('My card was billed for an order I cancelled.', 'billing'),
        ('The tracking page says my parcel is lost.', 'shipping'),
      ]) {
        final fitted = await task.evaluateChoice(text, _choiceExamples());
        final fromHead = await task.evaluateChoice(text, loaded);
        expect(fitted.selectedKey, topic);
        expect(fromHead.selectedKey, topic);
        for (final key in _topics.keys) {
          expect(
            fromHead.probabilities[key],
            closeTo(fitted.probabilities[key]!, 1e-5),
          );
        }
      }
    });

    test('prewarmBoolean fits the examples without changing answers', () async {
      const text = 'Refund me, the lamp arrived shattered.';
      final before = await task.evaluateBoolean(text, _booleanExamples());
      await task.prewarmBoolean(_booleanExamples());
      final after = await task.evaluateBoolean(text, _booleanExamples());
      expect(after.probabilityTrue, closeTo(before.probabilityTrue, 1e-5));
    });

    test('a corrupt fitted head is a TaskException', () async {
      await expectLater(
        task.evaluateBoolean(
          'text',
          BooleanQuestion('', fittedHead: Uint8List.fromList([1, 2, 3, 4])),
        ),
        throwsA(isA<TaskException>()),
      );
    });
  });

  test('Laya refuses to export a fitted head', skip: noLaya, () async {
    final task = await DecisionMaker.create(
      DecisionMakerOptions(modelPath: _laya),
    );
    addTearDown(task.dispose);
    await expectLater(
      task.exportFittedHeadBoolean(_booleanExamples()),
      throwsA(isA<TaskException>()),
    );
  });
}
