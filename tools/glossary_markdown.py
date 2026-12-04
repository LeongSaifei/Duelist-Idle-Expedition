"""Generate the Markdown reference tables from the game's terminology and data."""

import json
import re

from copy_terms import CONSTANT, PUBLIC_TERMS, QUOTED, resolve, resource_icon_filename

DOCUMENT = "docs/development/glossary.md"
REGENERATE = "python3 tools/check_glossary.py --write-docs"
TERM_LABEL = re.compile(r"(?:\*\*([^*\n]+)\*\*|「([^」\n]+)」)[ \t]*<!-- term:([^ \t]+) -->")


def gd_literals(source):
    names = {
        "RESOURCE_ORDER", "JOB_ORDER", "JOB_MATERIALS", "RETIRED_TERMS",
        "TEAM_NAMES", "BOND_TITLES", "BOND_THRESHOLDS", "GROUPS", "NAMES",
    }
    trailing_comma = re.compile(QUOTED + r"|,(?=\s*[\]}])")
    return {
        key: json.loads(trailing_comma.sub(lambda match: "" if match[0] == "," else match[0], value))
        for key, value in CONSTANT.findall(source)
        if key in names
    }


def table(headers, rows):
    return "\n".join(
        "| " + " | ".join(str(cell).replace("|", r"\|") for cell in row) + " |"
        for row in (headers, ["---"] * len(headers), *rows)
    )


def tables(root, terms, read_text=None):
    if read_text is None:
        read_text = lambda path: (root / path).read_text(encoding="utf-8")
    runtime = json.loads(read_text(PUBLIC_TERMS))

    def retired(name):
        return "、".join(f"~~{old}~~" for old, new in runtime["RETIRED_TERMS"].items() if new == name) or "—"

    def bucket(name):
        return ((key.partition("/")[2], value) for key, value in terms.items() if key.startswith(name + "/"))

    source = read_text

    notes = json.loads(source("data/copy/resource_notes.json"))
    resources = dict(bucket("RESOURCES"))
    yield "resources", table(
        ("内部 ID", "正式名", "图标键", "用途", "淘汰词"),
        [(f"`{key}`", f"**{resources[key]}**", f"`{resource_icon_filename(key).removesuffix('.svg')}`",
          resolve(notes[key], terms), retired(resources[key])) for key in runtime["RESOURCE_ORDER"]],
    )

    characters = json.loads(source("data/characters.json"))
    balance = json.loads(source("data/game_balance.json"))
    heroes = {hero["id"]: hero for hero in balance["heroes"]}
    jobs = dict(bucket("JOBS"))
    job_rows = []
    for key in runtime["JOB_ORDER"]:
        material = runtime["JOB_MATERIALS"][key]
        default = heroes[key]["visual_id"]
        pool = [default, *(visual for visual, actor in characters.items() if visual != default and actor.get("job") == key)]
        examples = "、".join(f"**{characters[visual]['name']}**（`{visual}`）" for visual in pool[:3])
        job_rows.append((f"`{key}`", f"**{jobs[key]}**", f"{resources[material]}（`{material}`）",
                         examples, retired(jobs[key])))
    yield "jobs", table(("职业 ID", "正式名", "专属材料", "可招募示例", "淘汰词"), job_rows)

    input_actions = source("scripts/services/input_actions.gd")
    routes = re.search(r"^const PAGE_BY_ACTION := \{(.*?)\}", input_actions, re.M | re.S)[1]
    shortcuts = {page: action for action, page in re.findall(r'&"(nav_\w+)": "(\w+)"', routes)}
    bindings = dict(re.findall(r'&"(nav_\w+)": \[KEY_(\w+)(?:,|\])', input_actions))
    pages = dict(bucket("PAGE_NAMES"))
    if set(shortcuts) != set(pages):
        raise ValueError("快捷键目标与页面目录不一致")
    yield "pages", table(("键名", "统一名称", "默认快捷键", "淘汰词"), [
        (f"`{key}`", f"**{name}**", f"`{bindings[shortcuts[key]]}`", retired(name))
        for key, name in pages.items()
    ])

    yield "halls", table(("厅堂 ID", "统一名称", "淘汰词"), [
        (f"`{key}`", f"**{name}**", retired(name))
        for key, name in [*bucket("CAMP_HALLS"), ("shop", pages["shop"])]
    ])

    fields = ("party", "party_b")
    teams = runtime["buckets"]["TEAM_NAMES"]
    if len(teams) != len(fields):
        raise ValueError("队伍与存档字段数量不一致")
    yield "teams", table(("队伍下标", "存档字段", "正式名", "淘汰词"), [
        *[(f"`{i}`", f"`{fields[i]}`", f"**{name}**", retired(name)) for i, name in enumerate(teams)],
        ("`-1`（未编入）", "—", f"**{terms['RESERVE_LABEL']}** / **{terms['RESERVE_SEAT']}**", "—"),
    ])

    thresholds = gd_literals(source("scripts/models/neighbors/camp_npcs.gd"))["BOND_THRESHOLDS"]
    titles = runtime["buckets"]["BOND_TITLES"]
    if len(titles) != len(thresholds):
        raise ValueError("情谊称号与等级门槛数量不一致")
    yield "bonds", table(("等级", "门槛", "称号", "淘汰词"), [
        (resolve(f"[[level:{i}]]", terms), thresholds[i], f"**{title}**", retired(title)) for i, title in enumerate(titles)
    ])

    def reference(buckets):
        return table(("术语 ID", "正式名"), [
            (f"`{group}/{key}`", name) for group in buckets for key, name in bucket(group)
        ])

    yield "labels", reference(("TEAM_STATUS", "TALENT_TIERS", "STATS", "VERBS", "FORGE_STATIONS", "SHOP_STATIONS"))
    yield "items", reference(("ITEMS", "INSCRIPTIONS", "OILS", "DOCTRINES", "KEEPSAKES"))
    yield "npc-groups", table(("分组 ID", "统一名称", "淘汰词"), [
        (f"`{key}`", f"**{name}**", retired(name)) for key, name in bucket("NPC_GROUP_NAMES")
    ])
    yield "neighbors", table(("邻里 ID", "姓名", "头衔"), [
        (f"`{key}`", name, terms[f"NPC_TITLES/{key}"]) for key, name in bucket("NPC_NAMES")
    ])
    yield "regions", reference(("REGIONS",))
    yield "occasions", reference(("OCCASIONS",))


def render(root, original, terms, *, write=False, read_text=None):
    updated = original
    errors = []
    for name, body in tables(root, terms, read_text):
        start = f"<!-- glossary:{name}:begin -->"
        end = f"<!-- glossary:{name}:end -->"
        pattern = re.compile(rf"^{re.escape(start)}\n(.*?)^{re.escape(end)}$", re.M | re.S)
        matches = list(pattern.finditer(original))
        if len(matches) != 1 or original.count(start) != 1 or original.count(end) != 1:
            line = original[:original.find(start)].count("\n") + 1 if start in original else 1
            errors.append(f"{DOCUMENT}:{line}: 术语表 {name} 缺少唯一的起止标记")
            continue
        match = matches[0]
        expected = "\n" + body + "\n\n"
        if match[1] == expected:
            continue
        if write:
            updated = pattern.sub(lambda _: f"{start}\n{expected}{end}", updated)
        else:
            first_line = original.count("\n", 0, match.start(1)) + 1
            actual = match[1].splitlines()
            wanted = expected.splitlines()
            offset = next((i for i, (old, new) in enumerate(zip(actual, wanted)) if old != new),
                          min(len(actual), len(wanted)))
            errors.append(f"{DOCUMENT}:{first_line + offset}: 术语表 {name} 已过期，请运行 {REGENERATE}")
    return updated, errors


def sync(root, terms, write=False):
    path = root / DOCUMENT
    original = path.read_text(encoding="utf-8")
    updated, errors = render(root, original, terms, write=write)
    if write and not errors and original != updated:
        path.write_text(updated, encoding="utf-8")
    return errors
