/// Google's official Python wheel the tests treat as ground truth on a host.
///
/// The reference tools run Google's own Python API from this wheel, and the
/// tests compare the family libraries with what it answered. Each receipt
/// records the wheel's and its C library's digests, which the tests check
/// against these pins. It is Google's `mediapipe-nightly` 1.1.0 release
/// candidate, a release older than the family libraries
/// (`familyRuntimeVersion`, Google's 1.4.0 release of December 11). Google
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

/// Google's wheel for the tasks whose answers [referenceWheels]' 1.1.0
/// cannot give: the Audio Transcriber and Text to Speech, new in Google's
/// 1.2.2 C API, the classic text tasks, whose Language Detector drops
/// low-probability languages since 1.1.0, and the Interactive Segmenter,
/// whose masks changed in 1.2.3. It is Google's `mediapipe` 1.4.0 release,
/// the release of December 11 that the family libraries also come from.
const releaseReferenceWheels = <String, ReferenceWheel>{
  'macos/arm64': (
    version: '1.4.0',
    url:
        'https://files.pythonhosted.org/packages/7f/28/'
        'e8553478aa3690c3c6fe23ea8e75c997742facc8a534b39f978b69a7c01d/'
        'mediapipe-1.4.0-py3-none-macosx_11_0_arm64.whl',
    wheelSha256:
        '375da7a3b4e4d5ffbcdbef53b849bc51e029c0d8a306da961df43a2964710b31',
    libraryName: 'libmediapipe.dylib',
    librarySha256:
        '59c8a27a3509a0cb788c17adc39fe5774a85f477536770cba67922980e5cff0a',
  ),
  'linux/x64': (
    version: '1.4.0',
    url:
        'https://files.pythonhosted.org/packages/14/e0/'
        'bbdf6948cc8013ba8fd694c3ea91759b2d077d1fb91fe71eef91e19cb6cf/'
        'mediapipe-1.4.0-py3-none-manylinux_2_28_x86_64.whl',
    wheelSha256:
        'cb7847db594a20f00b057105000508492d00af1036824528c9a206e29a8f6b76',
    libraryName: 'libmediapipe.so',
    librarySha256:
        '09af6d1d924be6c3391c428e24f30f5e217f33fce16a6d50c10231509622a259',
  ),
  'linux/arm64': (
    version: '1.4.0',
    url:
        'https://files.pythonhosted.org/packages/c8/e1/'
        'f2382e6b0fc13d9224d2c6b93a8d95b127e81fe7bb9e3ffc2534d8f7a573/'
        'mediapipe-1.4.0-py3-none-manylinux_2_28_aarch64.whl',
    wheelSha256:
        'ade464874424f2ac2b6562f20fa66e28b9107792bfa123073fe29e6bd698a835',
    libraryName: 'libmediapipe.so',
    librarySha256:
        '26be3dbeed7077afeeb1339a28af96ae3fe4b04783a634f3aef1e00fe97a461d',
  ),
  'windows/x64': (
    version: '1.4.0',
    url:
        'https://files.pythonhosted.org/packages/e2/d7/'
        '39833dd73c62f82802000b98c579a7e0beabb0b0a67b26c2536ccb0f1582/'
        'mediapipe-1.4.0-py3-none-win_amd64.whl',
    wheelSha256:
        '584822d48995141ba4ee0611b710258dfbe06ec8e413ccbe0de52a903d20daef',
    libraryName: 'libmediapipe.dll',
    librarySha256:
        'ac9d4a1fd9869dfce2d66ccca5bb6f658c0b66421d75a9226d8364c28021af3d',
  ),
  'windows/arm64': (
    version: '1.4.0',
    url:
        'https://files.pythonhosted.org/packages/f7/74/'
        'e6cca479c5d10a8116f058f5a6664276e693b1065bf6dc7837897e165453/'
        'mediapipe-1.4.0-py3-none-win_arm64.whl',
    wheelSha256:
        '63aad82bec623f9a94f5a685432b2d9af4948eb6c14d282774f447e1babb2162',
    libraryName: 'libmediapipe.dll',
    librarySha256:
        '0a70a87aaaf92eb46e99ce19cad27090f26ccb19f9d31d14d83279e6544d1ade',
  ),
};

/// The [referenceWheels] row for [target] (such as `macos/arm64`), or null
/// where no host generates references.
ReferenceWheel? referenceWheel(String target) => referenceWheels[target];

/// The [releaseReferenceWheels] row for [target], or null where no host
/// generates references with it.
ReferenceWheel? releaseReferenceWheel(String target) =>
    releaseReferenceWheels[target];
