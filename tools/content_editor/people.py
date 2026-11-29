"""Playable appearances, regional encounters and individually authored neighbors."""

import base64
import json
import math
import os
import shutil
import subprocess
import tempfile
from pathlib import Path



from stages import CAMPAIGN, CLASSES, ids

BALANCE = "data/game_balance.json"
NEIGHBORS = "data/camp_npcs.json"
NAMES = "data/characters.json"
GLOSSARY = "data/terms.json"
GALLERY = "assets/characters/gallery_catalog.json"
MODULES = ("humans", "monsters", "neighbors")
PROFILE = ("skill_name", "story")
STATS = ("hp", "atk", "def", "interval", "range", "hp_step", "atk_step")
NPC_PROFILE = (
    "bio",
    "personality",
    "habit",
    "clue",
    "bond_note",
    "greet_verb",
    "gift_name",
    "gift_label",
    "gift_reply",
    "wish_reply",
)
NPC_TEXT_KEYS = {
    "verb",
    "label",
    "reply",
    "line",
    "repeat",
    "great_tag",
    "great_line",
    "good_tag",
    "good_line",
}
SOURCES = {
    "humans": (NAMES, BALANCE, GALLERY, GLOSSARY),
    "monsters": (NAMES, CAMPAIGN, GALLERY, GLOSSARY),
    "neighbors": (NEIGHBORS, GLOSSARY),
}




def parse(raw, path):
    return json.loads(raw[path])


def roster(campaign, region):
    lineup = {**campaign["enemy_visuals"], **campaign["region_enemy_visuals"][region]}
    return {**lineup, "boss": campaign["boss_visuals"][region]}


def encounters(store, campaign):
    from stages import WAVES, stage_path, wave_template

    waves = json.loads((store.root / WAVES).read_bytes())
    stages = {}
    for stage, (region, _) in ids(campaign).items():
        lineup = roster(campaign, region)
        record = json.loads((store.root / stage_path(stage)).read_bytes())
        template = wave_template(waves[record["waves"]], record["board"])
        for wave in template["waves"]:
            for enemy in wave["enemies"]:
                key = lineup["boss" if enemy.get("boss") else enemy["class_id"]]
                found = stages.setdefault(key, [])
                if stage not in found:
                    found.append(stage)
    return stages


def field_paths(doc, index):
    base = ("neighbors", index)
    row = get(doc, base)
    key = row["id"]
    texts = {}
    schedule = {}

    def add(label, path, v):
        if isinstance(v, str):
            texts[label] = path

    for k in NPC_PROFILE:
        if k in row:
            add("profile/" + k, base + (k,), row[k])
    for k, v in row.get("greetings", {}).items():
        add("greetings/" + k, base + ("greetings", k), v)
    for i, v in enumerate(row["bond_lines"]):
        add("bond_lines/" + str(i + 1), base + ("bond_lines", i), v)

    def dialogue(label, path, value):
        for k, v in value.items():
            if isinstance(v, dict):
                dialogue(label + "/" + k, path + (k,), v)
            elif k in NPC_TEXT_KEYS:
                add(label + "/" + k, path + (k,), v)

    for k in ("moments", "play", "favor", "venue_acts", "lesson"):
        if k in row:
            dialogue(k, base + (k,), row[k])
    for i, pair in enumerate(doc["social_pairs"]):
        for side in ("a", "b"):
            if pair[side] == key:
                for kind in ("ambient", "choice", "win", "pout", "topic"):
                    field = "topic" if kind == "topic" else kind + "_" + side
                    if field in pair:
                        add(
                            "social_pairs/" + pair["id"] + "/" + kind,
                            ("social_pairs", i, field),
                            pair[field],
                        )
    path = base + ("routine",)
    for period in get(doc, path):
        schedule[period] = path + (period,)
    return texts, schedule


def get(obj, path):
    for part in path:
        obj = obj[part]
    return obj


def actor_names(raw):
    return {key: row["name"] for key, row in parse(raw, NAMES).items()}


def index(store):
    from copy_terms import read_terms

    raw = store.read(set().union(*SOURCES.values()))
    balance, campaign, npcs = (parse(raw, k) for k in (BALANCE, CAMPAIGN, NEIGHBORS))
    names = actor_names(raw)
    characters = parse(raw, NAMES)
    terminology = parse(raw, GLOSSARY)
    families = terminology["FAMILIES"]
    npc_names = {row["id"]: row["name"] for row in npcs["neighbors"]}
    signed = {
        m: store.revision({p: raw[p] for p in files}) for m, files in SOURCES.items()
    }
    jobs = terminology["buckets"]["JOBS"]
    regions = [
        dict(name=r["name"], lineup=roster(campaign, i))
        for i, r in enumerate(campaign["regions"])
    ]
    terms = read_terms(store.root)
    venues = {k: terms[f"CAMP_VENUE_NAMES/{k}"] for k in npcs["venues"]}
    snapshots = encounters(store, campaign)
    gallery = {
        r["id"]: r for r in parse(raw, GALLERY)["roles"] if not r.get("parent_id")
    }
    records = []
    for key, actor in characters.items():
        profile = actor["profile"]
        module = "humans" if key.startswith("Humans/") else "monsters"
        value = {
            "name": names[key],
            "profile": {k: profile[k] for k in PROFILE},
        }
        row = dict(
            module=module,
            key=key,
            title=names[key],
            group=jobs[characters[key]["job"]] if module == "humans" else families[characters[key]["family"]],
            revision=signed[module],
            files=SOURCES[module][:3],
            value=value,
            animations=[a["name"] for a in gallery[key]["animations"]],
        )
        if module == "humans":
            value["pool"] = characters[key]["job"]
            default = next(
                (h for h in balance["heroes"] if h["visual_id"] == key), None
            )
            row["default_for"] = default["id"] if default else ""
            if default:
                row["files"] += (GLOSSARY,)
                value["archetype"] = {
                    k: default[k] for k in (*STATS, "skill", "role")
                }
        else:
            value["lore"] = actor.get("lore", "")
            row["stages"] = snapshots.get(key, [])
            value["assignments"] = []
        records.append(row)
    for i, npc in enumerate(npcs["neighbors"]):
        key = npc["id"]
        npc.setdefault("personality", "")
        texts, schedule = field_paths(npcs, i)
        keepsake = next((k for k in npcs["keepsakes"] if k["npc_id"] == key), None)
        records.append(
            dict(
                module="neighbors",
                key=key,
                title=npc_names[key],
                group=terms[f'NPC_GROUP_NAMES/{npc["group"]}'],
                revision=signed["neighbors"],
                files=[NEIGHBORS],
                title_text=npc["title"],
                keepsake=keepsake["name"] if keepsake else "",
                value=dict(
                    name=npc["name"], title=npc["title"], unlock_camp=npc["unlock_camp"],
                    texts={k: get(npcs, p) for k, p in texts.items()},
                    schedule={
                        k: {f: get(npcs, p)[f] for f in ("activity", "venue")}
                        for k, p in schedule.items()
                    },
                ),
            )
        )
    return records, dict(
        jobs=jobs,
        pairs={
            p["id"]: f"{npc_names[p['a']]}与{npc_names[p['b']]}"
            for p in npcs["social_pairs"]
        },
        regions=regions,
        venues=venues,
        monsters={r["key"]: r["title"] for r in records if r["module"] == "monsters"},
    )


def checked_text(store, new, old, *, allow_terms=False):
    if old != new:
        store.text(new, allow_terms=allow_terms)
        if not store.same_format(old, new):
            raise ValueError("请保留原句中的格式参数")
    return new


def prepare(store, req):
    from catalog import Conflict

    module, key, value = req["module"], req["key"], req["value"]
    raw = store.read(SOURCES[module])
    if store.revision(raw) != req["revision"]:
        raise Conflict("相关源文件已更改，请重新载入。")
    if module == "neighbors":
        npc = parse(raw, NEIGHBORS)
        found = next((i for i, row in enumerate(npc["neighbors"]) if row["id"] == key), None)
        if found is None:
            raise ValueError("未知邻里")
        row = npc["neighbors"][found]
        name, title = value["name"], value["title"]
        checked_text(store, name, row["name"])
        checked_text(store, title, row["title"])
        if (not name.strip() or name != name.strip() or len(name.splitlines()) != 1
            or len(title) != 4 or title != title.strip()
            or any(c in name + title for c in "%{}[]\r\n")
            or any(n["name"] == name and n["id"] != key for n in npc["neighbors"])):
            raise ValueError("邻里需要唯一的单行姓名和四字头衔")
        row.update(name=name, title=title)
        row.setdefault("personality", "")
        texts, sched = field_paths(npc, found)
        if (
            value["texts"].keys() != texts.keys()
            or value["schedule"].keys() != sched.keys()
        ):
            raise ValueError("对白或作息字段无效")
        for name, p in texts.items():
            get(npc, p[:-1])[p[-1]] = checked_text(
                store, value["texts"][name], get(npc, p), allow_terms=True
            )
        for period, path in sched.items():
            target = get(npc, path)
            entry = value["schedule"][period]
            if entry["venue"] not in npc["venues"]:
                raise ValueError("未知场所")
            target["activity"] = checked_text(
                store, entry["activity"], target["activity"], allow_terms=True
            )
            target["venue"] = entry["venue"]
        level = value["unlock_camp"]
        if type(level) is not int or level < 1:
            raise ValueError("营火门槛须为正整数")
        row["unlock_camp"] = level
        data = {NEIGHBORS: npc}
    else:
        records = parse(raw, NAMES)
        if key not in records or key.split("/")[0] != (
            "Humans" if module == "humans" else "Monsters"
        ):
            raise ValueError("未知外观")
        if set(value["profile"]) != set(PROFILE) or (module == "humans" and "lore" in value):
            raise ValueError("资料字段无效")
        actor = records[key]
        profile = actor["profile"]
        for k in PROFILE:
            profile[k] = checked_text(store, value["profile"][k], profile[k])
        if module == "monsters":
            if not isinstance(value["lore"], str):
                raise ValueError("图鉴短文须为文字")
            if value["lore"]:
                actor["lore"] = checked_text(store, value["lore"], actor.get("lore", ""))
            else:
                actor.pop("lore", None)
        data = {NAMES: records}
        if module == "humans":
            balance = parse(raw, BALANCE)
            job = value["pool"]
            if job not in {h["id"] for h in balance["heroes"]}:
                raise ValueError("请选择现有职业")
            default = next((h for h in balance["heroes"] if h["visual_id"] == key), None)
            if default and job != default["id"]:
                raise ValueError("默认角色必须属于对应职业")
            records[key]["job"] = job
            data[NAMES] = records
            if default:
                archetype = value["archetype"]
                for k in STATS:
                    v = archetype[k]
                    if (
                        type(v) not in (int, float)
                        or not math.isfinite(v)
                        or v < 0
                        or (k in ("hp", "interval", "hp_step", "atk_step") and v <= 0)
                        or (k in ("hp", "atk", "def") and type(v) is not int)
                    ):
                        raise ValueError("职业属性的取值无效：" + k)
                    default[k] = v
                for k in ("role", "skill"):
                    default[k] = checked_text(
                        store,
                        archetype[k],
                        default[k],
                        allow_terms=k == "role",
                    )
            data[BALANCE] = balance
        else:
            campaign = parse(raw, CAMPAIGN)
            valid = {k for k in records if k.startswith("Monsters/")}
            seen = set()
            for edit in value["assignments"]:
                i, slot, new = edit["region"], edit["slot"], edit["visual"]
                if (
                    type(i) is not int
                    or not 0 <= i < len(campaign["regions"])
                    or slot not in (*CLASSES, "boss")
                    or new not in valid
                    or (i, slot) in seen
                ):
                    raise ValueError("区域阵容无效")
                old = roster(campaign, i)[slot]
                if key not in (old, new):
                    raise ValueError("只能调整与当前魔物有关的席位")
                seen.add((i, slot))
                if new == old:
                    continue
                if slot == "boss":
                    campaign["boss_visuals"][i] = new
                else:
                    campaign["region_enemy_visuals"][i][slot] = new
            data[CAMPAIGN] = campaign
    if module in ("humans", "monsters"):
        name = value["name"]
        if name != actor["name"]:
            store.text(name)
            if (
                not 1 <= len(name) <= 24 or name != name.strip()
                or any(ord(c) < 32 or c in '"\\' for c in name)
                or any(other != key and row["name"] == name for other, row in records.items())
            ):
                raise ValueError("角色正式名须为唯一的 1 至 24 字单行文字")
            actor["name"] = name
    _, changes, diff = store.diff({k: raw[k] for k in data}, data)
    return raw, changes, diff


def engine_path():
    return (
        os.environ.get("GODOT_BIN")
        or shutil.which("godot")
        or "/Applications/Godot.app/Contents/MacOS/Godot"
    )


def clip(store, key, action):
    roles = parse(store.read([GALLERY]), GALLERY)["roles"]
    role = next((r for r in roles if r["id"] == key and not r.get("parent_id")), None)
    if not role or action not in [a["name"] for a in role["animations"]]:
        raise ValueError("未知外观或动作")
    with tempfile.TemporaryDirectory(prefix="expedition-actor-") as tmp:
        p = subprocess.run(
            [
                engine_path(),
                "--headless",
                "--path",
                str(store.root),
                "--script",
                "res://tools/content_editor/actor_frames.gd",
                "--",
                key,
                action,
                tmp,
            ],
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            timeout=30,
        )
        if p.returncode or "SCRIPT ERROR" in p.stderr:
            raise ValueError("动画读取失败：" + p.stderr[-1000:])
        result = json.loads(
            next((line for line in p.stdout.splitlines() if line.startswith("{")), "")
        )
        result["image"] = (
            "data:image/png;base64,"
            + base64.b64encode((Path(tmp) / "clip.png").read_bytes()).decode()
        )
        return result


def verify(store, module, key):
    from copy_terms import read_terms, resolve

    record = next(
        (r for r in index(store)[0] if r["module"] == module and r["key"] == key), None
    )
    if record is None:
        raise ValueError("未知条目")
    value = record["value"]
    if module == "neighbors":
        terms = read_terms(store.root)
        expected = dict(
            gift=resolve(value["texts"]["profile/gift_reply"], terms),
            personality=resolve(value["texts"]["profile/personality"], terms),
            unlock_camp=value["unlock_camp"],
        )
        message = "已核对性格、赠礼回应与营火门槛。"
    elif module == "humans":
        job = value["pool"] or record["default_for"]
        expected = dict(job=job, registered=bool(job), name=value["name"])
        message = "已核对人物卷收录状态与职业归属。"
    else:
        expected = dict(stages=record["stages"], name=value["name"])
        message = f"已核对实际波次，魔物出现于 {len(record['stages'])} 关。"
    proc = subprocess.run(
        [
            engine_path(),
            "--headless",
            "--path",
            str(store.root),
            "--script",
            "res://tools/content_editor/verify_person.gd",
            "--",
            module,
            key,
        ],
        capture_output=True,
        text=True,
        timeout=60,
    )
    if proc.returncode or "SCRIPT ERROR" in proc.stderr:
        raise ValueError("Godot 读取失败：" + proc.stderr[-1200:])
    result = json.loads(
        next((line for line in proc.stdout.splitlines() if line.startswith("{")), "")
    )
    if result != expected:
        raise ValueError("游戏读取结果与编辑器条目不一致")
    return message
