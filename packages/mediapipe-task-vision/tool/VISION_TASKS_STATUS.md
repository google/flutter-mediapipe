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
| Web | `@mediapipe/tasks-vision` 1.4.0 JavaScript/WASM through `mediapipe_vision` |
| iOS arm64 and simulator | Google's 1.4.0 vision library (`MediaPipeTasksVisionC`), which this package's hook bundles |
| Android arm64, x86_64 and 32-bit armeabi-v7a (CPU) | Google's 1.4.0 vision library (`libmediapipe_tasks_vision.so`), which this package's hook bundles |
| macOS arm64 | Google's 1.4.0 vision library (`libmediapipe_tasks_vision`) |
| Linux x64 and arm64 | Google's 1.4.0 vision library |
| Windows x64 and arm64 | Google's 1.4.0 vision library |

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
| Pose Landmarker | WebGL | Metal | GPU [l] | Metal [h] [d] | GL ES [k] [d] | CPU |
| Gesture Recognizer | WebGL | Metal | GPU [l] | Metal [h] | GL ES [k] | CPU |
| Holistic Landmarker | WebGL | CPU [e] | CPU [e] | CPU [e] | GL ES [e] | CPU |
| Object Detector | WebGL | Metal | GPU | Metal [h] | GL ES | CPU |
| Image Classifier | WebGL | Metal | GPU | Metal [h] | GL ES | CPU |
| Image Embedder | WebGL | Metal | GPU | Metal [h] | GL ES [f] | CPU |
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
  references in the package suites). Pose's Metal masks have no reference
  to compare with and are checked without one [d].
- **Linux and Windows:** `tool/test_desktop.py` compares every task with
  references the pinned wheel generates on the same runner, then builds and
  runs a Flutter app. Linux GPU is checked on CI runners, x64 and arm64,
  whose Mesa renderer is renamed past Google's software-GPU check
  (`tool/prepare_gpu_reference.py --test`): Face Landmarker, Object
  Detector, Image Classifier and Image Segmenter against the pinned wheel's
  GPU output on the same runner, within the bounds measured there
  (`test/fixtures/linux_gl/tolerances.json`), and Hand, Pose, Gesture,
  Face Detector, Holistic and Image Embedder against Google's C API on the
  same runner [i] [k] [e] [f], Pose with its segmentation masks too [d]. The gallery runs Face Landmarker,
  Hand Landmarker and Face Detector on that GPU inside a Flutter app. A
  physical GPU run is pending.

## Upstream limits

0.7.0 moved the libraries from MediaPipe 1.3.0 to 1.4.0. Each limit below
names the release it was last tested with; none was tested again with 1.4.0
unless it says so.

- [b] Google's Windows library exports the stateful Interactive
  Segmenter and its masks agree with the macOS wheel's within 0.045, but a
  stroke takes about 25 s on GitHub's Windows runner against 0.3 s on its
  Linux runner, and Google's Windows Python wheel lacks the API. The package
  does not offer the task on Windows.
- [d] Pose's segmentation masks on the desktop GPUs. Before 1.3.0 Google's
  libraries gave no float masks there (Metal failed on the first frame;
  OpenGL ES returned 8-bit RGBA images), and up to 0.6.0 the package refused
  the request. Google fixed both in 1.3.0: on macOS the mask is converted on
  the CPU while inference stays on Metal, and on Linux the 8-bit mask is
  returned as floats. Since 0.6.1 the package passes the request through.
  - Linux: the mask is one float32 channel of the image's size, in IMAGE
    and VIDEO mode. It is still computed in 8 bits, so its confidences take
    256 levels where the CPU's are continuous, and it differs from the CPU
    mask along the silhouette's edge. On `pose.jpg`, on Mesa's software
    renderer (x64, December 5, 2026), the two masks cover the same body
    (intersection over union 0.978 at 0.5; means 0.0675 and 0.0676) and
    differ by 0.0022 a pixel on average, by more than 0.1 on 0.8% of the
    pixels and by 0.62 at the most, along the silhouette. The tests compare
    the GPU's mask with Google's C API on the same runner, as [i] says for
    Face Detector (they agree to the ninth decimal), and check VIDEO mode
    without a reference. No physical GPU has run it.
  - macOS: the reference wheel predates the fix and has no Metal masks to
    compare with. `test/landmark_tasks_test.dart` checks, in IMAGE and VIDEO
    mode, that the Metal mask has the image's size and confidences from 0
    to 1, covers the shoulders and hips and leaves the image's corners out,
    and reports its distance from the CPU reference's mask without bounding
    it: one run is too few to set a bound from. On GitHub's macOS arm64
    runner (run 47526952103, December 5, 2026) the Metal mask's mean was
    0.06754 against the CPU reference's 0.06759, its minimum and maximum
    were the same, and the largest difference among the 2,120 samples was
    0.50 (0.80 against 0.30, on the silhouette's edge). No other Mac has
    run it.
- [e] Holistic's GPU. Google's libraries failed to open Holistic's graph on
  the GPU delegate, in its face blendshapes model, when each was last
  tested: the 1.0.1 Linux wheel (September 25, 2026), the 1.1.0 macOS wheel,
  the pre-release 1.1.0 iOS library on an iPhone 15 Pro and the Android
  library on a Pixel 8a (all October 7, 2026; `upstream-issues.md` in git
  history at `44b99b6`). Google then ran the blendshapes model on the CPU
  whenever the graph runs on the GPU (October 23, 2026, a change quoting the
  Pixel 8a's error), and its 1.3.0 library runs the rest of the graph on
  LiteRT's GPU accelerator, except the pose detector, which it also keeps on
  the CPU.
  - Linux: since 0.6.1 the package offers the GPU. The tests compare it with
    Google's C API on the same runner, x64 and arm64, with the blendshapes
    and the pose mask, on a portrait (`landmark-ex1.jpg`) and on `pose.jpg`
    [i]. Against the CPU, on Mesa's software renderer on one x64 host
    (December 6, 2026), face landmarks were within 0.0046 (Face
    Landmarker's within 0.016 on the same portrait), blendshape scores up to
    0.18 apart (Face Landmarker's 0.12), and the mask, computed in 8 bits as
    Pose's is [d], had an intersection over union of 0.95 to 0.98.
    Holistic's pose landmarks are Pose Landmarker's: Holistic and Pose
    Landmarker with its lite model give the same landmarks on each
    delegate, to 1e-7. On the portrait, whose right hand is out of the
    frame, the GPU puts that wrist and its fingers up to 1.29 from where the
    CPU does, with a presence of 0.02 to 0.03 (0.33 to 0.48 on the CPU);
    Pose Landmarker does exactly the same, and its landmarks inside the
    frame and visible are within 0.043. On `pose.jpg` the largest difference
    is 0.0095. No physical GPU has run it.
  - macOS, iOS and Android: not tested on 1.3.0 or 1.4.0; the package offers
    the CPU only.
- [f] Image Embedder on Linux's GPU. Google's 1.0.1 Linux wheel aborted the
  process during its first embeds on OpenGL ES (September 25, 2026; glibc
  reported a corrupted heap). Google's 1.3.0 library runs the embedder on
  LiteRT's GPU accelerator instead (since November 21, 2026); we found no
  upstream change that names the crash. On Mesa's software renderer on one
  x64 host (December 6, 2026) it ran 400 embeds under glibc's heap checking,
  in IMAGE and VIDEO mode, as floats, normalized and quantized, with no
  error, and every frame's embedding was the same. Its embedding of
  `landmark-ex1.jpg` has a cosine of 0.9995 with the reference wheel's
  Metal embedding of it, and 0.963 with the CPU's, where the wheel's own
  Metal and CPU embeddings have 0.965. Since 0.6.1 the package offers it;
  the tests compare it with Google's C API on the same runner, x64 and
  arm64, as floats and quantized [i]. No physical GPU has run it.
- [g] The stroke segmenter's GPU.
  - Linux: Google's 1.0.1 Linux wheel aborted the process on a stroke
    (September 25, 2026). Google's 1.3.0 library does not abort, but its GPU
    path draws some strokes differently from its CPU path, so the masks
    differ in kind, not by rounding. On Mesa's software renderer on one x64
    host (December 6, 2026), through Google's C API, the package suite's 20
    stateful cases gave masks whose intersection over union with the CPU's
    (which match its 1.3.0 goldens) was 0.97 to 0.99 for taps, completed
    lassos and a new image, and 0.87 for a tap on a blank image and for a
    tap, a lasso and a negative stroke together, but 0.62 and 0.63 for two
    negative drags, 0.61 for a lasso with a negative stroke, and 0 for an
    unfinished lasso, which the GPU filled
    whole. A second run gave the same masks bit for bit. The first stroke
    after an image took 38 to 45 s there and later strokes 3.3 to 4.9 s,
    against 0.7 to 1.1 s on the CPU. The package offers the CPU only.
  - macOS: Google's stroke shader asked for GLSL 330 in an OpenGL 2.1
    context and failed to compile (1.0.0, 1.0.1 and the 1.1.0 wheel), and
    the 1.2.3 wheel answered with a 4-channel 8-bit image. Not tested on
    1.3.0; the package offers the CPU only.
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
