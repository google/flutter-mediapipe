## 0.7.0

- Upgrade every mediapipe package to 0.7.0 together. Each family's hook now
  bundles Google's MediaPipe 1.4.0 libraries (its release build of December
  11, 2026: build_date 20261211, revision 1042163936), pinned by SHA-256 as
  before, on Android, iOS, macOS, Linux and Windows, and browsers load
  Google's 1.4.0 web runtime. MediaPipe moves from 1.3.0 on both.
- 1.4.0's C API keeps `MpBaseOptions` and the layout of every options struct
  but one: `MpTextEmbedderOptions` gains `sentence_piece_model_path`. The
  build therefore accepts `mediapipe_text` releases from 0.7.0 only, and the
  other families from 0.6.0 as before.
- The reference tools' release wheel (`releaseReferenceWheels`) moves from
  Google's `mediapipe` 1.2.3 to 1.4.0, the wheel of the bundled libraries.
- Google's 1.4.0 archive adds `dxcompiler.dll` for a Direct3D 12 WebGPU path
  in its Windows libraries. The hooks do not bundle it, and the delegates the
  packages offer on Windows are unchanged.
- `TaskWorker` forwards stream subscription cancellation to the worker
  isolate via `WorkerTask.cancelStream()` and skips starting queued streams
  that were cancelled before they began.
- Breaking in browsers: `classifierSettingsJson` leaves a score threshold of
  zero or less unset, so the model's own threshold applies, as it does
  natively. Google's C++ applies a classifier's threshold only above zero,
  and its JavaScript applies any value, so sending zero made the same options
  answer differently in browsers (Language Detector listed every language
  there, and the likely ones natively). Object Detector, whose C++ applies
  the threshold as given, passes `alwaysThreshold` and is unchanged.
- Documentation and README updates across the packages (including browser CPU
  support for retrieval tasks and fact-checked capability notes).

## 0.6.1

- The default CPU thread count goes back to what it was before 0.6.0. A
  task whose app leaves `cpuNumThreads` null sends Google's runtime 0 again
  and takes its own default, as Google's Python API does, which always
  sends 0. 0.6.0 picked a count itself, half the processors up to 2 or 4 by
  task; 0.6.1 picks none. `cpuNumThreads` stays, for apps that want more.
  - macOS, Linux and Windows: Google's default is one thread (four for
    Interactive Segmenter, which 0.6.0 left to Google too). So the twelve
    tasks 0.6.0 gave up to 2 or 4 threads run on one again, and are slower
    than with 0.6.0 on machines with four processors or more; the family
    changelogs name the tasks and the measured gain that goes. Checked on
    Linux x64 with the 1.3.0 libraries: with 0, each of the twelve uses the
    CPU time of one thread.
  - Android and iOS: Google's default is itself half the cores, from 1 to
    4 (read in MediaPipe's source, not measured on a phone). Tasks 0.6.0
    capped at 4 get the same count; those it capped at 2 can get up to 4.
  - `cpuNumThreads` works as in 0.6.0: a positive count is passed as it is,
    0 asks for Google's default, a negative one throws. For 0.6.0's speed,
    pass the count 0.6.0 picked, which `defaultCpuNumThreads` in
    `platform_interface.dart` still returns.
  - Tasks that already left the count to Google's runtime in 0.6.0 do not
    change.
- Browsers move from Google's npm 1.2.3 web runtime to its npm 1.3.0
  (`@mediapipe/tasks-*` 1.3.0, December 3, 2026), the release the other
  platforms run since 0.6.0, pinned by npm integrity and SHA-384 as before.
  From 1.3.0, Google's web runtime refuses a WebGL renderer it reads as
  software (`llvmpipe`, `softpipe`: "GPU emulation detected"); in Firefox on
  such a renderer its CPU tasks abort too. 0.6.0's entry said browsers keep
  1.2.3, the newest on npm; Google had published npm 1.3.0 on December 3,
  2026, before 0.6.0 reached pub.dev.
- Capability queries report MediaPipe 1.3.0 as the runtime on Android, iOS,
  macOS, Linux and Windows, the libraries 0.6.0 already runs; 0.6.0 reported
  1.2.3 there. `tool/pin_nightly.py` now moves that version with the pin,
  and `tool/check_repository.py` fails when it differs from
  `familyRuntimeVersion`.
- CI fills the native hook tests' libraries from a SHA-256-checked cache
  (`tool/prefill_runtimes.dart`) before the tests run, and the hook tests
  that bundle one of Google's libraries get 5 minutes instead of 30 seconds:
  a live download on Linux arm64 timed out once.
- The README links to a new vision guide, preparing vision input (files,
  pixels, video frames and camera frames, with rotation), whose samples are
  files under `samples/`. The core guide and `doc/privacy_and_licenses.md`
  name the 1.3.0 native libraries.

## 0.6.0

- Upgrade every mediapipe package to 0.6.0 together. Each family's hook
  now bundles Google's MediaPipe 1.3.0 libraries (its build #12 of
  December 2, 2026: build_date 20261202, changelist 1034830637, which
  replaced its earlier 1.3.0 builds at the same URL), pinned by SHA-256 as
  before, on Android, iOS, macOS, Linux and Windows. Browsers keep Google's
  1.2.3 web runtime, the newest on npm.
- Breaking for the C API: 1.3.0's `MpBaseOptions` grows from 80 to 144
  bytes (CPU, GPU and LiteRT delegate fields), live-stream callbacks take
  `user_data` and `error_msg`, and options with a callback gain
  `result_callback_user_data`. The bindings follow Google's 1.3.0 headers,
  and the Dart API is unchanged.
- Since every task's options moved, the build now accepts family releases
  from 0.6.0 only: with this core, a hosted `mediapipe_vision` (or any
  other family) older than 0.6.0 stops the build with a message to upgrade
  it. Upgrade all mediapipe packages to 0.6.0 together.
- `TaskOptions` takes `cpuNumThreads`, MediaPipe 1.3.0's `cpu_num_threads`:
  the CPU threads Google's runtime runs a task's model on. Null, the
  default, picks the task's measured default: half the processors, at
  least 1 and at most the task's cap (`defaultCpuNumThreads`). 0 leaves
  the count to Google's runtime, which runs most tasks on one thread, as
  every task did before; a positive count is passed as it is, and a
  negative one throws. The GPU and browsers ignore it.
- Downloads read the `MEDIAPIPE_RATE_LIMIT_PATIENCE` environment variable, a
  number of seconds: the last URL keeps being retried for that long while
  its host answers HTTP 429, instead of three attempts. Without it nothing
  changes. This repository's CI sets 600, after Hugging Face answered 429
  for longer than three attempts and failed a job at its model download.

## 0.5.0

- Upgrade every mediapipe package to 0.5.0 together. MediaPipe stays at
  1.2.3 and its option structs keep their layout, so the build still
  accepts family releases from 0.3.0.
- Adds Windows arm64: each family's hook bundles Google's MediaPipe 1.2.3
  `windows_arm64` DLL, from the same archive as the other platforms and
  pinned by SHA-256 like them.
- Windows arm64 runs every supported Windows task on the CPU, as Windows
  x64 does.
- On a Windows arm64 machine, install Flutter from its git repository in
  native ARM64 PowerShell so Flutter fetches the native `windows-arm64`
  Dart SDK and builds `windows/arm64` natively: Flutter's Windows SDK
  archive ships only an x64 Dart SDK.
- CI adds GitHub's `windows-11-arm` runner for every family's tests, the
  native hook tests, bundled models, the object detection sample and the
  gallery's desktop tests.
- The family packages' models now download from Google's LiteRT community
  on Hugging Face (`huggingface.co/litert-community`), each pinned to a
  fixed revision, instead of Google's
  `storage.googleapis.com/mediapipe-models` bucket. Hugging Face redirects
  downloads to its CDN, `*.hf.co`; the privacy and web setup docs list both
  for firewalls and content security policies. Google's per-family
  MediaPipe libraries still come from its release archive on
  `storage.googleapis.com`.
- The iOS code that keeps downloaded models out of iCloud backup moves to
  its own file, imported only where `dart:ffi` exists, so build systems
  that compile each conditional import on its own (Bazel's Dart rules) can
  build core for the web. Nothing changes for Flutter apps.

## 0.4.1

- Upgrade every mediapipe package to 0.4.1 together. MediaPipe stays at
  1.2.3 and its option structs keep their layout, so the build still
  accepts family releases from 0.3.0.
- `linuxArm64CpuOnly` now names the task rather than every task: Face
  Landmarker, Image Classifier, Image Segmenter and Object Detector run on
  the GPU on Linux arm64 in `mediapipe_vision` 0.4.1. The audio, decision
  and retrieval tasks still give it as the reason they offer no GPU there.
- CI checks the Linux arm64 GPU on GitHub's `ubuntu-24.04-arm` runners,
  with Mesa's software renderer, against Google's aarch64 wheel. A
  Raspberry Pi 5's GPU has not been tested.

## 0.4.0

- Upgrade every mediapipe package to 0.4.0 together. Adds Linux arm64
  (aarch64): each family's hook bundles Google's MediaPipe 1.2.3
  `linux_arm64` library, from the same archive as the other platforms and
  pinned by SHA-256 like them. MediaPipe stays at 1.2.3 and its option
  structs keep their layout, so the build still accepts family releases
  from 0.3.0.
- Linux arm64 runs every task on the CPU. A GPU request there fails with
  `linuxArm64CpuOnly`, exported from `platform_interface.dart`, as the
  reason. No GPU delegate has been validated on Linux arm64.
- Linux arm64 needs glibc 2.27 or later (Raspberry Pi OS Bullseye,
  Ubuntu 18.04 and later) and, even on the CPU, EGL and OpenGL ES:
  `sudo apt-get install libegl1 libgles2`, which Raspberry Pi OS Lite
  lacks. Google's library uses Arm's LSE atomic and RCPC load
  instructions, so it needs a Raspberry Pi 5 (Cortex-A76, ARMv8.2) or
  newer: on a Pi 4 or older (Cortex-A72 or earlier) it stops with an
  illegal instruction.
- On a Linux arm64 machine, install Flutter from its git repository:
  Flutter publishes no Linux arm64 SDK archive.
- CI runs on GitHub's `ubuntu-24.04-arm` runners as well: every family's
  tests, the native hook tests, bundled models, the object detection
  sample and the gallery's desktop tests, and a Raspberry Pi CPU check
  under qemu.
- The package is now licensed under Apache 2.0, like the rest of the
  repository, in place of BSD-3-Clause. Releases up to 0.3.0 keep
  BSD-3-Clause.

## 0.3.0

- Upgrade every mediapipe package to 0.3.0 together. MediaPipe 1.2.3
  changes the layout of the native option structs (`MpBaseOptions` grows
  from 72 to 80 bytes), so every family package now requires
  `mediapipe_core` ^0.3.0. The build now stops with a clear message when a
  family package older than 0.3.0 is used with this release.
- Runs Google's MediaPipe 1.2.3 instead of 1.2.2, with new SHA-256 pins
  for its native libraries.
- With 1.2.3 every task's usage uploads carry the app's ID and version, not
  only the eight that 1.2.2's did; `doc/privacy_and_licenses.md` describes
  them.
- Adds `MpBaseOptions.npuDispatchLibraryDir`, null by default, for the
  field MediaPipe 1.2.3 adds to its base options.
- Accepts Flutter 3.44 and newer, down from 3.47. The package accepts the
  dependency versions Flutter 3.44 resolves, from `hooks` 2.0.0 and
  `code_assets` 1.1.0. iOS and macOS builds with Xcode 27 need Flutter
  3.47 or later.
- CI tests the package on Flutter 3.50.0, the latest stable release,
  instead of 3.47.9.
- The README's badge names Flutter 3.50.0.

## 0.2.1

- The README links to two new vision guides: video and live stream samples
  for every camera task, and the options and extra outputs. Its link to the
  object detection sample app points to `samples/apps/object_detection`,
  where the app moved; the old folder keeps a README that links there.
- [The core guide](https://github.com/google/flutter-mediapipe/blob/main/doc/mediapipe_core.md)
  names MediaPipe 1.2.2 as the native runtime and has a sample for
  `ModelStore.find` and `ModelStore.clear`.
- Every complete Dart sample in the docs is also a file under `samples/` in
  the repository, named in a comment above its block, and
  `tool/check_docs.py` fails when a block and its file differ by a byte.
  `samples/README.md`, written by `tool/samples_index.py`, lists them by
  package, task and mode.

## 0.2.0

- Google's MediaPipe 1.2.2 native release (build of November 2, 2026)
  replaces 1.2.0 on Android, iOS, macOS, Linux and Windows, and
  `@mediapipe/tasks-*` 1.2.2 replaces 1.2.0-rc.20261018 in browsers.
- Sends Google's renumbered `MpDelegate` values (0 is now the default, 1 the
  CPU, 2 the GPU), which 1.2.1 changed in the C API.
- `pin_nightly.py --release X.Y.Z` pins Google's release builds as well as
  nightlies.
- `fillBaseOptions` gives Google's libraries the app's ID and version on
  Android and iOS, as Google's native SDKs do: the package name and
  `versionCode` on Android, the bundle ID and `CFBundleShortVersionString` on
  iOS. Every task accepts them, but with 1.2.2 only eight tasks' usage uploads
  carry them; `doc/privacy_and_licenses.md` names them. Core now depends on
  `jni` and `jni_flutter`, which `path_provider_android` already brings into
  Android apps.
- On Android each family runs its Google library's `JNI_OnLoad` once, before
  its first task, so usage uploads leave Android apps with 1.2.2 as on other
  platforms; Flutter's `dlopen` of the library does not run it.
- Removes `familyRuntimeBaseUrl` and the native libraries' unused mirror URL:
  Google's archive is now their only source.

## 0.1.4

- The README is now the repository's README, word for word, with absolute links
  so it works on GitHub and on pub.dev. Its reference sections (shared types,
  verified downloads and offline builds, bundled and on-demand models, the web
  runtime) moved to [the core guide](https://github.com/google/flutter-mediapipe/blob/main/doc/mediapipe_core.md).
- The README and code comments no longer refer to removed notes.

## 0.1.3

- Downloads of models and native libraries wait out short network failures. At
  the last URL, a failed DNS lookup or a lost connection is retried for 75
  seconds from the first failure, rather than giving up after three attempts
  within seconds. Earlier URLs keep three attempts, so a blocked primary still
  reaches its mirror quickly, and a digest mismatch still moves to the next URL
  at once. With no network at all, the error now appears after about 75 seconds.
- The README says this package comes with every family, and to add it from
  pub.dev only if your own code imports `package:mediapipe_core`.

## 0.1.2

Release 0.1.2.

## 0.1.1

Adds Google's `NOTICE` at the package root.

## 0.1.0

The first release of this rewrite, replacing Google's
`mediapipe_core` 0.0.1 (May 2024), which held only the shared containers of
Google's text package; [MIGRATION.md](MIGRATION.md) maps that API.

- The shared layer of every task family. `mediapipe_core.dart` is the one
  library apps see, through each family's library, which re-exports it;
  `platform_interface.dart` is for family packages and plugins.
- 32-bit Android (armeabi-v7a), whose libraries Google builds for API 28 too:
  `tasksRuntimeTargets` includes it, for the vision, classic text and audio
  tasks on the CPU; `largeModelRuntimeTargets` leaves it out for the tasks
  whose models a 32-bit process cannot hold, which refuse it with
  `largeModelNeeds64Bit`.
- Downloads, verifies and prepares Google's MediaPipe 1.2.0 C library for
  each family (`bundleFamilyRuntime`), which the vision, text, audio,
  retrieval and decision hooks bundle on Android 9+, iOS, macOS arm64, Linux
  x64 and Windows x64, so an app ships only the families it uses. Each
  library is read from Google's nightly archive with HTTP range requests,
  then from a mirror.
- `downloadVerified` reads a member of a zip archive (a `.zip` URL with the
  member as its fragment), retries a request three times on a connection
  error, a timeout or HTTP 408, 429, 500, 502, 503 or 504, honoring
  `Retry-After`, and resumes a dropped download.
- Shared types: `TaskOptions` (the base of every options class, with `model`,
  `modelPath`, `modelBytes` and `delegate`), one `Delegate`,
  `TaskCapabilities`, and the value types `MediaPipeCategory`,
  `Classifications`, `Embedding`, `Detection`, `BoundingBox`,
  `NormalizedKeypoint`, `NormalizedLandmark`, `Landmark`, `Matrix`,
  `ConfidenceMask` and `CategoryMask`.
- `TaskPlatform.browserEngine` (`BrowserEngine.webkit`, `blink` or `gecko`,
  read from the user agent in browsers), for a family whose browser runtime
  fails in one engine.
- Shared errors: `MediaPipeException`, with `RuntimeUnavailableException`
  (whose `fix` says what to change), `ModelDownloadException` and
  `TaskException`. `checkClassifierSettings` and `requireDelegate` give every
  family the same option checks and delegate refusal. Every classifier's
  options implement `ClassifierSettings`, which `classifierSettingsJson`
  names as Google's JavaScript API does, and `decodeClassifications`,
  `decodeEmbedding` and `decodeCategory` read the results the browser
  adapters deliver.
- Models are bundled with the app at build time.
  `dart run mediapipe_core:bundle_models` downloads the models an app lists
  under `hooks.user_defines.<family>.models`, verifies each against its pin,
  writes them into `assets/mediapipe/` and removes unlisted ones; `--check`
  verifies that folder in CI. A task's `model:` uses the store's cache, then
  the app's bundled copy, and downloads only when `ModelStore.allowDownloads`
  is true; otherwise task creation throws a `RuntimeUnavailableException`
  whose `fix` names the pubspec entry to add.
- `ModelStore`: verified models cached and shared across isolates and
  processes, in Cache Storage in browsers. `get` and `find` return a
  `ModelSource` (`path` on native platforms, `bytes` in browsers), and `find`
  never uses the network.
- Verified runtime downloads with mirror fallback and offline or internal
  sources (`hooks.user_defines.mediapipe_core.asset_source`).
- `MediaPipeWebRuntime`: one setting for where browsers load Google's
  runtimes, every file checked against its pinned SHA-384, and
  `dart run mediapipe_core:web_runtime` to self-host them.
