"""Check removal, immutable archived bytes and unchanged remaining resources."""
import json
from asset_paths import ROOT, active_catalog
from retire_familiars import ARCHIVE, sha


def verify():
    ledger=json.loads((ARCHIVE/'archive_manifest.json').read_text())
    for rel,digest in ledger['files'].items():
        assert sha(ARCHIVE/rel)==digest,rel
        assert not (ROOT/rel).exists(),f'Retired resource returned to active inputs: {rel}'
    for rel,digest in ledger['retained_runtime_sha256'].items():
        assert sha(ROOT/rel)==digest,f'Unrelated character changed: {rel}'
    for name in ['catalog.json','gallery_catalog.json']:
        rel='assets/animations/characters/'+name
        before=json.loads((ARCHIVE/'metadata'/rel).read_text())
        current=json.loads((ROOT/rel).read_text())
        assert current==active_catalog(before),name
    for name in ['character_almanac.json','character_codex.json']:
        rel='data/'+name
        before=json.loads((ARCHIVE/'metadata'/rel).read_text())
        current=json.loads((ROOT/rel).read_text())
        assert current=={id:entry for id,entry in before.items() if not id.startswith('Familiars/')}
    gallery=json.loads((ROOT/'assets/animations/characters/gallery_catalog.json').read_text())
    manifest=json.loads((ROOT/'assets/animations/characters/asset_manifest.json').read_text())
    assert not any(id.startswith('Familiars/') for id in manifest['roles'])
    assert not any('/Familiars/' in uri for uri in manifest['images'])
    assert (gallery['character_count'],gallery['effect_count'],gallery['animation_count'])==(100,86,732)
    assert len(manifest['images'])==3838
    print(f"Retirement verified: {len(ledger['files'])} exact archived files; {len(ledger['retained_runtime_sha256'])} remaining files unchanged; 100 characters / 86 effects / 732 animations / 3838 PNGs.")


if __name__=='__main__':verify()
