"""Official expedition stages, shared wave templates and per-stage appearance."""

from copy import deepcopy
from pathlib import Path
import json
import difflib
import math
import os
import shutil
import subprocess
import tempfile

CAMPAIGN = "data/expedition/campaign.json"
LAYOUTS = "data/expedition/layouts.json"
ART = "data/map_art/assignments.json"
THEMES = "data/map_art/themes.json"
WAVES = "data/expedition/waves.json"
STAGE_DIR = "data/expedition/stages"
LANDMARKS = "assets/icons/expedition/landmarks/landmarks.json"
FILES = (CAMPAIGN, LAYOUTS, ART, THEMES, WAVES, LANDMARKS)
CLASSES = ("warrior", "archer", "mage", "tank")
PROFILES = ("morning", "day", "dusk", "night")
WEATHER = (
    "night_fireflies",
    "none",
    "petals",
    "leaves",
    "snow",
    "fireflies",
    "rain",
    "spores",
    "ash",
    "wind_sand",
    "sea_spray",
    "chaff",
    "paper_slips",
    "cinders",
    "catkins",
)


def ids(campaign):
    return {
        f"stage_{n + 1:03}": divmod(n, 5)
        for n in range(len(campaign["regions"]) * 5)
    }


def stage_path(key):
    return f"{STAGE_DIR}/{key}.json"


def read(store):
    raw = store.read(FILES)
    campaign = json.loads(raw[CAMPAIGN])
    raw.update(store.read(stage_path(key) for key in ids(campaign)))
    return raw, {key: json.loads(value) for key, value in raw.items()}


def slot_wave(slot):
    return f"wave_slot_{slot + 1}"


def wave_template(spec, board):
    return spec.get("by_board", {}).get(board, spec["template"])


def dependencies(data, key, value):
    row = data[stage_path(key)]
    _, slot = ids(data[CAMPAIGN])[key]
    home = slot_wave(slot)
    chosen = home if value["scope"] == "inherit" else value["wave_id"]
    return {
        "stage": row, "wave": data[WAVES].get(chosen),
        "home": data[WAVES][home]["template"],
        "board": data[LAYOUTS]["maps"].get(value["layout"]),
        "theme": data[THEMES]["themes"].get(value["theme"]),
        "landmark": data[LANDMARKS].get(value["landmark"]),
        "shared": [stage for stage in ids(data[CAMPAIGN]) if data[stage_path(stage)]["waves"] == chosen]
        if value["scope"] == "shared" else [],
    }


def index(store):
    raw, data = read(store)
    campaign, layouts, library = (data[p] for p in (CAMPAIGN, LAYOUTS, WAVES))
    store.refresh_icons()
    landmarks = {
        key: {
            "key": key, "icon_id": "expedition/" + key, "name": spec["caption"],
            "rect": store.icon_directory["expedition/" + key]["region"],
        }
        for key, spec in data[LANDMARKS].items()
    }
    revision = store.revision(raw)
    records = []
    stages = ids(campaign)
    for n, (key, (region, slot)) in enumerate(stages.items(), 1):
        path = stage_path(key)
        row = data[path]
        base = library[slot_wave(slot)]["template"]
        spec = library[row["waves"]]
        appearance = row["art"]
        landmark = landmarks[row["landmark"]]
        records.append(
            dict(
                module="stages", key=key, title=f"第 {n} 关",
                group=campaign["regions"][region]["name"], revision=revision,
                files=[path, WAVES, LAYOUTS, THEMES, LANDMARKS],
                base=base, source=row, overridden=row["waves"] != slot_wave(slot),
                wave_id=row["waves"], home_wave=slot_wave(slot),
                landmark=landmark,
                shared=[k for k in stages if data[stage_path(k)]["waves"] == row["waves"]],
                value=dict(
                    scope="local", wave_id=row["waves"], template=wave_template(spec, row["board"]),
                    layout=row["board"], landmark=row["landmark"],
                    weather=appearance.get("weather", ""),
                    fog=appearance.get("effects", {}).get("fog"),
                    theme=appearance.get("theme", "art_shrine"),
                    profile=appearance.get("effects", {}).get("profile", ""),
                ),
            )
        )
    return records, dict(
        maps=layouts["maps"], themes=list(data[THEMES]["themes"]),
        classes=CLASSES, profiles=PROFILES, weather=WEATHER,
        landmarks=landmarks,
        theme_sources=data[THEMES]["themes"], landmark_sources=data[LANDMARKS],
        waves=library,
        routes={key: data[stage_path(key)]["waves"] for key in stages},
    )


def validate_template(template, base, store):
    if not isinstance(template, dict) or set(template) != set(base):
        raise ValueError("模板字段与关位不符")
    store.text(template["desc"])

    def number(v, low):
        return type(v) in (int, float) and math.isfinite(v) and v >= low

    if not number(template["scale"], 0.001) or (
        "seconds" in base and not number(template["seconds"], 0.001)
    ):
        raise ValueError("强度和时限必须大于零")
    if type(template.get("duel", False)) is not bool or template.get(
        "duel"
    ) != base.get("duel"):
        raise ValueError("决斗关位不可变更")
    if not isinstance(template["waves"], list) or not template["waves"]:
        raise ValueError("关卡至少需要一波敌人")
    for wave in template["waves"]:
        if (
            not isinstance(wave, dict)
            or set(wave) != {"enemies"}
            or not isinstance(wave["enemies"], list)
            or not 1 <= len(wave["enemies"]) <= 5
        ):
            raise ValueError("每波须有一至五个敌人")
        for e in wave["enemies"]:
            if (
                not isinstance(e, dict)
                or set(e) - {"class_id", "cell", "hp", "dmg", "armor", "boss"}
                or e.get("class_id") not in CLASSES
            ):
                raise ValueError("敌人类型或字段无效")
            if (
                not number(e.get("hp"), 0.001)
                or not number(e.get("dmg"), 0)
                or type(e.get("armor")) is not int or e["armor"] < 0
                or type(e.get("boss", False)) is not bool
            ):
                raise ValueError("请检查敌人的生命、攻击、护甲和首领标记")
            if (
                not isinstance(e.get("cell"), list)
                or len(e["cell"]) != 2
                or any(type(i) is not int or i < 0 for i in e["cell"])
            ):
                raise ValueError("出生坐标需要两个非负整数")


def prepare(store, req):
    raw, data = read(store)
    key, v = req["key"], req["value"]
    stages = ids(data[CAMPAIGN])
    if key not in stages:
        raise ValueError("未知关卡")
    if req["revision"] != store.revision(raw):
        from catalog import Conflict

        before = req.get("dependencies")
        current = dependencies(data, key, v)
        if before != current:
            def lines(value):
                return json.dumps(value, sort_keys=True, ensure_ascii=False, indent=2).splitlines(True)

            draft = {"wave": v.get("template"), "board": v.get("layout"), "theme": v.get("theme")}
            change = "".join(difflib.unified_diff(lines(before), lines(current), "编辑时的依赖", "磁盘上的依赖"))
            raise Conflict("关卡或选中的共用资源已更新。草稿已保留。\n" + change
                           + "\n当前草稿的设置\n" + "".join(lines(draft)))
    row = data[stage_path(key)]
    _, slot = stages[key]
    library = data[WAVES]
    base_id = slot_wave(slot)
    base = library[base_id]["template"]
    scope = v["scope"]
    board = v["layout"]
    if board not in data[LAYOUTS]["maps"] or v["theme"] not in data[THEMES]["themes"] or v["profile"] not in ("", *PROFILES):
        raise ValueError("未知棋盘、美术主题或光照")
    wave_id = base_id if scope == "inherit" else v["wave_id"]
    if wave_id not in library or (scope != "fork" and board not in library[wave_id]["boards"]):
        raise ValueError("所选波次未声明支持当前棋盘，请选择兼容波次。")
    if scope not in ("local", "shared", "inherit", "fork"):
        raise ValueError("未知波次修改范围")
    original = wave_template(library[wave_id], board)
    template = original if scope == "inherit" else v["template"]
    validate_template(template, base, store)
    if scope == "shared":
        spec = library[wave_id]
        if board in spec.get("by_board", {}):
            spec["by_board"][board] = template
        else:
            spec["template"] = template
    elif scope == "fork" or (scope == "local" and template != original):
        wave_id = f"{key}_local"
        while wave_id in library and any(
            other != key and data[stage_path(other)]["waves"] == wave_id for other in stages
        ):
            wave_id += "_copy"
        library[wave_id] = {"boards": [board], "template": template}
    row["board"], row["waves"] = board, wave_id
    landmark = v["landmark"]
    if landmark not in data[LANDMARKS]:
        raise ValueError("未知舆图地标")
    row["landmark"] = landmark
    old = row["art"]
    appearance = deepcopy(old)
    if v["theme"] != appearance.get("theme", "art_shrine"):
        appearance["theme"] = v["theme"]
    if v["profile"]:
        appearance.setdefault("effects", {})["profile"] = v["profile"]
    elif "effects" in appearance:
        appearance["effects"].pop("profile", None)
        if not appearance["effects"]:
            del appearance["effects"]
    if v["weather"] not in ("", *WEATHER):
        raise ValueError("未知天气")
    if v["weather"]:
        appearance["weather"] = v["weather"]
    else:
        appearance.pop("weather", None)
    fog = v["fog"]
    if fog is not None:
        if type(fog) not in (int, float) or not 0 <= fog <= 1:
            raise ValueError("雾量应在 0 到 1 之间")
        appearance.setdefault("effects", {})["fog"] = fog
    elif "effects" in appearance:
        appearance["effects"].pop("fog", None)
        if not appearance["effects"]:
            del appearance["effects"]
    if old != appearance:
        row["art"] = appearance
    return raw, data


def engine(root, key, data, render=False):
    godot = (
        os.environ.get("GODOT_BIN")
        or shutil.which("godot")
        or "/Applications/Godot.app/Contents/MacOS/Godot"
    )
    with tempfile.TemporaryDirectory(prefix="expedition-stage-") as t:
        folder = Path(t)
        (folder / "source.json").write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        cmd = [
            godot,
            *(
                [
                    "--resolution",
                    "800x500",
                    "--position",
                    "-4096,-4096",
                    "--rendering-method",
                    "gl_compatibility",
                ]
                if render
                else ["--headless"]
            ),
            "--path",
            str(root),
            "--script",
            "res://tools/content_editor/check_stage.gd",
            "--",
            str(folder),
            key,
        ]
        if render:
            cmd.append("render")
        proc = subprocess.run(
            cmd, capture_output=True, encoding="utf-8", errors="replace", timeout=50
        )
        if (
            proc.returncode
            or "STAGE_VALID" not in proc.stdout.splitlines()
            or "SCRIPT ERROR" in proc.stderr
        ):
            raise ValueError(
                (proc.stdout + "\n" + proc.stderr).strip()[-4500:]
                or "Godot 关卡检查失败"
            )
        if render:
            return (folder / "board.png").read_bytes()
        return "Godot 已校验所有正式关卡的波次、首领、棋盘部署和所选美术。"
