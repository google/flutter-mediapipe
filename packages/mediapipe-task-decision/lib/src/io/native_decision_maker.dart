import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:mediapipe_core/mediapipe_core.dart';
import 'package:mediapipe_core/native_structs.dart'
    show checkNativeStatus, fillBaseOptions, nativeCpuNumThreads, nativeString;
import 'package:mediapipe_core/platform_interface.dart';
import 'package:mediapipe_core/task_worker.dart';

import '../capabilities.dart';
import '../types/options.dart';
import 'third_party/mediapipe/decision_bindings.dart' as mp;

/// This process's target, as [decisionRuntimeTargets] names it.
final _target =
    '${Platform.operatingSystem}/${Abi.current().toString().split('_').last}';

/// Fails before a worker starts where no library with Decision Maker was
/// bundled.
void requireDecisionRuntime() {
  if (!decisionRuntimeTargets.containsKey(_target)) {
    throw RuntimeUnavailableException(
      "Google's Decision Maker library is unavailable on this platform.",
      fix:
          "Google's Decision Maker library covers "
          '${decisionRuntimeTargets.keys.join(', ')}, and browsers run its '
          'JavaScript runtime.',
    );
  }
  try {
    runJniOnLoad(
      Native.addressOf<
        NativeFunction<
          Int32 Function(
            Pointer<mp.MpDecisionMakerOptions>,
            Pointer<Pointer<Void>>,
            Pointer<Pointer<Char>>,
          )
        >
      >(mp.create),
    );
  } catch (error) {
    if (missingLinuxGraphicsLibraries('$error') case final missing?) {
      throw missing;
    }
    throw RuntimeUnavailableException(
      "Google's Decision Maker library is unavailable.",
      fix: tasksRuntimeUnavailable('Decision Maker', Platform.operatingSystem),
    );
  }
}

/// Google's Decision Maker, created, used and closed on one worker isolate.
/// Requests and results are the JSON shapes of Google's JavaScript API, so
/// both runtimes share one decoder.
final class NativeDecisionMaker
    extends WorkerTask<Map<String, Object?>, Object?, Never> {
  /// Loads Google's task and acquires its handle.
  NativeDecisionMaker(DecisionMakerOptions options) {
    using((arena) {
      final native = arena<mp.MpDecisionMakerOptions>();
      fillBaseOptions(
        native.ref.baseOptions,
        arena,
        modelPath: options.modelPath,
        modelBytes: options.modelBytes,
        cpuNumThreads: nativeCpuNumThreads(options, CpuThreadProfile.runtime),
      );
      // 0 keeps the model's budget, as Google's header defines it.
      native.ref.maxNumTokens = options.maxNumTokens;
      native.ref.skipHeadCompatibilityCheck =
          options.skipHeadCompatibilityCheck;
      final output = arena<Pointer<Void>>();
      _check((error) => mp.create(native, output, error));
      _handle = output.value;
      if (_handle == nullptr) {
        throw StateError('MediaPipe returned no DecisionMaker.');
      }
    });
  }

  Pointer<Void> _handle = nullptr;

  /// Runs one request (see `DecisionBackend.run`).
  @override
  Object? run(Map<String, Object?> request) {
    if (_handle == nullptr) throw StateError('DecisionMaker has been closed.');
    final question = request['question']! as Map<String, Object?>;
    return using((arena) {
      Pointer<Char> string(String? value) =>
          value == null ? nullptr : value.toNativeUtf8(allocator: arena).cast();
      Pointer<Pointer<Char>> strings(List<String> values) {
        if (values.isEmpty) return nullptr;
        final array = arena<Pointer<Char>>(values.length);
        for (var i = 0; i < values.length; i++) {
          array[i] = string(values[i]);
        }
        return array;
      }

      // A fitted head travels as base64 (the browser request is JSON).
      Pointer<Uint8> head(int Function(int) setLength) {
        final encoded = question['fittedHead'] as String?;
        if (encoded == null) return nullptr;
        final bytes = base64Decode(encoded);
        final out = arena<Uint8>(bytes.length);
        out.asTypedList(bytes.length).setAll(0, bytes);
        setLength(bytes.length);
        return out;
      }

      List<String> list(Object? values) =>
          values == null ? const [] : (values as List).cast<String>();
      int prompt() => switch (question['inputPrompt']) {
        'CLASSIFICATION' => 1,
        'NONE' => 2,
        _ => 0,
      };

      // A null temperature is sent as 0, which Google's header reads as the
      // model's calibrated temperature, as it reads any value below 0.
      final temperature = (question['temperature'] as num?)?.toDouble() ?? 0;
      void fillBoolean(mp.MpBooleanQuestion q) {
        final positive = list(question['positiveExamples']);
        final negative = list(question['negativeExamples']);
        final condition = question['condition']! as String;
        q
          // Google's header makes the condition optional with examples or a
          // fitted head, where an empty string is an error.
          ..condition = condition.isEmpty ? nullptr : string(condition)
          ..threshold = (question['threshold']! as num).toDouble()
          ..temperature = temperature
          ..normalizePrior = question['normalizePrior']! as bool
          ..positiveExamples = positive.isEmpty ? nullptr : strings(positive)
          ..positiveExamplesCount = positive.length
          ..negativeExamples = negative.isEmpty ? nullptr : strings(negative)
          ..negativeExamplesCount = negative.length
          ..inputPrompt = prompt()
          ..fittedHead = head((n) => q.fittedHeadLength = n);
      }

      void fillChoice(mp.MpChoiceQuestion q) {
        final criteria = (question['criteria']! as Map).cast<String, String>();
        q
          ..keys = strings(criteria.keys.toList())
          ..descriptions = strings(criteria.values.toList())
          ..count = criteria.length
          ..temperature = temperature
          ..instructions = string(question['instructions'] as String?)
          ..scoringMode = question['scoringMode']! as int
          ..normalizePrior = question['normalizePrior']! as bool
          ..inputPrompt = prompt()
          ..omitBalancedClassWeights = question['balanceClassWeights'] == false
          ..fittedHead = head((n) => q.fittedHeadLength = n);
        if (criteria.isEmpty) {
          // A fitted head's own keys answer.
          q
            ..keys = nullptr
            ..descriptions = nullptr;
        }
        if ((question['examples'] as Map?)?.cast<String, Object?>()
            case final byKey?) {
          // In the order of `keys`, as Google's header pairs them.
          final keys = criteria.keys.toList();
          final lists = arena<Pointer<Pointer<Char>>>(keys.length);
          final counts = arena<Int32>(keys.length);
          for (var i = 0; i < keys.length; i++) {
            final examples = list(byKey[keys[i]]);
            lists[i] = strings(examples);
            counts[i] = examples.length;
          }
          q
            ..examples = lists
            ..exampleCounts = counts;
        }
      }

      void fillScore(mp.MpScoreQuestion q) {
        final rubric = (question['rubric']! as List).cast<String>();
        q
          ..rubric = strings(rubric)
          ..count = rubric.length
          ..temperature = temperature
          ..instructions = string(question['instructions'] as String?);
      }

      final method = request['method']! as String;
      // Google's 1.3.0 C API prewarms a boolean or a choice directly and a
      // score as a one-question schema, as its Android, iOS and Python
      // prewarm(question) accept every type.
      Uint8List exported(
        int Function(Pointer<Pointer<Uint8>>, Pointer<Int32>, mp.MpErrorOut)
        call,
      ) {
        final out = arena<Pointer<Uint8>>();
        final length = arena<Int32>();
        _check((e) => call(out, length, e));
        if (out.value == nullptr) {
          throw StateError('MediaPipe returned no fitted head.');
        }
        try {
          return Uint8List.fromList(out.value.asTypedList(length.value));
        } finally {
          mp.freeFittedHead(out.value);
        }
      }

      switch (method) {
        case 'exportFittedHeadBoolean':
          final q = arena<mp.MpBooleanQuestion>();
          fillBoolean(q.ref);
          return exported(
            (out, length, e) =>
                mp.exportFittedHeadBoolean(_handle, q, out, length, e),
          );
        case 'exportFittedHeadChoice':
          final q = arena<mp.MpChoiceQuestion>();
          fillChoice(q.ref);
          return exported(
            (out, length, e) =>
                mp.exportFittedHeadChoice(_handle, q, out, length, e),
          );
        case 'prewarmBoolean':
          // Google's 1.3.0 C API prewarms a boolean question directly, which
          // also fits its examples.
          final q = arena<mp.MpBooleanQuestion>();
          fillBoolean(q.ref);
          _check((e) => mp.prewarmBoolean(_handle, q, e));
          return null;
        case 'prewarmChoice':
          final q = arena<mp.MpChoiceQuestion>();
          fillChoice(q.ref);
          _check((e) => mp.prewarmChoice(_handle, q, e));
          return null;
        case 'prewarmScore':
          // Google's C API has no score prewarm, so a score question is
          // prewarmed as a one-question schema.
          final schema = arena<mp.MpSchemaQuestion>();
          schema.ref.name = string('question');
          schema.ref.questionType = mp.kMpQuestionTypeScore;
          fillScore(schema.ref.scoreQuestion);
          _check((e) => mp.prewarmSchema(_handle, schema, 1, e));
          return null;
      }
      final texts = method.endsWith('Batch')
          ? (request['texts']! as List).cast<String>()
          : [request['text']! as String];
      final prefix = string(request['sharedPrefix'] as String?);
      switch (method) {
        case 'boolean' || 'booleanBatch':
          final q = arena<mp.MpBooleanQuestion>();
          fillBoolean(q.ref);
          final results = arena<mp.MpBooleanResult>(texts.length);
          if (method == 'boolean') {
            _check(
              (e) =>
                  mp.evaluateBoolean(_handle, string(texts[0]), q, results, e),
            );
            return _boolean(results.ref);
          }
          _check(
            (e) => mp.evaluateBooleanBatch(
              _handle,
              prefix,
              strings(texts),
              texts.length,
              q,
              results,
              e,
            ),
          );
          return [for (var i = 0; i < texts.length; i++) _boolean(results[i])];
        case 'choice' || 'choiceBatch':
          final q = arena<mp.MpChoiceQuestion>();
          fillChoice(q.ref);
          final results = arena<mp.MpChoiceResult>(texts.length);
          if (method == 'choice') {
            _check(
              (e) =>
                  mp.evaluateChoice(_handle, string(texts[0]), q, results, e),
            );
            try {
              return _choice(results.ref);
            } finally {
              mp.closeChoiceResult(results);
            }
          }
          _check(
            (e) => mp.evaluateChoiceBatch(
              _handle,
              prefix,
              strings(texts),
              texts.length,
              q,
              results,
              e,
            ),
          );
          try {
            return [for (var i = 0; i < texts.length; i++) _choice(results[i])];
          } finally {
            mp.closeChoiceResultBatch(results, texts.length);
          }
        case 'score' || 'scoreBatch':
          final q = arena<mp.MpScoreQuestion>();
          fillScore(q.ref);
          final results = arena<mp.MpScoreResult>(texts.length);
          if (method == 'score') {
            _check(
              (e) => mp.evaluateScore(_handle, string(texts[0]), q, results, e),
            );
            try {
              return _score(results.ref);
            } finally {
              mp.closeScoreResult(results);
            }
          }
          _check(
            (e) => mp.evaluateScoreBatch(
              _handle,
              prefix,
              strings(texts),
              texts.length,
              q,
              results,
              e,
            ),
          );
          try {
            return [for (var i = 0; i < texts.length; i++) _score(results[i])];
          } finally {
            mp.closeScoreResultBatch(results, texts.length);
          }
      }
      throw ArgumentError.value(method, 'method');
    });
  }

  /// Releases Google's task; later calls do nothing.
  @override
  void close() {
    if (_handle == nullptr) return;
    final task = _handle;
    _handle = nullptr;
    _check((error) => mp.close(task, error));
  }
}

Map<String, Object?> _boolean(mp.MpBooleanResult result) => {
  'value': result.value,
  'probabilityTrue': result.probabilityTrue,
  'confidence': result.confidence,
};

Map<String, Object?> _choice(mp.MpChoiceResult result) => {
  'selectedKey': nativeString(result.selectedKey) ?? '',
  'probabilities': {
    for (var i = 0; i < result.count; i++)
      nativeString(result.keys[i])!: result.probabilities[i],
  },
  'confidence': result.confidence,
};

Map<String, Object?> _score(mp.MpScoreResult result) => {
  'expectedScore': result.expectedScore,
  'probabilities': [
    for (var i = 0; i < result.count; i++) result.probabilities[i],
  ],
  'confidence': result.confidence,
  'selectedKey': nativeString(result.selectedKey) ?? '',
};

/// Frees Google's error string on success and failure alike.
void _check(int Function(Pointer<Pointer<Char>>) call) =>
    checkNativeStatus(call, mp.errorFree);
