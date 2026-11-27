#!/usr/bin/env python3
"""Unified One-Command Option C v2 Character Forge CLI.

Given a single AI-generated Base image (transparent or solid-background JPG/PNG) for ANY unit
in the 44-unit Alchemist/Monster queue (or any new character), this CLI automatically:
  1. Extracts clean RGBA master to docs/animation/sprite/concepts/<Unit>/pixel_1x_20261127/raw/Base/000.png
  2. Pixelizes onto the unit's exact canonical 1x canvas & pivot
  3. Harmonizes strictly into #1-#26 14-color dusky dark-fantasy palette (max_sat <= 0.56)
  4. Segments using the unit's optimal topology (humanoid / floating / quadruped / amorphous)
  5. Bakes every contract animation with #02 Blademaster bone-ivory crescents + waning slivers
  6. Migrates all attached VFX idempotently from archive backup to native 1x
  7. Publishes atomically via revise_pixel_1x (preserving UIDs & immutable 2x backup)
  8. Runs audit_sprite_motion.py --strict, updates pixel_1x_overhaul_progress.json, and syncs sprite_list.xlsx!

Example:
  python3 tools/sprite_cleanup/forge_unit_1x.py \\
      --unit Humans/Alchemist/MadChemist \\
      --src /path/to/madchemist_base.jpg
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))

from asset_paths import ROOT
import build_batch_1x
import compile_archive_1x
import compose_action_1x
import migrate_vfx_1x
import pixelize_1x
import revise_pixel_1x
import rig_bake_1x as rb
import sync_1x_excel
import synth_idle_1x

# Faction-calibrated low-sat #1-#26 dark-fantasy accent tints
FACTION_ACCENTS: dict[str, tuple[int, int, int]] = {
    "Alchemist": (152, 206, 148),  # muted alchemy sage-emerald
    "Swamp": (146, 198, 134),      # muted bog-toxin green
    "Undead": (176, 162, 204),     # muted spectral plum-lavender
    "Void": (168, 138, 206),       # muted astral amethyst
    "Clockwork": (212, 178, 118),  # muted antique brass
    "Abyssal": (148, 204, 214),    # muted deep-sea celadon
    "Inferno": (218, 142, 92),     # muted ember ochre
    "Monk": (212, 186, 126),       # muted dharma gold
}

# Complete topology & choreography registry for all 44 remaining units (Alchemist 5 + Monsters 39)
UNIT_TOPOLOGIES: dict[str, dict[str, Any]] = {
    # --- Alchemist (5) ---
    "Humans/Alchemist/MadChemist": {"topology": "humanoid", "cloth": "left", "default_atk": "throw", "accent": (156, 210, 142)},
    "Humans/Alchemist/Pyromaniac": {"topology": "humanoid", "cloth": "left", "default_atk": "throw", "accent": (218, 144, 88)},
    "Humans/Alchemist/Toxicologist": {"topology": "humanoid", "cloth": "left", "default_atk": "throw", "accent": (146, 202, 152)},
    "Humans/Alchemist/Bapper": {"topology": "humanoid", "cloth": "none", "default_atk": "throw", "accent": (214, 168, 102)},
    "Humans/Alchemist/PlagueDoctor": {"topology": "humanoid", "cloth": "left", "default_atk": "cast", "accent": (148, 196, 164)},
    # --- Swamp (5) ---
    "Monsters/Swamp/Basilisk": {"topology": "quadruped", "default_atk": "bite"},
    "Monsters/Swamp/BogHag": {"topology": "humanoid", "cloth": "center", "default_atk": "cast"},
    "Monsters/Swamp/Hydra": {"topology": "amorphous", "default_atk": "lash"},
    "Monsters/Swamp/FungalGiant": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    "Monsters/Swamp/MireFiend": {"topology": "quadruped", "default_atk": "claw"},
    # --- Undead (6) ---
    "Monsters/Undead/Banshee": {"topology": "floating", "default_atk": "cast"},
    "Monsters/Undead/Abomination": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    "Monsters/Undead/DreadKnight": {"topology": "humanoid", "cloth": "left", "default_atk": "overhead"},
    "Monsters/Undead/Lich": {"topology": "floating", "default_atk": "cast"},
    "Monsters/Undead/GraveDigger": {"topology": "humanoid", "cloth": "none", "default_atk": "overhead"},
    "Monsters/Undead/Wraith": {"topology": "floating", "default_atk": "claw"},
    # --- Void (7) ---
    "Monsters/Void/RiftStalker": {"topology": "humanoid", "cloth": "left", "default_atk": "claw"},
    "Monsters/Void/AbyssTentacle": {"topology": "amorphous", "default_atk": "lash"},
    "Monsters/Void/AstralDevourer": {"topology": "amorphous", "default_atk": "bite"},
    "Monsters/Void/CosmicWeaver": {"topology": "floating", "default_atk": "cast"},
    "Monsters/Void/VoidLarva": {"topology": "amorphous", "default_atk": "bite"},
    "Monsters/Void/RiftColossus": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    "Monsters/Void/VoidBehemoth": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    # --- Clockwork (7) ---
    "Monsters/Clockwork/ClockworkSniper": {"topology": "humanoid", "cloth": "left", "default_atk": "throw"},
    "Monsters/Clockwork/TeslaCore": {"topology": "floating", "default_atk": "cast"},
    "Monsters/Clockwork/SawbladeScamp": {"topology": "quadruped", "default_atk": "claw"},
    "Monsters/Clockwork/GearProwler": {"topology": "quadruped", "default_atk": "bite"},
    "Monsters/Clockwork/ClockworkKing": {"topology": "floating", "default_atk": "slam"},
    "Monsters/Clockwork/FlameAutomaton": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    "Monsters/Clockwork/ShieldDrone": {"topology": "floating", "default_atk": "cast"},
    # --- Abyssal (8) ---
    "Monsters/Abyssal/CrabBrute": {"topology": "quadruped", "default_atk": "claw"},
    "Monsters/Abyssal/DrownedCaptain": {"topology": "humanoid", "cloth": "left", "default_atk": "overhead"},
    "Monsters/Abyssal/Siren": {"topology": "floating", "default_atk": "cast"},
    "Monsters/Abyssal/AnglerCultist": {"topology": "humanoid", "cloth": "center", "default_atk": "cast"},
    "Monsters/Abyssal/TideCaller": {"topology": "floating", "default_atk": "cast"},
    "Monsters/Abyssal/Krakenspawn": {"topology": "quadruped", "default_atk": "lash"},
    "Monsters/Abyssal/DeepseaHunter": {"topology": "humanoid", "cloth": "left", "default_atk": "horizontal"},
    "Monsters/Abyssal/BarnacleGolem": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    # --- Inferno (6) ---
    "Monsters/Inferno/Hellhound": {"topology": "quadruped", "default_atk": "bite"},
    "Monsters/Inferno/PitLord": {"topology": "humanoid", "cloth": "left", "default_atk": "slam"},
    "Monsters/Inferno/FireImp": {"topology": "humanoid", "cloth": "none", "default_atk": "claw"},
    "Monsters/Inferno/MagmaColossus": {"topology": "humanoid", "cloth": "none", "default_atk": "slam"},
    "Monsters/Inferno/BrimstoneDemon": {"topology": "humanoid", "cloth": "left", "default_atk": "overhead"},
    "Monsters/Inferno/FlameDancer": {"topology": "humanoid", "cloth": "left", "default_atk": "lash"},
}


def _infer_action_styles(
    anim_names: list[str],
    default_atk: str,
    accent: tuple[int, int, int],
) -> dict[str, tuple[str, tuple[int, int, int]]]:
    styles: dict[str, tuple[str, tuple[int, int, int]]] = {}
    for an in anim_names:
        low = an.lower()
        if low in ("idle", "run", "walk", "float", "move", "crawl", "fly", "hit", "death"):
            continue
        if "shield" in low or "guard" in low or "block" in low or "barrier" in low:
            styles[an] = ("shield", accent)
        elif "parry" in low:
            styles[an] = ("parry", accent)
        elif "dash" in low or "hop" in low or "leap" in low or "pounce" in low or "charge" in low:
            styles[an] = ("pounce" if ("pounce" in low or "leap" in low) else "dash", accent)
        elif "drink" in low or "brew" in low:
            styles[an] = ("drink", accent)
        elif "attack2" in low:
            alt = "overhead" if default_atk in ("horizontal", "claw", "bite") else ("uppercut" if default_atk == "overhead" else "cast")
            styles[an] = (alt, accent)
        elif "attack" in low:
            styles[an] = (default_atk, accent)
        elif any(k in low for k in ("cast", "breath", "spray", "ink", "wave", "eruption", "rain", "scream", "nova", "beam", "bomb", "throw", "toss", "potion")):
            styles[an] = ("throw" if ("bomb" in low or "throw" in low or "toss" in low or "potion" in low) else "cast", accent)
        elif any(k in low for k in ("whip", "pull", "lash", "tentacle")):
            styles[an] = ("lash", accent)
        else:
            styles[an] = (default_atk, accent)
    return styles


def build_open_stance_prompt(unit_id: str, visual_desc: str = "") -> str:
    """Generate the standardized Option C v3 single-image AI prompt (open silhouette + #1-#26 lineless style)."""
    unit_name = unit_id.split("/")[-1]
    subclass = unit_id.split("/")[1]
    spec = UNIT_TOPOLOGIES.get(unit_id, {})
    topo = spec.get("topology", "humanoid")
    stance_hint = {
        "floating": "levitating/floating calmly in mid-air with trailing robes/aura cleanly separated below",
        "quadruped": "low four-legged/crawling side-profile combat stance with head, torso, tail, and legs cleanly separated",
        "amorphous": "coiled upright side-profile creature silhouette with clear base, body, and striking tip",
    }.get(topo, "clean open-silhouette 3/4 side-view combat stance facing RIGHT with both arms and weapon held clearly away from the chest/torso and both legs clearly separated")
    desc_part = f" Character traits: {visual_desc}." if visual_desc else ""
    return (
        f"Single 2D dark-fantasy pixel art game sprite of {unit_name} ({subclass}), matching the exact visual style of the attached "
        f"lineless dark-fantasy reference sheet (#01 Berserker, #02 Blademaster, #05 Warlord, #12 Necromancer). "
        f"Pose: {stance_hint}.{desc_part} "
        f"Art direction: sleek lineless pixel art (NO thick black outlines, NO chibi proportions), limited 12-15 muted desaturated dark-fantasy colors "
        f"with cool dusky slate-plum shadows and crisp 2-tone flat shading, authentic 1x low-res pixel clusters, facing RIGHT. "
        f"Strict constraints: single character only, centered, pure transparent background, ZERO ground shadow, ZERO glowing aura/particles, ZERO text or grid."
    )


def _publish_layered_fallback(
    unit_id: str,
    base_arr: np.ndarray,
    logical_body_height: int,
    pivot: tuple[int, int],
    canvas: tuple[int, int],
    floating: bool,
    accent: tuple[int, int, int],
) -> dict[str, Any]:
    """Zero-detachment fallback when an unusual AI pose fragments under skeletal auto-rigging.

    Synthesizes 0.0px foot-locked layered Idle (synth_idle_1x), clean stride/hover Move, solid bone-ivory Hit,
    #02 Blademaster bone-ivory Attack1 + faction-signature Attack2/Specials, and crisp Death.
    """
    unit_name = unit_id.split("/")[-1]
    subclass = unit_id.split("/")[1]
    accent_hex = f"{accent[0]:02x}{accent[1]:02x}{accent[2]:02x}"
    (body_role, body_man), vfx_roles = build_batch_1x._discover_existing_contract(unit_id)
    stage_dir = build_batch_1x.WORK_ROOT / unit_name / "fallback_v3"
    stage_dir.mkdir(parents=True, exist_ok=True)

    base_im = Image.fromarray(base_arr, "RGBA")
    ys_b, xs_b = np.where(base_arr[:, :, 3] > 127)
    y_top, y_bot = int(ys_b.min()), int(ys_b.max())
    bh = max(1, y_bot - y_top + 1)

    if floating:
        idle_rig = {"mode": "floating", "n_frames": 8, "fps": 8.0, "hover_curve": [0, 0, -1, -1, -1, -1, 0, 0], "tail_split_y": None}
    else:
        idle_rig = {
            "mode": "grounded", "n_frames": 8, "fps": 8.0,
            "torso_split_y": y_top + int(round(bh * 0.74)), "head_split_y": y_top + int(round(bh * 0.30)),
            "breath_curve": [0, 0, 1, 1, 1, 1, 0, 0], "head_curve": [0, 0, 0, 1, 1, 1, 1, 0],
            "secondary_regions": [],
        }
    idle_f, _ = synth_idle_1x.synthesize_idle_frames(base_im, idle_rig)
    hit_f, hit_d, hit_fps = compose_action_1x.synthesize_hit_frames(base_im)

    cx = int(round((int(xs_b.min()) + int(xs_b.max())) * 0.52)) + (5 if canvas[0] >= 140 else 2)
    cy = int(round((y_top + y_bot) * 0.50))
    rx = max(16.0, min(34.0 if canvas[0] >= 140 else 22.0, (int(xs_b.max() - xs_b.min() + 1)) * 0.68))
    ry = max(14.0, min(26.0 if canvas[0] >= 140 else 18.0, bh * 0.56))

    body_anims = []
    for existing_anim in body_man["animations"]:
        aname = existing_anim["name"]
        low = aname.lower()
        folder = build_batch_1x._resolve_folder_case(unit_id, aname)
        if low == "idle":
            frames, durs, fps, loop = idle_f, [1.0] * len(idle_f), 8.0, True
        elif low == "hit":
            frames, durs, fps, loop = hit_f, hit_d, hit_fps, False
        elif low in ("run", "walk", "float", "move", "crawl", "fly"):
            if floating or low in ("float", "fly"):
                frames, durs, fps = compose_action_1x.synthesize_floating_move(base_im, lean_px=2, n_frames=6)
                fps = 9.0
            else:
                frames = compile_archive_1x.synthesize_grounded_move(base_im, n_frames=6, stride_px=(2 if canvas[0] >= 140 else 1))
                durs, fps = [1.0] * 6, (10.0 if low == "run" else 9.0)
            loop = True
        elif low == "death":
            frames, durs = compile_archive_1x.synthesize_generic_death(base_im)
            fps, loop = 8.0, False
        else:
            is_skill = low not in ("attack", "attack1")
            s_deg = 105.0 if is_skill else -138.0
            e_deg = -62.0 if is_skill else 54.0
            f0 = compose_action_1x.shift_sprite(base_im, -2, 0)
            f1 = compose_action_1x.shift_sprite(base_im, -4, 1)
            f2 = compose_action_1x.draw_pixel_slash_arc(
                compose_action_1x.shift_sprite(base_im, 4, 0),
                center=(cx, cy), radius_x=rx, radius_y=ry, start_deg=s_deg, end_deg=e_deg,
                thickness=4.8 if canvas[0] >= 140 else 3.4, outer_hex=accent_hex, inner_hex=accent_hex, tip_hex="f2eace",
            )
            f3 = compose_action_1x.draw_pixel_slash_arc(
                compose_action_1x.shift_sprite(base_im, 5, 0),
                center=(cx + 2, cy), radius_x=rx, radius_y=ry, start_deg=s_deg + (16 if not is_skill else -16), end_deg=e_deg,
                thickness=2.2, outer_hex=accent_hex, inner_hex=accent_hex, tip_hex="f2eace", thin_sliver=True,
            )
            if is_skill:
                arr2, arr3 = np.asarray(f2).copy(), np.asarray(f3).copy()
                v2, v3 = np.zeros_like(arr2), np.zeros_like(arr3)
                sc = 0.72 if canvas[0] <= 100 else 1.0
                rb.draw_faction_signature_vfx(v2, subclass, (cx + 4, cy), phase=0, scale=sc)
                rb.draw_faction_signature_vfx(v3, subclass, (cx + 6, cy), phase=1, scale=sc)
                f2 = Image.fromarray(rb.alpha_over_hard(arr2, v2), "RGBA")
                f3 = Image.fromarray(rb.alpha_over_hard(arr3, v3), "RGBA")
            f4 = compose_action_1x.shift_sprite(base_im, 2, 0)
            f5 = base_im.copy()
            frames, durs, fps, loop = [f0, f1, f2, f3, f4, f5], [0.85, 1.15, 0.9, 1.15, 0.95, 0.9], 10.0, bool(existing_anim["loop"])
        body_anims.append({
            "name": aname, "folder": folder, "fps": fps, "loop": loop,
            "frames": build_batch_1x._save_seq(stage_dir / folder, frames, durs),
        })

    staged_roles: dict[str, Any] = {
        unit_id: {
            "canvas": list(canvas), "pivot": list(pivot),
            "logical_body_height": int(logical_body_height), "is_effect": False, "animations": body_anims,
        }
    }
    for v_role, v_man in vfx_roles:
        vid, vname = v_role["id"], v_role["name"]
        v_pd = float(v_man.get("pixel_density", 2))
        v_div = 2 if v_pd >= 2.0 else 1
        v_off = v_man["scene"]["offset"]
        v_anims, v_canvas, v_pivot = [], None, None
        for va in v_man["animations"]:
            vaname = va["name"]
            vfolder = build_batch_1x._resolve_folder_case(vid, vaname)
            osz = va["frames"][0]["size"]
            v_canvas = [int(osz[0] // v_div), int(osz[1] // v_div)]
            v_pivot = [int(round(-v_off[0] / v_div)), int(round(-v_off[1] / v_div))]
            src_pngs = sorted(build_batch_1x._vfx_source_dir(f"{vid}/{vfolder}").glob("*.png"))
            v_frames, v_fps = migrate_vfx_1x.migrate_vfx_sequence(src_pngs, n_colors=14, target_fps=min(12.0, max(8.0, float(va["fps"]))))
            v_durs = [float(f["duration"]) for f in va["frames"]]
            if len(v_durs) != len(v_frames):
                v_durs = [1.0] * len(v_frames)
            v_anims.append({"name": vaname, "folder": vfolder, "fps": v_fps, "loop": bool(va["loop"]),
                            "frames": build_batch_1x._save_seq(stage_dir / f"VFX_{vname}_{vaname}", v_frames, v_durs)})
        staged_roles[vid] = {"canvas": v_canvas, "pivot": v_pivot, "is_effect": True, "animations": v_anims}
    return revise_pixel_1x.publish_unit_1x(unit_id, staged_roles, build_batch_1x.BACKUP_DIR)


def forge_unit(
    unit_id: str,
    src_path: Path,
    topology_override: str | None = None,
    target_h_override: int | None = None,
    sync_excel: bool = True,
) -> dict[str, Any]:
    (body_role, body_man), _ = build_batch_1x._discover_existing_contract(unit_id)
    unit_name = unit_id.split("/")[-1]
    subclass = unit_id.split("/")[1]

    # Exact canonical 1x canvas & pivot from manifest
    old_pd = float(body_man.get("pixel_density", 1))
    div = 2 if old_pd >= 2.0 else 1
    first_sz = body_man["animations"][0]["frames"][0]["size"]
    canvas = (int(first_sz[0] // div), int(first_sz[1] // div))
    old_off = body_man["scene"]["offset"]
    pivot = (int(round(-old_off[0] / div)), int(round(-old_off[1] / div)))

    default_h = int(body_role.get("logical_body_height") or 48)
    target_h = int(target_h_override or min(64, max(28, default_h)))
    if canvas[1] <= 100:
        target_h = min(target_h, 46)

    spec = UNIT_TOPOLOGIES.get(unit_id, {})
    topology = topology_override or spec.get("topology", "humanoid")
    floating = topology == "floating"
    accent = tuple(spec.get("accent", FACTION_ACCENTS.get(subclass, (212, 186, 126))))
    default_atk = spec.get("default_atk", "overhead")
    arc_scale = 0.72 if canvas[0] <= 100 else (0.82 if target_h <= 44 else 1.0)

    # 1. Extract clean RGBA raw master into concepts directory
    raw_dst = ROOT / f"docs/animation/sprite/concepts/{unit_name}/pixel_1x_20261127/raw/Base/000.png"
    build_batch_1x._extract_master(src_path, raw_dst)

    # 2. Pixelize & harmonize to #1-#26 14-color palette
    im_1x, _, _ = pixelize_1x.pixelize_master_to_canvas(
        raw_dst,
        target_height=target_h,
        canvas=canvas,
        pivot=pivot,
        n_colors=18,
    )
    base_arr, pal = rb.harmonize_to_house_style(np.asarray(im_1x), max_sat=0.56, sat_scale=0.82, n_colors=14)

    # 3. Auto-segment with matching topology & run anti-detachment cohesion gate BEFORE publishing!
    if topology == "quadruped":
        rig, _, _ = rb.auto_segment_quadruped(base_arr, harmonize=False)
    elif topology == "amorphous":
        rig, _, _ = rb.auto_segment_amorphous(base_arr, floating=False, harmonize=False)
    elif topology == "floating":
        rig, _, _ = rb.auto_segment_humanoid(base_arr, floating=True, harmonize=False)
    else:
        rig, _, _ = rb.auto_segment_humanoid(
            base_arr,
            floating=False,
            cloth_side=spec.get("cloth", "center"),
            harmonize=False,
        )

    probe_idle, _, _ = rb.bake_idle_house(rig, floating=floating, foot_lock_y=pivot[1])
    probe_run, _, _ = rb.bake_run_house(rig, floating=floating, foot_y=pivot[1])
    probe_hit, _, _ = rb.bake_hit_house(rig)
    cohesion_ok, base_c, max_c = rb.check_limb_cohesion(
        base_arr,
        [np.asarray(f) for f in (probe_idle + probe_run + probe_hit)],
        max_extra_components=2,
    )

    rig_mode = f"skeletal:{topology}"
    anim_names = [a["name"] for a in body_man["animations"]]
    action_styles = _infer_action_styles(anim_names, default_atk, accent)

    audit_cmd = [sys.executable, str(ROOT / "tools/sprite_cleanup/audit_sprite_motion.py"), "--strict", "--units", unit_id]
    if floating:
        audit_cmd.extend(["--floating", unit_id])

    if cohesion_ok:
        report = rb.publish_rigged_unit_1x(
            unit_id=unit_id,
            rig=rig,
            action_styles=action_styles,
            logical_body_height=target_h,
            pivot=pivot,
            canvas=canvas,
            floating=floating,
            arc_scale=arc_scale,
        )
        res = subprocess.run(audit_cmd, text=True, capture_output=True)
        if res.returncode != 0:
            print(f"[FALLBACK] {unit_id} failed skeletal motion audit -> switching cleanly to layered_fallback")
            cohesion_ok = False
    else:
        print(f"[FALLBACK] {unit_id} limb cohesion gate tripped (base={base_c}, max={max_c}) -> switching cleanly to layered_fallback")

    if not cohesion_ok:
        rig_mode = "layered_fallback"
        report = _publish_layered_fallback(unit_id, base_arr, target_h, pivot, canvas, floating, accent)
        res = subprocess.run(audit_cmd, text=True, capture_output=True)
        if res.returncode != 0:
            raise RuntimeError(f"Fallback motion audit also failed for {unit_id}:\n{res.stdout}\n{res.stderr}")

    # 6. Update progress tracker JSON (record rig_mode for morning review transparency)
    prog_path = ROOT / "docs/animation/sprite/pixel_1x_overhaul_progress.json"
    if prog_path.is_file():
        prog = json.loads(prog_path.read_text(encoding="utf-8"))
        mb = prog.setdefault("method_breakdown", {})
        ai_list = mb.setdefault("brand_new_ai_1x_redrawn", [])
        arch_list = mb.setdefault("archive_dark_fantasy_1x_recompiled", [])
        if unit_id not in ai_list:
            ai_list.append(unit_id)
        if unit_id in arch_list:
            arch_list.remove(unit_id)
        prog.setdefault("rig_modes", {})[unit_id] = rig_mode
        prog_path.write_text(json.dumps(prog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    # 7. Sync Excel & verify character names
    if sync_excel:
        sync_1x_excel.sync_units([unit_id])
        subprocess.check_call([sys.executable, str(ROOT / "tools/sprite_cleanup/sync_character_names.py")])

    print(f"FORGED Option C v3 [{rig_mode}]: {unit_id} ({len(pal)} colors, canvas={canvas}, audit=PASS)")
    return report


def main() -> int:
    ap = argparse.ArgumentParser(description="Option C v3 single-image character forge CLI (with anti-detachment fallback)")
    ap.add_argument("--unit", required=True, help="Canonical unit id, e.g. Humans/Alchemist/MadChemist")
    ap.add_argument("--src", help="Path to AI-generated single Base image (JPG/PNG)")
    ap.add_argument("--print-prompt", action="store_true", help="Print the open-stance #1-#26 lineless prompt for --unit and exit")
    ap.add_argument("--desc", default="", help="Optional visual trait summary for --print-prompt")
    ap.add_argument("--topology", choices=["humanoid", "floating", "quadruped", "amorphous"], default=None)
    ap.add_argument("--target-height", type=int, default=None)
    ap.add_argument("--no-excel", action="store_true", help="Skip immediate Excel sync (batch sync at end)")
    args = ap.parse_args()
    if args.print_prompt:
        print(build_open_stance_prompt(args.unit, args.desc))
        return 0
    if not args.src:
        ap.error("--src is required unless --print-prompt is set")
    forge_unit(args.unit, Path(args.src), args.topology, args.target_height, sync_excel=not args.no_excel)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
