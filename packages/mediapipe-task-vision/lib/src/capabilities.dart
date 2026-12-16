/// Query per-task delegate support without loading a model.
library;

import 'package:mediapipe_core/mediapipe_core.dart';
import 'package:mediapipe_core/platform_interface.dart';

import 'vision_task_backend.dart';

/// Why the iOS Simulator offers the CPU only: Google's MediaPipe aborts the
/// app there as soon as a GPU task processes an image, which no caller can
/// catch.
/// Devices keep the GPU.
const _simulatorGpuGap =
    "Google's MediaPipe aborts the app on the iOS Simulator's GPU (Metal) path; "
    'use the CPU delegate on the simulator. iPhones and iPads run the GPU.';

/// Why an Android emulator offers the CPU only: it renders OpenGL ES in
/// software (SwiftShader). With its default renderer
/// (`-gpu swiftshader_indirect`, OpenGL ES 3.0) Google's GPU inference fails,
/// through its Android SDK as through its C library. With `-gpu guest`
/// (OpenGL ES 3.1 through ANGLE on SwiftShader's Vulkan) Google's 1.3.0
/// library runs Hand Landmarker, Gesture Recognizer, Pose Landmarker and Face
/// Detector, with the right results, but 3 to 50 times slower than on the
/// CPU (API 35 x86_64 emulator, December 1, 2026). So an emulator on
/// SwiftShader keeps the CPU for every task, with either renderer, rather
/// than send its users to a software GPU; the gallery's
/// sdk_android_gpu_test.dart checks Google's GPU path on the `guest` emulator
/// directly. Phones keep the GPU.
String? _emulatorGpuGap(TaskPlatform platform) =>
    platform.operatingSystem == 'android' &&
        (platform.gpu?.toLowerCase().contains('swiftshader') ?? false)
    ? 'This Android emulator renders OpenGL ES in software (SwiftShader), '
          "where Google's GPU inference fails or runs many times slower than "
          'the CPU; use the CPU delegate. Phones run the GPU.'
    : null;

/// 32-bit Android (armeabi-v7a) runs the vision tasks on the CPU; this
/// package has not validated Google's GPU path there.
const _arm32GpuGap =
    "The GPU on 32-bit Android (armeabi-v7a) is not validated; the vision "
    'tasks run there on the CPU.';

/// Query official FaceLandmarker platform support without creating a task.
Future<TaskCapabilities> queryFaceLandmarkerCapabilities() async =>
    faceLandmarkerCapabilitiesForPlatform(await currentTaskPlatform());

/// Face Landmarker: CPU on Google's vision library on Android, iOS, macOS,
/// Linux and Windows, and the registered web adapter; GPU everywhere but
/// Windows and the iOS Simulator.
TaskCapabilities faceLandmarkerCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'FaceLandmarker',
      webAdapter: faceLandmarkerBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
    );

/// Query Face Detector support on this process platform without a model.
Future<TaskCapabilities> queryFaceDetectorCapabilities() async =>
    faceDetectorCapabilitiesForPlatform(await currentTaskPlatform());

/// Face Detector runs where Face Landmarker does. On Linux its GPU
/// returns with MediaPipe 1.3.0, whose Linux library gives LiteRT the OpenGL
/// buffers its GPU inference needs.
TaskCapabilities faceDetectorCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'FaceDetector',
      webAdapter: faceDetectorBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
    );

/// Query Hand Landmarker support on this process platform without a model.
Future<TaskCapabilities> queryHandLandmarkerCapabilities() async =>
    handLandmarkerCapabilitiesForPlatform(await currentTaskPlatform());

/// Hand Landmarker runs where Face Landmarker does. On Linux its GPU
/// returns with MediaPipe 1.3.0, whose Linux library gives LiteRT the OpenGL
/// buffers its GPU inference needs.
TaskCapabilities handLandmarkerCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'HandLandmarker',
      webAdapter: handLandmarkerBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
    );

/// Query Pose Landmarker support on this process platform without a model.
Future<TaskCapabilities> queryPoseLandmarkerCapabilities() async =>
    poseLandmarkerCapabilitiesForPlatform(await currentTaskPlatform());

/// Pose Landmarker runs where Face Landmarker does. On Linux its GPU
/// returns with MediaPipe 1.3.0, whose Linux library gives LiteRT the OpenGL
/// buffers its GPU inference needs.
TaskCapabilities poseLandmarkerCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'PoseLandmarker',
      webAdapter: poseLandmarkerBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
    );

/// Query Gesture Recognizer support on this process platform without a model.
Future<TaskCapabilities> queryGestureRecognizerCapabilities() async =>
    gestureRecognizerCapabilitiesForPlatform(await currentTaskPlatform());

/// Gesture Recognizer runs where Face Landmarker does. On Linux its GPU
/// returns with MediaPipe 1.3.0, whose Linux library gives LiteRT the OpenGL
/// buffers its GPU inference needs.
TaskCapabilities gestureRecognizerCapabilitiesForPlatform(
  TaskPlatform platform,
) => _visionTaskCapabilities(
  platform,
  'GestureRecognizer',
  webAdapter: gestureRecognizerBackendFactory != null,
  linuxGpu: true,
  macosGpu: true,
);

/// Query Holistic Landmarker support on this process platform without a model.
Future<TaskCapabilities> queryHolisticLandmarkerCapabilities() async =>
    holisticLandmarkerCapabilitiesForPlatform(await currentTaskPlatform());

/// Holistic Landmarker runs on the CPU where Face Landmarker does, and on
/// the GPU on Linux x64 and arm64 and in browsers. On Linux, Google's 1.3.0
/// library runs its graph on LiteRT's GPU accelerator, with the face
/// blendshapes model and the pose detector on the CPU (blendshapes since its
/// October 2026 fix), and CI compares it with Google's own C API output on
/// the same host. Its pose landmarks are Pose Landmarker's, delegate for
/// delegate. Google's libraries failed to open its face blendshapes model on
/// macOS, iPhone and Android GPUs when each was last tested, on October 7,
/// 2026, and those were not tested again (footnote e of
/// tool/VISION_TASKS_STATUS.md).
TaskCapabilities holisticLandmarkerCapabilitiesForPlatform(
  TaskPlatform platform,
) => _visionTaskCapabilities(
  platform,
  'HolisticLandmarker',
  webAdapter: holisticLandmarkerBackendFactory != null,
  linuxGpu: true,
  desktopGpuGap:
      'Google\'s macOS runtime failed to open its face blendshapes model on '
      'the GPU when last tested (MediaPipe 1.1.0), and macOS was not tested '
      'again with 1.3.0 or 1.4.0.',
  iosGpuGap:
      'Google\'s iOS library failed to open its face blendshapes model on '
      'the GPU when last tested (a MediaPipe 1.1.0 pre-release), and iOS was '
      'not tested again with 1.3.0 or 1.4.0.',
  androidGpuGap:
      'Google\'s Android library failed to open its face blendshapes model on '
      'the GPU when last tested (a Pixel 8a, October 2026), and Android was '
      'not tested again with 1.3.0 or 1.4.0.',
);

/// CPU on Google's vision library (Android, iOS, macOS arm64, Linux x64 and
/// arm64, and Windows x64 and arm64) and the registered web adapter; GPU on
/// iOS, Android and the web, and with [linuxGpu] on Linux x64 and arm64
/// (OpenGL ES, needing EGL and a GPU driver), and with [macosGpu] on macOS
/// arm64 (Metal), where CI compares it with Google's own GPU output on the
/// same machine. Withdrawn while Google's 1.1.1 to 1.2.3 libraries gave
/// wrong Metal results (no hands, a different top class), it returns on
/// 1.3.0, which converts the image to RGBA before the GPU upload. An
/// [androidGpuGap] withdraws the Android GPU and is the reason an Android
/// device reports, except on an emulator, which loses the GPU for every task
/// ([_emulatorGpuGap]); an [iosGpuGap] withdraws an iPhone's GPU the same
/// way, and the iOS Simulator always loses the GPU ([_simulatorGpuGap]). An
/// iPhone's GPU is offered, and was tested on an iPhone 15 Pro (iOS 27) with
/// Google's 1.2.2 library.
TaskCapabilities _visionTaskCapabilities(
  TaskPlatform platform,
  String name, {
  required bool webAdapter,
  bool linuxGpu = false,
  bool macosGpu = false,
  String? desktopGpuGap,
  String? androidGpuGap,
  String? iosGpuGap,
}) {
  final androidGap = _emulatorGpuGap(platform) ?? androidGpuGap;
  return TaskCapabilities.onTargets(
    platform: platform,
    delegates: {
      Delegate.cpu: {
        'linux/x64': null,
        'linux/arm64': null,
        'windows/x64': null,
        'windows/arm64': null,
        'macos/arm64': '14.0',
        'ios/arm64': '15.0',
        'android/arm64': null,
        // 32-bit Arm (armeabi-v7a): Google's library for it, on the CPU.
        'android/arm': null,
        // Google's library ships x86_64; the emulator CI job runs it on the
        // CPU.
        'android/x64': null,
        if (webAdapter) 'web/unknown': null,
      },
      Delegate.gpu: {
        if (linuxGpu) 'linux/x64': null,
        if (linuxGpu) 'linux/arm64': null,
        if (macosGpu) 'macos/arm64': '14.0',
        if (!platform.simulator && iosGpuGap == null) 'ios/arm64': '15.0',
        if (androidGap == null) 'android/arm64': null,
        if (webAdapter) 'web/unknown': null,
      },
    },
    runtimeVersion: tasksRuntimeVersionOn(platform),
    unavailableReasons: {
      Delegate.cpu:
          '$name requires Linux x64 or arm64, Windows x64 or arm64, macOS '
          'arm64, iOS, Android, or the web adapter package.',
      Delegate.gpu:
          (platform.target == 'android/arm' ? _arm32GpuGap : null) ??
          (platform.operatingSystem == 'android' ? androidGap : null) ??
          (platform.simulator ? _simulatorGpuGap : null) ??
          (platform.operatingSystem == 'ios' ? iosGpuGap : null) ??
          [
            '$name GPU requires ${_either([if (linuxGpu) 'Linux x64 or arm64', if (macosGpu) 'macOS arm64', if (iosGpuGap == null) 'iOS', if (androidGpuGap == null) 'Android', 'the web adapter'])}.',
            ?desktopGpuGap,
          ].join(' '),
    },
  );
}

/// [items] as an English list ending in "or": `a`, `a or b`, `a, b, or c`.
String _either(List<String> items) => switch (items) {
  [final only] => only,
  [final first, final second] => '$first or $second',
  _ => '${items.take(items.length - 1).join(', ')}, or ${items.last}',
};

/// Query Image Segmenter support on this process platform without a model.
Future<TaskCapabilities> queryImageSegmenterCapabilities() async =>
    imageSegmenterCapabilitiesForPlatform(await currentTaskPlatform());

/// Why Image Segmenter offers no GPU on Android: Google's Android task aborts
/// the app when it reads a GPU mask on a PowerVR GPU and on a Pixel 3's
/// Adreno 630, in its Java SDK and its C library alike, which no caller can
/// catch.
const _androidSegmenterGpuGap =
    "Google's Android Image Segmenter aborts the app when it reads a GPU "
    'mask on PowerVR and Adreno 630 GPUs, in its Java SDK and its C library '
    'alike, which no caller can catch; use the CPU delegate.';

/// Image Segmenter, declared as [imageClassifierCapabilitiesForPlatform],
/// except on Android, where only the CPU is offered
/// ([_androidSegmenterGpuGap]).
TaskCapabilities imageSegmenterCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'ImageSegmenter',
      webAdapter: imageSegmenterBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
      androidGpuGap: _androidSegmenterGpuGap,
    );

/// Query Image Classifier support on this process platform without a model.
Future<TaskCapabilities> queryImageClassifierCapabilities() async =>
    imageClassifierCapabilitiesForPlatform(await currentTaskPlatform());

/// Image Classifier runs where Face Landmarker does.
TaskCapabilities imageClassifierCapabilitiesForPlatform(
  TaskPlatform platform,
) => _visionTaskCapabilities(
  platform,
  'ImageClassifier',
  webAdapter: imageClassifierBackendFactory != null,
  linuxGpu: true,
  macosGpu: true,
);

/// Query Image Embedder support on this process platform without a model.
Future<TaskCapabilities> queryImageEmbedderCapabilities() async =>
    imageEmbedderCapabilitiesForPlatform(await currentTaskPlatform());

/// Image Embedder runs where Face Landmarker does. On Linux's GPU, Google's
/// 1.3.0 library runs it on LiteRT's GPU accelerator, and CI compares it with
/// Google's own C API output on the same host; Google's 1.0.1 Linux runtime,
/// on TensorFlow Lite's OpenGL ES delegate, aborted there (footnote f of
/// tool/VISION_TASKS_STATUS.md).
TaskCapabilities imageEmbedderCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'ImageEmbedder',
      webAdapter: imageEmbedderBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
    );

/// Describe the package's stateful MagicTouch support on this process platform.
Future<TaskCapabilities> queryInteractiveSegmenterCapabilities() async =>
    interactiveSegmenterCapabilitiesForPlatform(await currentTaskPlatform());

/// Evaluate support for an explicit process platform snapshot: CPU on Google's
/// vision library on Android, iOS, macOS and Linux, and the web adapter.
/// Google's Windows library exports the stateful API too, but a stroke takes
/// about 25 seconds on it, so Windows stays off.
TaskCapabilities interactiveSegmenterCapabilitiesForPlatform(
  TaskPlatform platform,
) {
  final adapter = interactiveSegmenterBackendFactory != null;
  return TaskCapabilities.onTargets(
    platform: platform,
    delegates: {
      Delegate.cpu: {
        'macos/arm64': '14.0',
        // Google's Linux libraries export the stateful API.
        'linux/x64': null,
        'linux/arm64': null,
        'ios/arm64': '15.0',
        'android/arm64': null,
        'android/arm': null,
        'android/x64': null,
        if (adapter) 'web/unknown': null,
      },
      // Google's browser task runs MagicTouch on WebGL 2, as its sample does
      // by default. Its mobile SDKs run it on CPU.
      Delegate.gpu: {if (adapter) 'web/unknown': null},
    },
    runtimeVersion: tasksRuntimeVersionOn(platform),
    unavailableReasons: {
      Delegate.cpu:
          'InteractiveSegmenter requires macOS arm64, Linux x64 or arm64, iOS, '
          "Android, or the web adapter package. Google's Windows library "
          'runs it too slowly to offer.',
      Delegate.gpu: switch (platform.operatingSystem) {
        'macos' =>
          'The official MediaPipe macOS GPU stroke shader requested GLSL 330 '
              'in an OpenGL 2.1 context and failed to compile in the 1.0.0, '
              '1.0.1 and 1.1.0 runtimes; the 1.2.3 wheel returned a 4-channel '
              '8-bit image instead of a mask. Not tested with 1.3.0 or '
              '1.4.0. Metal itself is fine; only GL-shader calculators are '
              'affected. This task supports CPU only.',
        'linux' =>
          'Interactive Segmenter GPU runs in browsers only; elsewhere it '
              'supports CPU only. Google\'s 1.3.0 Linux GPU path returns '
              'different masks from its CPU for negative drags, unfinished '
              'lassos, lassos with a negative stroke and a tap on a blank '
              'image.',
        _ =>
          'Interactive Segmenter GPU runs in browsers only; elsewhere it '
              'supports CPU only.',
      },
    },
  );
}

/// Describe the package's Object Detector support on this process platform.
Future<TaskCapabilities> queryObjectDetectorCapabilities() async =>
    objectDetectorCapabilitiesForPlatform(await currentTaskPlatform());

/// Object Detector runs where Face Landmarker does.
TaskCapabilities objectDetectorCapabilitiesForPlatform(TaskPlatform platform) =>
    _visionTaskCapabilities(
      platform,
      'ObjectDetector',
      webAdapter: objectDetectorBackendFactory != null,
      linuxGpu: true,
      macosGpu: true,
    );
