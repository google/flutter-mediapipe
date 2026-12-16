/// Google's outputs the EmbeddingGemma, Proofreader and Summarizer tests
/// compare with: the checked-in macOS arm64 fixtures, or the same-host
/// references `tool/prepare_modern_text_reference.py` generated into
/// `MEDIAPIPE_MODERN_TEXT_REFERENCE_DIR` (`<task>.json`), which the Linux and
/// Windows CI runners do with the wheel their runtime comes from.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:mediapipe_core/src/native_assets/reference_wheels.dart'
    show releaseReferenceWheels;
import 'package:mediapipe_text/mediapipe_text.dart';
import 'package:test/test.dart';

/// The reference for [task] (`embedding_gemma`, `proofreader` or
/// `summarizer`).
Map<String, dynamic> loadReference(String task) {
  final directory = Platform.environment['MEDIAPIPE_MODERN_TEXT_REFERENCE_DIR'];
  final file = directory == null
      ? File('test/fixtures/$task/official_reference.json')
      : File('$directory/$task.json');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

/// The ctypes layouts recorded with [reference], with the structs Google
/// changed after the reference wheel as its `mediapipe` 1.2.3 ctypes declare
/// them (clang agrees: `tool/abi_check.cc`). 1.2.3 added the base options'
/// NPU dispatch folder, which moves every field after them by 8 bytes.
Map<String, dynamic> referenceAbi(Map<String, dynamic> reference) => {
  ...reference['abi'] as Map<String, dynamic>,
  ..._since123,
};

const _since123 = <String, Map<String, Object>>{
  'MpBaseOptionsC': {
    'size': 144,
    'alignment': 8,
    'offsets': {
      'model_asset_buffer': 0,
      'model_asset_buffer_count': 8,
      'model_asset_path': 16,
      'file_descriptor': 24,
      'delegate': 28,
      'host_environment': 32,
      'host_system': 36,
      'host_version': 40,
      'ca_bundle_path': 48,
      'app_id': 56,
      'app_version': 64,
      'npu_dispatch_library_dir': 72,
      // Added in 1.3.0 (clang, from before PyPI had a 1.3.0 wheel).
      'cpu_num_threads': 80,
      'cpu_use_xnnpack': 84,
      'gpu_cached_kernel_path': 88,
      'gpu_serialized_model_dir': 96,
      'gpu_model_token': 104,
      'gpu_backend': 112,
      'litert_runtime_handle': 120,
      'litert_gpu_accelerator_handle': 128,
      'litert_runtime_context': 136,
    },
  },
  '_MpTextEmbedderOptionsC': {
    'size': 160,
    'alignment': 8,
    'offsets': {
      'base_options': 0,
      'embedder_options': 144,
      'sentence_piece_model_path': 152,
    },
  },
  '_MpTextProofreaderOptionsC': {
    'size': 168,
    'alignment': 8,
    'offsets': {
      'base_options': 0,
      'max_num_tokens': 144,
      'cache_dir': 152,
      'min_log_severity': 160,
    },
  },
  '_MpTextSummarizerOptionsC': {
    'size': 168,
    'alignment': 8,
    'offsets': {
      'base_options': 0,
      'mode': 144,
      'max_num_tokens': 148,
      'cache_dir': 152,
      'min_log_severity': 160,
    },
  },
};

/// A reference is Google's answer only when it came from the wheel the tests
/// pin (core's `releaseReferenceWheels`), the release the libraries come
/// from, so
/// the comparisons check each answer against the runtime the task supports
/// here.
Future<void> expectReferenceRuntime(
  Map<String, dynamic> reference,
  Future<TaskCapabilities> Function() capabilities,
) async {
  expect((await capabilities()).supportedDelegates, contains(Delegate.cpu));
  expect(
    {
      for (final wheel in releaseReferenceWheels.values)
        'mediapipe==${wheel.version}',
    },
    contains(reference['runtime']),
    reason:
        'The reference was generated with another MediaPipe version than '
        "the pinned reference wheel. Generate same-host references with "
        'tool/prepare_modern_text_reference.py and point '
        'MEDIAPIPE_MODERN_TEXT_REFERENCE_DIR at them.',
  );
}

/// Requires [actual] to follow Google's [expected] from the start for 80
/// characters, or in full when Google's is shorter. Google's generated text
/// differs between builds and machines late in long answers: greedy decoding
/// picks another word once floating-point noise flips a near tie, so Google's
/// per-family libraries and its reference wheel, different builds, part after
/// 100 to 170 characters of a summary on most hosts, though not on an M4 Mac.
/// The text also depends on the requests before it on the same task: on
/// Google's x86_64 1.0.0 builds the first streamed request of a fresh
/// Proofreader was worded differently from the reference, recorded after a
/// completed one. The reference tests replay the generator's request order and
/// compare exactly; the stream and lifecycle checks do not, so they ask this
/// much, and the Summarizer's count their exact matches.
void expectFollows(String? actual, String? expected, {String? reason}) {
  final a = expected ?? '';
  final b = actual ?? '';
  var prefix = 0;
  while (prefix < a.length && prefix < b.length && a[prefix] == b[prefix]) {
    prefix++;
  }
  expect(
    prefix,
    greaterThanOrEqualTo(math.min(80, a.length)),
    reason: '${reason ?? ''}: Google answered "$a", the task answered "$b"',
  );
}
