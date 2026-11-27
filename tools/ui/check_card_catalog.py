"""Verify complete card provenance, canonical mapping and safe compilation.

Requires Pillow. --baseline optionally checks import identities and retained art.
"""
from pathlib import Path
import argparse
import hashlib
import json
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--baseline', type=Path)
    args = parser.parse_args()
    manifest = json.loads((ROOT/'assets/ui/cards/humans/manifest.json').read_text())
    covers = manifest['covers']
    assert len(covers) == 50, 'Expected the complete 50-character human catalogue'
    paths = set()
    for visual, record in covers.items():
        expected = 'res://assets/ui/cards/humans/'+visual.removeprefix('Humans/').replace('/','_').lower()+'.png'
        assert record['image'] == expected, f'ID-to-cover mismatch: {visual}'
        assert expected not in paths, f'Duplicate portrait: {visual}'
        paths.add(expected)
        target = ROOT/expected[6:]
        assert Image.open(target).size == (1086,1448), f'Canvas changed: {visual}'
        assert digest(target) == record['sha256'], f'Runtime hash mismatch: {visual}'
        assert target.with_suffix('.png.import').exists(), f'Missing import identity: {visual}'
        for key, hash_key in [('source_original','source_sha256'),('reference_sprite','reference_sha256')]:
            path = ROOT/record[key].removeprefix('res://')
            assert path.is_file() and digest(path) == record[hash_key], f'Provenance mismatch: {visual} {key}'
    planned = set()
    for folder, count in [('gameplay_identity',6),('catalog_identity',44)]:
        plan = json.loads((ROOT/f'archive/sources/ui/cards/authoring/source/{folder}/prompts.json').read_text())
        assert len(plan['entries']) == count, f'Incomplete prompt set: {folder}'
        for entry in plan['entries']:
            visual = entry['visual']
            assert visual not in planned, f'Duplicate identity prompt: {visual}'
            planned.add(visual)
            record = covers[visual]
            assert record['source_original'] == entry['source'], f'Wrong source: {visual}'
            assert record['reference_sprite'] == entry['reference'], f'Wrong reference: {visual}'
            assert record['identity_prompt'] == entry['prompt'], f'Wrong prompt: {visual}'
    assert planned == set(covers), 'The prompt sets must cover the entire catalogue'
    if args.baseline:
        baseline = json.loads(args.baseline.read_text())
        for category in ['imports','retained']:
            for relative, expected in baseline[category].items():
                assert digest(ROOT/relative) == expected, f'Existing {category} changed: {relative}'
    print('CARD_CATALOG_PASSED: 50 unique portraits, canvas sizes, source/reference hashes, full prompts'+('; import identities and earlier six retained' if args.baseline else ''))


if __name__ == '__main__':
    main()
