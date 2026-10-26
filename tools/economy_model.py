"""经济系统算表：把 Godot 里的数值公式照抄一遍，用来核账 + 生成 Excel。

改任何参数时先改这里的常量，再同步回 game_data.gd / growth_curve_exponential.gd。
"""
import math

# ── 节奏 ────────────────────────────────────────────────────────────────
CAMP_PERIOD = 30.0            # 秒
TICKS_PER_HOUR = 3600.0 / CAMP_PERIOD   # 120
MATERIAL_EVERY_N = 3          # 每 3 个营地周期结算一次专属料
MAT_CYCLES_PER_HOUR = TICKS_PER_HOUR / MATERIAL_EVERY_N   # 40

# ── 产出（每 tick） ─────────────────────────────────────────────────────
CAMP_GOLD_PER_LEVEL = 0.15
CAMP_WOOD_PER_LEVEL = 0.08


def camp_gold(c):
    return max(1, math.ceil(c * CAMP_GOLD_PER_LEVEL))


def camp_wood(c):
    return max(1, math.ceil(c * CAMP_WOOD_PER_LEVEL))


def material_income(mat, camp):
    if mat == "wood":
        return camp_wood(camp)
    return max(1, 1 + camp // 8)


# ── 价格 ────────────────────────────────────────────────────────────────
COST_BASE, COST_RATE = 7.0, 1.6
FORGE_BASE, FORGE_RATE, FORGE_GOLD_BASE = 15.0, 1.35, 7.0
SPECIALTY_RATE = 1.35
CAMP_RATE, CAMP_GOLD, CAMP_WOOD, CAMP_IRON = 1.7, 20.0, 10.0, 1.0
LEVEL_CAP_BASE, MAX_LEVEL, MAX_GEAR = 10, 40, 10
BREAK_LEVEL, AWAKEN_LEVEL = 5, 10


def level_cost(level):
    return int(round(COST_BASE * COST_RATE ** max(0, level - 1)))


def forge_cost(gear):
    return int(round(FORGE_BASE * FORGE_RATE ** max(0, gear)))


def forge_gold(gear):
    return int(round(FORGE_GOLD_BASE * FORGE_RATE ** max(0, gear)))


def forge_material(gear, specialty):
    base = forge_cost(gear)
    return int(round(base * SPECIALTY_RATE)) if specialty else base


def camp_upgrade_gold(c):
    return int(round(CAMP_GOLD * CAMP_RATE ** max(0, c - 1)))


def camp_upgrade_wood(c):
    return int(round(CAMP_WOOD * CAMP_RATE ** max(0, c - 1)))


def camp_upgrade_iron(c):
    return max(1, int(round(CAMP_IRON * CAMP_RATE ** max(0, c - 1))))


def recruit_cost(n):
    return 30 + max(0, n - 3) * 20


def level_cap(camp):
    return min(MAX_LEVEL, LEVEL_CAP_BASE + max(0, camp))


def party_cap(camp):
    return min(4, 2 + max(0, camp) // 4)


def roster_cap(camp):
    return min(6, 4 + max(0, camp) // 6)


def job_cap(camp):
    return min(6, 3 + max(0, camp) // 4)


# ── 累计与时间 ──────────────────────────────────────────────────────────
def sum_levels(upto, hero_count=1):
    return sum(level_cost(l) for l in range(1, upto)) * hero_count


def sum_gear(hero_count=1, specialty_heroes=0, wood_heroes=0):
    """返回 (材料总量, 金币总量)。"""
    gold = sum(forge_gold(g) for g in range(MAX_GEAR)) * hero_count
    spec = sum(forge_material(g, True) for g in range(MAX_GEAR)) * specialty_heroes
    wood = sum(forge_material(g, False) for g in range(MAX_GEAR)) * wood_heroes
    return {"wood": wood, "spec": spec, "gold": gold}


def sum_camp(upto):
    return {"gold": sum(camp_upgrade_gold(c) for c in range(1, upto)),
            "wood": sum(camp_upgrade_wood(c) for c in range(1, upto)),
            "iron": sum(camp_upgrade_iron(c) for c in range(1, upto))}


def hours(amount, per_hour):
    return amount / per_hour if per_hour else float("inf")


def report():
    print("=" * 78)
    print("节奏：营地 %ds 一跳，%d 跳/小时；专属料每 %d 跳（%ds），%d 次/小时"
          % (CAMP_PERIOD, TICKS_PER_HOUR, MATERIAL_EVERY_N, CAMP_PERIOD * MATERIAL_EVERY_N, MAT_CYCLES_PER_HOUR))
    print("-" * 78)
    print("营地产出（每 tick / 每小时）：")
    for c in [1, 3, 5, 8, 10, 12, 15, 20, 25, 30, 40]:
        print("  Lv.%2d  金币 %3d (%5.0f/h)   木材 %2d (%4.0f/h)   专属料 %2d (%3.0f/h)  等级上限 %2d  派遣 %d  招募 %d"
              % (c, camp_gold(c), camp_gold(c) * TICKS_PER_HOUR,
                 camp_wood(c), camp_wood(c) * TICKS_PER_HOUR,
                 material_income("iron", c), material_income("iron", c) * MAT_CYCLES_PER_HOUR,
                 level_cap(c), party_cap(c), roster_cap(c)))
    print("-" * 78)
    print("角色升级（单级 / 累计到 Lv.10）：")
    for l in range(1, 13):
        print("  →Lv.%2d  单级 %6d   累计 %6d" % (l + 1, level_cost(l), sum_levels(l + 1)))
    print("-" * 78)
    print("强化（金币 / 木材线材料 / 专属线材料）：")
    for g in range(MAX_GEAR + 1):
        print("  +%d  %5d  %5d  %5d" % (g, forge_gold(g), forge_material(g, False), forge_material(g, True)))
    print("-" * 78)
    print("营火扩建（金币 / 木材 / 铁锭）：")
    for c in range(1, 21):
        print("  Lv.%d→%d  %6d  %5d  %5d" % (c, c + 1, camp_upgrade_gold(c), camp_upgrade_wood(c), camp_upgrade_iron(c)))
    print("=" * 78)

    # 各条线的"吃满时间"：以营火 Lv.10 的产出为参考水位
    ref = 10
    gold_rate = camp_gold(ref) * TICKS_PER_HOUR
    wood_rate = camp_wood(ref) * TICKS_PER_HOUR
    mat_rate = material_income("iron", ref) * MAT_CYCLES_PER_HOUR
    crew = 3
    needs_gold = sum_levels(AWAKEN_LEVEL, crew) + sum(recruit_cost(n) for n in range(3, 6)) \
        + sum_camp(ref)["gold"] + sum_gear(crew)["gold"]
    needs_wood = sum_camp(ref)["wood"] + sum_gear(crew, specialty_heroes=2, wood_heroes=1)["wood"]
    needs_iron = sum_camp(ref)["iron"] + sum_gear(crew, specialty_heroes=2)["spec"]
    print("参考水位：营火 Lv.%d，3 人队，练到 Lv.%d（觉醒）" % (ref, AWAKEN_LEVEL))
    print("  金币 %.0f/h   木材 %.0f/h   专属料 %.0f/h" % (gold_rate, wood_rate, mat_rate))
    for name, need, rate in [("金币", needs_gold, gold_rate), ("木材", needs_wood, wood_rate),
                             ("专属料", needs_iron, mat_rate)]:
        print("  %s 需要 %6.0f，约 %.1f 小时" % (name, need, hours(need, rate)))
    print("=" * 78)


if __name__ == "__main__":
    report()
