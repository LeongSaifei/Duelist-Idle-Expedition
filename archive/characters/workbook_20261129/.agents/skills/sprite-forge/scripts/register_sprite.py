#!/usr/bin/env python3
"""
Excel Registration & Synchronization Engine for Duelist-Idle-Expedition.
Maintains docs/animation/sprite/sprite_list.xlsx. An existing legacy secondary
workbook may be updated, but no new workbook is created in assets/sprites.
Synchronizes:
- Sheet 1 ('sprite list'): Character rows, sliced asset inventories, skills, mechanics
- Sheet 2 ('架构统计 (Overview)'): Subclass unit counts, sorted EN rosters, sorted CN rosters
"""
import argparse
import json
import os
import re
import tempfile
import sys
from pathlib import Path
import openpyxl

PROJECT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(PROJECT/'tools/sprite_cleanup'))
from asset_paths import is_active_role


def sync_animation_details(workbook, roles):
    """Keep one row per published animation, keyed by full parent role ID."""
    if '动画明细' not in workbook.sheetnames:
        return
    sheet = workbook['动画明细']
    identities = {row[5]: (row[0], row[3])
                  for row in workbook['sprite list'].iter_rows(min_row=2, values_only=True)}
    retired = [list(row) for row in sheet.iter_rows(min_row=2, values_only=True)
               if row[2] and not is_active_role(row[2])]
    if sheet.max_row > 1:
        sheet.delete_rows(2, sheet.max_row - 1)
    for role in sorted(roles, key=lambda r: (identities.get(r.get('parent_id', r['id']), (9999, ''))[0], r['id'])):
        if not is_active_role(role['id']):
            continue
        parent = role.get('parent_id', role['id'])
        if parent not in identities:
            continue
        number, name = identities[parent]
        for action in role['animations']:
            sheet.append([number, name, parent, '附属特效' if role.get('parent_id') else '角色本体',
                          role['id'], action['name'], action['frame_count'], action['fps'],
                          bool(action['loop']), role.get('pixel_density', 1), role['resource'], role.get('scene', '')])
    for row in retired:
        sheet.append(row)
    if 'SpriteAnimations' in sheet.tables:
        sheet.tables['SpriteAnimations'].ref = f'A1:L{sheet.max_row}'
        sheet.tables['SpriteAnimations'].autoFilter.ref = sheet.tables['SpriteAnimations'].ref
    for row in sheet.iter_rows(min_row=2):
        sheet.row_dimensions[row[0].row].height = 30
        for cell in row:
            cell.alignment = openpyxl.styles.Alignment(vertical='top', wrap_text=True)

FACTIONS_CN = {
    'Humans': '人类',
    'Monsters': '魔物',
    'Familiars': '灵宠',
}

SUBCLASSES_CN = {
    'Samurai': '武士',
    'Knight': '骑士',
    'Warlock': '术士',
    'Ranger': '射手',
    'Assassin': '刺客',
    'Swamp': '沼泽',
    'Undead': '亡灵',
    'Void': '虚空',
    'Warhound': '战犬',
    'Feline': '灵猫',
    'Wilderness': '山野',
    'Clockwork': '机巧',
    'Abyssal': '深海',
    'Monk': '武僧',
    'Alchemist': '炼金',
    'Inferno': '炼狱',
    'Dragonkin': '龙裔',
    'Spirits': '仙灵',
}


def classify_sprites(files, name_en, folder=None):
    """Classify sprite sheet PNGs into animation functional groups."""
    groups = {
        'idle': [],
        'attack': [],
        'move': [],
        'hit': [],
        'death': [],
        'special': [],
    }

    for f in sorted(files, key=lambda p: p.as_posix()):
        relative = f.relative_to(folder) if folder else Path(f.name)
        stem = relative.parts[0] if len(relative.parts) > 1 else f.stem
        name = relative.as_posix()
        key = stem.casefold()
        if 'idle' in key:
            groups['idle'].append(name)
        elif key.startswith('attack'):
            groups['attack'].append(name)
        elif key in ('run', 'walk', 'move', 'runfast') or any(
            key.startswith(f'{move}_part') for move in ('run', 'walk', 'move', 'runfast')
        ):
            groups['move'].append(name)
        elif key.startswith('hit'):
            groups['hit'].append(name)
        elif key == 'death' or key.startswith('death_part'):
            groups['death'].append(name)
        else:
            # Jump, Fall, Dash, Crouch, Roll, Slide, VFX, Familiar actions (Bark, Laying, Licking, etc.)
            groups['special'].append(name)

    return {k: ', '.join(v) for k, v in groups.items()}


def get_subclass_code(cell_val):
    """Extract standard subclass English code from cell value like 'Samurai 武士' or '武士 (Samurai)'."""
    if not cell_val:
        return ''
    val = str(cell_val).strip()
    match = re.search(r'\(([^)]+)\)', val)
    if match:
        return match.group(1).strip().casefold()
    return val.split()[0].casefold()


def matches_unit(row_path, row_name, row_faction, row_subclass, faction, subclass, name_en):
    """An English name may belong to several factions; the path is authoritative."""
    path = str(row_path or '').strip().strip('/')
    if path:
        return path.casefold() == f'{faction}/{subclass}/{name_en}'.casefold()
    return (str(row_name or '').strip().casefold() == name_en.casefold()
            and get_subclass_code(row_faction) == faction.casefold()
            and get_subclass_code(row_subclass) == subclass.casefold())


def sync_single_workbook(excel_path, folder, faction, subclass, name_en, name_cn,
                         skill='', action_plan='', mechanic=''):
    if not is_active_role(f'{faction}/{subclass}/{name_en}'):
        raise ValueError('Retired category: preserve historical workbook rows without republishing')
    if not excel_path.is_file():
        raise FileNotFoundError(f'Workbook does not exist: {excel_path}')

    files = sorted((p for p in folder.rglob('*.png') if p.is_file()),
                   key=lambda p: p.relative_to(folder).as_posix())
    if not files:
        raise ValueError(f'No PNG sprite files found in unit folder: {folder}')

    wb = openpyxl.load_workbook(excel_path)
    detail = wb['sprite list']
    overview = wb['架构统计 (Overview)']

    # Format faction and subclass labels for Sheet 1 & Sheet 2
    f_cn = FACTIONS_CN.get(faction, faction)
    s_cn = SUBCLASSES_CN.get(subclass, subclass)

    detail_faction = f'{f_cn} ({faction})'
    detail_subclass = f'{s_cn} ({subclass})'
    overview_faction = f'{faction} {f_cn}'
    overview_subclass = f'{subclass} {s_cn}'

    # 1. Update or append row in Sheet 1: 'sprite list'
    target_row = None
    max_id = 0
    for r in range(2, detail.max_row + 1):
        cell_id = detail.cell(r, 1).value
        cell_name = detail.cell(r, 5).value
        if isinstance(cell_id, int):
            max_id = max(max_id, cell_id)
        if matches_unit(detail.cell(r, 6).value, cell_name, detail.cell(r, 2).value,
                        detail.cell(r, 3).value, faction, subclass, name_en):
            target_row = r

    is_new = False
    if target_row is None:
        is_new = True
        target_row = detail.max_row + 1
        detail.cell(target_row, 1, max_id + 1)

    groups = classify_sprites(files, name_en, folder)
    all_sprites = ', '.join(f.relative_to(folder).as_posix() for f in files)

    try:
        rel_path = folder.relative_to(PROJECT / 'assets' / 'sprites').as_posix()
    except ValueError:
        rel_path = f'{faction}/{subclass}/{name_en}'

    # Write core metadata
    detail.cell(target_row, 2, detail_faction)
    detail.cell(target_row, 3, detail_subclass)
    detail.cell(target_row, 4, name_cn)
    detail.cell(target_row, 5, name_en)
    detail.cell(target_row, 6, rel_path)

    # Preserve or update design text
    if skill:
        detail.cell(target_row, 7, skill)
    if action_plan:
        detail.cell(target_row, 8, action_plan)
    if mechanic:
        detail.cell(target_row, 16, mechanic)

    # Organized workbooks list action names; legacy workbooks keep file lists.
    compact = detail.cell(1, 9).value == '待机动作'
    catalog_path = PROJECT / 'assets/animations/characters/gallery_catalog.json'
    roles = json.loads(catalog_path.read_text())['roles'] if catalog_path.is_file() else []
    role_id = f'{faction}/{subclass}/{name_en}'
    role = next((v for v in roles if v['id'] == role_id), None)
    if compact:
        action_groups = {key: [] for key in groups}
        for action in role['animations'] if role else []:
            name = action['name']
            key = name.casefold()
            group = ('idle' if 'idle' in key else 'attack' if key.startswith('attack') else
                     'move' if key in ('run', 'runfast', 'walk', 'move', 'float', 'hover', 'fly', 'crawl', 'slither') else
                     'hit' if key.startswith('hit') else 'death' if key.startswith('death') else 'special')
            action_groups[group].append(name)
        action_groups['special'].extend('特效:' + v['id'].rsplit('/', 1)[-1]
                                       for v in roles if v.get('parent_id') == role_id)
        groups = {key: ', '.join(values) or '—' for key, values in action_groups.items()}

    # Write the compatible summary columns.
    detail.cell(target_row, 9, groups['idle'])
    detail.cell(target_row, 10, groups['attack'])
    detail.cell(target_row, 11, groups['move'])
    detail.cell(target_row, 12, groups['hit'])
    detail.cell(target_row, 13, groups['death'])
    detail.cell(target_row, 14, groups['special'])
    detail.cell(target_row, 15, '见「动画明细」；PNG清单见 asset_manifest.json' if compact else all_sprites)

    # Optional audit columns in the reconciled workbook use the full role ID.
    if detail.cell(1, 17).value == 'PNG数量':
        detail.cell(target_row, 17, len(files))
        catalog_path = PROJECT / 'assets/animations/characters/gallery_catalog.json'
        if catalog_path.is_file():
            roles = json.loads(catalog_path.read_text())['roles']
            role_id = f'{faction}/{subclass}/{name_en}'
            role = next((v for v in roles if v['id'] == role_id), None)
            if role:
                detail.cell(target_row, 18, len(role['animations']))
                detail.cell(target_row, 19, sum(v.get('parent_id') == role_id for v in roles))
                detail.cell(target_row, 20, role.get('pixel_density', 1))

    if 'SpriteInventory' in detail.tables:
        detail.tables['SpriteInventory'].ref = f'A1:U{detail.max_row}'
        detail.tables['SpriteInventory'].autoFilter.ref = detail.tables['SpriteInventory'].ref
    # Extend bounded overview formulas when a new character row is appended.
    for row in overview:
        for cell in row:
            if cell.data_type == 'f' and "'sprite list'!" in cell.value:
                cell.value = re.sub(r"('sprite list'!\$[A-Z]+\$2:\$[A-Z]+\$)\d+",
                                    lambda m: m[1] + str(detail.max_row), cell.value)

    # 2. Re-compute Sheet 2: '架构统计 (Overview)'
    groups_by_subclass = {}
    for r in range(2, detail.max_row + 1):
        sub_val = detail.cell(r, 3).value
        en_val = detail.cell(r, 5).value
        cn_val = detail.cell(r, 4).value
        fac_val = detail.cell(r, 2).value
        if sub_val and en_val:
            sub_code = get_subclass_code(sub_val)
            if sub_code not in groups_by_subclass:
                groups_by_subclass[sub_code] = {'faction': fac_val, 'sub_raw': sub_val, 'units': {}}
            groups_by_subclass[sub_code]['units'][str(en_val).strip()] = str(cn_val or '').strip()

    # Map existing overview rows by subclass code
    overview_rows = {}
    for r in range(2, overview.max_row + 1):
        sub_val = overview.cell(r, 2).value
        if sub_val:
            code = get_subclass_code(sub_val)
            overview_rows[code] = r

    # Update existing overview rows
    for code, row_idx in overview_rows.items():
        if code in groups_by_subclass:
            units = sorted(groups_by_subclass[code]['units'].items(), key=lambda x: x[0].casefold())
            if overview.cell(row_idx, 3).data_type != 'f':
                overview.cell(row_idx, 3, len(units))
            overview.cell(row_idx, 4, ', '.join(en for en, _ in units))
            overview.cell(row_idx, 5, ', '.join(cn for _, cn in units))
        else:
            # 0 units
            overview.cell(row_idx, 3, 0)
            overview.cell(row_idx, 4, None)
            overview.cell(row_idx, 5, None)

    # Insert new subclasses before the summary so formulas never include themselves.
    for code, info in groups_by_subclass.items():
        if code not in overview_rows:
            total_row = next((r for r in range(2, overview.max_row + 1)
                              if str(overview.cell(r, 1).value).startswith('合计')), None)
            new_r = total_row or overview.max_row + 1
            if total_row:
                overview.insert_rows(total_row)
            overview_rows[code] = new_r
            overview.cell(new_r, 1, overview_faction if code == subclass.casefold() else str(info['faction']))
            overview.cell(new_r, 2, overview_subclass if code == subclass.casefold() else str(info['sub_raw']))
            units = sorted(info['units'].items(), key=lambda x: x[0].casefold())
            overview.cell(new_r, 3, len(units))
            overview.cell(new_r, 4, ', '.join(en for en, _ in units))
            overview.cell(new_r, 5, ', '.join(cn for _, cn in units))

    for row_idx in overview_rows.values():
        overview.cell(row_idx, 3, f'=COUNTIFS(\'sprite list\'!$B$2:$B${detail.max_row},A{row_idx},\'sprite list\'!$C$2:$C${detail.max_row},B{row_idx})')
        for target, source in ((7, 'Q'), (8, 'R'), (9, 'S')):
            overview.cell(row_idx, target, f'=SUMIFS(\'sprite list\'!${source}$2:${source}${detail.max_row},\'sprite list\'!$B$2:$B${detail.max_row},A{row_idx},\'sprite list\'!$C$2:$C${detail.max_row},B{row_idx})')
    total_row = next((r for r in range(2, overview.max_row + 1)
                      if str(overview.cell(r, 1).value).startswith('合计')), None)
    if total_row:
        for col in ('C', 'G', 'H', 'I'):
            overview[f'{col}{total_row}'] = f'=SUM({col}2:{col}{total_row-1})'
    if 'SpriteOverview' in overview.tables:
        overview.tables['SpriteOverview'].ref = f'A1:I{(total_row - 1) if total_row else overview.max_row}'
        overview.tables['SpriteOverview'].autoFilter.ref = overview.tables['SpriteOverview'].ref

    sync_animation_details(wb, roles)

    # Atomic workbook save
    fd, temp_file = tempfile.mkstemp(suffix='.xlsx', dir=excel_path.parent)
    os.close(fd)
    try:
        wb.save(temp_file)
        os.replace(temp_file, excel_path)
    finally:
        if os.path.exists(temp_file):
            os.unlink(temp_file)

    status_str = 'Appended new unit' if is_new else 'Updated existing unit'
    print(f'[{status_str}] {name_en} ({name_cn}) -> Row {target_row} in {excel_path.name}')
    print(f'  Slices Registered: {len(files)} files ({all_sprites})')


def register_unit(faction, subclass, name_en, name_cn, folder=None, excel=None,
                  skill='', action_plan='', mechanic=''):
    # Name validation
    if re.search(r'\d', name_en) or not re.fullmatch(r'[A-Z][a-zA-Z]*', name_en):
        raise ValueError(f'Invalid English name: "{name_en}". Must be pure PascalCase with NO digits (e.g. Blademaster)')
    if len(name_cn) > 4 or not re.fullmatch(r'[\u3400-\u9fff]+', name_cn):
        raise ValueError(f'Invalid Chinese name: "{name_cn}". Must contain 1 to 4 Han characters (e.g. 狂战, 憎恶巨怪)')

    # Unit asset folder
    if folder:
        unit_folder = Path(folder).resolve()
    else:
        unit_folder = (PROJECT / 'assets' / 'sprites' / faction / subclass / name_en).resolve()

    if not unit_folder.is_dir():
        raise FileNotFoundError(f'Unit folder not found: {unit_folder}')

    # Target workbooks to synchronize
    workbooks = []
    if excel:
        workbooks.append(Path(excel).resolve())
    else:
        primary_excel = (PROJECT / 'docs' / 'animation' / 'sprite' / 'sprite_list.xlsx').resolve()
        if primary_excel.is_file():
            workbooks.append(primary_excel)

        # Check secondary path in assets/sprites/
        secondary_excel = (PROJECT / 'assets' / 'sprites' / 'sprite list.xlsx').resolve()
        # If secondary exists and is NOT a symlink to primary, update it as well
        if secondary_excel.is_file() and not secondary_excel.is_symlink() and secondary_excel != primary_excel:
            workbooks.append(secondary_excel)

    if not workbooks:
        raise FileNotFoundError('No valid sprite_list.xlsx found in project docs')

    for wb_path in workbooks:
        sync_single_workbook(
            excel_path=wb_path,
            folder=unit_folder,
            faction=faction,
            subclass=subclass,
            name_en=name_en,
            name_cn=name_cn,
            skill=skill,
            action_plan=action_plan,
            mechanic=mechanic,
        )


def inventory_payload(faction, subclass, name_en, name_cn, folder=None):
    """Read final assets for external workbook authoring; never writes Excel."""
    unit = f'{faction}/{subclass}/{name_en}'
    directory = Path(folder).resolve() if folder else PROJECT/'assets/sprites'/unit
    if not directory.is_dir():
        raise FileNotFoundError(directory)
    roles = json.loads((PROJECT/'assets/animations/characters/gallery_catalog.json').read_text())['roles']
    selected = [role for role in roles if role['id'] == unit or role.get('parent_id') == unit]
    parent = next(role for role in selected if role['id'] == unit)
    groups = {key: [] for key in ['idle','attack','move','hit','death','special']}
    for action in parent['animations']:
        name = action['name']; key = name.casefold()
        group = ('idle' if 'idle' in key else 'attack' if key.startswith('attack') else
                 'move' if key in ('run','runfast','walk','move','float','hover','fly','crawl','slither') else
                 'hit' if key.startswith('hit') else 'death' if key.startswith('death') else 'special')
        groups[group].append(name)
    groups['special'].extend('特效:'+r['id'].rsplit('/',1)[-1] for r in selected if r.get('parent_id') == unit)
    return {'unit':unit, 'name_cn':name_cn, 'png_count':sum(1 for p in directory.rglob('*.png')),
            'core_actions':len(parent['animations']), 'effect_count':len(selected)-1,
            'pixel_density':parent.get('pixel_density',1), 'roles':selected,
            'groups':{key:', '.join(values) or '—' for key,values in groups.items()}}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--faction', required=True, help='Faction name (Humans, Monsters, Familiars)')
    p.add_argument('--subclass', required=True, help='Subclass name (Samurai, Knight, Undead, Void, etc.)')
    p.add_argument('--name-en', required=True, help='English unit name in PascalCase without digits (e.g. Abomination)')
    p.add_argument('--name-cn', required=True, help='Chinese unit name up to 4 characters (e.g. 憎恶巨怪)')
    p.add_argument('--folder', type=Path, help='Custom folder path for unit assets')
    p.add_argument('--excel', type=Path, help='Custom path to sprite_list.xlsx')
    p.add_argument('--skill', default='', help='Signature skill name (e.g. 腐肉缝合·血腥肉钩)')
    p.add_argument('--action-plan', default='', help='Action implementation plan')
    p.add_argument('--mechanic', default='', help='Combat mechanic and design notes')
    p.add_argument('--inventory-json', type=Path, help='Read final PNG/catalogue inventory to JSON; do not edit any workbook')

    args = p.parse_args()

    if args.inventory_json:
        payload = inventory_payload(args.faction,args.subclass,args.name_en,args.name_cn,args.folder)
        args.inventory_json.parent.mkdir(parents=True,exist_ok=True)
        args.inventory_json.write_text(json.dumps(payload,ensure_ascii=False,indent=2)+'\n')
        print('Final asset inventory written; workbook unchanged')
        return

    try:
        register_unit(
            faction=args.faction,
            subclass=args.subclass,
            name_en=args.name_en,
            name_cn=args.name_cn,
            folder=args.folder,
            excel=args.excel,
            skill=args.skill,
            action_plan=args.action_plan,
            mechanic=args.mechanic,
        )
    except (ValueError, FileNotFoundError, KeyError) as exc:
        p.error(str(exc))


if __name__ == '__main__':
    main()
