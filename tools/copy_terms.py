"""Read the Godot glossary and validate explicit term references in JSON copy."""

import json
import re

GLOSSARY = "scripts/contracts/glossary.gd"
ITEMS = "data/bag_shop.json"
NEIGHBORS = "data/camp_npcs.json"
REFERENCE = re.compile(r"\[\[term:([A-Z_]+(?:/[a-zA-Z0-9_]+)*)\]\]")
ICON_REFERENCE = re.compile(r"\[\[icon:([a-z0-9_]+)\]\]")
QUOTED = r'"(?:[^"\\]|\\.)*"'
CONSTANT = re.compile(
    rf"^const ([A-Z_]+)(?:: [^=]+ =| :=) (\{{[\s\S]*?\n\}}|\[[\s\S]*?\]|{QUOTED})",
    re.M,
)


def read_terms(root, read_text=None):
    if read_text is None:
        read_text = lambda path: (root / path).read_text(encoding="utf-8")
    source = read_text(GLOSSARY)
    entry = source.split("static var _term_sources := {", 1)[1].split("\n}", 1)[0]
    buckets = set(re.findall(r'"([A-Z_]+)":', entry))
    terms = {}
    for match in CONSTANT.finditer(source):
        bucket, literal = match.groups()
        if bucket not in buckets:
            continue
        if literal.startswith("{"):
            pairs = re.findall(rf"({QUOTED})\s*:\s*({QUOTED})", literal)
            terms.update(
                {
                    f"{bucket}/{json.loads(key)}": json.loads(value)
                    for key, value in pairs
                }
            )
        elif literal.startswith("["):
            terms.update(
                {
                    f"{bucket}/{index}": json.loads(value)
                    for index, value in enumerate(re.findall(QUOTED, literal))
                }
            )
        else:
            terms[bucket] = json.loads(literal)
    items = json.loads(read_text(ITEMS))["items"]
    npcs = json.loads(read_text(NEIGHBORS))
    for rows, field, bucket in (
        (items, "name", "ITEMS"),
        (npcs["base"] + npcs["extra"], "name", "NPC_NAMES"),
        (npcs["base"] + npcs["extra"], "title", "NPC_TITLES"),
        (npcs["keepsakes"], "name", "KEEPSAKES"),
    ):
        terms.update({f"{bucket}/{row['id']}": row[field] for row in rows})
    characters = json.loads(read_text("data/characters.json"))
    terms.update({f"CHARACTERS/{key}": row["name"] for key, row in characters.items()})
    occasions = json.loads(read_text("data/occasions.json"))
    terms.update({f"OCCASIONS/{row['id']}": row["name"] for row in occasions})
    # Venue labels point to the same page or hall names used by the game.
    venues = re.search(r"^const CAMP_VENUE_NAMES := \{(.*?)\n\}", source, re.M | re.S)
    if venues:
        entry = rf'"(\w+)": (\w+)\["(\w+)"\](?: \+ ({QUOTED}))?'
        for venue, bucket, key, suffix in re.findall(entry, venues[1]):
            terms[f"CAMP_VENUE_NAMES/{venue}"] = terms[f"{bucket}/{key}"] + (
                json.loads(suffix) if suffix else ""
            )
    return terms


def resolve(text, terms):
    def replace(match):
        if match[1] not in terms:
            raise ValueError(f"未知术语 ID：{match[1]}")
        return terms[match[1]]

    def replace_icon(match):
        key = f"RESOURCES/{match[1]}"
        if key not in terms:
            raise ValueError(f"未知资材图标 ID：{match[1]}")
        return terms[key]

    result = ICON_REFERENCE.sub(replace_icon, REFERENCE.sub(replace, text))
    if "[[icon:" in result:
        raise ValueError("资材图标引用格式应为 [[icon:gold]]")
    if "[[term:" in result:
        raise ValueError("术语引用格式应为 [[term:RESOURCES/gold]]")
    return result


def resource_icon_filename(resource_id):
    return {"gold": "coin", "metals": "metal"}.get(resource_id, resource_id) + ".svg"


# Descriptive fields in authored data consumed by GameplayCatalog._resolve_description_terms().
DESCRIPTION_FIELDS = {
    "data/occasions.json": {},
    "data/bag_shop.json": {
        "items": {"desc", "short", "use_label", "codex_source", "codex_short"},
        "curio_sets": {"text"},
    },
    "data/forge_workshop.json": {
        "inscriptions": {"subtitle", "codex_source", "codex_short"},
        "doctrines": {"subtitle"},
        "oils": {"subtitle", "codex_source", "codex_short"},
    },
    "data/game_balance.json": {
        "achievements": {"desc"},
        "collection_milestones": {"desc"},
        "achievement_stages": {"note"},
        "heroes": {"detail", "role"},
    },
    "data/camp_npcs.json": {
        "base": {"facility_label"},
        "extra": {"facility_label"},
        "keepsakes": {"passive_text", "equip_text"},
    },
}


def supports_copy(file, path):
    if file == "data/occasions.json":
        return len(path) >= 2 and path[1] not in {"id", "art_id", "kind"}
    if file == "data/character_almanac.json":
        return len(path) == 2 and path[1] in {"role", "skill", "advice"}
    return file.startswith("data/copy/") or (
        len(path) == 3
        and isinstance(path[1], int)
        and path[2] in DESCRIPTION_FIELDS.get(file, {}).get(path[0], ())
    )
