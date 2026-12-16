## 0.7.0

- Upgrade every mediapipe package to 0.7.0 together, so this package now
  requires `mediapipe_core` ^0.7.0, which pins Google's MediaPipe 1.4.0
  libraries (its release build of December 11, 2026). MediaPipe moves from
  1.3.0 to 1.4.0 on Android, iOS, macOS, Linux and Windows, and browsers load
  `@mediapipe/tasks-vision` 1.4.0.
- Documentation and capability-reason wording cleanups for Interactive
  Segmenter, Holistic Landmarker, Pose Landmarker masks, and vision guides.
- Breaking in browsers: a `scoreThreshold` of zero or less, the default, no
  longer replaces the model's own threshold for Image Classifier and Gesture
  Recognizer there. Google's native runtime applies a threshold only above
  zero, so the same options could answer differently in browsers. Object
  Detector is unchanged: Google applies its threshold as given.
- Fix: in browsers, Image Classifier and Image Embedder apply
  `regionOfInterest` to a `VisionImage.fromBrowserFrame` image. It was
  dropped, and the whole frame was used.
- Fix: in browsers, Object Detector results keep a detection's keypoints, as
  the native runtime does.
- Fix: `HandLandmarksConnections.all` and `.palm` draw the palm's
  index-finger edge from the wrist, `(0, 5)`, as Google's C++ and JavaScript
  list it. They had `(1, 5)`, from Google's 1.0.0 Python.

## 0.6.1

- The default CPU thread count goes back to what it was before 0.6.0. When
  an app leaves `cpuNumThreads` null, every task takes Google's own default
  again, as with Google's Python API. 0.6.0 asked for half the processors:
  up to 4 threads for Face Landmarker, Gesture Recognizer, Hand, Pose and
  Holistic Landmarker, Object Detector and Image Classifier, and up to 2
  for Face Detector and Image Embedder. `cpuNumThreads` stays, and works
  as in 0.6.0, for apps that want more.
  - On macOS, Linux and Windows those nine tasks run on one thread again.
    0.6.0's entry measured its default as 20 to 46% faster than one thread
    for most tasks on GitHub's 4-core runners; an app that wants that speed
    sets `cpuNumThreads` (2 on such a machine). A thread count changes
    results in the low bits at most (`test/cpu_threads_native_test.dart`).
  - On Android and iOS Google's default is half the cores, from 1 to 4
    (read in MediaPipe's source, not measured on a phone): the count 0.6.0
    sent for the seven tasks, and up to 4 where 0.6.0 sent at most 2 for
    Face Detector and Image Embedder.
  - Image Segmenter and Interactive Segmenter already took Google's
    default and do not change; for Interactive Segmenter that is four
    threads on every platform.
- Browsers move from Google's npm 1.2.3 web runtime to its npm 1.3.0
  (`@mediapipe/tasks-vision` 1.3.0), the release the other platforms run
  since 0.6.0. 0.6.0's entry said browsers keep 1.2.3, the newest on npm;
  Google had published npm 1.3.0 on December 3, 2026, before 0.6.0 reached
  pub.dev.
- Capability queries report MediaPipe 1.3.0 as the runtime on Android, iOS,
  macOS, Linux and Windows, the libraries 0.6.0 already runs; 0.6.0 reported
  1.2.3 there.
- Pose Landmarker returns its segmentation masks on the GPU on macOS and
  Linux. Up to 0.6.0, `PoseLandmarker.create` threw an `UnsupportedError`
  there for `outputSegmentationMasks` with `Delegate.gpu`, because Google's
  libraries before 1.3.0 gave no float masks on those GPUs: Metal failed on
  the first frame, and OpenGL ES returned 8-bit RGBA images. Google's 1.3.0
  libraries, which 0.6.0 already runs, fix both, so the refusal is gone.
  Apps that caught it and asked for masks on the CPU keep working.
- On Linux's GPU those masks are 8-bit values returned as floats, 256
  levels where the CPU's confidences are continuous, and they differ from
  the CPU mask along the silhouette's edge. On the test image, on Mesa's
  software renderer, the two masks cover the same body (intersection over
  union 0.978 at a confidence of 0.5) and differ by 0.0022 a pixel on
  average, by more than 0.1 on 0.8% of the pixels and by 0.62 at the most,
  along the silhouette. Ask for masks on the CPU where that matters.
- How the GPU masks are checked:
  - Linux, on GitHub's runners and Mesa's renamed software renderer:
    against Google's own C API on the same runner, as Pose's landmarks are
    (`tool/prepare_gpu_reference.py --c-api-tasks`,
    `test/linux_c_api_gpu_test.dart`), and in VIDEO mode without a
    reference. No physical Linux GPU was tested.
  - macOS: Google's reference wheel predates the fix and has no Metal masks,
    so `test/landmark_tasks_test.dart` checks the Metal mask without a
    reference, in IMAGE and VIDEO mode: the image's size, confidences from 0
    to 1, the body under the shoulder and hip landmarks and none of it in
    the image's corners. It reports the mask's distance from the CPU
    reference's mask and does not bound it: one run is too few to set a
    bound from. On GitHub's macOS arm64 runner (run 47526952103, December
    5, 2026) the Metal mask's mean was 0.06754 against the CPU reference's
    0.06759, its minimum and maximum were the same, and the largest
    difference among the 2,120 samples was 0.50 (0.80 against 0.30, on the
    silhouette's edge). No other Mac has run it.
- Image Embedder and Holistic Landmarker run on the GPU on Linux, x64 and
  arm64. Up to 0.6.0 their capability queries offered only the CPU there,
  and `create` threw a `RuntimeUnavailableException` for `Delegate.gpu`,
  because Google's 1.0.1 Linux runtime aborted the embedder on OpenGL ES and
  failed to open Holistic's face blendshapes model. Google's 1.3.0 library,
  which 0.6.0 already runs, runs both on LiteRT's GPU accelerator, with
  Holistic's blendshapes model and pose detector on the CPU.
  - CI compares both with Google's own C API on the same runner, on
    GitHub's x64 and arm64 runners and Mesa's renamed software renderer, as
    Hand, Pose, Gesture and Face Detector are
    (`tool/prepare_gpu_reference.py --c-api-tasks`,
    `test/linux_c_api_gpu_test.dart`): Holistic with its blendshapes and
    pose mask on a portrait and a full body, the embedder as floats and
    quantized. No physical Linux GPU was tested.
  - Their GPU results differ from their CPU results as Google's do. The
    embedder's GPU embedding of the test portrait has a cosine of 0.963 with
    its CPU embedding, where Google's own Metal and CPU embeddings of it
    have 0.965. Holistic's pose landmarks are Pose Landmarker's on each
    delegate; on that portrait the GPU puts the off-frame right hand up to
    1.29 from where the CPU does, both with a presence under 0.5, as Pose
    Landmarker has done on Linux's GPU since 0.6.0. Its blendshape scores
    differ by up to 0.18 and its mask is 8-bit, like Pose's.
  - macOS, iOS and Android keep Holistic on the CPU: their GPUs failed to
    open its blendshapes model when last tested, before 1.3.0
    (`tool/VISION_TASKS_STATUS.md`, [e] and [f]).
- On Linux, Interactive Segmenter still runs on the CPU only. Google's 1.0.1
  Linux runtime aborted on a stroke on the GPU; its 1.3.0 library does not,
  but its GPU path returns different masks from its CPU path for negative
  drags, unfinished lassos, lassos with a negative stroke and a tap on a
  blank image, so the capability query's reason now says that
  (`tool/VISION_TASKS_STATUS.md`, [g]).
- `third_party/README.md` says its NOTICE comes from the 1.3.0 build.
- CI fills the vision hook tests' libraries from a SHA-256-checked cache
  before they run, and those tests get 5 minutes instead of 30 seconds: a
  live download of Google's 1.3.0 archive on Linux arm64 timed out once.

## 0.6.0

- Upgrade every mediapipe package to 0.6.0 together, so this package now
  requires `mediapipe_core` ^0.6.0, which pins Google's MediaPipe 1.3.0
  libraries (Google's build #12 of December 2, 2026). MediaPipe moves from
  1.2.3 to 1.3.0 on Android, iOS, macOS, Linux and Windows; browsers keep
  Google's 1.2.3 web runtime, the newest on npm.
- On Android the GPU's name is now read through FFI, from EGL and OpenGL
  ES, instead of through a Java plugin. The name still decides which tasks
  offer the GPU on a device, and it keeps the form `renderer (vendor)`.
- The package no longer contains Java or Gradle code. Tasks ran through
  FFI already, and apps need no change.
- Holistic Landmarker's `minFaceSuppressionThreshold` and
  `minPoseSuppressionThreshold` now default to 0.3, the default in Google's
  C header and on its Android, iOS, Web and Python APIs. They defaulted to
  0.5, which suppressed fewer overlapping detections. Pass 0.5 to keep the
  old behavior.
- On Android phones (arm64), Hand Landmarker, Gesture Recognizer, Pose
  Landmarker and Face Detector run on the GPU again. Google's 1.3.0 Android
  library links LiteRT's GPU accelerator in, which their GPU graphs need and
  which 1.2.3 looked for as a plugin it did not ship. Android emulators keep
  the CPU for every task: their OpenGL ES is SwiftShader, where Google's GPU
  inference fails (`-gpu swiftshader_indirect`) or runs 3 to 50 times
  slower than the CPU (`-gpu guest`). 32-bit Android stays on the CPU.
- `gallery/tool/test_android_gpu.sh` checks the four tasks on an API 35
  emulator's GPU (`-gpu guest`) and CPU against Google's own C API output on
  the same emulator, and that output against the checked-in references in
  `test/fixtures/android_gpu/` (`tool/android_gpu_reference/`).
- On Linux x64 and arm64, eight vision tasks offer the OpenGL ES GPU: Face
  Landmarker, Object Detector, Image Classifier and Image Segmenter as
  before, and Hand Landmarker, Gesture Recognizer, Pose Landmarker and Face
  Detector again. Google's 1.3.0 Linux library (its build of December 2,
  2026) links LiteRT's GPU accelerator in and gives it the OpenGL buffers
  these tasks' GPU inference needs; its earlier 1.3.0 builds failed there
  with UNIMPLEMENTED, and 1.2.3 had no accelerator for the second four.
  Image Embedder, Holistic Landmarker and Interactive Segmenter keep the
  CPU on Linux.
- How Linux's GPU is checked, on GitHub's x64 and arm64 runners, where
  Mesa's software renderer stands in for a GPU under another name (no
  physical Linux GPU was tested):
  - Hand, Gesture, Pose and Face Detector are compared with Google's own C
    API on the same runner (`tool/prepare_gpu_reference.py --c-api-tasks`,
    `test/linux_c_api_gpu_test.dart`), since Google's reference wheel does
    not run them on Linux's GPU. They agree within 0.0001.
  - Face Landmarker, Object Detector, Image Classifier and Image Segmenter
    are compared with Google's reference wheel on the same runner, as
    before. The 1.3.0 library computes them on LiteRT's accelerator in half
    precision and the wheel on TensorFlow Lite's delegate, so six groups of
    values differ by more than the suites' defaults; each has a bound
    measured on both runners, rounded up, in
    `test/fixtures/linux_gl/tolerances.json` (0.0027 on a classifier score,
    0.0052 on a detector score, 7 pixels on a box 4143 wide, 0.0041 on a
    face landmark). Two results near a tie are accepted by rule: another
    category at a rank whose score agrees within the bound, and another
    candidate box for the same object. CPU results match exactly.
- On Apple Silicon Macs, nine vision tasks offer the Metal GPU again: Face
  Detector, Face Landmarker, Hand Landmarker, Gesture Recognizer, Pose
  Landmarker, Image Classifier, Image Embedder, Object Detector and Image
  Segmenter. Google's library from 1.1.1 to 1.2.3 gave wrong Metal results
  (Hand Landmarker found no hands, Image Classifier the wrong class); 1.3.0
  converts its input to RGBA before the GPU upload and matches Google's own
  Metal output within Metal's rounding. The tests compare with Google's wheel
  on the same Mac, or with the checked-in M4 Metal references, within bounds
  measured on an M4 Max and on GitHub's macOS 15 runners
  (`test/fixtures/macos_metal/tolerances.json`). Holistic Landmarker and
  Interactive Segmenter keep the CPU.
- Interactive Segmenter's tests compare with Google's 1.3.0 masks, dumped
  from its C library on each host CPU (macOS arm64, Linux x64, Linux arm64)
  with per-host tolerances measured on GitHub's runners, since 1.3.0's
  XNNPACK kernels differ between AVX2 and AVX512 CPUs
  (`test/fixtures/interactive_segmentation/mediapipe-1.3.0/goldens.json`).
- Every task's options take `cpuNumThreads`. By default Face Landmarker,
  Gesture Recognizer, Hand, Pose and Holistic Landmarker, Object Detector
  and Image Classifier run on half the processors, at most 4 threads, and
  Face Detector and Image Embedder on at most 2. On GitHub's 4-core
  runners most tasks run 20 to 46% faster than on one thread, with outputs
  identical to one thread's. Image Segmenter and Interactive Segmenter leave the count to
  Google's runtime. Pass `cpuNumThreads: 0` to keep one thread.

## 0.5.0

- Upgrade every mediapipe package to 0.5.0 together, so this package now
  requires `mediapipe_core` ^0.5.0, which pins Google's Windows arm64
  libraries. MediaPipe stays at 1.2.3.
- Adds Windows arm64: the 10 vision tasks supported on Windows x64 run
  there on the CPU, with the same capabilities and `tasks` build-setting
  checks (Interactive Segmenter remains unavailable on Windows).
- CI runs the vision tasks, bundled models and the object detection sample
  on GitHub's `windows-11-arm` runners.
- Every vision model now downloads from Google's LiteRT community on
  Hugging Face (`huggingface.co/litert-community`), each pinned to a fixed
  revision, instead of Google's `storage.googleapis.com/mediapipe-models`
  bucket. The files are byte-identical, so their SHA-256 pins are
  unchanged. Hugging Face names two of them differently, so the Object
  Detector and Image Classifier models download as
  `efficientdet_lite0_float32.tflite` and
  `efficientnet_lite0_float32.tflite`. The model store and bundles find
  files by SHA-256, so apps need no change.

## 0.4.1

- Upgrade every mediapipe package to 0.4.1 together, so this package now
  requires `mediapipe_core` ^0.4.1. MediaPipe stays at 1.2.3.
- Face Landmarker, Image Classifier, Image Segmenter and Object Detector
  offer the GPU on Linux arm64, through OpenGL ES, as they do on Linux
  x64; EGL and a GPU driver are required. Their capability queries now
  list it. The other vision tasks run on the CPU only there and give Linux
  x64's reasons.
- CI runs the four tasks' GPU suites, and the gallery's Face Landmarker
  GPU demo, on GitHub's `ubuntu-24.04-arm` runners with Mesa's software
  renderer renamed past Google's software-GPU check, and they match Google's
  own GPU output from its aarch64 wheel. A Raspberry Pi 5's V3D GPU has
  not been tested.

## 0.4.0

- Upgrade every mediapipe package to 0.4.0 together, so this package now
  requires `mediapipe_core` ^0.4.0, which pins Google's Linux arm64
  libraries. MediaPipe stays at 1.2.3.
- Adds Linux arm64 (aarch64): all 11 vision tasks run there on the CPU,
  with the same checks as Linux x64. A GPU request there fails with a
  clear reason. The `tasks` build setting accepts the same tasks on Linux
  arm64 as on Linux x64.
- Linux arm64 needs glibc 2.27 or later (Raspberry Pi OS Bullseye,
  Ubuntu 18.04 and later) and, even on the CPU, EGL and OpenGL ES:
  `sudo apt-get install libegl1 libgles2`, which Raspberry Pi OS Lite
  lacks. Google's library uses Arm's LSE atomic and RCPC load
  instructions, so it needs a Raspberry Pi 5 (Cortex-A76, ARMv8.2) or
  newer: on a Pi 4 or older (Cortex-A72 or earlier) it stops with an
  illegal instruction.
- CI runs every vision task, bundled models and the object detection
  sample on GitHub's `ubuntu-24.04-arm` runners.
- The package is now licensed under Apache 2.0, like the rest of the
  repository, in place of BSD-3-Clause. Releases up to 0.3.0 keep
  BSD-3-Clause.

## 0.3.0

- Upgrade every mediapipe package to 0.3.0 together. MediaPipe 1.2.3
  changes the layout of the native option structs, so this package now
  requires `mediapipe_core` ^0.3.0.
- Runs Google's MediaPipe 1.2.3 instead of 1.2.2, with new SHA-256 pins
  for its native libraries.
- On Linux, Hand Landmarker, Gesture Recognizer and Pose Landmarker now
  run on the CPU only. Google's 1.2.3 Linux library runs part of their
  graphs on LiteRT, whose GPU plugin (libLiteRtGpuAccelerator.so) it does
  not ship, so their GPU graphs fail to open; 1.2.2 ran them on the GPU.
  Asking for the GPU there fails with a clear reason, as it already does
  for Face Detector.
- On Android, Hand Landmarker, Gesture Recognizer and Pose Landmarker now
  run on the CPU only as well: Google's 1.2.3 Android library needs the
  same missing GPU plugin, so their GPU graphs failed to open on a Pixel
  8a, where 1.2.2 ran all three on the GPU. Asking for the GPU there fails
  with a clear reason, and the gallery opens them on the CPU.
- Accepts Flutter 3.44 and newer, down from 3.47. The package accepts the
  dependency versions Flutter 3.44 resolves, from `hooks` 2.0.0,
  `code_assets` 1.1.0 and, for development, `ffigen` 21.0.0. iOS and macOS
  builds with Xcode 27 need Flutter 3.47 or later.
- CI tests the package on Flutter 3.50.0, the latest stable release,
  instead of 3.47.9.
- The object detection sample app builds on Flutter 3.44.0, 3.47.9 and
  3.50.0: its Android project uses the Android Gradle plugin 9.3.3, Gradle
  9.5.0 and Kotlin 2.4.20, and it takes its Material widgets from
  `material_ui` 1.2.0 or later, since Flutter 3.50 deprecates the SDK's
  copy.

## 0.2.1

- The README's video and live stream samples are complete functions. The live
  stream sample gives a frame that arrives in the same millisecond as the one
  before it the next millisecond, since a repeated timestamp throws.
- The README's GPU sample takes the delegate from the capability query and
  falls back to the CPU when the GPU it was offered is refused, as on Linux
  with only a software renderer.
- The README has a browser sample that draws face landmarks over a playing
  `<video>` with `BrowserOverlay` and `VisionImage.fromBrowserFrame`.
- Two new guides: [video and live stream samples](https://github.com/google/flutter-mediapipe/blob/main/doc/guides/vision/video_and_live_stream.md)
  for each of the ten camera tasks, and
  [options and extra outputs](https://github.com/google/flutter-mediapipe/blob/main/doc/guides/vision/options_and_outputs.md):
  capability queries, regions of interest, RGB input, transformation
  matrices, masks, quantized embeddings and the tuning options.
- The README's link to the object detection sample app points to
  `samples/apps/object_detection`, where the app moved.
- In WebKit browsers, a task whose create fails is created once more in a
  fresh worker with its own copy of the model bytes. On macOS WebKit,
  Google's web runtime sometimes fails to create a sound task, for example
  with "Unable to initialize TagMaps for node"; a model that is really bad
  fails both times. Each retry logs a `MEDIAPIPE_WEBKIT_CREATE_RETRY`
  warning in the console.

## 0.2.0

- Google's MediaPipe 1.2.2 native release (build of November 2, 2026)
  replaces 1.2.0 on Android, iOS, macOS, Linux and Windows, and
  `@mediapipe/tasks-*` 1.2.2 replaces 1.2.0-rc.20261018 in browsers.
- The regenerated bindings carry Google's renumbered delegates.
- Gives Google's library the app's ID and version on Android and iOS, as
  core's `fillBaseOptions` does. Every vision task accepts them, but with 1.2.2 only
  Interactive Segmenter's usage uploads carry them; the other vision tasks
  upload both fields empty.
- The README and the support matrix say that GPU on iPhone was tested on an
  iPhone 15 Pro (iOS 27) with 1.2.2, for the nine tasks with an iOS GPU path.

## 0.1.4

- The README's links to `mediapipe_core`'s reference sections point to
  [the core guide](https://github.com/google/flutter-mediapipe/blob/main/doc/mediapipe_core.md),
  where those sections moved.
- Error messages and the README no longer refer to removed notes.

## 0.1.3

- The README installs the package with `flutter pub add`, drops the steps for
  depending on a clone by path, states the Flutter 3.47 minimum and recommends
  the latest stable release.
- With `mediapipe_core` 0.1.3, downloads of models and native libraries wait out
  short network failures.

## 0.1.2

Release 0.1.2.

## 0.1.1

Adds Google's `NOTICE` at the package root.

## 0.1.0

The first release.

- Face Detector, Face Landmarker, Hand Landmarker, Gesture Recognizer, Pose
  Landmarker, Holistic Landmarker, Object Detector, Image Classifier, Image
  Embedder, Image Segmenter and Interactive Segmenter on Android, iOS, macOS,
  Linux, Windows and the web, through Google's official runtimes. Windows has
  no Interactive Segmenter: Google's Windows runtime takes about 25 seconds
  a stroke.
- On 32-bit Android (armeabi-v7a) every task runs on the CPU; the GPU is not
  offered there yet.
- Image Segmenter offers only the CPU on Android: Google's Android task
  aborts the app when it reads a GPU mask on PowerVR and Adreno 630 GPUs,
  in its C library and its Java SDK alike.
- Every task is one class with the same API on every platform, and
  `mediapipe_vision.dart` is the only app library. Tasks use Google's verbs
  (`detect`, `recognize`, `classify`, `embed` and `segment`, and their
  `ForVideo` forms), and results use core's shared types (`Detection`,
  `BoundingBox`, `MediaPipeCategory`, `NormalizedLandmark` and `Landmark`,
  `Matrix`, `Classifications`, `Embedding`, `ConfidenceMask`). Every
  result extends `VisionResult`, with the input's size and the frame's
  timestamp.
- Image, video and live stream running modes on every platform, the web
  included. In live stream mode every camera-capable task has `detectAsync`
  (`recognizeAsync`, `classifyAsync`, `embedAsync`, `segmentAsync`), a
  `results` stream and `droppedFrames`. Google's flow limiter (one frame in
  flight, the newest one waiting) runs in front of Google's VIDEO graph, so a
  frame that runs gets the result Google's LIVE_STREAM gives it, and a
  dropped frame is never copied to the runtime. `VisionImage.deferred`
  converts a live stream frame only when the task starts it.
- `VisionImage.fromBrowserFrame` and `BrowserOverlay` for browser camera
  frames; both exist on every platform.
- The Interactive Segmenter takes Google's `Stroke` and `BrushMode`, with
  Google's rule that a stroke of any mode has at least one point, and
  returns a `ConfidenceMask`. Image Classifier and Image Embedder take a
  region of interest.
- `queryXxxCapabilities()` reports the supported delegates and why any other
  is unavailable. The same input checks run on every platform, with the
  browser's timestamp limit (9007199254740 ms) everywhere, and errors name
  the task.
- `VisionModels.byName` names every pinned model for
  `hooks.user_defines.mediapipe_vision.models`, which
  `dart run mediapipe_core:bundle_models` bundles into the app. `model:` uses
  the bundled copy and downloads at run time only when
  `ModelStore.allowDownloads` is true; app-supplied paths and bytes work too.
- The `tasks` build setting leaves the face tasks' own macOS libraries out of
  apps that do not use them.
- On macOS every task runs on the CPU for now: Google's library since 1.1.1 gives
  different Metal results from its 1.1.0 wheel, so the GPU stays withdrawn
  until Google says whether the change is intended.
- On macOS, a GPU task reopens its native task after converting 1 GiB of
  frames, since Google's macOS GPU path keeps every frame until the task
  closes. Tasks that reopen hold their model in memory, so the app may delete
  the model file after creating them.
