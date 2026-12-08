/// The CPU thread count each task's measurements suggest. Since 0.6.1 no
/// task asks for it by default: an app that sets no count gets Google's own
/// default (0), as with Google's Python API. 0.6.0 asked for it.
library;

/// How many CPU threads a task's model gains from, measured on MediaPipe
/// 1.3.0 (Linux and Windows x64 and arm64, macOS arm64; Dec 2026). What an
/// app can pass as `cpuNumThreads`; the package does not apply it since
/// 0.6.1.
enum CpuThreadProfile {
  /// Leave the count to Google's runtime (0). For tasks that gain nothing
  /// from more threads (Image Segmenter, Decision Maker), tasks whose tiny
  /// model gets slower with any (Language Detector), and tasks Google's
  /// runtime already runs on several threads (Interactive Segmenter, where
  /// one thread is 58-111% slower). Also for tasks not measured yet.
  runtime(0),

  /// Small models whose gain stops at two threads and that get slower with
  /// more: Text Classifier (8 threads on 4 cores made it 15-20x slower),
  /// Audio Classifier, Face Detector and Image Embedder.
  small(2),

  /// Vision and embedding models that gain up to four threads: 40-68%
  /// faster than one thread on 4-core machines.
  large(4);

  const CpuThreadProfile(this.cap);

  /// The most threads the measurements suggest; 0 leaves it to Google.
  final int cap;
}

/// Requires a null, zero or positive thread count that fits a C int.
void checkCpuNumThreads(int? threads) {
  if (threads != null && (threads < 0 || threads > 0x7fffffff)) {
    throw ArgumentError.value(
      threads,
      'cpuNumThreads',
      'Must be null, 0 or a positive C int',
    );
  }
}

/// The `cpu_num_threads` the measurements suggest for a task: [requested]
/// when the app set one, otherwise half the [processors] (the physical cores
/// on most machines, and room for the app's own threads and a second task),
/// at least 1 and at most the [profile]'s cap; 0 for
/// [CpuThreadProfile.runtime]. 0.6.0 sent this by default. Since 0.6.1 a
/// task sends 0 when the app set no count (`nativeCpuNumThreads`), and this
/// is the count to pass as `cpuNumThreads` for 0.6.0's speed.
int defaultCpuNumThreads(
  CpuThreadProfile profile, {
  required int processors,
  int? requested,
}) {
  if (requested != null) return requested;
  if (profile.cap == 0) return 0;
  final half = processors ~/ 2;
  return half < 1 ? 1 : (half > profile.cap ? profile.cap : half);
}
