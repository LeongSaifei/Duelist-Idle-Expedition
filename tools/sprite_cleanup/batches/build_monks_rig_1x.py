#!/usr/bin/env python3
"""Build & publish all 5 Monk units using Option C v2 (single AI Base + 2D Skeleton Rig + #1-#26 VFX).

Uses the 5 already-saved AI Base masters under docs/animation/sprite/concepts/<Unit>/pixel_1x_20261127/raw/Base/000.png
(zero additional AI quota!) and compiles every contract animation in #1-#26 house style:
  1. Humans/Monk/IronFist     (grounded, steel gauntlets + saffron sash, golden/celadon chi crescents)
  2. Humans/Monk/WindDancer   (grounded, flowing teal waist ribbon, sage gale crescent & wind wisps)
  3. Humans/Monk/DrunkenFist  (grounded, raised clay gourd + crimson sash, gourd drink & drunken strikes)
  4. Humans/Monk/ZenMaster    (floating meditating lotus sage, golden dharma wave & barrier ring)
  5. Humans/Monk/TigerClaw    (grounded, dual steel claws + tiger pelt, triple claw rakes & pounce)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from asset_paths import ROOT
import pixelize_1x
import rig_bake_1x as rb


def _load_harmonized_base(unit_name: str, target_h: int, pivot: tuple[int, int]) -> tuple[np.ndarray, np.ndarray]:
    raw_base = ROOT / f"docs/animation/sprite/concepts/{unit_name}/pixel_1x_20261127/raw/Base/000.png"
    if not raw_base.is_file():
        raise FileNotFoundError(f"Missing AI Base master: {raw_base}")
    im_1x, _, _ = pixelize_1x.pixelize_master_to_canvas(
        raw_base,
        target_height=target_h,
        canvas=(162, 162),
        pivot=pivot,
        n_colors=18,
    )
    arr, pal = rb.harmonize_to_house_style(np.asarray(im_1x), max_sat=0.56, sat_scale=0.82, n_colors=14)
    return arr, pal


def _build_ironfist_custom_rig(base: np.ndarray) -> rb.SkeletonRig:
    """Precision custom segmentation for IronFist (with torso inpainting behind left iron gauntlet)."""
    occ = base[:, :, 3] > 127
    yy, xx = np.mgrid[0:162, 0:162]
    r_ch = base[:, :, 0].astype(np.int16)
    g_ch = base[:, :, 1].astype(np.int16)
    b_ch = base[:, :, 2].astype(np.int16)
    is_steel = (b_ch >= r_ch - 14) & (r_ch < 190)
    is_saffron = (r_ch > b_ch + 28) & (g_ch > b_ch + 12)

    m_head = occ & (yy <= 60) & (xx >= 79) & (xx <= 89)
    m_arm_back = occ & (
        ((xx <= 76) & (yy >= 60) & (yy <= 73))
        | ((xx >= 76) & (xx <= 81) & (yy >= 62) & (yy <= 72) & is_steel)
    )
    m_arm_front = occ & (xx >= 89) & (yy >= 58) & (yy <= 73)
    m_cloth = occ & (yy >= 77) & (yy <= 96) & (xx >= 77) & (xx <= 88) & (is_saffron | ((xx >= 80) & (xx <= 86)))
    m_leg_back = occ & (yy >= 77) & (xx <= 82) & (~m_cloth)
    m_leg_front = occ & (yy >= 77) & (xx >= 85) & (~m_cloth)
    m_torso = occ & ~(m_head | m_arm_back | m_arm_front | m_cloth | m_leg_back | m_leg_front)

    def cut(m: np.ndarray) -> np.ndarray:
        p = np.zeros_like(base)
        p[m] = base[m]
        return p

    p_head, p_torso = cut(m_head), cut(m_torso)
    p_ab, p_af = cut(m_arm_back), cut(m_arm_front)
    p_cloth, p_lb, p_lf = cut(m_cloth), cut(m_leg_back), cut(m_leg_front)

    skin_mid = rb.sample_median_color(base, 83, 64, 2)
    skin_dark = rb.sample_median_color(base, 80, 61, 2)
    saffron_mid = rb.sample_median_color(base, 86, 68, 2)
    belt_dark = rb.sample_median_color(base, 82, 74, 2)
    pants_dark = rb.sample_median_color(base, 76, 82, 2)

    for y in range(62, 73):
        for x in range(76, 82):
            if p_torso[y, x, 3] <= 127:
                if y >= 71:
                    p_torso[y, x] = belt_dark
                elif x >= 79 and y >= 66:
                    p_torso[y, x] = saffron_mid
                elif x >= 77:
                    p_torso[y, x] = skin_mid if (x + y) % 3 != 0 else skin_dark

    rb.patch_joint_cap(p_ab, 76, 63, 3.2, skin_mid)
    rb.patch_joint_cap(p_af, 89, 64, 3.2, skin_mid)
    rb.patch_joint_cap(p_head, 84, 61, 2.2, skin_dark)
    rb.patch_joint_cap(p_lb, 79, 78, 4.0, pants_dark)
    rb.patch_joint_cap(p_lf, 87, 78, 4.0, pants_dark)
    rb.patch_joint_cap(p_cloth, 83, 77, 2.5, saffron_mid)

    bones = [
        rb.BoneSpec("root", None, (83.0, 101.0), 0),
        rb.BoneSpec("pelvis", "root", (83.0, 77.0), 0),
        rb.BoneSpec("leg_back", "pelvis", (78.0, 79.0), 10, p_lb, sockets={"foot_back": (67.0, 100.0)}),
        rb.BoneSpec("leg_front", "pelvis", (88.0, 79.0), 12, p_lf, sockets={"foot_front": (96.0, 100.0)}),
        rb.BoneSpec("cloth", "pelvis", (83.0, 77.0), 16, p_cloth, sockets={"cloth_tip": (84.0, 94.0)}),
        rb.BoneSpec("torso", "pelvis", (83.0, 76.0), 20, p_torso, sockets={"chest": (84.0, 66.0)}),
        rb.BoneSpec("head", "torso", (84.0, 61.0), 25, p_head, sockets={"crown": (84.0, 51.0)}),
        rb.BoneSpec("arm_front", "torso", (89.0, 64.0), 18, p_af, sockets={"hand_front": (100.0, 64.0)}),
        rb.BoneSpec("arm_back", "torso", (76.0, 63.0), 30, p_ab, sockets={"hand_back": (79.0, 65.0)}),
    ]
    return rb.SkeletonRig(bones)


MONK_SPECS: list[dict[str, Any]] = [
    {
        "unit_id": "Humans/Monk/IronFist",
        "target_h": 51,
        "pivot": (81, 101),
        "floating": False,
        "custom_rig": _build_ironfist_custom_rig,
        "sway_amp": 1.0,
        "actions": {
            "attack1": ("horizontal", (212, 186, 126)),
            "attack2": ("uppercut", (162, 214, 196)),
            "parry": ("parry", (212, 186, 126)),
        },
    },
    {
        "unit_id": "Humans/Monk/WindDancer",
        "target_h": 44,
        "pivot": (81, 102),
        "floating": False,
        "cloth_side": "left",
        "sway_amp": 0.95,
        "arc_scale": 0.80,
        "actions": {
            "attack": ("overhead", (148, 206, 194)),
            "step_dash": ("dash", (158, 214, 202)),
        },
    },
    {
        "unit_id": "Humans/Monk/DrunkenFist",
        "target_h": 51,
        "pivot": (81, 100),
        "floating": False,
        "cloth_side": "left",
        "sway_amp": 1.15,
        "actions": {
            "attack1": ("horizontal", (214, 152, 92)),
            "attack2": ("overhead", (202, 118, 86)),
            "drink": ("drink", (218, 166, 98)),
        },
    },
    {
        "unit_id": "Humans/Monk/ZenMaster",
        "target_h": 52,
        "pivot": (81, 93),
        "floating": True,
        "cloth_side": "center",
        "sway_amp": 0.9,
        "actions": {
            "attack": ("palm_wave", (218, 192, 122)),
            "shield": ("shield", (218, 192, 122)),
        },
    },
    {
        "unit_id": "Humans/Monk/TigerClaw",
        "target_h": 51,
        "pivot": (81, 100),
        "floating": False,
        "cloth_side": "center",
        "sway_amp": 1.0,
        "actions": {
            "attack1": ("claw", (196, 112, 88)),
            "attack2": ("overhead", (218, 174, 96)),
            "pounce": ("pounce", (218, 174, 96)),
        },
    },
]


def main() -> int:
    results = []
    for spec in MONK_SPECS:
        uid = spec["unit_id"]
        uname = uid.split("/")[-1]
        base, pal = _load_harmonized_base(uname, spec["target_h"], spec["pivot"])
        if "custom_rig" in spec:
            rig = spec["custom_rig"](base)
        else:
            rig, _, _ = rb.auto_segment_humanoid(
                base,
                floating=spec["floating"],
                cloth_side=spec.get("cloth_side", "center"),
                harmonize=False,
            )
        res = rb.publish_rigged_unit_1x(
            unit_id=uid,
            rig=rig,
            action_styles=spec["actions"],
            logical_body_height=spec["target_h"],
            pivot=spec["pivot"],
            floating=spec["floating"],
            sway_amp=spec.get("sway_amp", 1.0),
            arc_scale=spec.get("arc_scale", 1.0),
        )
        results.append(res)
        print(f"Published Option C v2: {uid} ({len(pal)} harmonized colors)")

    # Update progress JSON: move the 5 Monks to brand_new_ai_1x_redrawn & clear partial_masters_saved
    prog_path = ROOT / "docs/animation/sprite/pixel_1x_overhaul_progress.json"
    if prog_path.is_file():
        prog = json.loads(prog_path.read_text(encoding="utf-8"))
        monk_ids = [s["unit_id"] for s in MONK_SPECS]
        mb = prog.setdefault("method_breakdown", {})
        ai_list = mb.setdefault("brand_new_ai_1x_redrawn", [])
        arch_list = mb.setdefault("archive_dark_fantasy_1x_recompiled", [])
        for mid in monk_ids:
            if mid not in ai_list:
                ai_list.append(mid)
            if mid in arch_list:
                arch_list.remove(mid)
        # Clear completed monks from partial_masters_saved
        pms = prog.get("partial_masters_saved", {})
        for mid in monk_ids:
            pms.pop(mid, None)
        prog["partial_masters_saved"] = pms
        prog["pipeline_note"] = (
            "Option C v2 (single AI Base + 2D Skeleton Rig + #1-#26 house-style bone-ivory crescent VFX) "
            "deployed for all 5 Monks (30/74 AI-based total, 44 archive-recompiled pending 05:56 auto-upgrade)."
        )
        prog_path.write_text(json.dumps(prog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Updated progress tracker: {len(ai_list)} AI-based / {len(arch_list)} archive-recompiled")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
