"""Writes official_defaults.json: Google's default for every task option.

Since MediaPipe 1.3.0 the C headers carry no default values (Google's commit
a97a872c removed the C++ member initializers), so the table is built from the
sources that still state them:

1. Google's 1.3.0 C headers, from the prebuilt archive: each option's
   "Suggested default: X." comment, and the "(default N)" ones.
2. supplement.json: the options those headers leave unsaid, each one taken
   from Google's C++ or Python source at a pinned commit, or from a 1.3.0
   header's prose; every entry names the text it was read from, and this
   script fails when that text is no longer at the source.
3. Google's 1.2.3 C headers: their C++ member initializers. They are not a
   source, only a cross-check: where they disagree with the table, the entry
   records it as a note.

The table is checked in; test/official_defaults_test.dart compares each
package's Dart defaults with it on every runner, with no network and no
native library. Run this script again only to move to a new MediaPipe
release, and review the diff:

    python3 -B tool/official_defaults/generate.py
"""

import argparse
import json
import re
import sys
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
PREBUILTS = 'https://storage.googleapis.com/mediapipe-assets/prebuilts/mediapipe_tasks_c'
VERSION = '1.3.0'
LEGACY_VERSION = '1.2.3'

# Each task's options header in a prebuilt archive: (family, path).
HEADERS = [
    ('audio', 'audio/audio_classifier/audio_classifier.h'),
    ('audio', 'audio/audio_transcriber/audio_transcriber.h'),
    ('audio', 'audio/text_to_speech/text_to_speech.h'),
    ('decision', 'decision/decision_maker/decision_maker.h'),
    ('retrieval', 'retrieval/semantic_retriever/semantic_retriever.h'),
    ('retrieval', 'retrieval/universal_embedder/universal_embedder.h'),
    ('text', 'text/language_detector/language_detector.h'),
    ('text', 'text/text_classifier/text_classifier.h'),
    ('text', 'text/text_embedder/text_embedder.h'),
    ('text', 'text/text_proofreader/text_proofreader.h'),
    ('text', 'text/text_summarizer/text_summarizer.h'),
    ('vision', 'vision/face_detector/face_detector.h'),
    ('vision', 'vision/face_landmarker/face_landmarker.h'),
    ('vision', 'vision/gesture_recognizer/gesture_recognizer.h'),
    ('vision', 'vision/hand_landmarker/hand_landmarker.h'),
    ('vision', 'vision/holistic_landmarker/holistic_landmarker.h'),
    ('vision', 'vision/image_classifier/image_classifier.h'),
    ('vision', 'vision/image_embedder/image_embedder.h'),
    ('vision', 'vision/image_segmenter/image_segmenter.h'),
    ('vision', 'vision/interactive_segmenter/interactive_segmenter.h'),
    ('vision', 'vision/object_detector/object_detector.h'),
    ('vision', 'vision/pose_landmarker/pose_landmarker.h'),
]

_STRUCT = re.compile(r'^\s*(?:typedef\s+)?struct\s+(Mp\w+Options)\s*\{')
_FIELD = re.compile(r'^\s*(?:const\s+)?(?:struct\s+|enum\s+)?[\w:]+[\s\*]+(\w+)\s*(?:=\s*([^;]+))?;')
_SUGGESTED = re.compile(r'Suggested default:\s*(\S+?)\.?(?:\s|$)')
_DEFAULT = re.compile(r'\(default ([^)]+)\)')
_NESTED = re.compile(r'^\s*struct\s+(MpClassifierOptions|MpEmbedderOptions)\s+(\w+)\s*;')


def fetch(url, cache):
    if url not in cache:
        with urllib.request.urlopen(url, timeout=60) as response:
            cache[url] = response.read().decode('utf-8')
    return cache[url]


def value(text):
    """A header's spelling of a value as JSON: numbers, booleans, null, or
    the enum constant's name."""
    text = text.strip().rstrip('f') if re.fullmatch(r'-?[\d.]+f?', text.strip()) else text.strip()
    if text in ('true', 'false'):
        return text == 'true'
    if text in ('NULL', 'nullptr'):
        return None
    if re.fullmatch(r'-?\d+', text):
        return int(text)
    if re.fullmatch(r'-?\d*\.\d+', text):
        return float(text)
    if leading := re.match(r'(-?\d+) = ', text):  # "4 = ERROR"
        return int(leading.group(1))
    return text.split('::')[-1]


def parse(header):
    """Yields (struct, line, field, suggested, initializer, nested) for each
    field of each options struct in a header."""
    struct = None
    comment = []
    for number, line in enumerate(header.splitlines(), 1):
        if match := _STRUCT.match(line):
            struct, comment = match.group(1), []
            continue
        if struct is None:
            continue
        if line.strip().startswith('}'):
            struct = None
            continue
        if line.strip().startswith('//'):
            comment.append((number, line.strip()[2:].strip()))
            continue
        if not line.strip():
            continue
        nested = _NESTED.match(line)
        field = _FIELD.match(line)
        if field or nested:
            prose = ' '.join(text for _, text in comment)
            found = _SUGGESTED.search(prose) or _DEFAULT.search(prose)
            at = None
            if found:
                key = found.group(0).split()[0].rstrip(':')
                at = next(n for n, text in comment if key in text)
            yield (struct, at or number,
                   nested.group(2) if nested else field.group(1),
                   value(found.group(1)) if found else None,
                   field.group(2) if field and field.group(2) else None,
                   nested.group(1) if nested else None,
                   found is not None)
        comment = []


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--output', type=Path, default=HERE / 'official_defaults.json')
    args = parser.parse_args()
    cache = {}
    supplement = json.loads((HERE / 'supplement.json').read_text())
    entries = {}
    nesting = {}
    legacy = {}
    for family, path in HEADERS:
        url = f'{PREBUILTS}/{VERSION}/{family}/include/{path}'
        for struct, line, field, suggested, _, nested, found in parse(fetch(url, cache)):
            if nested:
                nesting.setdefault(nested, []).append((struct, field))
            elif found:
                entries[(struct, field)] = {
                    'struct': struct, 'field': field, 'value': suggested,
                    'source': f'{url}#L{line}',
                }
        try:
            old = fetch(f'{PREBUILTS}/{LEGACY_VERSION}/{family}/include/{path}', cache)
        except OSError:
            continue  # a header 1.2.3 did not ship
        for struct, line, field, _, initializer, _, _ in parse(old):
            if initializer is not None:
                legacy[(struct, field)] = (value(initializer), line, path)

    # supplement.json: each entry's quoted text must still be at its source.
    for item in supplement['entries']:
        text = fetch(item['source'], cache)
        if item['quote'] not in text:
            sys.exit(f"{item['source']} no longer says {item['quote']!r}")
        line = text[:text.index(item['quote'])].count('\n') + 1
        targets = ([(item['struct'], item['field'])] if 'struct' in item else
                   [(struct, f"{name}.{item['field']}")
                    for struct, name in nesting.get(item['nested_in'], [])])
        if not targets:
            sys.exit(f'{item} names no options struct')
        for struct, field in targets:
            if (struct, field) in entries:
                sys.exit(f'{struct}.{field} is in both a header and supplement.json')
            entries[(struct, field)] = {
                'struct': struct, 'field': field, 'value': item['value'],
                'source': f"{item['source'].split('#')[0]}#L{line}",
                **({'meaning': item['meaning']} if 'meaning' in item else {}),
            }

    for key, (old, line, path) in sorted(legacy.items()):
        entry = entries.get(key)
        if entry is not None and old != entry['value']:
            entry['note'] = (f'MediaPipe {LEGACY_VERSION}\'s {path}:{line} initialized it to '
                             f'{json.dumps(old)}; {VERSION} and Google\'s other platforms say '
                             f'{json.dumps(entry["value"])}.')
    table = {
        'mediapipe': VERSION,
        'generated_by': 'tool/official_defaults/generate.py',
        'entries': [entries[key] for key in sorted(entries)],
    }
    args.output.write_text(json.dumps(table, indent=2) + '\n')
    print(f'{len(entries)} options from {len({s for s, _ in entries})} structs -> {args.output}')


if __name__ == '__main__':
    main()
