#!/usr/bin/env python3
"""
Polish all 100 active roles (74 [NEW] + 26 [ORIG]):
1. Calibrate per-action weapon-tip contact anchors in data/expedition/melee_art.json
   for all 45 [NEW] melee roles (preserving existing hand-tuned anchors).
2. Tune per-archetype attack pacing (FPS & anticipation/impact-hold/recovery durations)
   across all 74 [NEW] roles' sprite_frames.tres (NEVER modifying [ORIG] studio roles!).
"""

import json
import re
from pathlib import Path
from PIL import Image

WT = Path(__file__).resolve().parents[2]
CHARS = WT / "assets/characters"
BASIC_JSON = WT / "data/expedition/basic_attacks.json"
MELEE_JSON = WT / "data/expedition/melee_art.json"
CATALOG_JSON = CHARS / "catalog.json"

AGILE_ROLES = {
    "Humans/Assassin/Duelist", "Humans/Assassin/Shinobi", "Humans/Assassin/ShadowBlade",
    "Humans/Assassin/Nightstalker", "Humans/Assassin/PhantomThief", "Humans/Assassin/Poisoner",
    "Humans/Monk/TigerClaw", "Humans/Monk/WindDancer", "Humans/Ranger/Windrunner",
    "Monsters/Clockwork/SawbladeScamp", "Monsters/Clockwork/GearProwler",
    "Monsters/Void/RiftStalker", "Monsters/Inferno/Hellhound", "Monsters/Void/VoidLarva",
    "Monsters/Inferno/FireImp",
}

PRECISION_ROLES = {
    "Humans/Ranger/Sharpshooter", "Humans/Ranger/Ballista", "Humans/Ranger/Falconer",
    "Humans/Ranger/Trapper", "Monsters/Clockwork/ClockworkSniper",
    "Humans/Alchemist/Bapper", "Humans/Alchemist/MadChemist", "Humans/Alchemist/Toxicologist",
    "Humans/Alchemist/Pyromaniac", "Humans/Alchemist/PlagueDoctor",
    "Monsters/Clockwork/ShieldDrone", "Monsters/Clockwork/TeslaCore",
}

CASTER_ROLES = {
    "Humans/Monk/ZenMaster", "Humans/Warlock/Chronomancer", "Humans/Warlock/Archon",
    "Humans/Warlock/Pyromancer", "Humans/Warlock/Electromancer",
    "Monsters/Abyssal/Siren", "Monsters/Abyssal/Krakenspawn", "Monsters/Abyssal/TideCaller",
    "Monsters/Void/CosmicWeaver", "Monsters/Abyssal/AnglerCultist",
    "Monsters/Undead/Lich", "Monsters/Swamp/BogHag", "Monsters/Undead/Banshee",
    "Monsters/Undead/Wraith", "Monsters/Void/AbyssTentacle",
}

TITAN_ROLES = {
    "Humans/Ranger/Cannoneer", "Monsters/Undead/Abomination", "Monsters/Void/AstralDevourer",
    "Monsters/Void/RiftColossus", "Monsters/Swamp/Hydra", "Monsters/Swamp/FungalGiant",
    "Monsters/Clockwork/SteamGoliath", "Monsters/Abyssal/CrabBrute",
    "Monsters/Inferno/PitLord", "Monsters/Void/VoidBehemoth",
    "Monsters/Clockwork/FlameAutomaton", "Monsters/Abyssal/BarnacleGolem",
    "Monsters/Inferno/MagmaColossus", "Monsters/Clockwork/ClockworkKing",
}

# Weight-classed attack curves: (fps, 6-frame duration profile [windup0, windup1, impact, follow0, follow1, recover])
PACING = {
    "agile":     (12.5, [0.72, 0.88, 1.15, 0.78, 0.72, 0.68]),
    "precision": (11.0, [0.82, 1.08, 1.12, 0.86, 0.80, 0.76]),
    "martial":   (10.5, [0.86, 1.14, 1.18, 0.90, 0.84, 0.80]),
    "caster":    (10.0, [0.88, 1.18, 1.16, 0.94, 0.88, 0.82]),
    "titan":     ( 8.8, [1.04, 1.34, 1.28, 1.02, 0.94, 0.88]),
}

HAND_TUNED_ANCHORS = {
    "Humans/Knight/Guardian",
    "Humans/Monk/IronFist",
    "Humans/Knight/Paladin",
    "Monsters/Abyssal/CrabBrute",
}


def role_dir(role_id: str) -> Path:
    parts = role_id.split("/")
    return CHARS / parts[0] / "/".join(parts[2:])


def weight_class(rid: str) -> str:
    if rid in AGILE_ROLES: return "agile"
    if rid in PRECISION_ROLES: return "precision"
    if rid in CASTER_ROLES: return "caster"
    if rid in TITAN_ROLES: return "titan"
    return "martial"


def measure_tip_uv(png_path: Path) -> list[float] | None:
    if not png_path.exists():
        return None
    im = Image.open(png_path).convert("RGBA")
    bb = im.getbbox()
    if not bb:
        return None
    w, h = im.size
    pix = im.getchannel("A").load()
    y_top = bb[1]
    y_bot = bb[1] + int((bb[3] - bb[1]) * 0.78)
    max_x = bb[0]
    ys = []
    for x in range(bb[2] - 1, bb[0] - 1, -1):
        col = [y for y in range(y_top, y_bot) if pix[x, y] > 32]
        if col:
            max_x = x
            ys = col
            break
    tip_y = sum(ys) / len(ys) if ys else (bb[1] + bb[3]) * 0.45
    return [round(max_x / float(w), 3), round(tip_y / float(h), 3)]


def update_tres_attack_pacing(tres_path: Path, attack_names: set[str], fps: float, curve: list[float]) -> int:
    txt = tres_path.read_text()
    updated = 0

    def repl_anim(m: re.Match) -> str:
        nonlocal updated
        prefix, body, loop_val, name, old_speed = m.group(1), m.group(2), m.group(3), m.group(4), m.group(5)
        if name not in attack_names:
            return m.group(0)
        # Replace durations only when frame count is 6 (standard [NEW] attack animation)
        dur_matches = list(re.finditer(r'"duration":\s*[0-9.]+', body))
        if len(dur_matches) != len(curve):
            return m.group(0)
        new_body = body
        # Replace from right to left to preserve offsets
        for idx in range(len(curve) - 1, -1, -1):
            dm = dur_matches[idx]
            new_body = new_body[:dm.start()] + f'"duration": {curve[idx]:.2f}' + new_body[dm.end():]
        updated += 1
        return f'{prefix}{new_body}],\n"loop": {loop_val},\n"name": &"{name}",\n"speed": {fps:.1f}'

    pattern = re.compile(
        r'("frames":\s*\[)(.*?)\],\s*"loop":\s*(true|false|0|1),\s*"name":\s*&"([^"]+)",\s*"speed":\s*([0-9.]+)',
        re.S,
    )
    new_txt = pattern.sub(repl_anim, txt)
    if updated > 0 and new_txt != txt:
        tres_path.write_text(new_txt)
    return updated


def main():
    basic = json.loads(BASIC_JSON.read_text())
    melee = json.loads(MELEE_JSON.read_text())
    catalog = json.loads(CATALOG_JSON.read_text())
    orig_ids = set(r["id"] if isinstance(r, dict) else r for r in catalog["roles"])

    anchored_roles = 0
    paced_anims = 0

    for rid in sorted(basic.keys()):
        if rid in orig_ids:
            continue
        rdir = role_dir(rid)
        tres = rdir / "sprite_frames.tres"
        if not tres.exists():
            continue

        # 1) Calibrate melee tip anchors on all non-hand-tuned [NEW] melee roles
        if rid in melee and rid not in HAND_TUNED_ANCHORS:
            txt = tres.read_text()
            ext = {m.group(2): m.group(1) for m in re.finditer(r'path="res://([^"]+)"\s+id="([^"]+)"', txt)}
            anims = {}
            for m in re.finditer(r'"frames":\s*\[(.*?)\],\s*"loop":\s*(?:true|false|0|1),\s*"name":\s*&"([^"]+)"', txt, re.S):
                anims[m.group(2)] = [ext.get(t, "") for t in re.findall(r'ExtResource\("([^"]+)"\)', m.group(1))]
            acts = list(basic[rid].keys())
            first_uv = None
            for i, act in enumerate(acts):
                cf = int(basic[rid][act])
                frames = anims.get(act, [])
                if cf < len(frames) and frames[cf]:
                    uv = measure_tip_uv(WT / frames[cf])
                    if uv:
                        if i == 0:
                            melee[rid]["anchor"] = uv
                            first_uv = uv
                        elif "actions" in melee[rid] and act in melee[rid]["actions"]:
                            melee[rid]["actions"][act]["anchor"] = uv
            if first_uv:
                anchored_roles += 1

        # 2) Tune per-archetype attack pacing on [NEW] roles
        cls = weight_class(rid)
        fps, curve = PACING[cls]
        atk_names = set(basic[rid].keys())
        # Also tune signature offensive skill animations if 6 frames
        paced_anims += update_tres_attack_pacing(tres, atk_names, fps, curve)

    MELEE_JSON.write_text(json.dumps(melee, indent=2, ensure_ascii=False) + "\n")
    print(f"POLISH_COMPLETE anchored_melee_roles={anchored_roles} paced_attack_anims={paced_anims}")


if __name__ == "__main__":
    main()
