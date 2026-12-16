/// Google's three decision questions, checked the same way on every
/// platform before they reach Google's runtime.
library;

import 'dart:convert';
import 'dart:typed_data';

/// How a question's examples, and the texts it is asked about, are embedded
/// on an embedding model, as Google's `InputPrompt` names it. Only used with
/// examples; null leaves Google's default, [classification].
enum InputPrompt {
  /// `task: classification | query: <text>`. Best for sentences.
  classification,

  /// The raw text. Best for single words and short phrases.
  none;

  /// Google's C value (`proto::DecisionInputPrompt`; 0 is unspecified).
  int get nativeValue => index + 1;

  /// Google's Web name.
  String get webName => name.toUpperCase();
}

/// A yes-or-no condition to check against a text: "The customer wants a
/// refund."
final class BooleanQuestion {
  /// [threshold] is the probability at which the answer becomes true;
  /// [temperature] overrides the model's calibrated softmax temperature
  /// when above 0; [normalizePrior] subtracts the model's empty-context prior
  /// to remove label bias.
  ///
  /// On an embedding model (EmbeddingGemma 2), [positiveExamples] and
  /// [negativeExamples] fit a classifier on inputs for which the answer is
  /// true and false, and [condition] may then be empty. [fittedHead] loads a
  /// classifier exported by `DecisionMaker.exportFittedHeadBoolean` instead
  /// of fitting one. Needs MediaPipe 1.3.0.
  BooleanQuestion(
    this.condition, {
    this.threshold = 0.5,
    this.temperature,
    this.normalizePrior = false,
    List<String> positiveExamples = const [],
    List<String> negativeExamples = const [],
    this.inputPrompt,
    Uint8List? fittedHead,
  }) : positiveExamples = List.unmodifiable(positiveExamples),
       negativeExamples = List.unmodifiable(negativeExamples),
       fittedHead = fittedHead == null ? null : Uint8List.fromList(fittedHead) {
    if (positiveExamples.isEmpty != negativeExamples.isEmpty) {
      throw ArgumentError(
        'A BooleanQuestion with examples needs both positiveExamples and '
        'negativeExamples.',
      );
    }
    for (final example in [...positiveExamples, ...negativeExamples]) {
      _checkText(example, 'example');
    }
    _checkFittedHead(fittedHead, hasExamples: positiveExamples.isNotEmpty);
    _checkText(
      condition,
      'condition',
      empty: positiveExamples.isNotEmpty || fittedHead != null,
    );
    if (!(threshold >= 0 && threshold <= 1)) {
      throw ArgumentError.value(threshold, 'threshold', 'Must be in [0, 1].');
    }
    _checkTemperature(temperature);
  }

  /// The natural-language condition.
  final String condition;

  /// The answer is true when the probability is at least this.
  final double threshold;

  /// Softmax temperature; null, 0 or below uses the model's calibrated one,
  /// as Google's APIs read `temperature <= 0` (their default is 0.0).
  final double? temperature;

  /// Whether to subtract the empty-context prior. Google's browser runtime
  /// ignores it.
  final bool normalizePrior;

  /// Inputs for which the answer is true, to fit a classifier on.
  final List<String> positiveExamples;

  /// Inputs for which the answer is false, to fit a classifier on.
  final List<String> negativeExamples;

  /// How examples and inputs are embedded; null is Google's default.
  final InputPrompt? inputPrompt;

  /// A serialized `FittedHead` from `exportFittedHeadBoolean`.
  final Uint8List? fittedHead;

  /// The question as Google's JavaScript API names it, with [fittedHead] in
  /// base64 so the request stays JSON.
  Map<String, Object?> toJson() => {
    'condition': condition,
    'threshold': threshold,
    'temperature': temperature,
    'normalizePrior': normalizePrior,
    if (positiveExamples.isNotEmpty) 'positiveExamples': positiveExamples,
    if (negativeExamples.isNotEmpty) 'negativeExamples': negativeExamples,
    if (inputPrompt case final prompt?) 'inputPrompt': prompt.webName,
    if (fittedHead case final head?) 'fittedHead': base64Encode(head),
  };
}

/// How Google's engine scores a choice's options.
enum ChoiceScoringMode {
  /// The engine's choice for the model and options.
  auto,

  /// Each option by its first token.
  singleToken,

  /// Each option by all of its tokens.
  fullOption,
}

/// One of several options for a text: "shipping", "billing" or "other".
final class ChoiceQuestion {
  /// [criteria] maps each option's key to a description of when it applies,
  /// in the order results list them. [instructions] is an optional task
  /// prompt for the model.
  ///
  /// On an embedding model (EmbeddingGemma 2), [examples] maps every key of
  /// [criteria] to inputs that belong to it and fits a classifier on them
  /// ([criteria] may be empty, as on the web, to use the examples' keys);
  /// [balanceClassWeights] weights each choice by N / (K * N_c) so choices
  /// with fewer examples are not penalized. [fittedHead] loads a classifier
  /// exported by `DecisionMaker.exportFittedHeadChoice` instead, and
  /// [criteria] may then be empty to use the head's own keys. Needs
  /// MediaPipe 1.3.0.
  ChoiceQuestion(
    Map<String, String> criteria, {
    this.instructions,
    this.temperature,
    this.scoringMode = ChoiceScoringMode.auto,
    this.normalizePrior = false,
    Map<String, List<String>>? examples,
    this.inputPrompt,
    this.balanceClassWeights = true,
    Uint8List? fittedHead,
  }) : criteria = Map.unmodifiable(
         // Examples give the choices only where some choice has one, as in
         // Google's Python and JavaScript.
         criteria.isEmpty &&
                 examples != null &&
                 examples.values.any((e) => e.isNotEmpty)
             ? {for (final key in examples.keys) key: ''}
             : criteria,
       ),
       examples = examples == null || examples.values.every((e) => e.isEmpty)
           ? null
           : Map.unmodifiable({
               for (final MapEntry(:key, :value) in examples.entries)
                 key: List<String>.unmodifiable(value),
             }),
       fittedHead = fittedHead == null ? null : Uint8List.fromList(fittedHead) {
    if (this.examples case final byKey?) {
      if (byKey.length != this.criteria.length ||
          !this.criteria.keys.every(byKey.containsKey)) {
        throw ArgumentError.value(
          byKey.keys.toList(),
          'examples',
          'Must have the same keys as criteria.',
        );
      }
      for (final MapEntry(:key, :value) in byKey.entries) {
        if (value.isEmpty) {
          throw ArgumentError.value(
            key,
            'examples',
            'Every choice needs at least one example.',
          );
        }
        for (final example in value) {
          _checkText(example, 'example');
        }
      }
    }
    _checkFittedHead(fittedHead, hasExamples: this.examples != null);
    if (fittedHead != null && this.criteria.isEmpty) {
      // The fitted head's own choice keys answer.
    } else if (this.criteria.length < 2) {
      throw ArgumentError.value(
        this.criteria.length,
        'criteria',
        'A choice needs at least two options.',
      );
    }
    for (final MapEntry(:key, :value) in this.criteria.entries) {
      _checkText(key, 'criteria key');
      _checkText(value, 'criteria description', empty: true);
    }
    if (instructions case final text?) _checkText(text, 'instructions');
    _checkTemperature(temperature);
  }

  /// Each option's key and description, in order.
  final Map<String, String> criteria;

  /// An optional task prompt.
  final String? instructions;

  /// Softmax temperature; null, 0 or below uses the model's calibrated one,
  /// as Google's APIs read `temperature <= 0` (their default is 0.0).
  final double? temperature;

  /// How the options are scored. Google's browser runtime ignores it.
  final ChoiceScoringMode scoringMode;

  /// Whether to subtract the empty-context prior. Google's browser runtime
  /// ignores it.
  final bool normalizePrior;

  /// Each choice's example inputs, keyed as [criteria], or null.
  final Map<String, List<String>>? examples;

  /// How examples and inputs are embedded; null is Google's default.
  final InputPrompt? inputPrompt;

  /// Whether choices with fewer examples are weighted up (Google's default).
  final bool balanceClassWeights;

  /// A serialized `FittedHead` from `exportFittedHeadChoice`.
  final Uint8List? fittedHead;

  /// The question as Google's JavaScript API names it, with [fittedHead] in
  /// base64 so the request stays JSON.
  Map<String, Object?> toJson() => {
    'criteria': criteria,
    'instructions': instructions,
    'temperature': temperature,
    'scoringMode': scoringMode.index,
    'normalizePrior': normalizePrior,
    'examples': ?examples,
    if (inputPrompt case final prompt?) 'inputPrompt': prompt.webName,
    if (examples != null) 'balanceClassWeights': balanceClassWeights,
    if (fittedHead case final head?) 'fittedHead': base64Encode(head),
  };
}

/// A grade on an ordered rubric, lowest first: "very unhappy" to "very
/// happy".
final class ScoreQuestion {
  /// [rubric] lists the levels from lowest to highest. [instructions] is an
  /// optional task prompt for the model.
  ScoreQuestion(List<String> rubric, {this.instructions, this.temperature})
    : rubric = List.unmodifiable(rubric) {
    if (rubric.length < 2) {
      throw ArgumentError.value(
        rubric.length,
        'rubric',
        'A rubric needs at least two levels.',
      );
    }
    for (final level in rubric) {
      _checkText(level, 'rubric level');
    }
    if (instructions case final text?) _checkText(text, 'instructions');
    _checkTemperature(temperature);
  }

  /// The levels, lowest first.
  final List<String> rubric;

  /// An optional task prompt.
  final String? instructions;

  /// Softmax temperature; null, 0 or below uses the model's calibrated one,
  /// as Google's APIs read `temperature <= 0` (their default is 0.0).
  final double? temperature;

  /// The question as Google's JavaScript API names it.
  Map<String, Object?> toJson() => {
    'rubric': rubric,
    'instructions': instructions,
    'temperature': temperature,
  };
}

/// Google's C API reads NUL-terminated strings, so an embedded NUL would
/// silently truncate on native platforms only.
void _checkText(String text, String name, {bool empty = false}) {
  if (!empty && text.isEmpty) {
    throw ArgumentError.value(text, name, 'Must not be empty.');
  }
  if (text.contains('\u0000')) {
    throw ArgumentError.value(text, name, 'Must not contain NUL.');
  }
}

/// Google's C API refuses an empty head and a head next to examples.
void _checkFittedHead(Uint8List? head, {required bool hasExamples}) {
  if (head == null) return;
  if (head.isEmpty) {
    throw ArgumentError.value(head, 'fittedHead', 'Must not be empty.');
  }
  if (hasExamples) {
    throw ArgumentError('A question cannot have both fittedHead and examples.');
  }
}

/// Google's runtimes read a temperature of 0 or below as the model's
/// calibrated one (decision_maker.h: "0 uses the default temperature"; its
/// Python and Web APIs: `temperature <= 0` uses it), and default it to 0.0,
/// so only a temperature that is not a number is refused.
void _checkTemperature(double? temperature) {
  if (temperature case final value? when !value.isFinite) {
    throw ArgumentError.value(value, 'temperature', 'Must be finite.');
  }
}
