# Vision task status

Where each MediaPipe vision task runs, on which delegate, and what proves it.
The capability queries in `lib/src/capabilities.dart` are the source of truth;
this table restates them for readers and must change in the same commit.
Hand and Face Landmarker's deeper per-platform evidence pages,
`HAND_LANDMARKER_STATUS.md` and `FACE_LANDMARKER_STATUS.md`, are in git history
at `9383185`.

Every target uses Google's official runtime, with no rebuild of MediaPipe:

| Target | Runtime |
| --- | --- |
| Web | `@mediapipe/tasks-vision` 1.2.3 JavaScript/WASM through `mediapipe_vision` |
| iOS arm64 and simulator | Google's 1.3.0 vision library (`MediaPipeTasksVisionC`), which this package's hook bundles |
| Android arm64, x86_64 and 32-bit armeabi-v7a (CPU) | Google's 1.3.0 vision library (`libmediapipe_tasks_vision.so`), which this package's hook bundles |
| macOS arm64 | Google's 1.3.0 vision library (`libmediapipe_tasks_vision`) |
| Linux x64 and arm64 | Google's 1.3.0 vision library |
| Windows x64 and arm64 | Google's 1.3.0 vision library |

## Support

CPU everywhere a cell has an entry; the entry names the GPU path when there is
one. ✗ means the package refuses the task on that target. The Linux and Windows
columns hold for x64 and arm64.

`test/status_table_test.dart` checks every cell against the capability
queries (✗, CPU, or the platform's GPU name) and that each footnote is
defined under [Upstream limits](#upstream-limits). The footnotes themselves
have no home in `tool/coverage/matrix.json` yet, so they are kept by hand.

| Task | Web | iOS | Android | macOS | Linux | Windows |
| --- | --- | --- | --- | --- | --- | --- |
| Face Detector | WebGL | Metal | GPU [l] | Metal [h] | GL ES [i] | CPU |
| Face Landmarker | WebGL | Metal | GPU | Metal [h] | GL ES | CPU |
| Hand Landmarker | WebGL | Metal | GPU [l] | Metal [h] | GL ES [k] | CPU |
| Pose Landmarker | WebGL | Metal | GPU [l] | Metal [h] | GL ES [k] | CPU |
| Gesture Recognizer | WebGL | Metal | GPU [l] | Metal [h] | GL ES [k] | CPU |
| Holistic Landmarker | WebGL | CPU [e] | CPU [e] | CPU [e] | CPU [e] | CPU |
| Object Detector | WebGL | Metal | GPU | Metal [h] | GL ES | CPU |
| Image Classifier | WebGL | Metal | GPU | Metal [h] | GL ES | CPU |
| Image Embedder | WebGL | Metal | GPU | Metal [h] | CPU [f] | CPU |
| Image Segmenter | WebGL | Metal | CPU [j] | Metal [h] | GL ES | CPU |
| Interactive Segmenter (strokes) | WebGL | CPU | CPU | CPU [g] | CPU [g] | ✗ [b] |

Pose and Holistic segmentation masks are returned on every target. Android
GPU is declared for arm64 devices only, and withdrawn on any emulator, whose
OpenGL ES is software (SwiftShader). iOS's Metal cells are offered on
iPhones and iPads, and were tested on an iPhone 15 Pro (iOS 27) with Google's
1.2.2 library; iPads were not tested (see [Evidence](#evidence)).

## Evidence

- **Web:** in Chrome, every task's output through the Dart adapter is identical
  to Google's JavaScript on the same image, on CPU and WebGL
  (`gallery/tool/browser/test_browser.mjs --suite=api`, both delegates, in CI).
  Firefox and WebKit run the CPU suite, WebKit on macOS: Linux WebKit builds
  give a worker's OffscreenCanvas no WebGL context, which Google's vision tasks
  need even on CPU.
- **iOS:** every task matches Google's references on the arm64 simulator (CPU)
  in CI (`gallery/integration_test/sdk_*_test.dart`). On an iPhone 15 Pro,
  before Google's 1.2.2 library, Face, Hand, Pose, Gesture and Holistic
  Landmarker ran on CPU and Metal, within 0.014 of each other. With 1.2.2, on
  an iPhone 15 Pro (iOS 27) in a release build, the nine tasks with an iOS GPU
  path ran on Metal: Metal memory grew on their GPU runs only and was released
  on dispose, their GPU outputs match Google's GPU references, and the device
  suites passed with the GPU required. iPads were not tested.
- **Android:** on Google's vision library, every task matches Google's
  references on CI's x86_64 emulator and an arm64 emulator (API 31, CPU), from
  the same integration tests, rotation and the padded pose mask included, and
  on Firebase Test Lab's Pixel 8a, Galaxy S24 and Galaxy A12 with the GPU
  required (`../../mediapipe-core/tool/PER_FAMILY_RUNTIMES.md`). With 1.2.3,
  the Pixel 8a failed to open Hand, Gesture and Pose's GPU graphs [k]; 1.3.0
  runs them and Face Detector on its linked-in LiteRT GPU accelerator [l].
  Earlier,
  on Google's Java SDK (tasks-vision 1.0.0), every task matched on the CI
  emulator and in Firebase Test Lab (`integration_test/sdk_all_test.dart`, 27
  tests, CPU then GPU): Google's CPU references on a Pixel 8a (Mali), a Galaxy
  S24 (Adreno) and a Galaxy A12 (PowerVR), and its GPU references on the
  Pixel 8a and the S24, except two Image Segmenter defects in that SDK's GPU
  path: category values one class low on the S24 and an abort on the A12.
  Google's GPU inference differs from its CPU inference for the image-model
  tasks (portrait.jpg's top class scores 0.80 on GPU, 0.31 on CPU, on every GPU
  tried), so GPU results are compared with the wheel's GPU output.
- **macOS:** the package tests compare every task with references from
  Google's 1.1.0 wheel on the same Mac, on the CPU (exactly) and on Metal
  (within measured bounds [h]), on an M4 Max and on GitHub's macOS 15
  runners (`tool/test_macos_references.py`, and the checked-in M4 Metal
  references in the package suites).
- **Linux and Windows:** `tool/test_desktop.py` compares every task with
  references the pinned wheel generates on the same runner, then builds and
  runs a Flutter app. Linux GPU is checked on CI runners, x64 and arm64,
  whose Mesa renderer is renamed past Google's software-GPU check
  (`tool/prepare_gpu_reference.py --test`): Face Landmarker, Object
  Detector, Image Classifier and Image Segmenter against the pinned wheel's
  GPU output on the same runner, within the bounds measured there
  (`test/fixtures/linux_gl/tolerances.json`), and Hand, Pose, Gesture and
  Face Detector against Google's C API on the same runner [i] [k]. The
  gallery runs Face Landmarker, Hand Landmarker and Face Detector on that
  GPU inside a Flutter app. A physical GPU run is pending.

## Upstream limits

- [b] Google's Windows library exports the stateful Interactive
  Segmenter and its masks agree with the macOS wheel's within 0.045, but a
  stroke takes about 25 s on GitHub's Windows runner against 0.3 s on its
  Linux runner, and Google's Windows Python wheel lacks the API. The package
  does not offer the task on Windows.
- [d] Google's desktop GPU paths give no float Pose masks
  (Metal fails; OpenGL ES returns 8-bit RGBA images), so the package refuses
  masks on those GPUs with the reason; landmarks run, and masks run on CPU.
- [e] Neither desktop runtime nor Google's iOS library opens
  Holistic's face blendshapes model on the GPU delegate.
- [f] Google's Linux runtime aborts the Image Embedder on OpenGL ES.
- [g] The stroke segmenter's GPU path fails on macOS and
  aborts on Linux.
- [h] Google's 1.1.1 to 1.2.3 macOS libraries gave wrong Metal results
  (no hands, a different top class), so the package offered the CPU only on
  macOS for those. 1.3.0 converts the image to RGBA before the GPU upload, and
  its Metal output is within Metal rounding of the 1.1.0 wheel's: as far from
  the CPU as the wheel's own Metal output is. The bounds, each the measured
  maximum rounded up, are recorded with their runs in
  `test/fixtures/macos_metal/tolerances.json`.
- [i] Face Detector's GPU runs on LiteRT. Up to 1.2.3, Google's Linux and
  Android libraries shipped without the LiteRT GPU plugin it needs, and the
  package offered the CPU there. Google's 1.3.0 libraries link LiteRT's GPU
  accelerator in, and the Linux one (its build of December 2, 2026) gives
  it OpenGL buffers; its earlier 1.3.0 builds failed the first GPU inference
  with UNIMPLEMENTED. Google's reference wheel does not run Face Detector on
  Linux's GPU ("Some ops are not accelerated"), so the tests compare the
  package with Google's C API on the same runner, within 0.0001 and a pixel
  (`tool/prepare_gpu_reference.py --c-api-tasks`,
  `test/linux_c_api_gpu_test.dart`). Android runs it too [l].
- [k] Since 1.2.3, Google's Linux and Android libraries run part of the
  Hand, Gesture and Pose graphs (the hand detector and the pose landmarks
  model) on LiteRT too, still without the plugin [i] names, so their GPU
  graphs fail to open ("No GPU accelerator is registered in the LiteRT
  environment") on a Linux runner and on a Pixel 8a (Mali), and the package
  offers the CPU there. Google's own 1.2.3 Python wheel also fails on the GPU
  on a Linux runner. Google's 1.2.2 library ran all three on the classic
  TFLite GPU delegate, on Linux (Mesa) and on that phone's GPU, and its 1.1.0
  wheel ran them on OpenGL ES. Google's 1.3.0 Linux library runs them on
  the GPU again and the tests compare them the way [i] says for Face
  Detector; Android runs them [l].
- [l] Google's 1.3.0 Android library links LiteRT's GPU accelerator in
  ("Statically linked GPU accelerator registered"), so Hand, Gesture, Pose
  and Face Detector run on the GPU of arm64 phones again.
  `gallery/tool/test_android_gpu.sh` proves the path on an API 35 x86_64
  emulator started with `-gpu guest` (OpenGL ES 3.1 on SwiftShader; GitHub
  Actions, December 1, 2026): `gallery/integration_test/sdk_android_gpu_test.dart` matches
  Google's own C API output on that emulator, CPU and GPU, within 1e-4, and
  the C API output matches the checked-in references in
  `test/fixtures/android_gpu/`. That software GPU is 3 to 50 times slower
  than the emulator's CPU, so the package keeps emulators on the CPU; no
  physical phone has run 1.3.0 yet.
- [j] Google's Android Image Segmenter aborts the app when
  it reads a GPU mask: its C library on a Pixel 3 (Adreno 630), and its Java
  SDK before it on PowerVR GPUs (Galaxy A12, Pixel 10, Pixel 11). No caller
  can catch it, so the package offers the CPU only on Android, where every
  check passes; the GPU had matched Google's GPU reference on Mali (Pixel
  8a) and Adreno 750 (Galaxy S24).
- The same SDK's Image Segmenter category mask was one class low on
  GPU on an Adreno GPU (Galaxy S24): person read 14, not 15. Confidence masks
  were right, so the most confident class recovers it. Its C library has not
  run on an Adreno GPU yet.
- Google's Windows runtime uploads usage logs to
  `play.googleapis.com`, and closing a task waits for the upload: usually one
  round trip, sometimes 20 to 34 s. CI's tests get 180 s each so a slow
  upload does not fail them.
