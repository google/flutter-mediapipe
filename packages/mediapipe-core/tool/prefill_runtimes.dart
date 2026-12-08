import 'dart:io';

import 'package:mediapipe_core/native_assets.dart';

/// Fills a directory with Google's per-family libraries, named by SHA-256 as
/// `asset_source` holds them, through core's verified download: its retries
/// and its patience for an outage, which a test's own time limit cuts short.
///
/// CI fills `build/split-runtimes-source` with what the hook tests bundle
/// (.github/actions/hook-runtimes), so they read Google's libraries from disk.
/// A library already there with the pinned SHA-256 is kept.
Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln(
      'Usage: dart run tool/prefill_runtimes.dart <directory> '
      '<family>/<target>...\n'
      'For example: vision/linux/arm64 text/windows/arm64',
    );
    exit(64);
  }
  final directory = Directory(args.first);
  await directory.create(recursive: true);
  for (final name in args.skip(1)) {
    final slash = name.indexOf('/');
    final family = slash < 0 ? name : name.substring(0, slash);
    final runtime = slash < 0
        ? null
        : familyRuntimes[family]?[name.substring(slash + 1)];
    if (runtime == null) {
      stderr.writeln('No pinned library for $name.');
      exit(64);
    }
    await downloadVerified(
      runtime.asset,
      File.fromUri(directory.uri.resolve(runtime.sha256)),
      source: '',
    );
    stdout.writeln('${runtime.sha256} $name');
  }
}
