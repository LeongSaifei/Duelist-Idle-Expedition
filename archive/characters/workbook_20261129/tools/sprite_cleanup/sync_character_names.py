"""Generate runtime names from sprite_list.xlsx without editing the workbook.

Run with --check in validation; rerun without it after editing the source table.
Uses only the Python standard library.
"""
import argparse
import io
import json
from pathlib import Path
import re
import zipfile
import xml.etree.ElementTree as ET
from asset_paths import is_active_role

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'docs/animation/sprite/sprite_list.xlsx'
OUTPUT = ROOT / 'scripts/models/character_names.gd'
NS = {'m': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}


def read_names(root=ROOT, workbook=None):
    categories, groups, names = {}, {}, {}
    with zipfile.ZipFile(io.BytesIO(workbook) if workbook is not None else root / SOURCE.relative_to(ROOT)) as book:
        strings = []
        if 'xl/sharedStrings.xml' in book.namelist():
            strings = [''.join(t.text or '' for t in item.findall('.//m:t', NS))
                       for item in ET.fromstring(book.read('xl/sharedStrings.xml')).findall('m:si', NS)]
        for path in book.namelist():
            if not re.fullmatch(r'xl/worksheets/sheet\d+\.xml', path):
                continue
            rows = []
            for row in ET.fromstring(book.read(path)).findall('.//m:sheetData/m:row', NS):
                cells = {}
                for cell in row.findall('m:c', NS):
                    value = cell.find('m:v', NS)
                    text = value.text if value is not None else ''.join(t.text or '' for t in cell.findall('.//m:t', NS))
                    cells[re.sub(r'\d', '', cell.attrib['r'])] = strings[int(text)] if cell.get('t') == 's' else text
                rows.append(cells)
            if not rows or rows[0].get('D') != '弈子中文名' or rows[0].get('F') != '磁盘相对路径':
                continue
            for row in rows[1:]:
                visual = row.get('F', '')
                if not visual:
                    continue
                category, group, english = visual.split('/')
                if not is_active_role(visual):
                    continue
                assert english == row['E'], f'English name/path mismatch: {visual}'
                assert visual not in names, f'Duplicate character: {visual}'
                names[visual] = row['D'].strip()
                for mapping, key, column in [(categories, category, 'B'), (groups, group, 'C')]:
                    match = re.fullmatch(r'(.+?)\s*[（(]([^()（）]+)[）)]', row[column])
                    assert match and match[2] == key, f'Category/path mismatch: {visual}'
                    label = match[1].strip()
                    assert key not in mapping or mapping[key] == label, f'Conflicting category: {key}'
                    mapping[key] = label
    assert names, 'Character sheet not found'
    catalog = json.loads((root / 'assets/animations/characters/gallery_catalog.json').read_text())
    published = {role['id'] for role in catalog['roles'] if not role.get('parent_id')}
    assert published == names.keys(), f'Workbook/catalog mismatch: {published ^ names.keys()}'
    return categories, groups, names


def render(root=ROOT, workbook=None):
    parts = ['extends RefCounted\n## Generated from docs/animation/sprite/sprite_list.xlsx.\n## Regenerate: python3 tools/sprite_cleanup/sync_character_names.py\n']
    for label, values in zip(['CATEGORIES', 'GROUPS', 'NAMES'], read_names(root, workbook)):
        parts.append('const ' + label + ' := ' + json.dumps(values, ensure_ascii=False, indent='\t') + '\n')
    parts.append('''
static func title(id: String) -> String:
	return str(NAMES.get(id, id.get_file()))

static func group_title(id: String) -> String:
	return str(GROUPS.get(id.get_slice("/", 1), id.get_slice("/", 1)))
''')
    return '\n'.join(parts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    content = render()
    if args.check:
        assert OUTPUT.read_text() == content, 'Runtime names differ from sprite_list.xlsx; rerun sync_character_names.py'
    else:
        OUTPUT.write_text(content)
    print('CHARACTER NAMES OK: all published characters and categories match sprite_list.xlsx')


if __name__ == '__main__':
    main()
