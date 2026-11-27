"""Compile reviewed image_gen identity edits without touching import identities.

--scope gameplay (default): original six refinements
--scope catalog: remaining 44 refinements
--scope all: rebuild both sets
"""
from pathlib import Path
import argparse
import json
import hashlib
from PIL import Image, ImageOps
ROOT=Path(__file__).resolve().parents[2]
PROFILES={'gameplay':('gameplay_identity','2026-11-08'),'catalog':('catalog_identity','2026-11-09')}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scope',choices=['gameplay','catalog','all'],default='gameplay')
    args=parser.parse_args()
    names=list(PROFILES) if args.scope=='all' else [args.scope]
    path=ROOT/'assets/ui/cards/humans/manifest.json';manifest=json.loads(path.read_text())
    jobs=[]
    for name in names:
        folder,date=PROFILES[name]
        plan=json.loads((ROOT/f'archive/sources/ui/cards/authoring/source/{folder}/prompts.json').read_text())
        for entry in plan['entries']:
            for key in ['source','reference']:
                if not (ROOT/entry[key].removeprefix('res://')).is_file():
                    raise FileNotFoundError(entry[key])
            jobs.append((name,date,entry))
    # Validate the entire requested scope before changing any runtime portrait.
    for name,date,entry in jobs:
        target=ROOT/entry['cover'].removeprefix('res://')
        size=tuple(entry['canvas_size'])
        original=ROOT/entry['source'].removeprefix('res://')
        reference=ROOT/entry['reference'].removeprefix('res://')
        image=Image.open(original).convert('RGBA')
        # Preserve the earlier six outputs exactly; new portraits fit without
        # stretching faces when the generator returns a taller source canvas.
        image=(ImageOps.fit(image,size,Image.Resampling.LANCZOS,centering=(.5,.35))
               if name=='catalog' else image.resize(size,Image.Resampling.LANCZOS))
        image.save(target)
        record=manifest['covers'][entry['visual']]
        record.update(sha256=hashlib.sha256(target.read_bytes()).hexdigest(),
                      generated_source=entry['source'],source_original=entry['source'],
                      source_sha256=hashlib.sha256(original.read_bytes()).hexdigest(),
                      reference_sprite=entry['reference'],
                      reference_sha256=hashlib.sha256(reference.read_bytes()).hexdigest(),
                      identity_prompt=entry['prompt'],identity_refinement_date=entry.get('date',date))
        record.pop('reference_row',None);record.pop('reference_column',None)
    # Backfill provenance for the earlier six without recompiling their PNGs.
    for record in manifest['covers'].values():
        for key,hash_key in [('source_original','source_sha256'),('reference_sprite','reference_sha256')]:
            if key in record and hash_key not in record:
                record[hash_key]=hashlib.sha256((ROOT/record[key].removeprefix('res://')).read_bytes()).hexdigest()
    manifest['version']=4
    manifest['identity_refinement_prompt_file']='res://archive/sources/ui/cards/authoring/source/gameplay_identity/prompts.json'
    manifest['identity_refinement_prompt_files']=[f'res://archive/sources/ui/cards/authoring/source/{folder}/prompts.json' for folder,_ in PROFILES.values()]
    manifest['identity_refinement_count']=sum('source_original' in record for record in manifest['covers'].values())
    path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    print(f'IDENTITY CARDS COMPILED: {len(jobs)} portraits; canvases and import identities preserved')

if __name__=='__main__':
    main()
