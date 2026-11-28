"""Editors for achievements, codex text, glossary terms and shared dialogue."""

import difflib
import json
import re
import subprocess
from pathlib import Path

import people
import workbook

MODULES = ("achievements", "codex", "glossary", "shared_npc")
GLOSSARY = people.GLOSSARY
BALANCE = people.BALANCE
NPC = people.NEIGHBORS
CODEX = "data/copy/codex_ui.json"
ALMANAC = "data/copy/almanac_ui.json"
LABELS = "data/copy/labels/almanac_ui.json"
NAMES = "data/copy/item_names.json"
TERMS = {
    "RESOURCES": "资材",
    "JOBS": "职业",
    "PAGE_SHORT": "页面短称",
    "PAGE_FULL": "页面全称",
    "FACILITY_PLAQUES": "木牌",
    "CAMP_HALLS_FULL": "营地厅堂全称",
    "CAMP_HALLS_SHORT": "营地厅堂短称",
    "CAMP_VENUE_NAMES": "营地场所",
    "FORGE_STATIONS": "锻坊",
    "SHOP_STATIONS": "万屋",
    "TALENT_TIERS": "专精",
    "STATS": "属性",
    "VERBS": "操作",
    "INSCRIPTIONS": "刀铭",
    "OILS": "药油",
    "DOCTRINES": "战策",
    "KEEPSAKES": "信物",
    "NPC_NAMES": "邻里名字",
    "NPC_TITLES": "邻里称号",
    "GAME_TITLE": "通用名称",
    "SETTLEMENT_NAME": "通用名称",
    "CAMPFIRE_NAME": "通用名称",
    "GUILD_NAME": "通用名称",
    "ROSTER_BOOK_NAME": "通用名称",
    "RESERVE_LABEL": "通用名称",
    "RESERVE_SEAT": "通用名称",
    "BOND_LABEL": "情谊",
    "TEAM_NAMES": "队名",
    "BOND_TITLES": "情谊阶位",
    "REGIONS": "远征地域",
    "RETIRED_TERMS": "旧词对应",
}
SHARED = {
    "news_lines": "营地消息",
    "festival_moments": "节庆对白",
    "weather_moments": "天气对白",
    "wake_grumbles": "叫醒回应",
    "charm_profiles": "御守文案",
    "toast_profiles": "围炉煮茶",
    "lesson_profiles": "共用请教",
    "rumor_fallbacks": "传闻",
    "venue_interactions": "场所通用互动",
    "venues": "场所名称",
}
COPY_GROUPS = {"npc_dialogue": "共用对白模板", "npc_interactions": "互动模板"}
QUOTED = r'"(?:[^"\\]|\\.)*"'
SOURCES = (
    GLOSSARY,
    BALANCE,
    NPC,
    CODEX,
    ALMANAC,
    LABELS,
    NAMES,
    "data/bag_shop.json",
    "data/copy/item_descs.json",
    "data/copy/material_descs.json",
    "data/copy/inscription_descs.json",
    "data/copy/oil_descs.json",
    "data/copy/doctrine_descs.json",
    "data/copy/npc_dialogue.json",
    "data/copy/npc_interactions.json",
    "data/expedition/campaign.json",
    people.NAMES,
    people.GALLERY,
    workbook.SOURCE,
)


def term_literals(source):
    for bucket, group in TERMS.items():
        match = re.search(
            rf"^const {bucket}(?:: [^=]+ =| :=) (\{{[\s\S]*?\n\}}|\[[\s\S]*?\]|{QUOTED})",
            source,
            re.M,
        )
        literal = match[1]
        offset = match.start(1)
        if literal.startswith("{"):
            tokens = [
                (json.loads(x[1]), x, 2)
                for x in re.finditer(rf"({QUOTED})\s*:\s*({QUOTED})", literal)
            ]
        elif literal.startswith("["):
            tokens = [
                (str(i), x, 0) for i, x in enumerate(re.finditer(QUOTED, literal))
            ]
        else:
            tokens = [("", re.match(QUOTED, literal), 0)]
        for key, token, index in tokens:
            start, end = token.span(index)
            yield (
                bucket,
                key,
                group,
                json.loads(token[index]),
                (offset + start, offset + end),
            )


def records(store, raw):
    from catalog import walk

    doc = {f: json.loads(v) for f, v in raw.items() if f.endswith(".json")}
    glossary = raw[GLOSSARY].decode()
    terms = {
        (cat, key): (value, span)
        for cat, key, _, value, span in term_literals(glossary)
    }
    versions = {}

    def record(module, key, title, group, fields, *, note="", runtime="", extra=()):
        files = tuple(dict.fromkeys([*(f for f, _ in fields.values()), *extra]))
        if files not in versions:
            versions[files] = store.revision({f: raw[f] for f in files})
        values = {
            label: (
                terms[tuple(path)][0] if f == GLOSSARY else people.get(doc[f], path)
            )
            for label, (f, path) in fields.items()
        }
        return dict(
            module=module,
            key=key,
            title=title,
            group=group,
            value=values,
            files=files,
            revision=versions[files],
            fields=fields,
            note=note,
            runtime=runtime,
        )

    data = doc[BALANCE]
    stage_names = {r["id"]: r["name"] for r in data["achievement_stages"]}
    for i, row in enumerate(data["achievements"]):
        fields = {
            label: (BALANCE, ("achievements", i, k))
            for k, label in (
                ("name", "名称"),
                ("desc", "说明"),
                ("goal", "目标"),
                ("stage", "分组"),
            )
        }
        if "hidden" in row:
            fields["隐藏"] = (BALANCE, ("achievements", i, "hidden"))
        fields.update(
            {
                f"奖励 · {terms['RESOURCES', k][0]}": (
                    BALANCE,
                    ("achievements", i, "reward", k),
                )
                for k in row["reward"]
            }
        )
        yield record(
            "achievements",
            row["id"],
            row["name"],
            stage_names[row["stage"]],
            fields,
            note="条件：" + row.get("kind", row.get("test", "")),
            runtime="achievement",
        )
    for i, row in enumerate(data["achievement_stages"]):
        fields = {
            label: (BALANCE, ("achievement_stages", i, k))
            for k, label in (("name", "名称"), ("note", "说明"))
        }
        yield record(
            "achievements",
            f"group:{row['id']}",
            row["name"],
            "分组说明",
            fields,
            runtime="achievement_group",
        )

    for bucket, key, group, title, _ in term_literals(glossary):
        # The campaign has its own name field for the same region index.
        extra = {
            "REGIONS": ("data/expedition/campaign.json",),
            "JOBS": (BALANCE, people.GALLERY, people.NAMES, workbook.SOURCE),
        }.get(bucket, ())
        yield record(
            "glossary",
            f"{bucket}/{key}".rstrip("/"),
            title,
            group,
            {"词条": (GLOSSARY, (bucket, key))},
            extra=extra,
            runtime="glossary",
        )

    for group, label in SHARED.items():
        for parts, line in walk(doc[NPC][group]):
            if group == "venue_interactions" and "_default" not in parts:
                continue
            path = (group, *parts)
            yield record(
                "shared_npc",
                "/".join(map(str, path)),
                line,
                label,
                {"文字": (NPC, path)},
                runtime="npc",
            )
    for name, label in COPY_GROUPS.items():
        file = f"data/copy/{name}.json"
        for key, line in doc[file].items():
            yield record(
                "shared_npc", key, line, label, {"文字": (file, (key,))}, runtime=name
            )

    for i, item in enumerate(doc["data/bag_shop.json"]["items"]):
        key = item["id"]
        yield record(
            "codex",
            key,
            doc[NAMES][key],
            "物品卷",
            {
                "来源": ("data/bag_shop.json", ("items", i, "codex_source")),
                "短说明": ("data/bag_shop.json", ("items", i, "codex_short")),
                "详情": ("data/copy/item_descs.json", (key,)),
            },
            runtime="item",
            extra=(NAMES,),
        )
    for key in (
        m.removeprefix("codex_item_catalog.catalog.").removesuffix(".short")
        for m in doc[CODEX]
        if m.startswith("codex_item_catalog.catalog.") and m.endswith(".short")
    ):
        if key.startswith("ins_"):
            bucket, file, term = "INSCRIPTIONS", "inscription_descs", key[4:]
        elif key.startswith("oil_"):
            bucket, file, term = "OILS", "oil_descs", key[4:]
        elif key.startswith("doc_"):
            bucket, file, term = "DOCTRINES", "doctrine_descs", key[4:]
        else:
            bucket, file, term = "RESOURCES", "material_descs", key
        glossary_key = "metals" if term == "metal" else term
        desc = f"data/copy/{file}.json"
        if (bucket, glossary_key) not in terms or term not in doc[desc]:
            continue
        p = f"codex_item_catalog.catalog.{key}"
        yield record(
            "codex",
            key,
            terms[bucket, glossary_key][0],
            "物品卷",
            {
                "来源": (CODEX, (p + ".source",)),
                "短说明": (CODEX, (p + ".short",)),
                "详情": (desc, (term,)),
            },
            runtime="item",
            extra=(GLOSSARY,),
        )
    for k, name in doc[CODEX].items():
        if k.startswith("codex.milestones.") and k.endswith(".name"):
            p = k.removesuffix(".name")
            yield record(
                "codex",
                p.rsplit(".", 1)[-1],
                name,
                "收集里程碑",
                {"名称": (CODEX, (k,)), "说明": (CODEX, (p + ".desc",))},
                runtime="milestone",
            )
    yield from almanac_rows(record, doc)


def almanac_rows(record, doc):
    text = doc[ALMANAC]
    groups = {
        "phenomena": "历书卷 · 天象",
        "occasions": "历书卷 · 节庆",
        "spells": "历书卷 · 季候",
        "terms": "历书卷 · 节气",
    }
    for category in ("phenomena", "occasions"):
        table = f"camp_calendar_model.{category}_catalog"
        for i, row in enumerate(doc[LABELS][table]):
            key = row["id"]
            fields = {
                "名称": (LABELS, (table, i, "name")),
                "提示": (LABELS, (table, i, "hint")),
            }
            if category == "phenomena":
                prefix = f"codex_almanac_catalog.phenomena_meta.{key}"
                fields.update(
                    {
                        label: (ALMANAC, (f"{prefix}.{k}",))
                        for k, label in (
                            ("season_text", "季节"),
                            ("window_text", "出现时段"),
                            ("trigger", "出现条件"),
                            ("blessing_title", "祝福名称"),
                            ("blessing_short", "祝福说明"),
                        )
                    }
                )
            else:
                table_name = (
                    "festivals" if row["kind"] == "festival" else "special_events"
                )
                prefix = f"camp_calendar_model.{table_name}.{key}"
                fields.update(
                    {
                        label: (ALMANAC, (f"{prefix}.{k}",))
                        for k, label in (
                            ("name", "营地名称"),
                            ("short", "营地短称"),
                            ("desc", "详情"),
                        )
                    }
                )
            yield record(
                "codex",
                f"{category}:{key}",
                row["name"],
                groups[category],
                fields,
                runtime="almanac",
            )
    pattern = r"camp_calendar_model\.solar_terms\.name(?:_(\d+))?"
    for k, name in text.items():
        match = re.fullmatch(pattern, k)
        if match:
            suffix = "_" + match[1] if match[1] else ""
            fields = {
                label: (ALMANAC, (f"camp_calendar_model.solar_terms.{field}{suffix}",))
                for field, label in (
                    ("hint", "提示"),
                    ("phenology", "物候"),
                    ("custom", "习俗"),
                )
                if f"camp_calendar_model.solar_terms.{field}{suffix}" in text
            }
            yield record(
                "codex",
                f"terms:{int(match[1] or 1) - 1}",
                name,
                groups["terms"],
                fields,
                note="节气名称用于已有存档的发现记录。",
                runtime="almanac",
            )
    for k, name in text.items():
        match = re.fullmatch(r"codex_almanac_catalog\.fallback_spells\.(\w+)\.name", k)
        if match:
            prefix = k.removesuffix(".name")
            fields = {
                label: (ALMANAC, (f"{prefix}.{field}",))
                for field, label in (
                    ("name", "名称"),
                    ("short", "短称"),
                    ("desc", "详情"),
                )
            }
            for j, phase in enumerate(
                key
                for key in text
                if re.fullmatch(re.escape(prefix) + r"(?:_\d+)?", key)
            ):
                fields[f"天气阶段 {j + 1}"] = (ALMANAC, (phase,))
            yield record(
                "codex",
                f"spells:{match[1]}",
                name,
                groups["spells"],
                fields,
                runtime="almanac",
            )


def index(store):
    return list(records(store, store.read(SOURCES)))


def prepare(store, req):
    from catalog import Conflict
    from copy_terms import supports_copy

    all_raw = store.read(SOURCES)
    row = next(
        (
            r
            for r in records(store, all_raw)
            if (r["module"], r["key"]) == (req["module"], req["key"])
        ),
        None,
    )
    if row is None:
        raise ValueError("未知条目")
    raw = {f: all_raw[f] for f in row["files"]}
    if row["revision"] != req["revision"]:
        raise Conflict("源文件已变更，请重新载入条目。")
    values = req["value"]
    if values.keys() != row["fields"].keys():
        raise ValueError("条目字段无效")
    data = {f: json.loads(v) for f, v in raw.items() if f.endswith(".json")}
    source = raw.get(GLOSSARY, b"").decode()
    rename = None
    for label, (file, path) in row["fields"].items():
        old, new = row["value"][label], values[label]
        if type(old) is bool and type(new) is not bool:
            raise ValueError("请选择可见性")
        if type(old) is int:
            if (
                type(new) is not int
                or not (1 if label == "目标" else 0) <= new <= 2147483647
            ):
                raise ValueError(f"{label}须为有效整数")
            if label == "分组" and new not in {
                r["id"] for r in data[BALANCE]["achievement_stages"]
            }:
                raise ValueError("请选择现有功绩分组")
        if old == new:
            continue
        if isinstance(old, str):
            # Almanac sections may use an intentionally empty description.
            if new != "" or row["runtime"] != "almanac":
                people.checked_text(
                    store, new, old, allow_terms=supports_copy(file, path)
                )
            elif not store.same_format(old, new):
                raise ValueError("请保留原句中的格式参数")
        if file == GLOSSARY:
            bucket, key = path
            if (
                any(c in new for c in "%{}[]")
                or len(new) > 40
                or new != new.strip()
                or any(c in new for c in '\r\n"\\')
            ):
                raise ValueError("请输入单行术语")
            if bucket in ("NPC_TITLES", "KEEPSAKES") and len(new) != 4:
                raise ValueError("称号和信物名称须为四字")
            entries = list(term_literals(source))
            if bucket in ("NPC_NAMES", "KEEPSAKES", "REGIONS") and any(
                b == bucket and k != key and v == new for b, k, _, v, _ in entries
            ):
                raise ValueError("同类正式名须唯一")
            start, end = next(
                span for b, k, _, _, span in entries if (b, k) == tuple(path)
            )
            source = source[:start] + json.dumps(new, ensure_ascii=False) + source[end:]
            if bucket == "JOBS":
                visual = next(
                    h["visual_id"] for h in data[BALANCE]["heroes"] if h["id"] == key
                )
                rename = (visual, old, new)
            if bucket == "REGIONS":
                data["data/expedition/campaign.json"]["regions"][int(key)]["name"] = new
        else:
            people.get(data[file], path[:-1])[path[-1]] = new

    _, changes, _ = store.diff({f: raw[f] for f in data}, data)
    if GLOSSARY in raw and source != raw[GLOSSARY].decode():
        changes[GLOSSARY] = source
    diff = make_diff(raw, changes)
    if rename:
        name_changes, name_diff = rename_actor(store, raw, *rename)
        changes.update(name_changes)
        diff += name_diff
    return raw, changes, diff


def replace_term(source, bucket, key, new):
    start, end = next(
        span for b, k, _, _, span in term_literals(source) if (b, k) == (bucket, key)
    )
    return source[:start] + json.dumps(new, ensure_ascii=False) + source[end:]


def rename_actor(store, raw, key, old, new):
    try:
        updated, generated = workbook.rename(store.root, raw[workbook.SOURCE], key, new)
    except (AssertionError, workbook.zipfile.BadZipFile, workbook.ET.ParseError) as exc:
        raise ValueError(f"无法同步角色工作簿：{exc}") from exc
    changes = {workbook.SOURCE: updated, people.NAMES: generated}
    diff = f"{workbook.SOURCE} · {key}\n- {old}\n+ {new}\n"
    return changes, diff + make_diff(raw, {people.NAMES: generated})


def make_diff(raw, changes):
    return "".join(
        line
        for file, new in changes.items()
        for line in difflib.unified_diff(
            raw[file].decode().splitlines(keepends=True),
            new.splitlines(keepends=True),
            file,
            file,
        )
    )


def verify(store, module, key):
    import tempfile

    row = next(
        (r for r in index(store) if (r["module"], r["key"]) == (module, key)), None
    )
    if row is None:
        raise ValueError("未知条目")
    with tempfile.TemporaryDirectory(prefix="expedition-editorial-") as folder:
        path = Path(folder) / "entry.json"
        path.write_text(json.dumps(row, ensure_ascii=False), encoding="utf-8")
        proc = subprocess.run(
            [
                people.engine_path(),
                "--headless",
                "--path",
                str(store.root),
                "--script",
                "res://tools/content_editor/verify_editorial.gd",
                "--",
                str(path),
            ],
            capture_output=True,
            text=True,
            timeout=60,
        )
    if (
        proc.returncode
        or "SCRIPT ERROR" in proc.stderr
        or "ENTRY_VERIFIED" not in proc.stdout
    ):
        raise ValueError((proc.stdout + "\n" + proc.stderr)[-2600:])
    return "Godot 已核对当前条目的登记和读取结果。"
