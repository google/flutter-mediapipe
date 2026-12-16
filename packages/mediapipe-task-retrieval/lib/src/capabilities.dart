/// The retrieval tasks' delegate support, queried without loading a model.
library;

import 'package:mediapipe_core/mediapipe_core.dart';
import 'package:mediapipe_core/platform_interface.dart';

import 'retrieval_backend.dart' show retrievalBackendFactory;

/// Where Google's retrieval library runs: core's shared 64-bit targets,
/// which Google's per-family build covers as its vision, text and audio
/// libraries do. 32-bit Android cannot hold its models
/// ([largeModelNeeds64Bit]).
const retrievalRuntimeTargets = largeModelRuntimeTargets;

const _desktopGpu =
    "Google's retrieval library runs the tasks on the CPU; this package has "
    'not validated a GPU path.';

/// Why a native target outside [retrievalRuntimeTargets] runs neither task.
const _noLibrary =
    "Google's retrieval library covers Android arm64 and x86_64, iOS, macOS "
    'arm64, Linux x64 and arm64, and Windows x64 and arm64, and browsers run '
    'its JavaScript runtime.';

final _unregistered = pluginNotRegistered('mediapipe_retrieval');
final _noPlugin = '${_unregistered.message} ${_unregistered.fix}';

String _noWebGpu(TaskPlatform platform) =>
    "Google's browser Universal Embedder runs Delegate.gpu only on a hardware "
    'WebGPU adapter and refuses a software one. Use Delegate.cpu instead. '
    'This browser has ${platform.gpu ?? 'no WebGPU adapter'}.';

/// Why the WebGPU delegate is withheld in WebKit (the CPU delegate still runs).
const embeddingGemma2WebKitUnavailable =
    "In WebKit, the engine of Safari and of every browser on iOS, Google's "
    'browser Universal Embedder (@mediapipe/tasks-retrieval) returned '
    'zeros for every input on WebGPU with both EmbeddingGemma 2 models '
    '(last checked on 1.2.0 nightlies; not re-tested in Safari/WebKit on '
    '1.3.0 or 1.4.0). Use Delegate.cpu, or a Chromium browser.';

/// Both tasks' support on [platform]: the CPU on Google's retrieval library
/// natively, and in browsers (once the plugin registers) the GPU on a hardware
/// WebGPU adapter outside WebKit plus the CPU in every browser. On the web GPU
/// is listed before CPU so callers using `supportedDelegates.first` prefer
/// WebGPU where available.
TaskCapabilities _capabilities(TaskPlatform platform) {
  final web = platform.operatingSystem == 'web';
  final noLibrary = platform.target == 'android/arm'
      ? largeModelNeeds64Bit
      : _noLibrary;
  final webPluginRegistered = retrievalBackendFactory != null;
  final webGpu = webPluginRegistered && hasHardwareWebGpu(platform);
  final webKit = platform.browserEngine == BrowserEngine.webkit;
  final cpuTargets = <String, String?>{
    ...retrievalRuntimeTargets,
    if (webPluginRegistered) 'web/unknown': null,
  };
  final gpuTargets = <String, String?>{
    if (webGpu && !webKit) 'web/unknown': null,
  };
  return TaskCapabilities.onTargets(
    platform: platform,
    delegates: {
      if (web) Delegate.gpu: gpuTargets,
      Delegate.cpu: cpuTargets,
      if (!web) Delegate.gpu: gpuTargets,
    },
    unavailableReasons: {
      Delegate.cpu: web ? _noPlugin : noLibrary,
      Delegate.gpu: web
          ? !webPluginRegistered
                ? _noPlugin
                : webGpu && webKit
                ? embeddingGemma2WebKitUnavailable
                : _noWebGpu(platform)
          : platform.target == 'linux/arm64'
          ? linuxArm64CpuOnly
          : retrievalRuntimeTargets.containsKey(platform.target)
          ? _desktopGpu
          : noLibrary,
    },
    runtimeVersion: tasksRuntimeVersionOn(platform),
  );
}

/// Query Universal Embedder support on this platform without a model.
Future<TaskCapabilities> queryUniversalEmbedderCapabilities() async =>
    universalEmbedderCapabilitiesForPlatform(await currentTaskPlatform());

/// Universal Embedder support on [platform]: the CPU on Google's retrieval
/// library, and in browsers WebGPU (hardware adapter, outside WebKit) and CPU.
TaskCapabilities universalEmbedderCapabilitiesForPlatform(
  TaskPlatform platform,
) => _capabilities(platform);

/// Query Semantic Retriever support on this platform without a model.
Future<TaskCapabilities> querySemanticRetrieverCapabilities() async =>
    semanticRetrieverCapabilitiesForPlatform(await currentTaskPlatform());

/// Semantic Retriever support on [platform], as for the embedder it runs on.
TaskCapabilities semanticRetrieverCapabilitiesForPlatform(
  TaskPlatform platform,
) => _capabilities(platform);
