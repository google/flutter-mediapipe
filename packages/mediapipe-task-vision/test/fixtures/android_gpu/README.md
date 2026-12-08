# Android GPU references (MediaPipe 1.3.0)

Google's own outputs for Hand Landmarker, Gesture Recognizer, Pose Landmarker
and Face Detector on Android, on the CPU (`cpu.json`) and the GPU
(`gpu.json`). They were made before Google published its 1.3.0 Android SDK,
and its Python wheel has no Android build, so they come from Google's 1.3.0 C
API alone, the way `tool/prepare_gpu_reference.py` makes same-host references
on Linux and macOS:

- the program is `tool/android_gpu_reference/android_gpu_reference.c` (no Dart
  and no package code), built with the NDK by
  `tool/android_gpu_reference/prepare_android_gpu_reference.sh`;
- the library is the one the package pins in mediapipe-core's
  `family_runtimes.dart`, `vision/android_x86_64/libmediapipe_tasks_vision.so`
  from `https://storage.googleapis.com/mediapipe-assets/prebuilts/mediapipe_tasks_c/1.3.0/`,
  checked against that pin (sha256 in `provenance.json`);
- the device is the API 35 `google_apis` x86_64 emulator started with
  `-gpu guest` (OpenGL ES 3.1 through ANGLE on SwiftShader), where LiteRT's
  statically linked GPU accelerator registers and runs every node on OpenGL;
  `provenance.json` records the device fingerprint, the renderer and the
  accelerator's log lines;
- the samples are `landmark_tasks/thumb_up.jpg` (hand, gesture),
  `landmark_tasks/pose.jpg` (pose) and `face_detection/landmark-ex1.jpg`
  (face), decoded by Google's own `MpImageCreateFromFile`.

They were generated on GitHub Actions (ubuntu-24.04, December 1, 2026);
two replicas on separate runners produced byte-identical `cpu.json` and
`gpu.json`.

## How they are used

`gallery/tool/test_android_gpu.sh` regenerates Google's outputs on the
emulator it runs on and compares them with these files
(`compare_android_gpu_reference.py`: every number within 1e-4, box edges within
1 pixel, the same labels), so a change in the library, the emulator image or
its renderer shows up. It then runs `gallery/integration_test/sdk_android_gpu_test.dart`,
which checks the package's CPU and GPU output against Google's from the same
run, within the same 1e-4 (box edges 1 pixel), and requires each delegate to be
closer to its own reference than to the other's. The CPU and GPU references
differ by 0.01 to 0.05 at their largest (Face Detector's box by up to 10 pixels), so a
GPU run that fell back to the CPU cannot pass.

To regenerate: start the emulator with `-gpu guest`, download the four models
(`dart tool/download_models.dart hand_landmarker gesture_recognizer
pose_landmarker face_detector`), then run
`tool/android_gpu_reference/prepare_android_gpu_reference.sh <serial> <dir>`
and copy `cpu.json`, `gpu.json` and `provenance.json` here.
