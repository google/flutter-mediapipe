import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:test/test.dart';

const _arm32 = TaskPlatform(operatingSystem: 'android', architecture: 'arm');

// Google's pinned C libraries, named so tool/pin_nightly.py moves it with
// the pin.
const _nativeRuntimeVersion = '1.4.0';

void main() {
  test('32-bit Android runs the vision tasks on the CPU only', () {
    for (final capabilities in [
      faceDetectorCapabilitiesForPlatform(_arm32),
      handLandmarkerCapabilitiesForPlatform(_arm32),
      imageSegmenterCapabilitiesForPlatform(_arm32),
      interactiveSegmenterCapabilitiesForPlatform(_arm32),
    ]) {
      expect(capabilities.supportedDelegates, {Delegate.cpu});
    }
    expect(
      faceDetectorCapabilitiesForPlatform(
        _arm32,
      ).unavailableReasons[Delegate.gpu],
      contains('32-bit Android'),
    );
  });

  test('Hand Landmarker follows each official runtime and adapter', () {
    TaskPlatform platform(String os, String architecture, [String? version]) =>
        TaskPlatform(
          operatingSystem: os,
          architecture: architecture,
          version: version,
        );
    const both = {Delegate.cpu, Delegate.gpu};
    // Google's 1.3.0 Linux library runs the palm detector on the GPU again;
    // its Windows library has no GPU.
    expect(
      handLandmarkerCapabilitiesForPlatform(
        platform('linux', 'x64'),
      ).supportedDelegates,
      both,
    );
    expect(
      handLandmarkerCapabilitiesForPlatform(
        platform('windows', 'x64'),
      ).supportedDelegates,
      {Delegate.cpu},
    );
    // macOS 14 and iOS 15 or later, where Google's vision library runs.
    expect(
      handLandmarkerCapabilitiesForPlatform(
        platform('macos', 'arm64', '14.0'),
      ).supportedDelegates,
      both,
    );
    expect(
      handLandmarkerCapabilitiesForPlatform(
        platform('macos', 'arm64', '13.6'),
      ).isSupported,
      isFalse,
    );
    final ios = handLandmarkerCapabilitiesForPlatform(
      platform('ios', 'arm64', '15.0'),
    );
    expect(ios.supportedDelegates, both);
    expect(ios.runtimeVersion, _nativeRuntimeVersion);
    // Since 1.3.0, Google's Android library runs the palm detector on its
    // linked-in LiteRT GPU accelerator on arm64 phones; the x86_64 emulator
    // images have no GPU path.
    expect(
      handLandmarkerCapabilitiesForPlatform(
        platform('android', 'arm64'),
      ).supportedDelegates,
      both,
    );
    final emulator = handLandmarkerCapabilitiesForPlatform(
      platform('android', 'x64'),
    );
    expect(emulator.supportedDelegates, {Delegate.cpu});
    expect(emulator.runtimeVersion, _nativeRuntimeVersion);
    // The web needs its registered adapter, absent here.
    final web = handLandmarkerCapabilitiesForPlatform(
      platform('web', 'unknown'),
    );
    expect(web.isSupported, isFalse);
    expect(web.unavailableReasons[Delegate.cpu], contains('adapter'));
  });

  test('MagicTouch reports its own GPU shader blocker', () {
    const mac = TaskPlatform(
      operatingSystem: 'macos',
      architecture: 'arm64',
      version: '14.0',
    );
    final result = interactiveSegmenterCapabilitiesForPlatform(mac);
    expect(result.supportedDelegates, {Delegate.cpu});
    expect(result.unavailableReasons[Delegate.gpu], contains('GLSL 330'));
    expect(result.runtimeVersion, _nativeRuntimeVersion);
  });

  test("MagicTouch stays off Google's Windows library, with the reason", () {
    final windows = interactiveSegmenterCapabilitiesForPlatform(
      const TaskPlatform(operatingSystem: 'windows', architecture: 'x64'),
    );
    expect(windows.isSupported, isFalse);
    expect(
      windows.unavailableReasons[Delegate.cpu],
      contains('runs it too slowly to offer'),
    );
  });

  test('macOS offers Metal again on 1.3.0, but not Holistic or MagicTouch', () {
    // Google's 1.1.1 to 1.2.3 libraries gave wrong Metal results; 1.3.0
    // matches Google's own GPU output again, so every task that ran on Metal
    // offers it. Holistic and MagicTouch keep their own reasons.
    const mac = TaskPlatform(
      operatingSystem: 'macos',
      architecture: 'arm64',
      version: '14.0',
    );
    for (final claim in [
      faceDetectorCapabilitiesForPlatform,
      faceLandmarkerCapabilitiesForPlatform,
      handLandmarkerCapabilitiesForPlatform,
      poseLandmarkerCapabilitiesForPlatform,
      gestureRecognizerCapabilitiesForPlatform,
      imageClassifierCapabilitiesForPlatform,
      imageEmbedderCapabilitiesForPlatform,
      imageSegmenterCapabilitiesForPlatform,
      objectDetectorCapabilitiesForPlatform,
    ]) {
      expect(claim(mac).supportedDelegates, {Delegate.cpu, Delegate.gpu});
    }
    expect(
      holisticLandmarkerCapabilitiesForPlatform(
        mac,
      ).unavailableReasons[Delegate.gpu],
      contains('face blendshapes model'),
    );
    expect(
      interactiveSegmenterCapabilitiesForPlatform(mac).supportedDelegates,
      {Delegate.cpu},
    );
    expect(
      objectDetectorCapabilitiesForPlatform(mac).runtimeVersion,
      _nativeRuntimeVersion,
    );
  });

  test('Face Landmarker offers GPU on Linux x64, not Windows', () {
    TaskCapabilities on(String os) => faceLandmarkerCapabilitiesForPlatform(
      TaskPlatform(operatingSystem: os, architecture: 'x64'),
    );
    expect(on('linux').supportedDelegates, {Delegate.cpu, Delegate.gpu});
    expect(on('windows').supportedDelegates, {Delegate.cpu});
    expect(on('windows').unavailableReasons[Delegate.gpu], isNotNull);
  });

  test('Linux arm64 offers what Linux x64 does, with the same reasons', () {
    const arm = TaskPlatform(operatingSystem: 'linux', architecture: 'arm64');
    const x64 = TaskPlatform(operatingSystem: 'linux', architecture: 'x64');
    for (final claim in [
      faceDetectorCapabilitiesForPlatform,
      faceLandmarkerCapabilitiesForPlatform,
      gestureRecognizerCapabilitiesForPlatform,
      handLandmarkerCapabilitiesForPlatform,
      holisticLandmarkerCapabilitiesForPlatform,
      imageClassifierCapabilitiesForPlatform,
      imageEmbedderCapabilitiesForPlatform,
      imageSegmenterCapabilitiesForPlatform,
      interactiveSegmenterCapabilitiesForPlatform,
      objectDetectorCapabilitiesForPlatform,
      poseLandmarkerCapabilitiesForPlatform,
    ]) {
      final result = claim(arm);
      expect(result.supportedDelegates, claim(x64).supportedDelegates);
      expect(result.runtimeVersion, _nativeRuntimeVersion);
      expect(
        result.unavailableReasons[Delegate.gpu],
        claim(x64).unavailableReasons[Delegate.gpu],
      );
    }
    // Google's aarch64 library runs these four on OpenGL ES, matching its
    // own GPU output on CI as on Linux x64.
    for (final claim in [
      faceLandmarkerCapabilitiesForPlatform,
      imageClassifierCapabilitiesForPlatform,
      imageSegmenterCapabilitiesForPlatform,
      objectDetectorCapabilitiesForPlatform,
    ]) {
      expect(claim(arm).supportedDelegates, {Delegate.cpu, Delegate.gpu});
    }
  });

  test('Windows arm64 offers what Windows x64 does, with the same reasons', () {
    const arm = TaskPlatform(operatingSystem: 'windows', architecture: 'arm64');
    const x64 = TaskPlatform(operatingSystem: 'windows', architecture: 'x64');
    for (final claim in [
      faceDetectorCapabilitiesForPlatform,
      faceLandmarkerCapabilitiesForPlatform,
      gestureRecognizerCapabilitiesForPlatform,
      handLandmarkerCapabilitiesForPlatform,
      holisticLandmarkerCapabilitiesForPlatform,
      imageClassifierCapabilitiesForPlatform,
      imageEmbedderCapabilitiesForPlatform,
      imageSegmenterCapabilitiesForPlatform,
      interactiveSegmenterCapabilitiesForPlatform,
      objectDetectorCapabilitiesForPlatform,
      poseLandmarkerCapabilitiesForPlatform,
    ]) {
      final result = claim(arm);
      expect(result.supportedDelegates, claim(x64).supportedDelegates);
      expect(result.runtimeVersion, _nativeRuntimeVersion);
      expect(
        result.unavailableReasons[Delegate.cpu],
        claim(x64).unavailableReasons[Delegate.cpu],
      );
      expect(
        result.unavailableReasons[Delegate.gpu],
        claim(x64).unavailableReasons[Delegate.gpu],
      );
    }
    expect(
      interactiveSegmenterCapabilitiesForPlatform(arm).isSupported,
      isFalse,
    );
  });

  test("Linux and Windows report Google's pinned libraries", () {
    for (final os in ['linux', 'windows']) {
      final platform = TaskPlatform(operatingSystem: os, architecture: 'x64');
      for (final result in [
        faceLandmarkerCapabilitiesForPlatform(platform),
        poseLandmarkerCapabilitiesForPlatform(platform),
        imageSegmenterCapabilitiesForPlatform(platform),
        imageClassifierCapabilitiesForPlatform(platform),
        objectDetectorCapabilitiesForPlatform(platform),
      ]) {
        expect(result.runtimeVersion, _nativeRuntimeVersion);
      }
    }
  });

  test('an unsupported platform fails closed for both delegates', () {
    final result = objectDetectorCapabilitiesForPlatform(
      const TaskPlatform(
        operatingSystem: 'linux',
        architecture: 'riscv64',
        version: '1.0',
      ),
    );
    expect(result.supportedDelegates, isEmpty);
    expect(result.isSupported, isFalse);
    // The platform itself is the blocker, so it explains both delegates.
    expect(result.unavailableReasons[Delegate.cpu], isNotNull);
    expect(result.unavailableReasons[Delegate.gpu], isNotNull);
  });

  test('Object Detector desktop x64: Linux GPU, Windows CPU only', () {
    final linux = objectDetectorCapabilitiesForPlatform(
      const TaskPlatform(operatingSystem: 'linux', architecture: 'x64'),
    );
    expect(linux.supportedDelegates, {Delegate.cpu, Delegate.gpu});
    final windows = objectDetectorCapabilitiesForPlatform(
      const TaskPlatform(operatingSystem: 'windows', architecture: 'x64'),
    );
    expect(windows.supportedDelegates, {Delegate.cpu});
    expect(windows.unavailableReasons[Delegate.gpu], contains('Linux'));
    expect(
      windows.supportedTargets.keys,
      containsAll(['linux/x64', 'linux/arm64', 'windows/x64', 'windows/arm64']),
    );
  });

  test('desktop GPU where Google\'s desktop runtimes run the task', () {
    const linux = TaskPlatform(operatingSystem: 'linux', architecture: 'x64');
    const windows = TaskPlatform(
      operatingSystem: 'windows',
      architecture: 'x64',
    );
    const macos = TaskPlatform(
      operatingSystem: 'macos',
      architecture: 'arm64',
      version: '15.0',
    );
    // macOS runs every task but Holistic on Metal.
    for (final (claim, onLinux) in [
      // Google's 1.3.0 Linux library gives LiteRT the OpenGL buffers their
      // hand detector and pose landmarks model need.
      (handLandmarkerCapabilitiesForPlatform, true),
      (poseLandmarkerCapabilitiesForPlatform, true),
      (gestureRecognizerCapabilitiesForPlatform, true),
      (imageClassifierCapabilitiesForPlatform, true),
      (imageSegmenterCapabilitiesForPlatform, true),
      // Google's 1.3.0 Linux library runs the embedder on LiteRT's GPU
      // accelerator; its 1.0.1 runtime aborted on TensorFlow Lite's.
      (imageEmbedderCapabilitiesForPlatform, true),
      // Linux runs Holistic on the GPU with 1.3.0, its blendshapes model on
      // the CPU; macOS was last tested on 1.1.0, which failed to open it.
      (holisticLandmarkerCapabilitiesForPlatform, true),
      // Face Detector's GPU inference runs on LiteRT too, as theirs does.
      (faceDetectorCapabilitiesForPlatform, true),
      (faceLandmarkerCapabilitiesForPlatform, true),
    ]) {
      expect(claim(linux).supportedDelegates.contains(Delegate.gpu), onLinux);
      expect(claim(windows).supportedDelegates, isNot(contains(Delegate.gpu)));
      expect(
        claim(macos).supportedDelegates.contains(Delegate.gpu),
        claim != holisticLandmarkerCapabilitiesForPlatform,
      );
    }
    expect(
      holisticLandmarkerCapabilitiesForPlatform(
        macos,
      ).unavailableReasons[Delegate.gpu],
      contains('face blendshapes model'),
    );
    // The stroke segmenter stays on the CPU on Linux: Google's GPU path
    // returns different masks for some strokes (VISION_TASKS_STATUS.md, [g]).
    final strokes = interactiveSegmenterCapabilitiesForPlatform(linux);
    expect(strokes.supportedDelegates, {Delegate.cpu});
    expect(
      strokes.unavailableReasons[Delegate.gpu],
      contains('different masks'),
    );
  });

  test('Image Segmenter offers only CPU on every Android GPU', () {
    TaskPlatform android(String? gpu) => TaskPlatform(
      operatingSystem: 'android',
      architecture: 'arm64',
      gpu: gpu,
    );
    // Google's task aborted the app on PowerVR and on a Pixel 3's Adreno
    // 630, and a GPU nobody has tried may be next.
    for (final gpu in [
      'PowerVR Rogue GE8320 (Imagination Technologies)',
      'Adreno (TM) 630 (Qualcomm)',
      'Mali-G715 (ARM)',
      'Adreno (TM) 750 (Qualcomm)',
      null,
    ]) {
      final capabilities = imageSegmenterCapabilitiesForPlatform(android(gpu));
      expect(capabilities.supportedDelegates, {Delegate.cpu}, reason: gpu);
      expect(
        capabilities.unavailableReasons[Delegate.gpu],
        allOf(contains('PowerVR'), contains('Adreno 630')),
      );
    }
    // Only Image Segmenter is withdrawn, and only on Android.
    expect(
      imageClassifierCapabilitiesForPlatform(
        android('PowerVR Rogue GE8320 (Imagination Technologies)'),
      ).supportedDelegates,
      contains(Delegate.gpu),
    );
    const linuxPowerVr = TaskPlatform(
      operatingSystem: 'linux',
      architecture: 'x64',
      gpu: 'PowerVR B-Series BXE-4-32 (Imagination Technologies)',
    );
    expect(
      imageSegmenterCapabilitiesForPlatform(linuxPowerVr).supportedDelegates,
      contains(Delegate.gpu),
    );
  });

  test('an Android emulator rendering on SwiftShader offers the CPU only', () {
    TaskPlatform android(String? gpu) => TaskPlatform(
      operatingSystem: 'android',
      architecture: 'arm64',
      gpu: gpu,
    );
    // As the vision plugin names an arm64 emulator's GPU on an Apple silicon
    // Mac.
    final emulator = android(
      'Android Emulator OpenGL ES Translator (ANGLE (Google, Vulkan 1.3.0 '
      '(SwiftShader Device (LLVM 10.0.0) (0x0000C0DE)), SwiftShader '
      'driver-5.0.0)) (Google (Google Inc. (Google)))',
    );
    const phone = 'Adreno (TM) 750 (Qualcomm)';
    final every = <String, TaskCapabilities Function(TaskPlatform)>{
      'face landmarker': faceLandmarkerCapabilitiesForPlatform,
      'face detector': faceDetectorCapabilitiesForPlatform,
      'hand landmarker': handLandmarkerCapabilitiesForPlatform,
      'pose landmarker': poseLandmarkerCapabilitiesForPlatform,
      'gesture recognizer': gestureRecognizerCapabilitiesForPlatform,
      'holistic landmarker': holisticLandmarkerCapabilitiesForPlatform,
      'image classifier': imageClassifierCapabilitiesForPlatform,
      'image embedder': imageEmbedderCapabilitiesForPlatform,
      'image segmenter': imageSegmenterCapabilitiesForPlatform,
      'object detector': objectDetectorCapabilitiesForPlatform,
    };
    // Withdrawn on every Android GPU, phones included: Google's library
    // failed to open Holistic's face blendshapes model on the GPU when last
    // tested, and aborts reading Image Segmenter's GPU mask.
    const phoneCpuOnly = {'holistic landmarker', 'image segmenter'};
    for (final MapEntry(key: name, value: claim) in every.entries) {
      final capabilities = claim(emulator);
      expect(capabilities.supportedDelegates, {Delegate.cpu}, reason: name);
      expect(
        capabilities.unavailableReasons[Delegate.gpu],
        contains('SwiftShader'),
        reason: name,
      );
      if (phoneCpuOnly.contains(name)) continue;
      // Phones, and a GPU the plugin could not name, keep the GPU.
      for (final gpu in [phone, null]) {
        expect(
          claim(android(gpu)).supportedDelegates,
          contains(Delegate.gpu),
          reason: '$name on $gpu',
        );
      }
    }
  });

  test("Android phones offer the CPU only where Google's GPU graph fails", () {
    // Google's Android library failed to open Holistic's face blendshapes
    // model on the GPU when last tested. Since 1.3.0 it links LiteRT's GPU
    // accelerator in, which Face Detector's GPU and the Hand, Gesture and
    // Pose graphs need (up to 1.2.3 it looked for a plugin it did not ship),
    // so they keep the GPU with Face Landmarker and the other tasks.
    for (final gpu in [
      'Mali-G715 (ARM)',
      'Adreno (TM) 750 (Qualcomm)',
      'PowerVR D-Series DXT-48-1536 (Imagination Technologies)',
      null,
    ]) {
      final phone = TaskPlatform(
        operatingSystem: 'android',
        architecture: 'arm64',
        gpu: gpu,
      );
      for (final (claim, gap) in [
        (holisticLandmarkerCapabilitiesForPlatform, 'face blendshapes model'),
      ]) {
        final capabilities = claim(phone);
        expect(capabilities.supportedDelegates, {Delegate.cpu}, reason: gpu);
        expect(
          capabilities.unavailableReasons[Delegate.gpu],
          contains(gap),
          reason: gpu,
        );
      }
      for (final claim in [
        faceLandmarkerCapabilitiesForPlatform,
        faceDetectorCapabilitiesForPlatform,
        handLandmarkerCapabilitiesForPlatform,
        poseLandmarkerCapabilitiesForPlatform,
        gestureRecognizerCapabilitiesForPlatform,
      ]) {
        expect(claim(phone).supportedDelegates, {
          Delegate.cpu,
          Delegate.gpu,
        }, reason: gpu);
      }
    }
    // Holistic's table names no Android target for its GPU anywhere.
    const macos = TaskPlatform(
      operatingSystem: 'macos',
      architecture: 'arm64',
      version: '15.0',
    );
    expect(
      holisticLandmarkerCapabilitiesForPlatform(
            macos,
          ).unavailableReasons[Delegate.gpu] ??
          '',
      isNot(contains('Android,')),
    );
  });

  test('the iOS Simulator offers the CPU only', () {
    // Google's iOS SDK aborts the app on the simulator's Metal path, so every
    // task that runs GPU on an iPhone offers only the CPU there.
    const device = TaskPlatform(
      operatingSystem: 'ios',
      architecture: 'arm64',
      version: '26.4',
    );
    const simulator = TaskPlatform(
      operatingSystem: 'ios',
      architecture: 'arm64',
      version: '26.4',
      simulator: true,
    );
    final tables = <String, TaskCapabilities Function(TaskPlatform)>{
      'face landmarker': faceLandmarkerCapabilitiesForPlatform,
      'face detector': faceDetectorCapabilitiesForPlatform,
      'hand landmarker': handLandmarkerCapabilitiesForPlatform,
      'pose landmarker': poseLandmarkerCapabilitiesForPlatform,
      'image segmenter': imageSegmenterCapabilitiesForPlatform,
      'object detector': objectDetectorCapabilitiesForPlatform,
    };
    for (final MapEntry(key: task, value: table) in tables.entries) {
      expect(table(device).supportedDelegates, {
        Delegate.cpu,
        Delegate.gpu,
      }, reason: task);
      final capabilities = table(simulator);
      expect(capabilities.supportedDelegates, {Delegate.cpu}, reason: task);
      expect(
        capabilities.unavailableReasons[Delegate.gpu],
        contains("iOS Simulator's GPU"),
        reason: task,
      );
    }
  });

  test("an iPhone offers Holistic's CPU only", () {
    // Google's iOS library failed to open Holistic's face blendshapes model
    // on Metal when last tested, as on the desktop GPUs; the other landmark
    // tasks keep the GPU.
    const device = TaskPlatform(
      operatingSystem: 'ios',
      architecture: 'arm64',
      version: '27.0',
    );
    final holistic = holisticLandmarkerCapabilitiesForPlatform(device);
    expect(holistic.supportedDelegates, {Delegate.cpu});
    expect(
      holistic.unavailableReasons[Delegate.gpu],
      contains('face blendshapes model'),
    );
    expect(poseLandmarkerCapabilitiesForPlatform(device).supportedDelegates, {
      Delegate.cpu,
      Delegate.gpu,
    });
    // The simulator keeps reporting its own, wider gap.
    expect(
      holisticLandmarkerCapabilitiesForPlatform(
        const TaskPlatform(
          operatingSystem: 'ios',
          architecture: 'arm64',
          version: '27.0',
          simulator: true,
        ),
      ).unavailableReasons[Delegate.gpu],
      contains("iOS Simulator's GPU"),
    );
  });
}
