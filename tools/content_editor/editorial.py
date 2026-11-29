"""Editors for achievements, codex text, glossary terms and shared dialogue."""

import difflib
import json
import re
import subprocess
from pathlib import Path

import people

MODULES = ("achievements", "codex", "glossary", "shared_npc", "occasions")
GLOSSARY = people.GLOSSARY
BALANCE = people.BALANCE
NPC = people.NEIGHBORS
CODEX = "data/copy/codex_ui.json"
ALMANAC = "data/copy/almanac_ui.json"
LABELS = "data/copy/labels/almanac_ui.json"
OCCASIONS = "data/occasions.json"
FORGE = "data/forge_workshop.json"
TERMS = {
    "RESOURCES": "资材",
    "JOBS": "职业",
    "PAGE_NAMES": "页面与建筑",
    "CAMP_HALLS": "室内厅堂",
    "EQUIPMENT_NAME": "通用名称",
    "FORGE_STATIONS": "锻造坊工位",
    "SHOP_STATIONS": "商铺工位",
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
    "weather_moments": "天气对白",
    "wake_grumbles": "叫醒回应",
    "charm_profiles": "御守文案",
    "toast_profiles": "围炉煮茶",
    "lesson_profiles": "共用请教",
    "rumor_fallbacks": "传闻",
    "venue_interactions": "场所通用互动",
    "venues": "场所互动",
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
    OCCASIONS,
    FORGE,
    "data/bag_shop.json",
    "data/copy/material_descs.json",
    "data/copy/inscription_descs.json",
    "data/copy/oil_descs.json",
    "data/copy/doctrine_descs.json",
    "data/copy/npc_dialogue.json",
    "data/copy/npc_interactions.json",
    "data/expedition/campaign.json",
    people.NAMES,
    people.GALLERY,
)


def term_literals(source):
    for bucket, group in TERMS.items():
        match = re.search(
            rf"^const {bucket}(?:: [^=]+ =| :=) (\{{[\s\S]*?\n\}}|\[[\s\S]*?\]|{QUOTED})",
            source,
            re.M,
        )
        if not match:
            continue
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


def leaves(value, path=()):
    if isinstance(value, dict):
        for key, child in value.items():
            yield from leaves(child, (*path, key))
    elif isinstance(value, list):
        for index, child in enumerate(value):
            yield from leaves(child, (*path, index))
    else:
        yield path, value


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
            "JOBS": (BALANCE, people.GALLERY, people.NAMES),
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

    for table in ("base", "extra", "keepsakes"):
        for i, row in enumerate(doc[NPC][table]):
            fields = (("KEEPSAKES", "name"),) if table == "keepsakes" else (
                ("NPC_NAMES", "name"), ("NPC_TITLES", "title"),
            )
            for bucket, field in fields:
                yield record(
                    "glossary", f"{bucket}/{row['id']}", row[field], TERMS[bucket],
                    {"词条": (NPC, (table, i, field))},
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
    for table, prefix, bucket, file in (
        ("inscriptions", "ins_", "INSCRIPTIONS", "inscription_descs"),
        ("oils", "oil_", "OILS", "oil_descs"),
    ):
        for i, row in enumerate(doc[FORGE][table]):
            key = row["id"]
            yield record(
                "codex", prefix + key, terms[bucket, key][0], "物品卷",
                {"来源": (FORGE, (table, i, "codex_source")),
                 "短说明": (FORGE, (table, i, "codex_short")),
                 "详情": (f"data/copy/{file}.json", (key,))},
                runtime="item", extra=(GLOSSARY,),
            )
    for i, row in enumerate(data["collection_milestones"]):
        fields = {
            "名称": (BALANCE, ("collection_milestones", i, "name")),
            "说明": (BALANCE, ("collection_milestones", i, "desc")),
            "目标": (BALANCE, ("collection_milestones", i, "goal")),
            **{
                f"奖励 / {terms['RESOURCES', k][0]}": (BALANCE, ("collection_milestones", i, "reward", k))
                for k in row["reward"]
            },
        }
        yield record("achievements", row["id"], row["name"], "收集进度奖励", fields, runtime="milestone",
                     note="条件 " + row["kind"])
    yield from almanac_rows(record, doc)


def almanac_rows(record, doc):
    text = doc[ALMANAC]
    groups = {
        "phenomena": "历书卷 · 天象",
        "occasions": "历书卷 · 节庆",
        "spells": "历书卷 · 季候",
        "terms": "历书卷 · 节气",
    }
    for i, row in enumerate(doc[LABELS]["camp_calendar_model.phenomena_catalog"]):
        key = row["id"]
        prefix = f"codex_almanac_catalog.phenomena_meta.{key}"
        fields = {
            "名称": (LABELS, ("camp_calendar_model.phenomena_catalog", i, "name")),
            "提示": (LABELS, ("camp_calendar_model.phenomena_catalog", i, "hint")),
            **{
                label: (ALMANAC, (f"{prefix}.{k}",))
                for k, label in (
                    ("season_text", "季节"), ("window_text", "出现时段"),
                    ("trigger", "出现条件"), ("blessing_title", "祝福名称"),
                    ("blessing_short", "祝福说明"),
                )
            },
        }
        yield record("codex", f"phenomena:{key}", row["name"], groups["phenomena"], fields, runtime="almanac")

    for i, row in enumerate(doc[OCCASIONS]):
        key = row["id"]
        fields = {
            label: (OCCASIONS, (i, field))
            for label, field in (
                ("名称", "name"), ("短称", "short"), ("描述", "desc"),
                ("线索", "hint"), ("游戏内季节", "season"), ("游戏内日期", "day")
            ) if field in row
        }
        for field, label in (("blessing", "祝福"), ("ritual", "仪式"), ("dialogue", "对白"), ("real_dates", "现实日期")):
            for path, value in leaves(row.get(field, {})):
                if isinstance(value, (str, int, float)) and not isinstance(value, bool) and path != ("ema_variant",):
                    fields[label + " / " + " / ".join(str(p) for p in path)] = (OCCASIONS, (i, field, *path))
        group = "节庆" if row["kind"] == "festival" else "营地事件"
        yield record("occasions", key, row["name"], group, fields, runtime="occasion")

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


def create_achievement(store, req):
    from catalog import Conflict

    raw = store.read([BALANCE])
    if store.revision(raw) != req["revision"]:
        raise Conflict("功绩目录已变更，请重新载入。")
    data = json.loads(raw[BALANCE])
    key, form = req["key"], req["value"]
    if not re.fullmatch(r"[a-z][a-z0-9_]{1,63}", key) or any(row["id"] == key for row in data["achievements"] + data["collection_milestones"]):
        raise ValueError("功绩需要唯一的小写 ID。")
    kind = form.get("kind")
    if not kind or kind not in {row.get("kind") for row in data["achievements"]}:
        raise ValueError("请选择已有条件，或在任务书交给 AI 接入新条件。")
    goal, stage = form.get("goal"), form.get("stage")
    if type(goal) is not int or not 1 <= goal <= 2147483647:
        raise ValueError("功绩目标须为正整数。")
    if type(stage) is not int or stage not in {row["id"] for row in data["achievement_stages"]}:
        raise ValueError("请选择现有功绩分组。")
    reward = {k: form.get(k, 0) for k in ("gold", "wood", "metals")}
    if not all(type(v) is int and 0 <= v <= 2147483647 for v in reward.values()):
        raise ValueError("功绩奖励须为非负整数。")
    data["achievements"].append(dict(
        id=key, name=store.text(form.get("name", "")),
        desc=store.text(form.get("desc", ""), allow_terms=True),
        kind=kind, goal=goal, stage=stage, reward={k: v for k, v in reward.items() if v},
    ))
    return store.diff(raw, {BALANCE: data})


def prepare(store, req):
    from catalog import Conflict
    from copy_terms import supports_copy

    if req["module"] == "achievements" and req.get("create") is True:
        return create_achievement(store, req)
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
        if row["runtime"] == "occasion":
            if isinstance(old, (int, float)) and (
                type(new) not in (int, float) or not 0 <= new <= 2147483647
            ):
                raise ValueError(f"{label}须为非负数字")
            if label == "游戏内季节" and not 0 <= new <= 3:
                raise ValueError("游戏内季节须为 0–3")
            if label == "游戏内日期" and not 1 <= new <= 30:
                raise ValueError("游戏内日期须为 1–30")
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
        if file == NPC and row["runtime"] == "glossary":
            table, _, field = path
            if not new.strip() or new != new.strip() or any(c in new for c in "%{}[]\r\n"):
                raise ValueError("请输入单行术语")
            if field == "title" and len(new) != 4:
                raise ValueError("邻里称号须为四字")
            if field == "name":
                tables = ("keepsakes",) if table == "keepsakes" else ("base", "extra")
                if any(entry["id"] != row["key"].split("/", 1)[1] and entry["name"] == new
                       for group in tables for entry in data[NPC][group]):
                    raise ValueError("同类正式名须唯一")
        if file == GLOSSARY:
            bucket, key = path
            if (
                any(c in new for c in "%{}[]")
                or (bucket != "KEEPSAKES" and len(new) > 40)
                or new != new.strip()
                or any(c in new for c in '\r\n"\\')
            ):
                raise ValueError("请输入单行术语")
            if bucket == "NPC_TITLES" and len(new) != 4:
                raise ValueError("邻里称号须为四字")
            entries = list(term_literals(source))
            if bucket in ("NPC_NAMES", "KEEPSAKES", "REGIONS") and any(
                b == bucket and k != key and v == new for b, k, _, v, _ in entries
            ):
                raise ValueError("同类正式名须唯一")
            start, end = next(
                span for b, k, _, _, span in entries if (b, k) == tuple(path)
            )
            source = source[:start] + json.dumps(new, ensure_ascii=False) + source[end:]
            if bucket == "REGIONS":
                data["data/expedition/campaign.json"]["regions"][int(key)]["name"] = new
        else:
            people.get(data[file], path[:-1])[path[-1]] = new

    if OCCASIONS in data:
        from datetime import date
        from copy_terms import read_terms

        resources = {term.split("/", 1)[1] for term in read_terms(store.root) if term.startswith("RESOURCES/")}
        item_ids = {row["id"] for row in json.loads((store.root / "data/bag_shop.json").read_bytes())["items"]}
        dates = set()
        for event in data[OCCASIONS]:
            for month, day in event.get("real_dates", []):
                actual = date(2000, month, day)
                if actual in dates:
                    raise ValueError("节庆现实日期重叠")
                dates.add(actual)
            if event.get("ritual"):
                ritual = event["ritual"]
                if ritual["mat"] not in resources or (ritual.get("seasonal_item") and ritual["seasonal_item"] not in item_ids):
                    raise ValueError("仪式引用了未知资材或物品 ID")
    _, changes, _ = store.diff({f: raw[f] for f in data}, data)
    if GLOSSARY in raw and source != raw[GLOSSARY].decode():
        changes[GLOSSARY] = source
    diff = make_diff(raw, changes)
    return raw, changes, diff


def replace_term(source, bucket, key, new):
    start, end = next(
        span for b, k, _, _, span in term_literals(source) if (b, k) == (bucket, key)
    )
    return source[:start] + json.dumps(new, ensure_ascii=False) + source[end:]


def rename_actor(store, raw, key, old, new, records=None):
    records = records if records is not None else json.loads(raw[people.NAMES])
    if any(k != key and row["name"] == new for k, row in records.items()):
        raise ValueError("角色正式名须唯一")
    records[key]["name"] = new
    _, changes, diff = store.diff({people.NAMES: raw[people.NAMES]}, {people.NAMES: records})
    return changes, diff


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
