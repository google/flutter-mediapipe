"""Pack Interactive Segmenter masks dumped by the Dart suite into goldens.

The 1.3.0 goldens were made before PyPI had a 1.3.0 Python wheel, so they
come from Google's C library itself: run the stateful CPU test with
MEDIAPIPE_IS_GOLDEN_DUMP set to an empty folder, on the host the set is for,
then pack that folder:

  MEDIAPIPE_IS_GOLDEN_DUMP=/tmp/is dart test test/interactive_segmenter_test.dart \\
      --plain-name 'stateful CPU masks'
  python3 -B tool/pack_interactive_segmenter_goldens.py --set linux_x64 /tmp/is

The dump holds one little-endian float32 mask per case, from that case's first
comparison. Cases with identical masks share one file. Hosts, the set each
uses and their tolerances are edited by hand in goldens.json; see README.md.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path

GOLDENS = (Path(__file__).resolve().parents[1] /
           'test/fixtures/interactive_segmentation/mediapipe-1.3.0')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--set', required=True)
    parser.add_argument('dump', type=Path)
    args = parser.parse_args()
    reference = json.loads((GOLDENS.parent / 'official_reference.json').read_text())
    names = [case['name'] for case in reference['cases']]
    manifest_path = GOLDENS / 'goldens.json'
    manifest = json.loads(manifest_path.read_text())
    folder = GOLDENS / args.set
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob('*.f32.gz'):
        old.unlink()
    files = {}
    cases = {}
    for name in names:
        data = (args.dump / f'{name}.f32').read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        if digest not in files:
            files[digest] = f'{args.set}/{name}.f32.gz'
            # mtime 0 keeps the gzip bytes reproducible.
            with (GOLDENS / files[digest]).open('wb') as raw:
                with gzip.GzipFile(filename='', mode='wb', fileobj=raw,
                                   mtime=0, compresslevel=9) as out:
                    out.write(data)
        cases[name] = {'mask': files[digest], 'sha256': digest}
    manifest.setdefault('sets', {})[args.set] = cases
    manifest_path.write_text(json.dumps(manifest, indent=2) + '\n')
    print(f'{args.set}: {len(cases)} cases in {len(files)} files')


if __name__ == '__main__':
    main()
