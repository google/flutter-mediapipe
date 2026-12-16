"""Generate independent Decision Maker references on the host running the tests.

Uses Google's checksum-pinned wheel for this host (core's
`releaseReferenceWheels`) and never rewrites the checked-in references or
changes test tolerances. Set MEDIAPIPE_DECISION_REFERENCE_DIR to the output
directory to test against it.
"""

import argparse
import json
from pathlib import Path
import platform
import subprocess
import sys

PACKAGE = Path(__file__).resolve().parents[1]
REPO = PACKAGE.parents[1]
FIXTURES = PACKAGE / 'test/fixtures'
MODELS = PACKAGE / 'models'

sys.path.insert(0, str(REPO / 'packages/mediapipe-core/tool'))
from official_wheels import host_runtime, pinned_venv  # noqa: E402
from tool_helpers import digest  # noqa: E402

WHEELS = 'releaseReferenceWheels'

# Each model file and the baseline fixture its reference matches.
TARGETS = (
    ('laya_s256.task', 'laya_s256_reference.json'),
    (
        'embeddinggemma-2-text-vision-440m.litertlm',
        'embedding_gemma_2_text_vision_reference.json',
    ),
)


def main():
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument(
      '--python',
      type=Path,
      help='Existing environment with the pinned wheel',
  )
  parser.add_argument(
      '--output-dir',
      type=Path,
      default=REPO / 'build/decision-reference',
  )
  args = parser.parse_args()
  runtime = host_runtime(WHEELS)
  output = args.output_dir.resolve()
  output.mkdir(parents=True, exist_ok=True)
  receipt = output / 'provenance.json'
  receipt.unlink(missing_ok=True)

  python = args.python
  if python is None:
    python = pinned_venv(
        REPO / f'build/ci-tmp/official-python-{runtime["version"]}',
        runtime,
    )

  files = {}
  log_file = output / 'official-python.log'
  with log_file.open('w', encoding='utf-8') as log:
    for model_name, fixture_name in TARGETS:
      model = MODELS / model_name
      out_file = output / fixture_name
      out_file.unlink(missing_ok=True)
      if not model.exists():
        continue
      result = subprocess.run(
          [
              str(python.absolute()),
              '-B',
              str(PACKAGE / 'tool/generate_reference.py'),
              str(model),
              str(out_file),
          ],
          stdout=log,
          stderr=subprocess.STDOUT,
      )
      if result.returncode != 0:
        print(
            '\n'.join(
                log_file.read_text(
                    encoding='utf-8',
                    errors='replace',
                ).splitlines()[-20:]
            ),
            flush=True,
        )
        result.check_returncode()
      baseline = FIXTURES / fixture_name
      files[fixture_name] = {
          'reference_sha256': digest(out_file),
          'baseline_sha256': digest(baseline),
      }

  if not files:
    raise RuntimeError(f'No Decision Maker models found under {MODELS}')

  report = {
      'source': 'official-python-api',
      'runtime': 'mediapipe==' + runtime['version'],
      'library_sha256': runtime['library_sha256'],
      'wheel_url': runtime['wheel_url'],
      'wheel_sha256': runtime['wheel_sha256'],
      'os': platform.platform(),
      'machine': platform.machine(),
      'files': files,
  }
  receipt.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
  print(json.dumps(report, indent=2), flush=True)


if __name__ == '__main__':
  main()
