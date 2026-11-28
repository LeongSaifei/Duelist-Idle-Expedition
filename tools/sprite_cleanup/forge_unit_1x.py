#!/usr/bin/env python3
"""Unified One-Command Option C v5 Character Forge CLI.

Supports BOTH:
  - Multi-pose hand-drawn AI keyframes (automatically detected in concepts/<Unit>/pixel_1x_20261127/raw/,
    graded with Base's exact locked palette for zero color flicker across Run/Attack/Skill/Death!)
  - Single-image AI Base + 2D hierarchical skeletal rig (with strengthened anti-detachment cohesion gate
    and cohesion-safe layered fallback sharing the exact same bespoke v5 VFX)

Every one of the 74 overhauled characters (Humans 33 + Monsters 41) has an individually calibrated
entry in `UNIT_TOPOLOGIES`:
  - Color profile + per-unit tone/saturation overrides calibrated to #01-#38 originals
  - Exact weapon-, range-, and monster-authentic bespoke v5 VFX per action slot (30+ distinct VFX)
  - Optional per-action weapon/muzzle/lure origin_rel calibration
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

FACTION_ACCENTS: dict[str, tuple[int, int, int]] = {
    "Alchemist": (146, 214, 134),
    "Assassin": (176, 158, 224),
    "Knight": (232, 194, 114),
    "Monk": (236, 194, 116),
    "Ranger": (218, 194, 130),
    "Samurai": (224, 204, 154),
    "Warlock": (186, 152, 236),
    "Swamp": (152, 214, 134),
    "Undead": (174, 168, 224),
    "Void": (182, 148, 234),
    "Clockwork": (232, 188, 102),
    "Abyssal": (140, 216, 226),
    "Inferno": (244, 138, 68),
}

# Individually polished Option C v5 registry for ALL 74 overhauled characters (Humans 33 + Monsters 41).
# Action tuples: (archetype, element) or (archetype, element, origin_rel_xy)
UNIT_TOPOLOGIES: dict[str, dict[str, Any]] = {
    # ===================== HUMANS (33) =====================
    # --- Alchemist (5) ---
    "Humans/Alchemist/Bapper": {
        "topology": "humanoid", "cloth": "none", "profile": "human_bright", "element": "fire",
        "accent": (236, 176, 94), "default_atk": "ranged_throw",
        "actions": {"attack": ("ranged_throw", "fire")},
    },
    "Humans/Alchemist/MadChemist": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "toxin",
        "accent": (144, 218, 128), "default_atk": "ranged_throw",
        "actions": {"attack": ("ranged_throw", "toxin"), "drink_potion": ("drink", "toxin")},
    },
    "Humans/Alchemist/PlagueDoctor": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "toxin",
        "accent": (134, 216, 162), "default_atk": "spear_thrust",
        "color_overrides": {"sat_boost": 1.48, "p10_anchor": 0.13},
        "actions": {"attack": ("spear_thrust", "toxin"), "heal": ("heal_cross", "toxin")},
    },
    "Humans/Alchemist/Pyromaniac": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "fire",
        "accent": (246, 144, 70), "default_atk": "breath_stream",
        "actions": {"attack": ("breath_stream", "fire"), "fire_wave": ("breath_stream", "fire")},
    },
    "Humans/Alchemist/Toxicologist": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "toxin",
        "accent": (138, 218, 124), "default_atk": "ranged_throw",
        "color_overrides": {"p10_anchor": 0.11, "med_L": 0.30, "sat_boost": 1.52},
        "actions": {"attack": ("ranged_throw", "toxin"), "toss": ("breath_stream", "toxin")},
    },
    # --- Assassin (6) ---
    "Humans/Assassin/Duelist": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "steel",
        "accent": (228, 208, 152), "default_atk": "blade_horizontal",
        "poses": {"attack1": "Atk", "attack2": "Atk"},
        "actions": {"attack1": ("blade_horizontal", "steel"), "attack2": ("spear_thrust", "steel")},
    },
    "Humans/Assassin/Nightstalker": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "void",
        "accent": (172, 150, 222), "default_atk": "claw_rake",
        "poses": {"attack1": "Atk", "attack2": "Atk"},
        "actions": {"attack1": ("claw_rake", "void"), "attack2": ("blade_horizontal", "void"), "shadowstep": ("dash", "void"), "runfast": ("dash", "void")},
    },
    "Humans/Assassin/PhantomThief": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "void",
        "accent": (182, 158, 228), "default_atk": "blade_horizontal",
        "color_overrides": {"p90_L": 0.68, "p10_anchor": 0.12, "max_gain": 2.35},
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("blade_horizontal", "void"), "vanish": ("vanish_smoke", "void")},
    },
    "Humans/Assassin/Poisoner": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "toxin",
        "accent": (134, 216, 132), "default_atk": "ranged_throw",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("ranged_throw", "toxin"), "roll": ("dash", "toxin"), "smoke": ("breath_stream", "toxin")},
    },
    "Humans/Assassin/ShadowBlade": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "void",
        "accent": (168, 156, 226), "default_atk": "blade_horizontal",
        "color_overrides": {"p90_L": 0.68, "max_gain": 2.35},
        "poses": {"attack1": "Atk", "attack2": "Atk"},
        "actions": {"attack1": ("blade_horizontal", "void"), "attack2": ("blade_uppercut", "void"), "slide": ("dash", "void"), "crouch": ("parry", "void")},
    },
    "Humans/Assassin/Shinobi": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "steel",
        "accent": (198, 202, 224), "default_atk": "blade_horizontal",
        "poses": {"attack1": "Atk", "shurikenthrow": "Atk"},
        "actions": {"attack1": ("blade_horizontal", "steel"), "shurikenthrow": ("ranged_throw", "steel")},
    },
    # --- Knight (4) ---
    "Humans/Knight/Banneret": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "steel",
        "accent": (236, 192, 102), "default_atk": "spear_thrust",
        "poses": {"attack1": "Atk_Spear", "flagplant": "FlagPlant"},
        "actions": {"attack1": ("spear_thrust", "steel", (0.86, 0.56)), "flagplant": ("flag_rally", "steel")},
    },
    "Humans/Knight/Crusader": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "arcane",
        "accent": (240, 206, 118), "default_atk": "blade_overhead",
        "poses": {"attack1": ("Atk1_Wind", "Atk2_Cleave"), "attack2": ("Atk1_Wind", "Atk2_Cleave")},
        "actions": {"attack1": ("blade_overhead", "arcane"), "attack2": ("blade_horizontal", "arcane")},
    },
    "Humans/Knight/Guardian": {
        "topology": "humanoid", "cloth": "center", "profile": "human_bright", "element": "steel",
        "accent": (152, 202, 236), "default_atk": "spear_thrust",
        "color_overrides": {"p90_L": 0.72, "max_gain": 2.35},
        "poses": {"attack1": "Atk_Thrust", "attack2": "Atk_Thrust", "block": "Block"},
        "actions": {"attack1": ("spear_thrust", "steel"), "attack2": ("blade_overhead", "steel"), "block": ("shield", "steel")},
    },
    "Humans/Knight/Inquisitor": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "void",
        "accent": (222, 128, 174), "default_atk": "whip_lash",
        "poses": {"attack": "Atk_Flail", "silence_cast": "Silence_Cast"},
        "actions": {"attack": ("whip_lash", "void"), "silence_cast": ("silence_seal", "void")},
    },
    # --- Monk (5) ---
    "Humans/Monk/DrunkenFist": {
        "topology": "humanoid", "cloth": "center", "profile": "human_bright", "element": "steel",
        "accent": (236, 186, 106), "default_atk": "fist_punch",
        "actions": {"attack1": ("fist_punch", "steel"), "attack2": ("fist_punch", "steel"), "drink": ("drink", "steel")},
    },
    "Humans/Monk/IronFist": {
        "topology": "humanoid", "cloth": "center", "profile": "human_bright", "element": "steel",
        "accent": (238, 196, 116), "default_atk": "fist_punch",
        "actions": {"attack1": ("fist_punch", "steel"), "attack2": ("fist_punch", "steel"), "parry": ("parry", "steel")},
    },
    "Humans/Monk/TigerClaw": {
        "topology": "humanoid", "cloth": "center", "profile": "human_bright", "element": "fire",
        "accent": (240, 166, 92), "default_atk": "claw_rake",
        "actions": {"attack1": ("claw_rake", "fire"), "attack2": ("claw_rake", "fire"), "pounce": ("pounce", "fire")},
    },
    "Humans/Monk/WindDancer": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "water",
        "accent": (144, 220, 208), "default_atk": "fist_punch",
        "actions": {"attack": ("fist_punch", "water"), "step_dash": ("dash", "water")},
    },
    "Humans/Monk/ZenMaster": {
        "topology": "floating", "profile": "human_bright", "element": "arcane",
        "accent": (242, 206, 116), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "arcane"), "shield": ("shield", "arcane")},
    },
    # --- Ranger (6) ---
    "Humans/Ranger/Ballista": {
        "topology": "humanoid", "cloth": "none", "profile": "human_bright", "element": "steel",
        "accent": (222, 194, 134), "default_atk": "ranged_bow",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("ranged_bow", "steel")},
    },
    "Humans/Ranger/Cannoneer": {
        "topology": "humanoid", "cloth": "none", "profile": "human_bright", "element": "fire",
        "accent": (246, 152, 74), "default_atk": "ranged_gun",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("ranged_gun", "fire")},
    },
    "Humans/Ranger/Falconer": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "steel",
        "accent": (220, 196, 128), "default_atk": "ranged_throw",
        "poses": {"attack": "Atk_Cmd", "attack_bow": "Atk_Bow"},
        "actions": {"attack": ("ranged_throw", "steel"), "attack_bow": ("ranged_bow", "steel")},
    },
    "Humans/Ranger/Sharpshooter": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "steel",
        "accent": (198, 218, 148), "default_atk": "ranged_bow",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("ranged_bow", "steel")},
    },
    "Humans/Ranger/Trapper": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "steel",
        "accent": (210, 188, 126), "default_atk": "ranged_throw",
        "poses": {"attack": "Atk", "trap_place": "Place"},
        "actions": {"attack": ("ranged_throw", "steel"), "trap_place": ("trap_snap", "steel")},
    },
    "Humans/Ranger/Windrunner": {
        "topology": "humanoid", "cloth": "left", "profile": "human_bright", "element": "water",
        "accent": (148, 222, 198), "default_atk": "ranged_bow",
        "poses": {"attack1": "Atk", "attack2": "Atk"},
        "actions": {"attack1": ("ranged_bow", "water"), "attack2": ("ranged_bow", "water")},
    },
    # --- Samurai (3) ---
    "Humans/Samurai/Kensei": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "steel",
        "accent": (234, 198, 124), "default_atk": "blade_overhead",
        "poses": {"attack1": ("Atk1_Wind", "Atk2_Smash"), "attack2": ("Atk1_Wind", "Atk2_Smash")},
        "actions": {"attack1": ("blade_overhead", "steel"), "attack2": ("heavy_slam", "steel")},
    },
    "Humans/Samurai/Ronin": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "steel",
        "accent": (220, 208, 178), "default_atk": "blade_horizontal",
        "poses": {"attack1": "Atk1_Slash", "attack2": "Atk2_Rise"},
        "actions": {"attack1": ("blade_horizontal", "steel"), "attack2": ("blade_uppercut", "steel"), "dash": ("dash", "steel")},
    },
    "Humans/Samurai/Spellblade": {
        "topology": "humanoid", "cloth": "left", "profile": "human_martial", "element": "electric",
        "accent": (152, 210, 238), "default_atk": "blade_horizontal",
        "poses": {"attack1": "Atk1", "attack2": "Atk2"},
        "actions": {"attack1": ("blade_horizontal", "electric"), "attack2": ("blade_overhead", "electric"), "dash": ("dash", "electric")},
    },
    # --- Warlock (4) ---
    "Humans/Warlock/Archon": {
        "topology": "floating", "profile": "human_bright", "element": "void",
        "accent": (188, 150, 240), "default_atk": "magic_orb",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("magic_orb", "void"), "hover": ("hover_glide", "void")},
    },
    "Humans/Warlock/Chronomancer": {
        "topology": "floating", "profile": "human_bright", "element": "arcane",
        "accent": (236, 208, 128), "default_atk": "magic_orb",
        "poses": {"attack": "Atk", "time_rewind": "Rewind"},
        "actions": {"attack": ("magic_orb", "arcane"), "time_rewind": ("time_clock", "arcane")},
    },
    "Humans/Warlock/Electromancer": {
        "topology": "floating", "profile": "human_bright", "element": "electric",
        "accent": (144, 226, 240), "default_atk": "magic_orb",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("magic_orb", "electric")},
    },
    "Humans/Warlock/Pyromancer": {
        "topology": "humanoid", "cloth": "center", "profile": "human_bright", "element": "fire",
        "accent": (246, 144, 68), "default_atk": "breath_stream",
        "poses": {"attack": "Atk"},
        "actions": {"attack": ("breath_stream", "fire")},
    },

    # ===================== MONSTERS (41) =====================
    # --- Swamp (5) ---
    "Monsters/Swamp/Basilisk": {
        "topology": "quadruped", "profile": "monster_vivid", "element": "toxin",
        "accent": (162, 216, 128), "default_atk": "monster_bite",
        "actions": {"attack": ("monster_bite", "toxin")},
    },
    "Monsters/Swamp/BogHag": {
        "topology": "humanoid", "cloth": "center", "profile": "monster_vivid", "element": "toxin",
        "accent": (152, 216, 136), "default_atk": "ranged_throw",
        "actions": {"attack": ("ranged_throw", "toxin"), "spore": ("breath_stream", "toxin")},
    },
    "Monsters/Swamp/Hydra": {
        "topology": "amorphous", "profile": "monster_vivid", "element": "toxin",
        "accent": (152, 218, 132), "default_atk": "triple_venom_bite",
        "actions": {"attack": ("triple_venom_bite", "toxin"), "revive": ("regen_spiral", "toxin")},
    },
    "Monsters/Swamp/FungalGiant": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_vivid", "element": "toxin",
        "accent": (158, 218, 142), "default_atk": "heavy_slam",
        "actions": {"attack": ("heavy_slam", "toxin"), "spore_aura": ("breath_stream", "toxin")},
    },
    "Monsters/Swamp/MireFiend": {
        "topology": "quadruped", "profile": "monster_vivid", "element": "toxin",
        "accent": (154, 210, 132), "default_atk": "claw_rake",
        "actions": {"attack": ("claw_rake", "toxin")},
    },
    # --- Undead (7) ---
    "Monsters/Undead/Abomination": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_arcane", "element": "toxin",
        "accent": (168, 208, 154), "default_atk": "blade_overhead",
        "actions": {"attack1": ("blade_overhead", "toxin"), "attack2": ("hook_chain", "toxin")},
    },
    "Monsters/Undead/Banshee": {
        "topology": "floating", "profile": "monster_arcane", "element": "sonic",
        "accent": (168, 200, 234), "default_atk": "claw_rake",
        "actions": {"attack1": ("claw_rake", "void"), "attack2": ("breath_stream", "sonic")},
    },
    "Monsters/Undead/BoneReaper": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_arcane", "element": "void",
        "accent": (212, 198, 228), "default_atk": "blade_overhead",
        "poses": {"attack1": "Atk_Slash", "spin": "Spin_Whirl"},
        "actions": {"attack1": ("blade_overhead", "void"), "spin": ("blade_horizontal", "void")},
    },
    "Monsters/Undead/DreadKnight": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_arcane", "element": "void",
        "accent": (180, 154, 226), "default_atk": "blade_overhead",
        "actions": {"attack1": ("blade_overhead", "void"), "attack2": ("blade_horizontal", "void")},
    },
    "Monsters/Undead/GraveDigger": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_arcane", "element": "toxin",
        "accent": (176, 202, 174), "default_atk": "heavy_slam",
        "actions": {"attack": ("heavy_slam", "toxin"), "tomb_place": ("grave_summon", "toxin")},
    },
    "Monsters/Undead/Lich": {
        "topology": "floating", "profile": "monster_arcane", "element": "frost",
        "accent": (138, 216, 244), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "frost"), "frost_cast": ("breath_stream", "frost")},
    },
    "Monsters/Undead/Wraith": {
        "topology": "floating", "profile": "monster_arcane", "element": "void",
        "accent": (164, 188, 232), "default_atk": "claw_rake",
        "actions": {"attack": ("claw_rake", "void"), "phase": ("dash", "void")},
    },
    # --- Void (7) ---
    "Monsters/Void/AbyssTentacle": {
        "topology": "amorphous", "profile": "monster_arcane", "element": "void",
        "accent": (180, 148, 232), "default_atk": "whip_lash",
        "actions": {"attack": ("whip_lash", "void")},
    },
    "Monsters/Void/AstralDevourer": {
        "topology": "amorphous", "profile": "monster_arcane", "element": "void",
        "accent": (184, 150, 234), "default_atk": "monster_bite",
        "actions": {"attack": ("monster_bite", "void")},
    },
    "Monsters/Void/CosmicWeaver": {
        "topology": "floating", "profile": "monster_arcane", "element": "void",
        "accent": (178, 154, 236), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "void"), "gravity_net": ("gravity_web", "void")},
    },
    "Monsters/Void/RiftColossus": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_arcane", "element": "void",
        "accent": (188, 146, 240), "default_atk": "heavy_slam",
        "color_overrides": {"sat_boost": 1.50, "p90_L": 0.68},
        "actions": {"attack": ("heavy_slam", "void"), "rift_open": ("rift_crack", "void")},
    },
    "Monsters/Void/RiftStalker": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_arcane", "element": "void",
        "accent": (188, 150, 236), "default_atk": "claw_rake",
        "actions": {"attack1": ("claw_rake", "void"), "roll": ("dash", "void")},
    },
    "Monsters/Void/VoidBehemoth": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_arcane", "element": "void",
        "accent": (180, 144, 238), "default_atk": "heavy_slam",
        "actions": {"attack": ("heavy_slam", "void"), "blackhole": ("blackhole_vortex", "void")},
    },
    "Monsters/Void/VoidLarva": {
        "topology": "amorphous", "profile": "monster_arcane", "element": "toxin",
        "accent": (176, 156, 228), "default_atk": "monster_bite",
        "actions": {"attack": ("monster_bite", "toxin"), "infest": ("breath_stream", "toxin")},
    },
    # --- Clockwork (8) ---
    "Monsters/Clockwork/ClockworkKing": {
        "topology": "floating", "profile": "monster_vivid", "element": "electric",
        "accent": (238, 194, 102), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "electric"), "hover": ("hover_glide", "electric"), "overload": ("steam_vent", "electric")},
    },
    "Monsters/Clockwork/ClockworkSniper": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_vivid", "element": "steel",
        "accent": (236, 186, 96), "default_atk": "ranged_gun",
        "actions": {"attack": ("ranged_gun", "steel"), "laser_aim": ("laser_aim", "steel")},
    },
    "Monsters/Clockwork/FlameAutomaton": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_vivid", "element": "fire",
        "accent": (246, 148, 72), "default_atk": "heavy_slam",
        "actions": {"attack": ("heavy_slam", "fire"), "spew": ("breath_stream", "fire", (0.68, 0.56))},
    },
    "Monsters/Clockwork/GearProwler": {
        "topology": "quadruped", "profile": "monster_vivid", "element": "steel",
        "accent": (230, 186, 102), "default_atk": "monster_bite",
        "actions": {"attack": ("monster_bite", "steel"), "pounce": ("pounce", "steel")},
    },
    "Monsters/Clockwork/SawbladeScamp": {
        "topology": "quadruped", "profile": "monster_vivid", "element": "steel",
        "accent": (232, 192, 112), "default_atk": "saw_sparks",
        "actions": {"attack": ("saw_sparks", "steel"), "charge": ("dash", "steel")},
    },
    "Monsters/Clockwork/ShieldDrone": {
        "topology": "floating", "profile": "monster_vivid", "element": "electric",
        "accent": (152, 218, 232), "default_atk": "laser_pulse",
        "actions": {"attack": ("laser_pulse", "electric"), "shield": ("shield", "electric")},
    },
    "Monsters/Clockwork/SteamGoliath": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_vivid", "element": "steel",
        "accent": (228, 188, 116), "default_atk": "heavy_slam",
        "poses": {"attack": ("Atk_Wind", "Atk_Slam")},
        "actions": {"attack": ("heavy_slam", "steel"), "steam_burst": ("steam_vent", "steel")},
    },
    "Monsters/Clockwork/TeslaCore": {
        "topology": "floating", "profile": "monster_vivid", "element": "electric",
        "accent": (144, 226, 236), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "electric"), "overload_pulse": ("breath_stream", "sonic")},
    },
    # --- Abyssal (8) ---
    "Monsters/Abyssal/AnglerCultist": {
        "topology": "humanoid", "cloth": "center", "profile": "monster_vivid", "element": "water",
        "accent": (144, 226, 220), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "water"), "flash_blind": ("lure_flash", "water", (0.76, 0.22))},
    },
    "Monsters/Abyssal/BarnacleGolem": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_vivid", "element": "water",
        "accent": (156, 212, 204), "default_atk": "heavy_slam",
        "color_overrides": {"sat_boost": 1.48},
        "actions": {"attack": ("heavy_slam", "water")},
    },
    "Monsters/Abyssal/CrabBrute": {
        "topology": "quadruped", "profile": "monster_vivid", "element": "water",
        "accent": (152, 216, 226), "default_atk": "pincer_crush",
        "actions": {"attack": ("pincer_crush", "water"), "shell_guard": ("shield", "water")},
    },
    "Monsters/Abyssal/DeepseaHunter": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_vivid", "element": "water",
        "accent": (140, 220, 230), "default_atk": "spear_thrust",
        "actions": {"attack1": ("spear_thrust", "water"), "attack2": ("spear_thrust", "water"), "waterdash": ("dash", "water")},
    },
    "Monsters/Abyssal/DrownedCaptain": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_vivid", "element": "water",
        "accent": (144, 210, 222), "default_atk": "blade_overhead",
        "actions": {"attack": ("blade_overhead", "water"), "ghost_anchor": ("hook_chain", "water")},
    },
    "Monsters/Abyssal/Krakenspawn": {
        "topology": "quadruped", "profile": "monster_vivid", "element": "water",
        "accent": (128, 178, 210), "default_atk": "whip_lash",
        "actions": {"attack": ("whip_lash", "water"), "ink": ("ink_splatter", "toxin")},
    },
    "Monsters/Abyssal/Siren": {
        "topology": "floating", "profile": "monster_vivid", "element": "sonic",
        "accent": (132, 220, 228), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "water"), "charm_song": ("breath_stream", "sonic")},
    },
    "Monsters/Abyssal/TideCaller": {
        "topology": "floating", "profile": "monster_vivid", "element": "water",
        "accent": (136, 216, 234), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "water"), "wave": ("tidal_wave", "water")},
    },
    # --- Inferno (6) ---
    "Monsters/Inferno/BrimstoneDemon": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_inferno", "element": "fire",
        "accent": (246, 138, 68), "default_atk": "blade_overhead",
        "color_overrides": {"max_gain": 2.80, "p90_L": 0.64, "med_L": 0.30, "p10_anchor": 0.11},
        "actions": {"attack1": ("blade_overhead", "fire"), "attack2": ("blade_horizontal", "fire")},
    },
    "Monsters/Inferno/FireImp": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_inferno", "element": "fire",
        "accent": (246, 148, 72), "default_atk": "magic_orb",
        "actions": {"attack": ("magic_orb", "fire"), "hop": ("dash", "fire")},
    },
    "Monsters/Inferno/FlameDancer": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_inferno", "element": "fire",
        "accent": (246, 138, 74), "default_atk": "whip_lash",
        "actions": {"attack": ("whip_lash", "fire"), "whippull": ("whip_lash", "fire")},
    },
    "Monsters/Inferno/Hellhound": {
        "topology": "quadruped", "profile": "monster_inferno", "element": "fire",
        "accent": (248, 136, 62), "default_atk": "monster_bite",
        "color_overrides": {"max_gain": 2.85, "p90_L": 0.60, "med_L": 0.28, "p10_anchor": 0.11, "sat_boost": 1.48},
        "actions": {"attack": ("monster_bite", "fire"), "flame_breath": ("breath_stream", "fire")},
    },
    "Monsters/Inferno/MagmaColossus": {
        "topology": "humanoid", "cloth": "none", "profile": "monster_inferno", "element": "fire",
        "accent": (248, 140, 66), "default_atk": "heavy_slam",
        "actions": {"attack": ("heavy_slam", "fire"), "eruption": ("magma_eruption", "fire")},
    },
    "Monsters/Inferno/PitLord": {
        "topology": "humanoid", "cloth": "left", "profile": "monster_inferno", "element": "fire",
        "accent": (246, 134, 66), "default_atk": "blade_overhead",
        "actions": {"attack": ("blade_overhead", "fire"), "rain_of_fire": ("meteor_rain", "fire")},
    },
}


def _infer_action_styles(
    anim_names: list[str],
    default_atk: str,
    accent: tuple[int, int, int],
    explicit_actions: dict[str, tuple] | None = None,
    default_element: str = "arcane",
) -> dict[str, tuple[str, tuple[int, int, int], str, tuple[float, float] | None]]:
    styles: dict[str, tuple[str, tuple[int, int, int], str, tuple[float, float] | None]] = {}
    exp = {k.lower(): v for k, v in (explicit_actions or {}).items()}
    for an in anim_names:
        low = an.lower()
        if low in ("idle", "run", "walk", "float", "move", "crawl", "fly", "hit", "death"):
            continue
        if low in exp:
            entry = exp[low]
            arch = entry[0]
            elem = entry[1] if len(entry) >= 2 else default_element
            orel = entry[2] if len(entry) >= 3 else None
            styles[an] = (arch, accent, elem, orel)
            continue
        if "shield" in low or "guard" in low or "block" in low or "barrier" in low:
            styles[an] = ("shield", accent, default_element, None)
        elif "parry" in low:
            styles[an] = ("parry", accent, default_element, None)
        elif "dash" in low or "hop" in low or "leap" in low or "pounce" in low or "charge" in low or "roll" in low or "slide" in low:
            styles[an] = ("pounce" if ("pounce" in low or "leap" in low) else "dash", accent, default_element, None)
        elif "drink" in low or "brew" in low:
            styles[an] = ("drink", accent, default_element, None)
        elif "laser" in low:
            styles[an] = ("laser_aim", accent, default_element, None)
        elif "attack" in low:
            styles[an] = (default_atk, accent, default_element, None)
        else:
            styles[an] = (default_atk, accent, default_element, None)
    return styles


def build_open_stance_prompt(unit_id: str, visual_desc: str = "") -> str:
    """Generate the standardized Option C v5 single-image AI prompt matching #01-#38 readability."""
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
        f"lineless pixel-art reference sheet. "
        f"Pose: {stance_hint}.{desc_part} "
        f"Art direction: crisp readable lineless pixel art (NO thick black cartoon borders), clear midtone and bright highlight contrast "
        f"(never pitch black or muddy), 12-16 clean colors with rich dark-fantasy hue separation, facing RIGHT. "
        f"Strict constraints: single character only, centered, pure flat white (#FFFFFF) background, ZERO ground shadow, ZERO aura/particles, ZERO text or grid."
    )


def _raw_alpha_height(png_path: Path) -> int:
    with Image.open(png_path) as im:
        arr = np.asarray(im.convert("RGBA"))
        ys = np.where(arr[:, :, 3] > 127)[0]
        return int(ys.max() - ys.min() + 1) if len(ys) else 1


def _load_locked_multi_poses(
    unit_name: str,
    base_raw_h: int,
    target_h: int,
    canvas: tuple[int, int],
    pivot: tuple[int, int],
    profile: str,
    base_pal: np.ndarray,
    color_overrides: dict[str, Any] | None = None,
) -> dict[str, Image.Image]:
    """Pixelize & palette-lock all extra hand-drawn AI raw pose masters for a unit (zero color flicker!)."""
    raw_dir = ROOT / f"docs/animation/sprite/concepts/{unit_name}/pixel_1x_20261127/raw"
    if not raw_dir.is_dir():
        return {}
    poses: dict[str, Image.Image] = {}
    for sub in sorted(raw_dir.iterdir()):
        if not sub.is_dir() or sub.name == "Base":
            continue
        p = sub / "000.png"
        if not p.is_file():
            continue
        rh = _raw_alpha_height(p)
        ratio = max(0.32, min(1.22, rh / max(1, base_raw_h)))
        pose_h = max(14, min(canvas[1] - 16, int(round(target_h * ratio))))
        im_p, _, _ = pixelize_1x.pixelize_master_to_canvas(
            p, target_height=pose_h, canvas=canvas, pivot=pivot, n_colors=24
        )
        graded, _ = rb.grade_to_original_profile(
            np.asarray(im_p), profile_name=profile, locked_palette=base_pal, overrides=color_overrides
        )
        poses[sub.name] = Image.fromarray(graded, "RGBA")
    return poses


def _publish_layered_or_multipose(
    unit_id: str,
    base_arr: np.ndarray,
    action_styles: dict[str, tuple[str, tuple[int, int, int], str, tuple[float, float] | None]],
    logical_body_height: int,
    pivot: tuple[int, int],
    canvas: tuple[int, int],
    floating: bool,
    arc_scale: float = 1.0,
    poses: dict[str, Image.Image] | None = None,
    pose_map: dict[str, str | tuple[str, str]] | None = None,
) -> dict[str, Any]:
    """Publish unit via hand-drawn multi-pose keyframes (when available) or cohesion-safe layered motion + v5 VFX."""
    unit_name = unit_id.split("/")[-1]
    poses = poses or {}
    pose_map = pose_map or {}
    (body_role, body_man), vfx_roles = build_batch_1x._discover_existing_contract(unit_id)
    stage_dir = build_batch_1x.WORK_ROOT / unit_name / "v5_stage"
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

    run_a = poses.get("Run_A") or poses.get("Walk_A")
    run_b = poses.get("Run_B") or poses.get("Walk_B")
    death_mid = poses.get("Death_Mid")
    death_down = poses.get("Death_Down")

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
            if (not floating) and run_a is not None and run_b is not None:
                # Authentic 6-frame multi-pose stride cycle!
                frames = [
                    run_a.copy(),
                    compose_action_1x.shift_sprite(run_a, 1, -1),
                    compose_action_1x.shift_sprite(base_im, 1, 0),
                    run_b.copy(),
                    compose_action_1x.shift_sprite(run_b, 1, -1),
                    compose_action_1x.shift_sprite(base_im, 0, 0),
                ]
                durs, fps = [1.0] * 6, (10.0 if low == "run" else 9.0)
            elif floating or low in ("float", "fly"):
                frames, durs, fps = compose_action_1x.synthesize_floating_move(base_im, lean_px=2, n_frames=6)
                fps = 9.0
            else:
                frames = compile_archive_1x.synthesize_grounded_move(base_im, n_frames=6, stride_px=(2 if canvas[0] >= 140 else 1))
                durs, fps = [1.0] * 6, (10.0 if low == "run" else 9.0)
            loop = True
        elif low == "death":
            if death_down is not None:
                mid_im = death_mid if death_mid is not None else compose_action_1x.shift_sprite(base_im, -3, 1)
                frames = [
                    compose_action_1x.shift_sprite(base_im, -3, 0),
                    compose_action_1x.shift_sprite(mid_im, -3, 0),
                    compose_action_1x.shift_sprite(mid_im, -5, 2),
                    compose_action_1x.shift_sprite(death_down, -2, -2),
                    death_down.copy(),
                    death_down.copy(),
                ]
                durs, fps, loop = [0.9, 1.0, 1.0, 1.0, 1.2, 1.5], 8.0, False
            else:
                frames, durs = compile_archive_1x.synthesize_generic_death(base_im)
                fps, loop = 8.0, False
        else:
            arch, accent, elem, orig_rel = action_styles.get(aname, ("blade_horizontal", (220, 194, 134), "arcane", None))
            pm = pose_map.get(low) or pose_map.get(aname)
            wind_im: Image.Image | None = None
            peak_im: Image.Image | None = None
            if isinstance(pm, tuple) and len(pm) == 2:
                wind_im = poses.get(pm[0])
                peak_im = poses.get(pm[1])
            elif isinstance(pm, str):
                peak_im = poses.get(pm)

            if arch in ("ranged_gun", "laser_aim"):
                shifts = [(0, 0), (1, 0), (-3, 0), (-2, 0), (-1, 0), (0, 0)]
            elif arch == "ranged_bow":
                shifts = [(-1, 0), (-2, 0), (1, 0), (0, 0), (0, 0), (0, 0)]
            elif arch in ("heavy_slam", "magma_eruption"):
                shifts = [(-2, -1), (-3, -2), (4, 1), (4, 1), (2, 0), (0, 0)]
            elif arch == "spear_thrust":
                shifts = [(-3, 0), (-5, 0), (6, 0), (5, 0), (2, 0), (0, 0)]
            elif arch in ("dash", "pounce"):
                dy_l = -4 if arch == "pounce" else -1
                shifts = [(-2, 1), (5, dy_l), (9, dy_l), (5, 0), (2, 0), (0, 0)]
            elif arch in ("shield", "support_aura", "parry", "drink", "heal_cross", "regen_spiral",
                          "steam_vent", "vanish_smoke", "silence_seal", "time_clock", "flag_rally",
                          "trap_snap", "lure_flash", "hover_glide"):
                shifts = [(0, 0), (0, -1), (0, -1), (0, -1), (0, 0), (0, 0)]
            else:
                shifts = [(-2, 0), (-4, 1), (4, 0), (5, 0), (2, 0), (0, 0)]

            frames = []
            for fi, (dx, dy) in enumerate(shifts):
                if peak_im is not None:
                    if fi == 0:
                        src_im = compose_action_1x.shift_sprite(wind_im if wind_im is not None else base_im, -1, 0)
                    elif fi == 1:
                        src_im = compose_action_1x.shift_sprite(wind_im if wind_im is not None else base_im, -2, 0)
                    elif fi == 2:
                        src_im = compose_action_1x.shift_sprite(peak_im, 2 if dx >= 0 else dx, dy)
                    elif fi == 3:
                        src_im = compose_action_1x.shift_sprite(peak_im, 1 if dx >= 0 else dx, 0)
                    elif fi == 4:
                        src_im = compose_action_1x.shift_sprite(base_im, 1, 0)
                    else:
                        src_im = base_im.copy()
                else:
                    src_im = compose_action_1x.shift_sprite(base_im, dx, dy)
                arr = np.asarray(src_im).copy()
                vfx = np.zeros_like(arr)
                rb.draw_v4_vfx(vfx, fi, arch, arr, accent, foot_y=pivot[1], scale=arc_scale, element=elem, origin_rel=orig_rel)
                rb.alpha_over_hard(arr, vfx)
                frames.append(Image.fromarray(arr, "RGBA"))
            durs = [0.85, 1.15, 1.0, 1.0, 0.95, 0.9]
            fps = 10.0 if arch not in ("drink", "shield", "parry", "support_aura", "hover_glide", "heal_cross") else 9.0
            loop = bool(existing_anim["loop"])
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
    profile = spec.get("profile", rb.default_color_profile_for_unit(unit_id))
    color_overrides = spec.get("color_overrides")
    accent = tuple(spec.get("accent", FACTION_ACCENTS.get(subclass, (220, 194, 134))))
    default_atk = spec.get("default_atk", "blade_overhead")
    default_elem = spec.get("element", "arcane")
    arc_scale = 0.72 if canvas[0] <= 100 else (0.86 if target_h <= 44 else 1.0)

    # 1. Extract clean RGBA raw master into concepts directory (skip if already pointing at raw_dst)
    raw_dst = ROOT / f"docs/animation/sprite/concepts/{unit_name}/pixel_1x_20261127/raw/Base/000.png"
    if not (raw_dst.exists() and src_path.resolve() == raw_dst.resolve()):
        build_batch_1x._extract_master(src_path, raw_dst)

    # 2. Pixelize & apply Option C v5 shadow-anchoring S-curve grading (with per-unit overrides)
    im_1x, _, _ = pixelize_1x.pixelize_master_to_canvas(
        raw_dst,
        target_height=target_h,
        canvas=canvas,
        pivot=pivot,
        n_colors=24,
    )
    base_arr, pal = rb.grade_to_original_profile(np.asarray(im_1x), profile_name=profile, overrides=color_overrides)

    anim_names = [a["name"] for a in body_man["animations"]]
    action_styles = _infer_action_styles(
        anim_names,
        default_atk,
        accent,
        explicit_actions=spec.get("actions"),
        default_element=default_elem,
    )

    audit_cmd = [sys.executable, str(ROOT / "tools/sprite_cleanup/audit_sprite_motion.py"), "--strict", "--units", unit_id]
    if floating:
        audit_cmd.extend(["--floating", unit_id])

    # 3. Check if unit has hand-drawn multi-pose raw keyframes (restores real Run/Atk/Skill/Death poses!)
    base_raw_h = _raw_alpha_height(raw_dst)
    multi_poses = _load_locked_multi_poses(unit_name, base_raw_h, target_h, canvas, pivot, profile, pal, color_overrides)
    pose_map = spec.get("poses", {})

    if len(multi_poses) >= 2 and (pose_map or "Death_Down" in multi_poses):
        rig_mode = f"multipose:{len(multi_poses)}"
        report = _publish_layered_or_multipose(
            unit_id, base_arr, action_styles, target_h, pivot, canvas, floating,
            arc_scale=arc_scale, poses=multi_poses, pose_map=pose_map,
        )
        res = subprocess.run(audit_cmd, text=True, capture_output=True)
        if res.returncode != 0:
            raise RuntimeError(f"Multipose motion audit failed for {unit_id}:\n{res.stdout}\n{res.stderr}")
    else:
        # Single-image Option C v5 skeletal rig + strengthened cohesion gate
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
        probe_atk_arr, _ = rig.render(rb.PoseTrack(
            rot={"torso": 18, "head": -9, "arm_front": 34, "arm_back": -22, "cloth": 24},
            dx={"pelvis": 7},
            dy={"pelvis": 1},
        ))
        cohesion_ok, base_c, max_c = rb.check_limb_cohesion(
            base_arr,
            [np.asarray(f) for f in (probe_idle + probe_run + probe_hit)] + [probe_atk_arr],
            max_extra_components=1,
        )

        rig_mode = f"skeletal:{topology}"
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
            report = _publish_layered_or_multipose(unit_id, base_arr, action_styles, target_h, pivot, canvas, floating, arc_scale=arc_scale)
            res = subprocess.run(audit_cmd, text=True, capture_output=True)
            if res.returncode != 0:
                raise RuntimeError(f"Fallback motion audit also failed for {unit_id}:\n{res.stdout}\n{res.stderr}")

    # Update progress tracker JSON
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
        prog["engine_version"] = "option_c_v5"
        prog.setdefault("rig_modes", {})[unit_id] = rig_mode
        prog.setdefault("color_profiles", {})[unit_id] = profile
        prog.setdefault("attack_archetypes", {})[unit_id] = {k: v[0] for k, v in action_styles.items()}
        prog_path.write_text(json.dumps(prog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    if sync_excel:
        sync_1x_excel.sync_units([unit_id])
        subprocess.check_call([sys.executable, str(ROOT / "tools/sprite_cleanup/sync_character_names.py")])

    atk_summary = ",".join(f"{k}:{v[0]}" for k, v in action_styles.items())
    print(f"FORGED Option C v5 [{rig_mode}|{profile}]: {unit_id} ({len(pal)} cols, {atk_summary}, audit=PASS)")
    return report


def main() -> int:
    ap = argparse.ArgumentParser(description="Option C v5 individual character forge CLI (multi-pose + 30+ bespoke VFX + #01-#38 palette)")
    ap.add_argument("--unit", required=True, help="Canonical unit id, e.g. Humans/Alchemist/MadChemist")
    ap.add_argument("--src", help="Path to AI-generated single Base image (JPG/PNG)")
    ap.add_argument("--print-prompt", action="store_true", help="Print the open-stance v5 prompt for --unit and exit")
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
