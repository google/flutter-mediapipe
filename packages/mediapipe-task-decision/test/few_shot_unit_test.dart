// Checks on MediaPipe 1.3.0's few-shot and fitted-head question fields,
// before any runtime sees them.
import 'dart:convert';
import 'dart:typed_data';

import 'package:mediapipe_decision/mediapipe_decision.dart';
import 'package:test/test.dart';

void main() {
  final head = Uint8List.fromList([1, 2, 3]);

  group('BooleanQuestion', () {
    test('examples make the condition optional', () {
      final q = BooleanQuestion(
        '',
        positiveExamples: ['yes'],
        negativeExamples: ['no'],
        inputPrompt: InputPrompt.none,
      );
      expect(q.toJson(), {
        'condition': '',
        'threshold': 0.5,
        'temperature': null,
        'normalizePrior': false,
        'positiveExamples': ['yes'],
        'negativeExamples': ['no'],
        'inputPrompt': 'NONE',
      });
    });

    test('without examples or a head the condition is required', () {
      expect(() => BooleanQuestion(''), throwsArgumentError);
    });

    test('examples need both lists', () {
      expect(
        () => BooleanQuestion('c', positiveExamples: ['yes']),
        throwsArgumentError,
      );
      expect(
        () => BooleanQuestion('c', negativeExamples: ['no']),
        throwsArgumentError,
      );
    });

    test('a fitted head is base64 in JSON and excludes examples', () {
      expect(
        BooleanQuestion('', fittedHead: head).toJson()['fittedHead'],
        base64Encode(head),
      );
      expect(
        () => BooleanQuestion(
          '',
          positiveExamples: ['yes'],
          negativeExamples: ['no'],
          fittedHead: head,
        ),
        throwsArgumentError,
      );
      expect(
        () => BooleanQuestion('', fittedHead: Uint8List(0)),
        throwsArgumentError,
      );
    });

    test('a 1.2.3 question keeps its 1.2.3 JSON', () {
      expect(BooleanQuestion('c').toJson().keys, [
        'condition',
        'threshold',
        'temperature',
        'normalizePrior',
      ]);
    });
  });

  group('ChoiceQuestion', () {
    test('examples follow the criteria keys', () {
      final q = ChoiceQuestion(
        {'a': '', 'b': ''},
        examples: {
          'a': ['x'],
          'b': ['y', 'z'],
        },
        balanceClassWeights: false,
      );
      expect(q.toJson()['examples'], {
        'a': ['x'],
        'b': ['y', 'z'],
      });
      expect(q.toJson()['balanceClassWeights'], isFalse);
    });

    test('examples must cover every key, each at least once', () {
      expect(
        () => ChoiceQuestion(
          {'a': '', 'b': ''},
          examples: {
            'a': ['x'],
          },
        ),
        throwsArgumentError,
      );
      expect(
        () => ChoiceQuestion(
          {'a': '', 'b': ''},
          examples: {
            'a': ['x'],
            'b': [],
          },
        ),
        throwsArgumentError,
      );
    });

    test('no example at all is a question without examples', () {
      final q = ChoiceQuestion(
        {'a': '', 'b': ''},
        examples: {'a': [], 'b': []},
      );
      expect(q.examples, isNull);
      expect(q.toJson().containsKey('examples'), isFalse);
    });

    test('examples may stand in for the criteria, as on the web', () {
      final q = ChoiceQuestion(
        const {},
        examples: {
          'a': ['x'],
          'b': ['y'],
        },
      );
      expect(q.criteria, {'a': '', 'b': ''});
    });

    test('empty example lists do not stand in for the criteria', () {
      // Google's Python and JavaScript read the choices from the examples
      // only where some choice has one.
      expect(
        () => ChoiceQuestion(const {}, examples: {'a': [], 'b': []}),
        throwsArgumentError,
      );
    });

    test('a fitted head may omit the criteria', () {
      expect(
        ChoiceQuestion(const {}, fittedHead: head).toJson()['fittedHead'],
        base64Encode(head),
      );
      expect(() => ChoiceQuestion(const {}), throwsArgumentError);
    });
  });

  test('InputPrompt has Google\'s C values', () {
    expect(InputPrompt.classification.nativeValue, 1);
    expect(InputPrompt.none.nativeValue, 2);
  });
}
