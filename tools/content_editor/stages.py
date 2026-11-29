"""Official expedition stages, shared wave templates and per-stage appearance."""

from copy import deepcopy
from pathlib import Path
import json
import math
import os
import shutil
import subprocess
import tempfile

CAMPAIGN = "data/expedition/campaign.json"
LAYOUTS = "data/expedition/layouts.json"
ART = "data/map_art/assignments.json"
THEMES = "data/map_art/themes.json"
LANDMARKS = "assets/icons/expedition/landmarks/landmarks.json"
FILES = (CAMPAIGN, LAYOUTS, ART, THEMES)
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
    slots = len(campaign["stage_templates"])
    return {
        f"stage_{n + 1:03}": (n // slots, n % slots)
        for n in range(len(campaign["regions"]) * slots)
    }


def layout_for(layouts, key, region, slot):
    by_stage = layouts["by_stage"]
    return by_stage.get(
        key,
        by_stage.get(f"r{region + 1}_s{slot + 1}", layouts["default_by_slot"][slot]),
    )


def index(store):
    raw = store.read(FILES)
    campaign, layouts, art, themes = (json.loads(raw[p]) for p in FILES)
    landmarks = json.loads((store.root / LANDMARKS).read_bytes())
    landmark_for = {
        v["stage_id"]: dict(key="expedition/"+k, rect=store.icon_directory["expedition/"+k]["region"], name=v["caption"])
        for k, v in landmarks.items()
        if v.get("stage_id")
    }
    revision = store.revision(raw)
    stages = ids(campaign)
    records = []
    overrides = campaign.get("stage_overrides", {})
    for n, (key, (region, slot)) in enumerate(stages.items(), 1):
        base = campaign["stage_templates"][slot]
        assignment = art["levels"].get(key, {})
        records.append(
            dict(
                module="stages",
                key=key,
                title=f"第 {n} 关",
                group=campaign["regions"][region]["name"],
                revision=revision,
                files=[CAMPAIGN, LAYOUTS, ART],
                default_layout=layouts["default_by_slot"][slot],
                base=base,
                overridden=key in overrides,
                landmark=landmark_for.get(key),
                shared=[
                    k
                    for k, (_, s) in stages.items()
                    if s == slot and k not in overrides
                ],
                value=dict(
                    scope="local",
                    inherit_layout=key not in layouts["by_stage"]
                    and f"r{region + 1}_s{slot + 1}" not in layouts["by_stage"],
                    template=overrides.get(key, base),
                    layout=layout_for(layouts, key, region, slot),
                    weather=assignment.get("weather", ""),
                    fog=assignment.get("effects", {}).get("fog"),
                    theme=assignment.get("theme", "art_shrine"),
                    profile=assignment.get("effects", {}).get("profile", ""),
                ),
            )
        )
    return records, dict(
        maps=layouts["maps"],
        themes=list(themes["themes"]),
        classes=CLASSES,
        profiles=PROFILES,
        weather=WEATHER,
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
                or set(e) - {"class_id", "cell", "hp", "dmg", "boss"}
                or e.get("class_id") not in CLASSES
            ):
                raise ValueError("敌人类型或字段无效")
            if (
                not number(e.get("hp"), 0.001)
                or not number(e.get("dmg"), 0)
                or type(e.get("boss", False)) is not bool
            ):
                raise ValueError("请检查敌人的生命、伤害倍率和首领标记")
            if (
                not isinstance(e.get("cell"), list)
                or len(e["cell"]) != 2
                or any(type(i) is not int or i < 0 for i in e["cell"])
            ):
                raise ValueError("出生坐标需要两个非负整数")


def prepare(store, req):
    raw = store.read(FILES)
    if req["revision"] != store.revision(raw):
        from catalog import Conflict

        raise Conflict("关卡或美术配置已变更，请重新载入。")
    data = {k: json.loads(v) for k, v in raw.items()}
    campaign, layouts, art, themes = (data[k] for k in FILES)
    key, v = req["key"], req["value"]
    stages = ids(campaign)
    if key not in stages:
        raise ValueError("未知关卡")
    region, slot = stages[key]
    base = campaign["stage_templates"][slot]
    scope = v["scope"]
    if scope == "inherit":
        campaign.get("stage_overrides", {}).pop(key, None)
        if not campaign.get("stage_overrides"):
            campaign.pop("stage_overrides", None)
    elif scope in ("shared", "local"):
        template = v["template"]
        validate_template(template, base, store)
        if scope == "shared":
            campaign["stage_templates"][slot] = template
        elif template != campaign.get("stage_overrides", {}).get(key, base):
            campaign.setdefault("stage_overrides", {})[key] = template
    else:
        raise ValueError("未知波次修改范围")
    if (
        v["layout"] not in layouts["maps"]
        or v["theme"] not in themes["themes"]
        or v["profile"] not in ("", *PROFILES)
    ):
        raise ValueError("未知棋盘、美术主题或光照")
    if v.get("inherit_layout"):
        layouts["by_stage"].pop(key, None)
        layouts["by_stage"].pop(f"r{region + 1}_s{slot + 1}", None)
    elif (
        v["layout"] != layout_for(layouts, key, region, slot)
        or key not in layouts["by_stage"]
        and f"r{region + 1}_s{slot + 1}" not in layouts["by_stage"]
    ):
        layouts["by_stage"][key] = v["layout"]
    old = art["levels"].get(key, {})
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
        art["levels"][key] = appearance
    return raw, data


def engine(root, key, data, render=False):
    godot = (
        os.environ.get("GODOT_BIN")
        or shutil.which("godot")
        or "/Applications/Godot.app/Contents/MacOS/Godot"
    )
    with tempfile.TemporaryDirectory(prefix="expedition-stage-") as t:
        folder = Path(t)
        for path in (CAMPAIGN, LAYOUTS, ART):
            (folder / Path(path).name).write_text(
                json.dumps(data[path], ensure_ascii=False), encoding="utf-8"
            )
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
