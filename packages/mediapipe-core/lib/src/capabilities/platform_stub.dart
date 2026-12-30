import 'package:web/web.dart' as web;

import 'task_capabilities.dart';

Future<TaskPlatform>? _platform;

/// Web has no packaged native task runtime. The GPU is what a registered
/// plugin's [taskPlatformGpuReader] names, such as the browser's WebGPU
/// adapter; the engine is what the user agent names. The platform is read once
/// and kept for the page, unless the reader throws: that read has no GPU, and
/// the next call reads again.
Future<TaskPlatform> currentTaskPlatform() => _platform ??= _readPlatform();

Future<TaskPlatform> _readPlatform() async {
  String? gpu;
  final reader = taskPlatformGpuReader;
  if (reader != null) {
    try {
      // Future.sync turns a synchronous throw into a failed future, so the
      // reset below runs after currentTaskPlatform has stored this read.
      gpu = await Future.sync(reader);
    } on Object {
      _platform = null;
    }
  }
  return TaskPlatform(
    operatingSystem: 'web',
    architecture: 'unknown',
    gpu: gpu,
    browserEngine: BrowserEngine.fromUserAgent(web.window.navigator.userAgent),
  );
}
