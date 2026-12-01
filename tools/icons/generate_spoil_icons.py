#!/usr/bin/env python3
"""Generate the handcrafted 16x16->32x32 (2x chunky pixel) Japanese craft atlas for all 180 expedition spoils."""
from __future__ import annotations

import colorsys
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/icons/items/spoils"
TILE = 32
GRID = 16
COLUMNS = 10

INK = (44, 30, 22, 255)
SHADOW = (38, 28, 20, 72)
SHADOW_CORE = (32, 22, 16, 108)
WARM_WHITE = (255, 248, 232)
WARM_SHADE = (52, 34, 24)


def hex_to_rgb(value: str) -> tuple[int, int, int]:
    h = value.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def clamp_rgb(r: float, g: float, b: float) -> tuple[int, int, int]:
    return (max(0, min(255, round(r))), max(0, min(255, round(g))), max(0, min(255, round(b))))


def mix_rgb(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return clamp_rgb(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def enrich_pigment(rgb: tuple[int, int, int], boost_s: float = 1.24, min_v: float = 0.28, max_v: float = 0.88) -> tuple[int, int, int]:
    """Lift muddy/grayish hexes into warm, luminous Japanese craft pigments while preserving identity."""
    r, g, b = rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if s > 0.04:
        s = min(0.84, max(s, 0.22) * boost_s)
    v = max(min_v, min(max_v, v * 1.06))
    nr, ng, nb = colorsys.hsv_to_rgb(h, s, v)
    return clamp_rgb(nr * 255.0, ng * 255.0, nb * 255.0)


def build_palette(main_hex: str, accent_hex: str) -> dict[str, tuple[int, int, int, int]]:
    m = enrich_pigment(hex_to_rgb(main_hex), 1.26, 0.30, 0.84)
    a = enrich_pigment(hex_to_rgb(accent_hex), 1.30, 0.38, 0.92)

    def rgba(rgb: tuple[int, int, int], alpha: int = 255) -> tuple[int, int, int, int]:
        return (rgb[0], rgb[1], rgb[2], alpha)

    return {
        "S": rgba(mix_rgb(m, WARM_WHITE, 0.68)),   # specular
        "H": rgba(mix_rgb(m, WARM_WHITE, 0.34)),   # sunlit highlight
        "M": rgba(m),                               # main body
        "D": rgba(mix_rgb(m, WARM_SHADE, 0.34)),   # shade
        "K": rgba(mix_rgb(m, WARM_SHADE, 0.58)),   # deep shadow
        "s": rgba(mix_rgb(a, WARM_WHITE, 0.62)),   # accent specular
        "h": rgba(mix_rgb(a, WARM_WHITE, 0.26)),   # accent highlight
        "a": rgba(a),                               # accent mid
        "d": rgba(mix_rgb(a, WARM_SHADE, 0.36)),   # accent shade
        "G": (244, 214, 128, 255),                  # gold hi
        "g": (208, 162, 74, 255),                   # gold mid
        "b": (144, 102, 42, 255),                   # gold/brass dark
        "W": (182, 134, 86, 255),                   # wood hi
        "w": (132, 90, 54, 255),                    # wood mid
        "u": (88, 56, 34, 255),                     # wood dark
        "P": (248, 238, 214, 255),                  # washi hi
        "p": (224, 208, 174, 255),                  # washi mid
        "q": (184, 164, 130, 255),                  # washi shade
        "R": (208, 72, 54, 255),                    # vermilion seal/cord hi
        "r": (156, 44, 34, 255),                    # vermilion cord dark
        "L": (255, 252, 240, 255),                  # bright glint
        "I": INK,                                   # explicit inner ink
    }


# 36 handcrafted 16x16 pixel-art craft templates (matching item_icons_atlas.png proportions: rows 1..13, shadow at 14)
TEMPLATES: dict[str, list[str]] = {
    "vial": [
        "................",
        "......WW........",
        "......wu........",
        ".....gGGg.......",
        "......PP........",
        ".....PSSH.......",
        "....PSHHMM......",
        "...PSHHMMMM.....",
        "...PshaaaaDD....",
        "...PhhaaaaDD....",
        "...PaaaaaddK....",
        "....PaddddK.....",
        ".....KDDDD......",
        "................",
        "................",
        "................",
    ],
    "gourd": [
        "................",
        ".......W........",
        "......Ww........",
        ".....SHHM.......",
        "....SHMMMD......",
        ".....RrrR.......",
        "....SHHMMDr.....",
        "...SHHMMMMD.....",
        "...SHMMaMMD.....",
        "...HMMaaMMD.....",
        "...DMMMMDDK.....",
        "....DDDDKK......",
        ".....KKKK.......",
        "................",
        "................",
        "................",
    ],
    "lantern": [
        "................",
        ".......g........",
        "......GgG.......",
        ".....uuuuu......",
        "....gPshhPg.....",
        "...gPshLLhPg....",
        "...gPhLLLLhg....",
        "...gPhLLaahg....",
        "...gPhaaaadg....",
        "....gPaddPg.....",
        ".....uuuuu......",
        ".......R........",
        ".......r........",
        "................",
        "................",
        "................",
    ],
    "orb": [
        "................",
        "................",
        ".....SHHH.......",
        "....SSHMMH......",
        "...SLHMMMhM.....",
        "...SHMMhhaD.....",
        "...HMMhaaaD.....",
        "...MMaMMaaD.....",
        "...DMMaaaDK.....",
        "....DMMaDK......",
        ".....DDKK.......",
        "......gg........",
        ".....gGGg.......",
        "................",
        "................",
        "................",
    ],
    "crystal": [
        "................",
        ".......S........",
        "......SSH.......",
        ".....SSHMM......",
        "....SSHMMMs.....",
        "...sSHMMMhha....",
        "..shSHMMMhha....",
        "..haSHMMMaaD....",
        "..aaHMMMDaaD....",
        "...DMMMDKddK....",
        "...uDDDKKuu.....",
        "..uuKKKuuuuu....",
        "....uuuuuu......",
        "................",
        "................",
        "................",
    ],
    "spark_cluster": [
        "................",
        ".......L........",
        "......sSh.......",
        "....S..h..s.....",
        "...SHM...sha....",
        "...HMD..S.ad....",
        "....D..SHM......",
        "..s...SHMMD..L..",
        ".sha..HMMDK.....",
        "..ad...DDK..s...",
        ".....S.....sha..",
        "....SHM.....d...",
        ".....DK.........",
        "................",
        "................",
        "................",
    ],
    "talisman": [
        "................",
        "......gGg.......",
        ".....RRRRR......",
        "....PPPPPPP.....",
        "....PPHHHPP.....",
        "....PPHaHPP.....",
        "....PPaaaPP.....",
        "....PPHaHPP.....",
        "....PPRrRPP.....",
        "....PPpRpPP.....",
        "....PpppppP.....",
        "....pqqqqqp.....",
        ".....q..q.......",
        "................",
        "................",
        "................",
    ],
    "scroll": [
        "................",
        "................",
        "....gPPPPPg.....",
        "...GGPPPPPGg....",
        "...gPPPPPPpg....",
        "....PPaHHpp.....",
        "....PPaaapp.....",
        "....PRRRRRp.....",
        "....PPprpqp.....",
        "....PPpppqq.....",
        "...gPPppqqqg....",
        "...GGqqqqqGg....",
        "....gqqqqqg.....",
        "................",
        "................",
        "................",
    ],
    "letter": [
        "................",
        "................",
        "................",
        "..PPPPPPPPPPPP..",
        "..PppPPPPPPppP..",
        "..PPPppPPppPPP..",
        "..PPPPpRRpPPPP..",
        "..PPPPPRrPPPPP..",
        "..PPPppPPppPPP..",
        "..PPpPPPPPPpPP..",
        "..ppqqqqqqqqpp..",
        "..qqqqqqqqqqqq..",
        "................",
        "................",
        "................",
        "................",
    ],
    "bell": [
        "................",
        ".......R........",
        "......RrR.......",
        "......GGG.......",
        ".....SHHHG......",
        "....SHHMMMD.....",
        "...SHMMaaMMD....",
        "...HMMaaaaMD....",
        "...MMMMMMMMD....",
        "...GDDDDDDDK....",
        "....GGggggg.....",
        "......RrR.......",
        ".......r........",
        "................",
        "................",
        "................",
    ],
    "flute": [
        "................",
        "................",
        "...........PP...",
        "..........PPH...",
        ".........PPHp...",
        "........PPHp....",
        ".......PPap.....",
        "......PPHp......",
        ".....PPap.R.....",
        "....PPHp..Rr....",
        "...PPHp....r....",
        "..PPqp..........",
        "..qq............",
        "................",
        "................",
        "................",
    ],
    "fan": [
        "................",
        "................",
        ".....HHHHHH.....",
        "...HHSHMMHHHH...",
        "..HHSMMaaMMHHH..",
        "..HSMMaaaaMMHD..",
        "...HMMaaaaMMD...",
        "....HMMMMMMD....",
        ".....wWWWWw.....",
        "......wWWw......",
        ".......RR.......",
        ".......rr.......",
        "................",
        "................",
        "................",
        "................",
    ],
    "mask": [
        "................",
        "....SH....HS....",
        "....SHHHHHHS....",
        "...SHMMMMMMHD...",
        "...HMMMMMMMMD...",
        "...HMIIMMIIKD...",
        "...HMaMMMMaMD...",
        "...HMaaMMaaMD...",
        "....HMMMMMMD....",
        "....DMMrrMMD....",
        ".....DMMMMK.....",
        "......DDKK......",
        "................",
        "................",
        "................",
        "................",
    ],
    "crown": [
        "................",
        "................",
        ".......G........",
        "..G...GGg...G...",
        "..GG..Ghg..GG...",
        "..GgG.Gag.GgG...",
        "..GHHGGaGGHHG...",
        "..GHHMMaMMHHG...",
        "..gMMaMMMaMMg...",
        "..gMMMMMMMMMg...",
        "..bGGGGGGGGGb...",
        "..bbbbbbbbbbb...",
        "................",
        "................",
        "................",
        "................",
    ],
    "ring": [
        "................",
        "......sSh.......",
        ".....shhaa......",
        "......aad.......",
        "....GGggGGg.....",
        "...GGg..gGGg....",
        "..GGg....gGGg...",
        "..Gg......gGg...",
        "..gg......ggg...",
        "..bg......ggb...",
        "...bb....bbb....",
        "....bbbbbbb.....",
        "................",
        "................",
        "................",
        "................",
    ],
    "compass": [
        "................",
        ".......G........",
        "......GgG.......",
        "....GGggGGg.....",
        "...GPPPpPPGg....",
        "..GPPRpPPpPGg...",
        "..GPPpRRPPpGg...",
        "..GPppPRaPpGg...",
        "..GPPpPPaaPGg...",
        "...GpppppPGg....",
        "....ggbbbgg.....",
        ".....bbbbb......",
        "................",
        "................",
        "................",
        "................",
    ],
    "gear": [
        "................",
        "......HH........",
        "...H..HM..H.....",
        "..HHSHMMHHHD....",
        "...SHMMMMMD.....",
        ".HHMMgaagMMD....",
        ".HMMgaLLagMD....",
        "...SMgaagMD.....",
        "..HHSMMMMDDD....",
        "...D..MD..D.....",
        "......KK........",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "valve": [
        "................",
        ".....GGGGG......",
        "...GGg...gGG....",
        "..Gg..gGg..Gg...",
        "..g...gRg...g...",
        "..ggggRRRgggg...",
        "..g...gRg...g...",
        "..bb..bGb..bb...",
        "...bbb...bbb....",
        ".....bGGGb......",
        "......MMM.......",
        ".....DMMMK......",
        ".....KKKKK......",
        "................",
        "................",
        "................",
    ],
    "key": [
        "................",
        "................",
        "....GGGGG.......",
        "...GGg.gGg......",
        "...Gg.a.Gg......",
        "...GGg.gGg......",
        "....GGGGG.......",
        "......Gg........",
        "......GggG......",
        "......Gg........",
        "......GggG......",
        "......Ggb.......",
        "......bb........",
        "................",
        "................",
        "................",
    ],
    "anchor": [
        "................",
        "......GGG.......",
        "......G.g.......",
        "......Gg........",
        "....HHHHHHH.....",
        "......HMD.......",
        "......HMD.......",
        "..H...HMD...H...",
        "..HH..HMD..HD...",
        "...HH.HMD.DD....",
        "....HHMMDDD.....",
        ".....DDKKK......",
        ".......K........",
        "................",
        "................",
        "................",
    ],
    "blade": [
        "................",
        "...........SL...",
        "..........SSL...",
        ".........SSH....",
        "........SSHM....",
        ".......SSHM.....",
        "......SSHM......",
        ".....SHMD.......",
        "....gGgD........",
        "...aRg..........",
        "..aar...........",
        "..rr............",
        "................",
        "................",
        "................",
        "................",
    ],
    "claw": [
        "................",
        ".........SS.....",
        ".......SSHH.....",
        "......SHHMM.....",
        ".....SHMMMD.....",
        "....SHMMMD......",
        "....HMMMD.......",
        "...HMMaD........",
        "...HMaD.........",
        "...gGg..........",
        "..gRRg..........",
        "..r..r..........",
        "................",
        "................",
        "................",
        "................",
    ],
    "horn": [
        "................",
        "..........SH....",
        ".........SHM....",
        "........SHMD....",
        "......SSHMD.....",
        ".....SHMMMD.....",
        "....SHMaMD......",
        "...SHMMaMD......",
        "...HMMMDD.......",
        "..gGGggK........",
        "..gMMMD.........",
        "..DDDDK.........",
        "................",
        "................",
        "................",
        "................",
    ],
    "bone": [
        "................",
        ".........PP.....",
        "........PPHP....",
        ".........PPp....",
        "........PPp.....",
        ".......PRRp.....",
        "......PRrp......",
        ".....PPp........",
        "....PPp.........",
        "...PPp..........",
        "..PPpp..........",
        "..pqp...........",
        "................",
        "................",
        "................",
        "................",
    ],
    "frond": [
        "................",
        ".......S........",
        "....S.SHH..s....",
        "...SHHSHM.sha...",
        "...SHMSHMHha....",
        "..SHHMSHMHaa....",
        "..HMMSHMDaaD....",
        "...HMDHMDaD.....",
        "....DMMMDK......",
        ".....RrrR.......",
        "......ww........",
        "......wu........",
        ".......s........",
        "................",
        "................",
        "................",
    ],
    "leaf_herb": [
        "................",
        "................",
        "....PPPPPPPP....",
        "...PPPPSSPPPP...",
        "...PPPSHHMPPP...",
        "...PPHHMHHMPP...",
        "...PPHMMaHMPP...",
        "...PPDMaaMDPP...",
        "...PPpDaaDpPP...",
        "...PpppaapppP...",
        "...pqqqqqqqqp...",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "root": [
        "................",
        ".......s........",
        "......shh.......",
        ".....sHMa.......",
        "....SHMMM.......",
        "....HMMaMD......",
        "...HMMaaMMD.....",
        "...DMM.aMMK.....",
        "..DMK..KMMK.....",
        "..DK....KDK.....",
        "........KK......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "mushroom": [
        "................",
        "................",
        ".....SHHHH......",
        "...SSHHMMHH.....",
        "..SHPhMMPhHM....",
        "..HMhMMMMhMMD...",
        "..MMMMMMMMMMD...",
        "...qqqqqqqqq....",
        ".....PPPPP......",
        ".....PPPpp......",
        ".....PPPpp......",
        ".....ppqqq......",
        "................",
        "................",
        "................",
        "................",
    ],
    "shell": [
        "................",
        "................",
        "......SHHH......",
        "....SSHHMMH.....",
        "...SHHMaMMHD....",
        "..SHMMaMaMMMD...",
        "..HMMaMMMaMMD...",
        "..HMaaaaaaaMD...",
        "...DMMMMMMDK....",
        "....DDMMMDK.....",
        ".....GggGK......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "pouch": [
        "................",
        ".....HH..HH.....",
        "......SHHS......",
        ".....RRRRRR.....",
        "....SHHMMMD.....",
        "...SHHMMMMMD....",
        "...SHMMGGMMD....",
        "...HMMGaaGMD....",
        "...HMMGGGGMD....",
        "...DMMMMMMDK....",
        "....DDDDDKK.....",
        ".....KKKKK......",
        "................",
        "................",
        "................",
        "................",
    ],
    "cloth": [
        "................",
        "................",
        "................",
        "...SHHHHHHHHH...",
        "..SHMMMMMMMMHD..",
        "..HGGGGGGGGGGD..",
        "..HMaaMMaaMMMD..",
        "..HMMMMMMMMMMD..",
        "..DGGGGGGGGGGK..",
        "..DDMMMMMMMMKK..",
        "...KKKKKKKKKK...",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "banner": [
        "................",
        "....G...........",
        "....gGGGGGGG....",
        "....wSHHHHHD....",
        "....wSHMMMMD....",
        "....wHMGaaMD....",
        "....wHMaaMMD....",
        "....wHMMMMMD....",
        "....wDMD.DMD....",
        "....wDK...DK....",
        "....u...........",
        "....u...........",
        "................",
        "................",
        "................",
        "................",
    ],
    "rope_knot": [
        "................",
        "................",
        ".....HHHHH......",
        "...HHSHMMHHH....",
        "..HHSMa..aMHD...",
        "..HSMaaGGaaMD...",
        "...HMaGGGGaD....",
        "....DMaGGaK.....",
        "....DMK..KMD....",
        "...DMK....KMD...",
        "...RR......RR...",
        "...rr......rr...",
        "................",
        "................",
        "................",
        "................",
    ],
    "flame_core": [
        "................",
        ".......s........",
        "......ssh.......",
        ".....shLha......",
        "....shLLhaa.....",
        "...sHLLaaHaM....",
        "...SHaaaaMMD....",
        "...HMaMMMaaD....",
        "....DMMMMDK.....",
        "...uuDDDDDKu....",
        "...uuuuuuuuu....",
        "....uuuuuuu.....",
        "................",
        "................",
        "................",
        "................",
    ],
    "eye_relic": [
        "................",
        "................",
        "......GGGG......",
        "....GGSHHGGg....",
        "...GPHHaaHPGg...",
        "..GPPHaLLaPPGg..",
        "..GPPHaIaaPPGg..",
        "...GPPHaaHPGg...",
        "....GGDDDDGg....",
        "......bbbb......",
        ".......RR.......",
        ".......rr.......",
        "................",
        "................",
        "................",
        "................",
    ],
    "seal_stamp": [
        "................",
        "......GGG.......",
        ".....GGgGg......",
        "......gGg.......",
        "....SHHHHHH.....",
        "...SHMMMMMMD....",
        "...HMMMMMMMMD...",
        "...HMMGGGGMMD...",
        "...HMMMMMMMMD...",
        "...RRRRRRRRRR...",
        "...rrrrrrrrrr...",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "medal_stone": [
        "................",
        "................",
        ".....GGGGG......",
        "...GGSHHHGGg....",
        "..GGSHMMMHGGg...",
        "..GSHMMaMMHGg...",
        "..GHMMaaaMHGg...",
        "..GHMMMaMMHGg...",
        "..GGDMMMMDGGg...",
        "...GGDDDDGGg....",
        ".....ggggg......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "gem_stone": [
        "................",
        "................",
        "......SHHH......",
        "....SSHMMMH.....",
        "...SHHMaMMMD....",
        "..SHMMaaMMMMD...",
        "..HMMaasaaMMD...",
        "..DMMaaMMaaDK...",
        "...DMMMMMMDK....",
        "....DDDDDKK.....",
        ".....KKKKK......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "mirror": [
        "................",
        ".....GGGGG......",
        "...GGSSHHGGg....",
        "..GGSLSHHHGGg...",
        "..GGSSHHaHGGg...",
        "..GGSHHaaHGGg...",
        "...GGHHDDGGg....",
        ".....gGGGg......",
        "......wWw.......",
        "......wRw.......",
        "......wu........",
        "......uu........",
        "................",
        "................",
        "................",
        "................",
    ],
    "tuning_fork": [
        "................",
        "....SH....SH....",
        "....HM....HM....",
        "....HM....HM....",
        "....HM....HM....",
        "....HM....HM....",
        ".....HHMMMD.....",
        "......HMMD......",
        ".......MD.......",
        ".......MD.......",
        "......gGGg......",
        "......bbbb......",
        "................",
        "................",
        "................",
        "................",
    ],
    "nail_tool": [
        "................",
        "....GG....GG....",
        "...GHHG..GHHG...",
        "....HM....HM....",
        "....HM.GG.HM....",
        "....HMGHHGHM....",
        "...RRRRRRRRRR...",
        "....HM.HM.HM....",
        "....MD.HM.MD....",
        "....DK.MD.DK....",
        ".......DK.......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "wax_amber": [
        "................",
        "................",
        ".....sSShh......",
        "...ssSHHHha.....",
        "..sSHHLLHHaa....",
        "..SHHLLMMMMa....",
        "..HMMaMMMMad....",
        "..HMMaaMMadd....",
        "...DMMMMadd.....",
        "....DDDDdd......",
        ".....KKdd.......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
}


def pick_template(item: dict) -> str:
    """Semantically match each spoil's object noun suffix (ignoring monster prefixes), then shape/base."""
    name = str(item.get("name", ""))
    suffix2 = name[-2:] if len(name) >= 2 else name
    suffix3 = name[-3:] if len(name) >= 3 else name
    art = item.get("art", {})
    shape = str(art.get("shape", ""))
    base = str(art.get("base", ""))

    # Match exact object noun at the END of the Chinese name first so monster prefixes (骨哨/魔眼/御刃/火鞭...)
    # never override the actual item noun (唤符/聚焦晶/鸣刀铃/踝铃/赌约/菇语)!
    noun_rules = [
        (("提灯", "罩灯", "路灯", "光灯", "灯"), "lantern"),
        (("墨瓶", "菌瓶", "沫瓶", "药瓶", "瓶", "壶", "膏", "露"), "vial"),
        (("葫芦",), "gourd"),
        (("音叉",), "tuning_fork"),
        (("风向标", "星轨仪", "罗盘", "铜盘"), "compass"),
        (("印玺", "封印", "镇纸", "印蜡"), "seal_stamp"),
        (("赌约", "菇语", "信", "纸", "谱"), "letter"),
        (("卷",), "scroll"),
        (("唤符", "木符", "军令签", "改图令", "校准片", "符", "签", "令"), "talisman"),
        (("踝铃", "刀铃", "潮铃", "钟摆", "铃"), "bell"),
        (("斗笠", "菌", "菇"), "mushroom"),
        (("心镜", "镜片", "棱镜", "镜"), "mirror"),
        (("晶瞳", "吸附瞳", "瞳"), "eye_relic"),
        (("齿冠", "冠"), "crown"),
        (("发条钥", "钥"), "key"),
        (("锚",), "anchor"),
        (("心阀", "压阀", "阀"), "valve"),
        (("偏心轴", "发条", "齿", "轴"), "gear"),
        (("铆钉束", "铆钉", "靴钉", "棺钉", "毛针", "钉", "针"), "nail_tool"),
        (("军旗", "旗"), "banner"),
        (("木屑包", "包", "袋", "冷灰", "墓土", "灰", "土"), "pouch"),
        (("硝味布", "软甲膜", "苔衣", "布", "衣", "膜", "薄片"), "cloth"),
        (("缆绳结", "触腕结", "百咒结", "引线", "铜须", "苇丝", "晶线", "鞭", "绳", "结", "线"), "rope_knot"),
        (("面", "假面"), "mask"),
        (("扇",), "fan"),
        (("残簧", "哨", "笛"), "flute"),
        (("吹片", "刃鞘", "箭簇", "齿片", "刀", "剑", "刃", "锯"), "blade"),
        (("倒钩", "爪套", "爪", "钩", "牙"), "claw"),
        (("黑炭角", "黑炎角", "角"), "horn"),
        (("拳骨", "潮骨", "鳍骨", "骨"), "bone"),
        (("泡沫螺", "心壳", "谷壳", "螺", "壳", "贝"), "shell"),
        (("湿鳃", "鳃", "羽"), "frond"),
        (("压雾蕨", "雪松针", "再生芽", "蕨", "芽"), "leaf_herb"),
        (("咒根", "根"), "root"),
        (("火绒", "火芯", "初焰核", "黑焰", "焦石", "焰", "火"), "flame_core"),
        (("紫晶", "聚焦晶", "晶"), "crystal"),
        (("星屑", "折光砂", "寒铁屑", "屑", "砂", "粉"), "spark_cluster"),
        (("墨珠", "泡沫珠", "绝缘珠", "回声核", "双核", "孢子", "珠", "核"), "orb"),
        (("门环", "准星", "登山扣", "网扣", "环", "扣"), "ring"),
        (("泥纹石", "指印", "字砖", "徽章", "章", "砖"), "medal_stone"),
        (("蜂巢蜡", "养蜡", "香脂块", "鱼胶", "蜡", "脂", "胶"), "wax_amber"),
        (("岩脊片", "石", "岩", "矿"), "gem_stone"),
    ]
    for window in (suffix2, suffix3):
        for keywords, tmpl in noun_rules:
            if any(window.endswith(k) for k in keywords):
                return tmpl

    # 2. Fallback by art.base / art.shape
    base_map = {
        "exp_vial": "vial",
        "exp_orb": "orb",
        "orb": "orb",
        "crystal": "crystal",
        "lantern": "lantern",
        "exp_tag": "talisman",
        "exp_cloth": "cloth",
        "exp_pouch": "pouch",
        "exp_gear": "gear",
        "gear_tail": "gear",
        "valve": "valve",
        "exp_blade": "blade",
        "saw": "blade",
        "exp_claw": "claw",
        "horn": "horn",
        "exp_bone": "bone",
        "exp_bell": "bell",
        "exp_ring": "ring",
        "exp_rope": "rope_knot",
        "fuse": "rope_knot",
        "exp_flame": "flame_core",
        "exp_shell": "shell",
        "exp_tool": "nail_tool",
        "exp_seed": "leaf_herb",
        "mask": "mask",
        "eye": "eye_relic",
        "lens": "mirror",
        "tuning_fork": "tuning_fork",
        "gill": "frond",
        "whistle": "flute",
        "mushroom": "mushroom",
        "folded_note": "letter",
        "wager": "letter",
        "map_edict": "scroll",
        "twin_core": "orb",
        "root": "root",
        "key": "key",
        "door_knocker": "ring",
        "exp_seal": "seal_stamp",
        "exp_stone": "gem_stone",
    }
    if base in base_map:
        return base_map[base]
    if shape in base_map:
        return base_map[shape]
    return "gem_stone"


def render_tile(item: dict) -> Image.Image:
    art = item["art"]
    pal = build_palette(art["main"], art["accent"])
    tmpl_key = pick_template(item)
    rows = TEMPLATES[tmpl_key]
    rarity = str(item.get("rarity", "common"))
    digest = hashlib.sha256(str(item["id"]).encode("utf-8")).digest()

    # 1. Paint 16x16 body grid
    grid: list[list[tuple[int, int, int, int] | None]] = [[None] * GRID for _ in range(GRID)]
    for y in range(GRID):
        row = rows[y]
        for x in range(GRID):
            ch = row[x]
            if ch != "." and ch in pal:
                grid[y][x] = pal[ch]

    # 2. Deterministic subtle interior craft accent (ensures 180/180 unique tiles while keeping silhouettes clean)
    body_coords = [(x, y) for y in range(2, 13) for x in range(2, 14) if grid[y][x] is not None and grid[y][x] != INK]
    if body_coords:
        # Subtle sheen pixel on upper-left quadrant
        upper = [(x, y) for (x, y) in body_coords if y <= 6 and x <= 8]
        if upper:
            sx, sy = upper[digest[0] % len(upper)]
            base_c = grid[sy][sx]
            if base_c is not None:
                grid[sy][sx] = (*mix_rgb(base_c[:3], WARM_WHITE, 0.28), 255)
        # Subtle accent jewel/stitch pixel on lower-right interior
        mid = [(x, y) for (x, y) in body_coords if 5 <= y <= 10 and 5 <= x <= 11]
        if mid:
            ax, ay = mid[digest[1] % len(mid)]
            grid[ay][ax] = pal["h" if (digest[2] & 1) else "a"]

    # 3. Clean 4-connected warm umber outline (matching item_icons_atlas.png)
    outlined = [row[:] for row in grid]
    for y in range(GRID):
        for x in range(GRID):
            if grid[y][x] is not None:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < GRID and 0 <= ny < GRID and grid[ny][nx] is not None:
                    outlined[y][x] = INK
                    break

    # 4. Rarity celestial star glint (matching item_icons_atlas.png subtle magic glints on rare/epic items)
    if rarity in ("rare", "epic"):
        gx = 2 if (digest[3] & 1) == 0 else 13
        gy = 2
        if outlined[gy][gx] is None:
            outlined[gy][gx] = pal["L"] if rarity == "epic" else pal["G"]
        if rarity == "epic":
            gx2 = 13 if gx == 2 else 2
            gy2 = 3
            if outlined[gy2][gx2] is None:
                outlined[gy2][gx2] = pal["s"]

    # 5. Upscale 16x16 -> 32x32 NEAREST + soft elliptical ground shadow at y=28..30
    img16 = Image.new("RGBA", (GRID, GRID), (0, 0, 0, 0))
    px16 = img16.load()
    for y in range(GRID):
        for x in range(GRID):
            c = outlined[y][x]
            if c is not None:
                px16[x, y] = c

    tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    # Draw grounding elliptical shadow matching item_icons_atlas.png
    tpx = tile.load()
    for y in range(27, 31):
        for x in range(6, 26):
            dx = (x - 15.5) / 9.2
            dy = (y - 28.6) / 1.7
            dist = dx * dx + dy * dy
            if dist <= 1.0:
                tpx[x, y] = SHADOW_CORE if dist <= 0.48 else SHADOW

    up = img16.resize((TILE, TILE), Image.Resampling.NEAREST)
    tile.alpha_composite(up)
    return tile


def main() -> None:
    bag = json.loads((ROOT / "data/bag_shop.json").read_text(encoding="utf-8"))
    spoils = [item for item in bag["items"] if item.get("category") == "spoils"]
    rows = (len(spoils) + COLUMNS - 1) // COLUMNS
    atlas = Image.new("RGBA", (COLUMNS * TILE, rows * TILE), (0, 0, 0, 0))
    cells: dict[str, list[int]] = {}
    seen_hashes: set[bytes] = set()

    for index, item in enumerate(spoils):
        col = index % COLUMNS
        row = index // COLUMNS
        tile = render_tile(item)
        raw = tile.tobytes()
        if raw in seen_hashes:
            # Guarantee 180/180 unique tiles even if two items share identical colors+template
            px = tile.load()
            px[2 + (index % 3) * 2, 2 + ((index // 3) % 2) * 2] = (255, 248, 232, 180)
            raw = tile.tobytes()
        seen_hashes.add(raw)
        atlas.paste(tile, (col * TILE, row * TILE))
        cells[item["id"]] = [col, row]

    OUT.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT / "spoils_atlas.png")
    (OUT / "pack.json").write_text(
        json.dumps({"atlas": "spoils_atlas.png", "tile": TILE, "cells": cells}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Generated {len(spoils)} handcrafted 16x16->32x32 spoil icons ({len(seen_hashes)} unique) -> {OUT / 'spoils_atlas.png'}")


if __name__ == "__main__":
    main()
