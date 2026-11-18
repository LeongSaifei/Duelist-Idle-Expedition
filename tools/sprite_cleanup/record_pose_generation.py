#!/usr/bin/env python3
"""Record one built-in imagegen result, without editing or regenerating pixels."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def record(payload):
    source = Path(payload['generated_path']).resolve()
    concept = Path(payload['concept']).resolve()
    concept.relative_to(ROOT/'docs/animation/sprite/concepts')
    action, index = payload['action'], int(payload['index'])
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_/]*', action) or '..' in action:
        raise ValueError('Invalid action path')
    digest = hashlib.sha256(source.read_bytes()).hexdigest()

    def invalid(message):
        failed = concept/'failed_sources'/action/f'{index:03d}'/(digest+'.png')
        failed.parent.mkdir(parents=True,exist_ok=True)
        if not failed.exists(): shutil.copyfile(source,failed)
        failed.with_suffix('.json').write_text(json.dumps(dict(payload,
            validation_error=message,source_sha256=digest),ensure_ascii=False,indent=2)+'\n')
        raise ValueError(message+'; original preserved at '+str(failed))

    with Image.open(source) as image:
        if image.format != 'PNG' or 'A' not in image.getbands():
            invalid('Source must be a real transparent PNG')
        if image.getchannel('A').getextrema()[0] != 0:
            invalid('Source requires alpha-zero pixels')
        if image.getchannel('A').getbbox() is None:
            invalid('Source contains no visible subject')
        size = image.size
    dest = concept/'raw'/action/f'{index:03d}.png'
    metadata = concept/'generation_records'/action/f'{index:03d}.json'
    if dest.exists() and hashlib.sha256(dest.read_bytes()).hexdigest() != digest:
        raise ValueError('Refusing to overwrite a different generated pose')
    dest.parent.mkdir(parents=True,exist_ok=True)
    metadata.parent.mkdir(parents=True,exist_ok=True)
    if not dest.exists(): shutil.copyfile(source,dest)
    data = dict(payload,source_sha256=digest,source_size=list(size),source=str(dest.relative_to(concept)),generator='built-in image_gen')
    metadata.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
    return {'unit':payload['unit'],'pose':action+f'/{index:03d}','size':size,'path':str(dest)}


if __name__ == '__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--record',required=True,help='JSON for exactly one generated pose')
    args=p.parse_args()
    print(json.dumps(record(json.loads(args.record)),ensure_ascii=False))
    # A coordinator may drain an overloaded queue. Always finish the durable
    # copy first; exit 75 asks workers to stop scheduling further requests.
    if (ROOT/'.tools/sprite_cleanup/work/pose_generation.pause').exists():
        print('Generation queue drain requested; completed pose is safely saved.')
        sys.exit(75)
