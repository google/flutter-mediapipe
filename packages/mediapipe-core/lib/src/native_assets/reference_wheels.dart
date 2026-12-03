/// Google's official Python wheel the tests treat as ground truth on a host.
///
/// The reference tools run Google's own Python API from this wheel, and the
/// tests compare the family libraries with what it answered. Each receipt
/// records the wheel's and its C library's digests, which the tests check
/// against these pins. It is Google's `mediapipe-nightly` 1.1.0 release
/// candidate, a release older than the family libraries
/// (`familyRuntimeVersion`, Google's 1.3.0 release of December 2). Google
/// published 1.1.0 itself on October 6, 2026 and a 1.1.1 nightly on
/// October 13; the pins move with the next regeneration of every fixture.
/// The family libraries' CPU output matches this wheel exactly on macOS, and
/// since 1.3.0 their Metal output is within measured bounds of its Metal
/// output (`mediapipe_vision`'s `test/fixtures/macos_metal`).
typedef ReferenceWheel = ({
  String version,
  String url,
  String wheelSha256,
  String libraryName,
  String librarySha256,
});

/// Google's wheel for each host that generates references.
const referenceWheels = <String, ReferenceWheel>{
  'macos/arm64': (
    version: '1.1.0rc20260925',
    url:
        'https://files.pythonhosted.org/packages/22/e7/'
        '4ab757489c2a167e7e84ff627389e7476c12e4b4998a332a7189d8b98eb0/'
        'mediapipe_nightly-1.1.0rc20260925-py3-none-macosx_11_0_arm64.whl',
    wheelSha256:
        '357a587c9ecfe73150a955cefd3715d01c1b5b58d70f9b09b1a80cb7f8761b2c',
    libraryName: 'libmediapipe.dylib',
    librarySha256:
        'a9d0e783f1aef73aae4a0e2df46154ced7d3dcb9ccd36989c092592921afcad6',
  ),
  'linux/x64': (
    version: '1.1.0rc20260925',
    url:
        'https://files.pythonhosted.org/packages/eb/ec/'
        '2caa83a45c295839e03a3dcbc3f2c883d5e07e128b1975a109420420b829/'
        'mediapipe_nightly-1.1.0rc20260925-py3-none-manylinux_2_28_x86_64.whl',
    wheelSha256:
        '634184cef1c39beb1bf0d0997a20e564c952303afc4cb42d18f2050a549393a2',
    libraryName: 'libmediapipe.so',
    librarySha256:
        '273e2ea1757c0e88e580c64829160f7711fdcd89ac2673a8fbbcab3058926087',
  ),
  'linux/arm64': (
    version: '1.1.0rc20260925',
    url:
        'https://files.pythonhosted.org/packages/70/5c/'
        '3967ed9ee966cd212bb6c02a4354ef91508131e728639457e65be7aa1b1b/'
        'mediapipe_nightly-1.1.0rc20260925-py3-none-manylinux_2_28_aarch64.whl',
    wheelSha256:
        '95e0df7c6fde228a8cc63cd2eccaf5adbdb0b6549807c5f23c0026908b7516f8',
    libraryName: 'libmediapipe.so',
    librarySha256:
        '6df1b1ed2a0e6f28c386ff4d9117d5d33c4b1ab8afe4e44513dd889f91ece065',
  ),
  'windows/x64': (
    version: '1.1.0rc20260925',
    url:
        'https://files.pythonhosted.org/packages/e4/e9/'
        '1fb04b4463213710ed62f1be71b22670d82a2d46316126cc6e8fb9b841c5/'
        'mediapipe_nightly-1.1.0rc20260925-py3-none-win_amd64.whl',
    wheelSha256:
        'b3ce6b3b4a3e870195930cbd96f626f49ad192ab591df0d9846a24302f64c0ff',
    libraryName: 'libmediapipe.dll',
    librarySha256:
        '67671f2f1bb5bf5ffcf6c1e7567859247f8fac7f111878b7b9b7e30f4bd8e103',
  ),
  'windows/arm64': (
    version: '1.1.0rc20260925',
    url:
        'https://files.pythonhosted.org/packages/40/b4/'
        '1eca9cdad46b493d93365f751c3cb4024df4bf38e9fd405ac398e2cd7d05/'
        'mediapipe_nightly-1.1.0rc20260925-py3-none-win_arm64.whl',
    wheelSha256:
        '63826a3b70c74e2e496d7ee2218c92c78bd461655daabc459bf599aaf03f1230',
    libraryName: 'libmediapipe.dll',
    librarySha256:
        '0f1ad9e15b82b836e363d8748a1ea6fc8ed29566556a27789ed454eef295487d',
  ),
};

/// Google's wheel for the tasks whose 1.2 answers [referenceWheels]' 1.1.0
/// cannot give: the Audio Transcriber and Text to Speech, new in Google's
/// 1.2.2 C API, the classic text tasks, whose Language Detector drops
/// low-probability languages since 1.1.0, and the Interactive Segmenter,
/// whose masks changed in 1.2.3. It is Google's `mediapipe` 1.2.3 release,
/// the release of November 11 that the family libraries also come from.
const releaseReferenceWheels = <String, ReferenceWheel>{
  'macos/arm64': (
    version: '1.2.3',
    url:
        'https://files.pythonhosted.org/packages/8a/31/'
        '5dcba256f3d7c02cabc834628006aa36c7b36752f1df18082e3dae6229fa/'
        'mediapipe-1.2.3-py3-none-macosx_11_0_arm64.whl',
    wheelSha256:
        '077ef409d79ef274b076d47a744018af5f7487c09a1d237e9d2f707d33e39867',
    libraryName: 'libmediapipe.dylib',
    librarySha256:
        '8c72a14446d905d5e3f68f38e9046e2c49964e8fad791f775d6ecf6738a5feaa',
  ),
  'linux/x64': (
    version: '1.2.3',
    url:
        'https://files.pythonhosted.org/packages/31/2a/'
        '5217e7c5d9984f71fedcc6b33862f6141178ac598d06b0d4b81ea647b9fc/'
        'mediapipe-1.2.3-py3-none-manylinux_2_28_x86_64.whl',
    wheelSha256:
        '1fcda646cc7b96f73453acc416ce31d0fba287d0f1fc095865272a7ea6986497',
    libraryName: 'libmediapipe.so',
    librarySha256:
        '7ce8b23159d3fd4e8b727e35afbfb35f3d45d6bde1ec11cc01c316b3bf469f63',
  ),
  'linux/arm64': (
    version: '1.2.3',
    url:
        'https://files.pythonhosted.org/packages/bf/ec/'
        'd29126f33b5c8de9b4ad70b2cf17d06853f3d9c13d8228a1e4c1887e630e/'
        'mediapipe-1.2.3-py3-none-manylinux_2_28_aarch64.whl',
    wheelSha256:
        '59d55f6395efbda2a053a8db18f598277e63c264f9a6f65a819c23d92b90fed8',
    libraryName: 'libmediapipe.so',
    librarySha256:
        '7c86336791c4d73bff5dce15c1ce911469870af136139e8d2a4598aee7f90e7f',
  ),
  'windows/x64': (
    version: '1.2.3',
    url:
        'https://files.pythonhosted.org/packages/a8/b8/'
        'e1b66b6adc856a2af7b995d69ddebee73a0368b95f1f2361aed2cd6f9748/'
        'mediapipe-1.2.3-py3-none-win_amd64.whl',
    wheelSha256:
        '2e2ebc8ae2c11ae032753bc3cafad5142ef0b755448509122bc6c1442bd19676',
    libraryName: 'libmediapipe.dll',
    librarySha256:
        'b5a7c1f2162996f88f947f9fba4930a04dcbced33eece033386064c37602a3de',
  ),
  'windows/arm64': (
    version: '1.2.3',
    url:
        'https://files.pythonhosted.org/packages/41/d0/'
        '5424adc1594d4951102c460fa9e71f714ba9b4ce38c49f10db39da8f3131/'
        'mediapipe-1.2.3-py3-none-win_arm64.whl',
    wheelSha256:
        '9b3871f1faeb6eb69c28675ea78cff7e45bb6dd2dc72b0d3d07ee06f73144976',
    libraryName: 'libmediapipe.dll',
    librarySha256:
        '835344fcacc3d283cf104b5a898a839289784f69bd183e6db2b0ce2d2b8fa038',
  ),
};

/// The [referenceWheels] row for [target] (such as `macos/arm64`), or null
/// where no host generates references.
ReferenceWheel? referenceWheel(String target) => referenceWheels[target];

/// The [releaseReferenceWheels] row for [target], or null where no host
/// generates references with it.
ReferenceWheel? releaseReferenceWheel(String target) =>
    releaseReferenceWheels[target];
