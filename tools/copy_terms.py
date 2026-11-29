"""Read the Godot glossary and validate explicit term references in JSON copy."""

import json
import re

PUBLIC_TERMS = "data/terms.json"
ACHIEVEMENT_NAME_LIMIT = 7
ITEMS = "data/bag_shop.json"
NEIGHBORS = "data/camp_npcs.json"
REFERENCE = re.compile(r"\[\[term:([A-Z_]+(?:/[a-zA-Z0-9_]+)*)\]\]")
ICON_REFERENCE = re.compile(r"\[\[icon:([a-z0-9_]+(?:/[a-z0-9_]+)*(?::[a-z0-9_]+)?)(?:\|([^\[\]\r\n]+))?\]\]")
LEVEL_REFERENCE = re.compile(r"\[\[level:(\d+|%d|\{[a-z_]+\})\]\]")
QUOTED = r'"(?:[^"\\]|\\.)*"'
CONSTANT = re.compile(
    rf"^const ([A-Z_]+)(?:: [^=]+ =| :=) (\{{[\s\S]*?\n\}}|\[[\s\S]*?\]|{QUOTED})",
    re.M,
)


def is_achievement_name(value):
    return (
        isinstance(value, str)
        and 1 <= len(value) <= ACHIEVEMENT_NAME_LIMIT
        and value == value.strip()
        and value.isprintable()
    )


def read_terms(root, read_text=None):
    if read_text is None:
        read_text = lambda path: (root / path).read_text(encoding="utf-8")
    definition = json.loads(read_text(PUBLIC_TERMS))
    terms = {}
    for bucket, group in definition["buckets"].items():
        if isinstance(group, str):
            terms[bucket] = group
        else:
            values = group.items() if isinstance(group, dict) else enumerate(group)
            terms.update({f"{bucket}/{key}": name for key, name in values})
    items = json.loads(read_text(ITEMS))["items"]
    npcs = json.loads(read_text(NEIGHBORS))
    for rows, field, bucket in (
        (items, "name", "ITEMS"),
        (npcs["neighbors"], "name", "NPC_NAMES"),
        (npcs["neighbors"], "title", "NPC_TITLES"),
        (npcs["keepsakes"], "name", "KEEPSAKES"),
    ):
        terms.update({f"{bucket}/{row['id']}": row[field] for row in rows})
    characters = json.loads(read_text("data/characters.json"))
    terms.update({f"CHARACTERS/{key}": row["name"] for key, row in characters.items()})
    occasions = json.loads(read_text("data/occasions.json"))
    terms.update({f"OCCASIONS/{row['id']}": row["name"] for row in occasions})
    forge = json.loads(read_text("data/forge_workshop.json"))
    for bucket in ("INSCRIPTIONS", "DOCTRINES", "OILS"):
        terms.update({f"{bucket}/{row['id']}": row["name"] for row in forge[bucket.lower()]})
    regions = json.loads(read_text("data/expedition/campaign.json"))["regions"]
    terms.update({f"REGIONS/{i}": row["name"] for i, row in enumerate(regions)})
    for venue, (bucket, key, suffix) in definition["CAMP_VENUE_NAMES"].items():
        terms[f"CAMP_VENUE_NAMES/{venue}"] = terms[f"{bucket}/{key}"] + suffix
    icon_directory = json.loads(read_text("assets/icons/_generated/directory.json"))
    terms.update({f"@icon/{id}": True for id, row in icon_directory.items() if row.get("sizes")})
    return terms


def resolve(text, terms):
    def replace(match):
        if match[1] not in terms:
            raise ValueError(f"未知术语 ID：{match[1]}")
        return terms[match[1]]

    def replace_icon(match):
        icon_id, alt = match.groups()
        key = f"RESOURCES/{icon_id.removeprefix('resources/')}"
        if key in terms and ("/" not in icon_id or icon_id.startswith("resources/")):
            return alt or terms[key]
        if not terms.get(f"@icon/{icon_id}"):
            raise ValueError(f"未知或未登记尺寸的图标 ID：{icon_id}")
        if not alt or not alt.strip():
            raise ValueError(f"图标 {icon_id} 需要提供替代文字")
        return alt

    result = ICON_REFERENCE.sub(replace_icon, REFERENCE.sub(replace, text))
    if "[[icon:" in result:
        raise ValueError("图标引用格式应为 [[icon:gold]] 或 [[icon:controls/search|查找]]")
    if "[[term:" in result:
        raise ValueError("术语引用格式应为 [[term:RESOURCES/gold]]")
    result = LEVEL_REFERENCE.sub(lambda match: "Lv\u2004" + match[1], result)
    if "[[level:" in result:
        raise ValueError("等级引用格式应为 [[level:5]]、[[level:%d]] 或 [[level:{level}]]")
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
        "inscriptions": {"desc", "subtitle", "codex_source", "codex_short"},
        "doctrines": {"desc", "subtitle"},
        "oils": {"desc", "subtitle", "codex_source", "codex_short"},
    },
    "data/game_balance.json": {
        "achievements": {"desc"},
        "collection_milestones": {"desc"},
        "achievement_stages": {"note"},
        "heroes": {"role"},
    },
    "data/camp_npcs.json": {
        "neighbors": {"facility_label"},
        "keepsakes": {"passive_text", "equip_text"},
    },
}


def supports_copy(file, path):
    if file == "data/occasions.json":
        return len(path) >= 2 and path[1] not in {"id", "art_id", "kind", "name", "short"}
    if file == "data/camp_npcs.json" and len(path) >= 3 and isinstance(path[1], int):
        if path[0] == "neighbors":
            return path[2] in {
                "facility_label", "clue", "bio", "personality", "bond_note", "habit", "gift_reply",
                "wish_reply", "greetings", "bond_lines", "moments", "play", "favor",
                "venue_acts", "lesson",
            } or (len(path) == 5 and path[2] == "routine" and path[4] == "activity")
        if path[0] == "social_pairs":
            return path[2] not in {"id", "a", "b"}
    return file.startswith("data/copy/") or (
        len(path) == 3
        and isinstance(path[1], int)
        and path[2] in DESCRIPTION_FIELDS.get(file, {}).get(path[0], ())
    )
