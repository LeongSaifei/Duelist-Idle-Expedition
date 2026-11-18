"""Archive retired familiars, preserving identities and exact animation bytes.

Dry-run by default. The workbook is snapshotted here, then annotated separately
with the spreadsheet editor; stable IDs and historical animation rows remain.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
from asset_paths import ROOT, active_catalog

ARCHIVE = ROOT / 'archive/retired_familiars_20261111'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def dump(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')


def retire(apply=False):
    runtime = ROOT / 'assets/animations/characters'
    gallery = json.loads((runtime/'gallery_catalog.json').read_text())
    retired = [r for r in gallery['roles'] if r['id'].startswith('Familiars/')]
    if not retired:
        raise ValueError('No active familiars; do not rerun an already applied retirement')
    trees = [ROOT/'assets/sprites/Familiars', runtime/'Familiars']
    trees += sorted(p for p in (ROOT/'.tools/sprite_cleanup/work').rglob('Familiars') if p.is_dir())
    files = {p.relative_to(ROOT).as_posix(): sha(p) for tree in trees
             for p in tree.rglob('*') if p.is_file() and p.name != '.DS_Store'}
    retained = {p.relative_to(ROOT).as_posix(): sha(p)
                for folder in ['assets/sprites', 'assets/animations/characters']
                for p in (ROOT/folder).rglob('*') if p.is_file() and p.name != '.DS_Store'
                and '/Familiars/' not in p.as_posix()
                and p.name not in ['catalog.json','gallery_catalog.json','asset_manifest.json']}
    summary = {'characters': sum('parent_id' not in r for r in retired),
               'effects': sum('parent_id' in r for r in retired),
               'animations': sum(len(r['animations']) for r in retired),
               'runtime_pngs': len(list((ROOT/'assets/sprites/Familiars').rglob('*.png'))),
               'archived_files': len(files), 'preserved_runtime_files': len(retained)}
    if not apply:
        return summary
    if ARCHIVE.exists():
        raise ValueError('Archive already exists; refusing to overwrite history')
    ARCHIVE.mkdir(parents=True)
    snapshots = [runtime/name for name in ['catalog.json','gallery_catalog.json','asset_manifest.json']]
    snapshots += [ROOT/'data'/name for name in ['character_almanac.json','character_codex.json']]
    snapshots += [ROOT/'docs/animation/sprite/sprite_list.xlsx', ROOT/'scripts/models/character_names.gd']
    for source in snapshots:
        dest = ARCHIVE/'metadata'/source.relative_to(ROOT)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, dest)
    # Move complete trees with their import sidecars and resource UIDs untouched.
    for tree in trees:
        dest = ARCHIVE/tree.relative_to(ROOT)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(tree), str(dest))
    for rel, digest in files.items():
        assert sha(ARCHIVE/rel) == digest, rel
    for name in ['catalog.json','gallery_catalog.json']:
        path = runtime/name
        dump(path, active_catalog(json.loads(path.read_text())))
    manifest_path = runtime/'asset_manifest.json'
    manifest = json.loads(manifest_path.read_text())
    manifest['roles'] = {id: value for id,value in manifest['roles'].items() if not id.startswith('Familiars/')}
    manifest['images'] = {uri: value for uri,value in manifest['images'].items() if '/Familiars/' not in uri}
    current = active_catalog(gallery)
    for key in ['character_count','effect_count','animation_count']:
        manifest[key] = current[key]
    dump(manifest_path, manifest)
    for name in ['character_almanac.json','character_codex.json']:
        path = ROOT/'data'/name
        dump(path, {id: value for id,value in json.loads(path.read_text()).items() if not id.startswith('Familiars/')})
    for rel, digest in retained.items():
        assert sha(ROOT/rel) == digest, rel
    dump(ARCHIVE/'archive_manifest.json', {'schema_version': 1, 'category': 'Familiars',
        'retired_date': '2026-11-11', 'summary': summary, 'files': files,
        'retained_runtime_sha256': retained})
    (ARCHIVE/'.gdignore').touch()
    (ARCHIVE/'README.md').write_text('# 灵宠动画归档\n\n28位灵宠与14套所属特效已从游戏和图鉴移除，保留全部228组动画、336张正式PNG，以及制作暂存、HD/调色中间版本、导入配置和资源UID。\n\nassets/保存移除前的正式资源，.tools/保存制作输入和中间版本，metadata/保存移除前的图录、清单、图鉴文案、名称及素材表。archive_manifest.json按原仓库相对路径保存SHA-256；帧序、时长、循环、锚点、透明度均未改变。归档保留历史URI，不参与Godot导入或运行。\n\n当前素材表保留原128个稳定编号和全部动画历史明细，灵宠标为已归档；统计总量包含历史资源，不代表当前游戏资源数量。恢复需显式重新启用类别、还原资源与清单，并同步素材表和名称生成器。不要直接把归档路径加入游戏。\n')
    return summary


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true')
    print(json.dumps(retire(parser.parse_args().apply), ensure_ascii=False))
