#!/usr/bin/env python3
"""Unit tests for the Option C v2 skeletal rig & #1-#26 house-style VFX baker."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import rig_bake_1x as rb


def _make_synthetic_warrior() -> np.ndarray:
    arr = np.zeros((162, 162, 4), dtype=np.uint8)
    # Boots/legs (y=79..101)
    arr[79:102, 74:79] = [44, 38, 56, 255]
    arr[79:102, 84:89] = [44, 38, 56, 255]
    # Center cloth (y=79..93)
    arr[79:94, 79:84] = [210, 152, 48, 255]
    # Torso (y=62..79)
    arr[62:79, 76:87] = [190, 130, 88, 255]
    # Arms (left x=68..75, right x=88..97)
    arr[63:71, 68:76] = [120, 140, 165, 255]
    arr[63:71, 87:97] = [120, 140, 165, 255]
    # Head (y=52..62)
    arr[52:62, 78:85] = [220, 174, 136, 255]
    return arr


class TestRigBake1x(unittest.TestCase):
    def test_harmonize_enforces_house_palette_and_saturation(self):
        arr = _make_synthetic_warrior()
        # Add an overly neon pixel
        arr[66:69, 92:96] = [0, 255, 255, 255]
        graded, pal = rb.harmonize_to_house_style(arr, max_sat=0.56, n_colors=14)
        self.assertLessEqual(len(pal), 14)
        alpha = graded[:, :, 3]
        self.assertTrue(np.all((alpha == 0) | (alpha == 255)))
        occ = alpha > 127
        rgb = graded[occ, :3].astype(np.float32) / 255.0
        mx, mn = rgb.max(axis=1), rgb.min(axis=1)
        sat = np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0.0)
        self.assertLessEqual(float(np.percentile(sat, 95)), 0.60)

    def test_auto_segment_and_grounded_idle_zero_foot_drift(self):
        base = _make_synthetic_warrior()
        rig, graded, pal = rb.auto_segment_humanoid(base, floating=False, cloth_side="center")
        frames, durs, fps = rb.bake_idle_house(rig, floating=False, foot_lock_y=101)
        self.assertEqual(len(frames), 8)
        self.assertEqual(fps, 8.0)
        foot_ys = []
        for f in frames:
            a = np.asarray(f)
            self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))
            foot_ys.append(int(np.where(a[:, :, 3] > 127)[0].max()))
        self.assertEqual(max(foot_ys) - min(foot_ys), 0)

    def test_house_crescent_and_strike_styles_binary_alpha(self):
        base = _make_synthetic_warrior()
        rig, _, _ = rb.auto_segment_humanoid(base, floating=False)
        for style in ("horizontal", "uppercut", "overhead", "claw", "palm_wave", "parry", "dash", "pounce", "drink", "shield"):
            frames, durs, fps = rb.bake_strike_house(rig, style=style, accent_rgb=(150, 210, 220))
            self.assertEqual(len(frames), 6)
            self.assertGreaterEqual(fps, 8.0)
            self.assertLessEqual(fps, 12.0)
            for f in frames:
                a = np.asarray(f)
                self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))

    def test_auto_segment_floating_idle_and_strike(self):
        base = _make_synthetic_warrior()
        rig, _, _ = rb.auto_segment_humanoid(base, floating=True)
        frames, durs, fps = rb.bake_idle_house(rig, floating=True)
        self.assertEqual(len(frames), 8)
        self.assertEqual(fps, 8.0)
        for f in frames:
            a = np.asarray(f)
            self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))

    def test_auto_segment_quadruped_and_amorphous(self):
        # Horizontal quadruped beast (44x28)
        quad = np.zeros((162, 162, 4), dtype=np.uint8)
        quad[74:92, 62:102] = [132, 68, 52, 255]
        quad[90:102, 68:74] = [82, 42, 38, 255]
        quad[90:102, 92:98] = [82, 42, 38, 255]
        q_rig, _, _ = rb.auto_segment_quadruped(quad)
        q_idle, _, _ = rb.bake_idle_house(q_rig, floating=False, foot_lock_y=101)
        self.assertEqual(len(q_idle), 8)
        for style in ("bite", "lash", "throw", "cast", "slam"):
            frames, _, _ = rb.bake_strike_house(q_rig, style=style)
            self.assertEqual(len(frames), 6)
            for f in frames:
                a = np.asarray(f)
                self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))

        # Tall tentacle / serpent amorphous shape
        amorph = np.zeros((162, 162, 4), dtype=np.uint8)
        amorph[52:102, 74:90] = [94, 58, 126, 255]
        a_rig, _, _ = rb.auto_segment_amorphous(amorph)
        a_idle, _, _ = rb.bake_idle_house(a_rig, floating=False, foot_lock_y=101)
        self.assertEqual(len(a_idle), 8)
        a_lash, _, _ = rb.bake_strike_house(a_rig, style="lash")
        self.assertEqual(len(a_lash), 6)

    def test_faction_signature_vfx_and_limb_cohesion_gate(self):
        # Faction VFX binary alpha across all 6 faction families
        for fac in ("Undead", "Void", "Warlock", "Clockwork", "Inferno", "Alchemist", "Swamp", "Abyssal", "Monk"):
            vfx = np.zeros((162, 162, 4), dtype=np.uint8)
            rb.draw_faction_signature_vfx(vfx, fac, (92.0, 72.0), phase=0)
            self.assertTrue(np.all((vfx[:, :, 3] == 0) | (vfx[:, :, 3] == 255)))
            self.assertGreater(int(np.sum(vfx[:, :, 3] > 127)), 4)

        # Cohesion gate passes connected hero, catches artificially detached limbs
        base = _make_synthetic_warrior()
        ok, base_c, max_c = rb.check_limb_cohesion(base, [base], max_extra_components=2)
        self.assertTrue(ok)
        broken = base.copy()
        broken[20:28, 20:28] = [200, 180, 160, 255]
        broken[20:28, 130:138] = [200, 180, 160, 255]
        broken[120:128, 20:28] = [200, 180, 160, 255]
        ok_broken, _, _ = rb.check_limb_cohesion(base, [broken], max_extra_components=2)
        self.assertFalse(ok_broken)

    def test_hit_f0_is_solid_ivory_silhouette(self):
        base = _make_synthetic_warrior()
        rig, _, _ = rb.auto_segment_humanoid(base, floating=False)
        frames, durs, fps = rb.bake_hit_house(rig)
        self.assertEqual(len(frames), 4)
        a0 = np.asarray(frames[0])
        occ = a0[:, :, 3] > 127
        self.assertTrue(np.any(occ))
        self.assertTrue(np.all(a0[occ] == np.array(rb.HOUSE_IVORY, dtype=np.uint8)))

    def test_v4_grade_profile_and_weapon_archetypes(self):
        # Dark synthetic monster should lift into readable #01-#26 luminance without losing binary alpha
        dark = _make_synthetic_warrior().copy()
        occ0 = dark[:, :, 3] > 127
        dark[occ0, :3] = (dark[occ0, :3].astype(np.float32) * 0.35).astype(np.uint8)
        graded, pal = rb.grade_to_original_profile(dark, profile_name="monster_inferno")
        self.assertLessEqual(len(pal), 12)
        self.assertTrue(np.all((graded[:, :, 3] == 0) | (graded[:, :, 3] == 255)))
        rgb_g = graded[graded[:, :, 3] > 127, :3].astype(np.float32) / 255.0
        lum_g = 0.2126 * rgb_g[:, 0] + 0.7152 * rgb_g[:, 1] + 0.0722 * rgb_g[:, 2]
        self.assertGreater(float(np.percentile(lum_g, 90)), 0.42)

        # Every v4 combat archetype must produce 6 binary-alpha frames
        rig, _, _ = rb.auto_segment_humanoid(graded, floating=False)
        for arch, elem in [
            ("blade_horizontal", "steel"), ("blade_overhead", "steel"), ("blade_uppercut", "steel"),
            ("spear_thrust", "water"), ("heavy_slam", "fire"), ("fist_punch", "steel"),
            ("claw_rake", "void"), ("ranged_bow", "steel"), ("ranged_gun", "steel"),
            ("laser_aim", "steel"), ("ranged_throw", "toxin"), ("magic_orb", "frost"),
            ("breath_stream", "fire"), ("breath_stream", "frost"), ("breath_stream", "sonic"),
            ("breath_stream", "water"), ("breath_stream", "toxin"),
            ("monster_bite", "fire"), ("whip_lash", "fire"), ("support_aura", "arcane"),
            ("shield", "arcane"), ("parry", "steel"), ("drink", "toxin"), ("dash", "void"), ("pounce", "fire"),
            ("magma_eruption", "fire"), ("pincer_crush", "water"), ("saw_sparks", "steel"),
            ("laser_pulse", "electric"), ("hook_chain", "water"), ("blackhole_vortex", "void"),
            ("rift_crack", "void"), ("gravity_web", "void"), ("meteor_rain", "fire"),
            ("lure_flash", "water"), ("heal_cross", "toxin"), ("regen_spiral", "toxin"),
            ("grave_summon", "toxin"), ("steam_vent", "steel"), ("vanish_smoke", "void"),
            ("silence_seal", "void"), ("time_clock", "arcane"), ("flag_rally", "steel"),
            ("trap_snap", "steel"), ("ink_splatter", "toxin"), ("tidal_wave", "water"),
            ("triple_venom_bite", "toxin"), ("hover_glide", "void"),
        ]:
            frames, durs, fps = rb.bake_v4_strike(rig, archetype=arch, accent_rgb=(210, 180, 110), element=elem)
            self.assertEqual(len(frames), 6)
            self.assertEqual(len(durs), 6)
            for f in frames:
                a = np.asarray(f)
                self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))

    def test_option_c_v6_smear_and_weight_classed_budgets(self):
        base = _make_synthetic_warrior()
        rig, _, _ = rb.auto_segment_humanoid(base, floating=False)
        base_im = Image.fromarray(base, "RGBA")
        cases = [
            ("agile", "blade_horizontal", 8, 3, 13.0),
            ("martial", "blade_overhead", 8, 3, 11.5),
            ("martial", "blade_uppercut", 8, 3, 11.5),
            ("martial", "spear_thrust", 8, 3, 11.5),
            ("caster", "breath_stream", 8, 3, 11.0),
            ("precision", "ranged_bow", 8, 3, 11.5),
            ("precision", "ranged_gun", 8, 3, 11.5),
            ("precision", "laser_pulse", 8, 3, 11.5),
            ("agile", "saw_sparks", 8, 3, 13.0),
            ("titan", "heavy_slam", 10, 5, 10.5),
            ("titan", "monster_bite", 10, 5, 10.5),
            ("agile", "claw_rake", 8, 3, 13.0),
        ]
        for wc, arch, exp_n, exp_cf, exp_fps in cases:
            frames, durs, fps, cf = rb.bake_v6_strike(
                rig, archetype=arch, accent_rgb=(216, 178, 108), weight_class=wc,
            )
            self.assertEqual(len(frames), exp_n)
            self.assertEqual(len(durs), exp_n)
            self.assertEqual(cf, exp_cf)
            self.assertAlmostEqual(fps, exp_fps)
            for f in frames:
                a = np.asarray(f)
                self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))
            mp_frames, mp_durs, mp_fps, mp_cf = rb.bake_v6_multipose_strike(
                base_im, archetype=arch, accent_rgb=(216, 178, 108), weight_class=wc,
            )
            self.assertEqual(len(mp_frames), exp_n)
            self.assertEqual(mp_cf, exp_cf)
            self.assertAlmostEqual(mp_fps, exp_fps)
            for f in mp_frames:
                a = np.asarray(f)
                self.assertTrue(np.all((a[:, :, 3] == 0) | (a[:, :, 3] == 255)))


if __name__ == "__main__":
    unittest.main()
