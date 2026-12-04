"""把当前经济系统摊成一张可手调的 Excel 工作簿。

设计要点：
- 「参数」页是**唯一的手调入口**，其余所有页都是引用它的公式。
  改一个底数/公比，全表即时重算，不用回头改 GDScript 再抄数。
- 每一页对应一条线：收入（营地 / 远征 / 挂机关卡）、开销（升级 / 强化 / 营火 / 招募）、
  以及一张「吃满时间」的汇总。
- 公式口径与 game_data.gd / growth_curve_exponential.gd 完全一致（含 ROUND / ROUNDUP / INT 的取整方式）。

用法：
    python tools/balance/build_economy_workbook.py [输出路径]
默认写到工程的 .local/artifacts/经济系统数值总表.xlsx。
"""
import sys
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter

# ── 与 GDScript 对齐的当前数值（只在「参数」页出现一次） ────────────────────
PARAMS = [
    # (名称, 值, 单位, 说明, 分组)
    ("营地结算周期", 30, "秒", "营地每跳多久结算一次；所有价格都是按这个周期标定的", "节奏"),
    ("专属料结算间隔", 3, "营地跳", "每 N 个营地跳结算一次职业专属料（90 秒）", "节奏"),
    ("离线结算上限", 8, "小时", "关掉游戏后最多按多少小时补发营地收益", "节奏"),
    ("秘银凝结周期", 12, "小时", "星台每 12 小时凝 1 枚秘银", "节奏"),
    ("秘银持有上限", 3, "枚", "超过上限就不再凝结", "节奏"),

    ("营火金币系数", 0.15, "金币/跳/级", "每跳金币 = ROUNDUP(营火等级 × 系数)，最少 1", "营地产出"),
    ("营火木材系数", 0.08, "木材/跳/级", "每跳木材 = ROUNDUP(营火等级 × 系数)，最少 1", "营地产出"),
    ("专属料基础产量", 1, "份", "专属料 = 基础 + INT(营火等级 ÷ 每级步长)，最少 1", "营地产出"),
    ("专属料每级步长", 8, "级", "营火每 8 级，专属料每周期多 1 份", "营地产出"),

    ("角色升级底数", 7, "金币", "Lv.1→2 的价格；之后每级 × 公比", "角色开销"),
    ("角色升级公比", 1.6, "倍", "等级价格是等比数列，这个数决定曲线有多陡", "角色开销"),
    ("强化材料底数", 15, "份", "+0→+1 的材料价；之后每级 × 公比", "强化开销"),
    ("强化材料公比", 1.35, "倍", "强化材料与强化金币共用同一个公比", "强化开销"),
    ("强化金币底数", 7, "金币", "+0→+1 的金币门票；每次强化材料与金币同时扣", "强化开销"),
    ("专属料强化倍率", 1.35, "倍", "走职业专属料线的角色，强化材料再乘这个倍率", "强化开销"),

    ("营火扩建金币底数", 20, "金币", "Lv.1→2 的金币价；之后每级 × 公比", "营火开销"),
    ("营火扩建木材底数", 10, "木材", "Lv.1→2 的木材价", "营火开销"),
    ("营火扩建铁锭底数", 1, "铁锭", "Lv.1→2 的铁锭价，最少 1 枚", "营火开销"),
    ("营火扩建公比", 1.7, "倍", "营火曲线比角色升级更陡：扩建是主轴消费", "营火开销"),

    ("招募底价", 30, "金币", "第 4 个人开始收费", "招募开销"),
    ("招募每多一人加价", 20, "金币", "第 N 个成员 = 底价 + (N-3) × 加价", "招募开销"),
    ("招募免费名额", 3, "人", "开局这三人不花招募费", "招募开销"),
    ("突破消耗秘银", 1, "枚", "Lv.5 突破，同时解锁专精", "秘银开销"),
    ("觉醒消耗秘银", 1, "枚", "Lv.10 觉醒", "秘银开销"),
    ("洗点消耗秘银", 1, "枚", "专精改选一次的价格", "秘银开销"),
    ("天赋刷新价", 10, "金币", "未入队角色可以反复测天赋，10 金币一次", "天赋"),

    ("等级上限基数", 10, "级", "营火 Lv.1 时能练到 Lv.11", "成长上限"),
    ("等级硬上界", 40, "级", "营火再高也练不过这里", "成长上限"),
    ("强化硬上界", 10, "级", "装备最多 +10", "成长上限"),
    ("派遣上限", 4, "人", "队伍里最多派几个人出征", "成长上限"),
    ("招募上限", 6, "人", "旅团最多几个人", "成长上限"),
    ("职业上限", 6, "人", "同职业最多几个人", "成长上限"),
    ("派遣每几级营火 +1", 4, "级", "派遣人数 = 2 + INT(营火 ÷ 4)", "成长上限"),
    ("招募每几级营火 +1", 6, "级", "招募人数 = 4 + INT(营火 ÷ 6)", "成长上限"),
    ("职业每几级营火 +1", 4, "级", "同职业 = 3 + INT(营火 ÷ 4)", "成长上限"),

    ("远征重复奖励系数", 0.55, "倍", "已通关的关卡再打，金币/木材按这个比例给，且不再给秘银", "远征"),
    ("普通关卡金币基数", 24, "金币", "风语林地第 1 关的金币底", "挂机关卡"),
    ("普通关卡每关金币加成", 6, "金币", "第 N 关金币 = 区域底 + N × 这个数", "挂机关卡"),
    ("首领关倍率", 3, "倍", "区域第 5 关是首领关，金币与木材都 ×3", "挂机关卡"),
]

REGIONS = [
    ("风语林地", 24, 4),
    ("琥珀荒原", 48, 8),
    ("暮色遗迹", 82, 14),
]

EXPEDITIONS = [
    ("林道巡逻", 3, "2 人 Lv.1", 15, 3, 1, 45),
    ("隘口遭遇", 3, "3 人 Lv.5", 25, 5, 1, 51),
    ("废墟守望", 3, "4 人 Lv.8", 40, 8, 1, 55),
]

HEROES = [
    ("莱恩", "守卫", "铁锭", 210),
    ("希尔", "游侠", "木材", 122),
    ("露米", "牧师", "圣灰", 140),
    ("薇拉", "法师", "晶尘", 105),
    ("夜雀", "刺客", "兽皮", 135),
    ("奥恩", "森卫", "琥珀脂", 280),
]

FONT = "Microsoft YaHei"
HEAD_FILL = PatternFill("solid", fgColor="E8E2D0")
INPUT_FILL = PatternFill("solid", fgColor="FFF2CC")
NOTE_FILL = PatternFill("solid", fgColor="F2F4F0")
THIN = Side(style="thin", color="C9C2AF")
BORDER = Border(left=THIN, right=THIN, top=THIN, bottom=THIN)


def sheet_title(ws, text, span=8):
    ws["A1"] = text
    ws["A1"].font = Font(name=FONT, size=14, bold=True)
    ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=span)
    ws.row_dimensions[1].height = 24


def header_row(ws, row, labels, widths=None):
    for i, label in enumerate(labels, start=1):
        cell = ws.cell(row=row, column=i, value=label)
        cell.font = Font(name=FONT, size=10, bold=True)
        cell.fill = HEAD_FILL
        cell.border = BORDER
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
    if widths:
        for i, width in enumerate(widths, start=1):
            ws.column_dimensions[get_column_letter(i)].width = width
    ws.row_dimensions[row].height = 30


def body(cell, fmt=None):
    cell.font = Font(name=FONT, size=10)
    cell.border = BORDER
    cell.alignment = Alignment(horizontal="center", vertical="center")
    if fmt:
        cell.number_format = fmt


def note(ws, row, text, span=8):
    cell = ws.cell(row=row, column=1, value=text)
    cell.font = Font(name=FONT, size=9, italic=True, color="5C5A50")
    cell.fill = NOTE_FILL
    ws.merge_cells(start_row=row, start_column=1, end_row=row, end_column=span)


def build(path: Path) -> None:
    wb = Workbook()

    # ── 参数页 ───────────────────────────────────────────────────────────
    ws = wb.active
    ws.title = "参数"
    sheet_title(ws, "经济系统 · 可调参数（只改这一页）", 6)
    note(ws, 2, "黄色格子是手调输入。本页以下所有表都是引用这里的公式：改完一个数，整本账立刻重算。", 6)
    header_row(ws, 3, ["分组", "参数", "值", "单位", "说明", "公式引用"], [10, 22, 12, 12, 62, 16])

    row = 4
    param_cell = {}
    for name, value, unit, desc, group in PARAMS:
        ws.cell(row=row, column=1, value=group)
        ws.cell(row=row, column=2, value=name)
        cell = ws.cell(row=row, column=3, value=value)
        cell.fill = INPUT_FILL
        cell.font = Font(name=FONT, size=10, bold=True)
        ws.cell(row=row, column=4, value=unit)
        ws.cell(row=row, column=5, value=desc)
        ref = "参数!$C$%d" % row
        ws.cell(row=row, column=6, value="=$C$%d" % row)
        for col in range(1, 7):
            c = ws.cell(row=row, column=col)
            c.border = BORDER
            if col != 3:
                c.font = Font(name=FONT, size=10)
            c.alignment = Alignment(
                horizontal="center" if col in (1, 3, 4) else "left",
                vertical="center", wrap_text=(col == 5))
        param_cell[name] = ref
        row += 1

    ws.freeze_panes = "A4"

    P = param_cell
    period = P["营地结算周期"]
    mat_n = P["专属料结算间隔"]

    # ── 节奏 ─────────────────────────────────────────────────────────────
    ws = wb.create_sheet("节奏")
    sheet_title(ws, "节奏：一小时的跳数决定了一切", 6)
    rows = [
        ("营地结算周期", "=%s" % period, "秒"),
        ("每小时营地跳数", "=3600/%s" % period, "跳/小时"),
        ("专属料每多少秒一份", "=%s*%s" % (period, mat_n), "秒"),
        ("每小时专属料份数", "=3600/(%s*%s)" % (period, mat_n), "份/小时"),
        ("每天营地跳数", "=3600*24/%s" % period, "跳/天"),
        ("每天金币（以营火 Lv.10 计）", "=ROUNDUP(10*%s,0)*3600*24/%s" % (P["营火金币系数"], period), "金币/天"),
        ("每天木材（以营火 Lv.10 计）", "=ROUNDUP(10*%s,0)*3600*24/%s" % (P["营火木材系数"], period), "木材/天"),
        ("秘银每天凝结", "=MIN(%s,24/%s)" % (P["秘银持有上限"], P["秘银凝结周期"]), "枚/天"),
        ("离线最多补发", "=%s" % P["离线结算上限"], "小时"),
    ]
    header_row(ws, 3, ["项目", "数值", "单位"], [34, 16, 14])
    for i, (name, formula, unit) in enumerate(rows, start=4):
        ws.cell(row=i, column=1, value=name)
        c = ws.cell(row=i, column=2, value=formula)
        ws.cell(row=i, column=3, value=unit)
        for col in range(1, 4):
            body(ws.cell(row=i, column=col), "#,##0.00" if col == 2 else None)
            if col == 1:
                ws.cell(row=i, column=col).alignment = Alignment(horizontal="left", vertical="center")
    note(ws, 14, "营地周期 30 秒 = 每小时 120 跳。以前是 5 秒一跳（720 跳），价格被迫推到四位数；"
                 "把跳数压到 1/6 的同时把价格也除 6，到手节奏完全不变、屏幕上的数字小一号。", 3)
    note(ws, 15, "专属料（铁锭/兽皮/晶尘/圣灰/琥珀脂）只喂一个角色，所以周期慢 3 倍、产量也不跟木材同量级。", 3)

    # ── 收入 · 营地 ───────────────────────────────────────────────────────
    ws = wb.create_sheet("收入·营地")
    sheet_title(ws, "收入 · 营地挂机（按营火等级）", 12)
    header_row(ws, 3, ["营火等级", "金币/跳", "木材/跳", "专属料/份", "金币/小时", "木材/小时",
                       "专属料/小时", "金币/天", "等级上限", "派遣人数", "招募人数", "同职业上限"],
               [10, 11, 11, 12, 12, 12, 12, 13, 11, 11, 11, 12])
    start = 4
    for i in range(30):
        r = start + i
        ws.cell(row=r, column=1, value=i + 1)
        ws.cell(row=r, column=2, value="=MAX(1,ROUNDUP(A%d*%s,0))" % (r, P["营火金币系数"]))
        ws.cell(row=r, column=3, value="=MAX(1,ROUNDUP(A%d*%s,0))" % (r, P["营火木材系数"]))
        ws.cell(row=r, column=4, value="=MAX(1,%s+INT(A%d/%s))" % (
            P["专属料基础产量"], r, P["专属料每级步长"]))
        ws.cell(row=r, column=5, value="=B%d*3600/%s" % (r, period))
        ws.cell(row=r, column=6, value="=C%d*3600/%s" % (r, period))
        ws.cell(row=r, column=7, value="=D%d*3600/(%s*%s)" % (r, period, mat_n))
        ws.cell(row=r, column=8, value="=E%d*24" % r)
        ws.cell(row=r, column=9, value="=MIN(%s,%s+A%d)" % (P["等级硬上界"], P["等级上限基数"], r))
        ws.cell(row=r, column=10, value="=MIN(%s,2+INT(A%d/%s))" % (P["派遣上限"], r, P["派遣每几级营火 +1"]))
        ws.cell(row=r, column=11, value="=MIN(%s,4+INT(A%d/%s))" % (P["招募上限"], r, P["招募每几级营火 +1"]))
        ws.cell(row=r, column=12, value="=MIN(%s,3+INT(A%d/%s))" % (P["职业上限"], r, P["职业每几级营火 +1"]))
        for col in range(1, 13):
            body(ws.cell(row=r, column=col), "#,##0" if col >= 5 else "0")
    note(ws, start + 31, "专属料产量只跟营火等级走；但**哪几条线在产**取决于你招到了谁（招到守卫才开始产铁锭）。", 12)
    ws.freeze_panes = "A4"

    # ── 收入 · 远征 ───────────────────────────────────────────────────────
    ws = wb.create_sheet("收入·远征")
    sheet_title(ws, "收入 · 远征关卡", 9)
    header_row(ws, 3, ["关卡", "波数", "推荐队伍", "首通金币", "首通木材", "首通秘银",
                       "重复金币", "重复木材", "整关秒数"],
               [16, 8, 14, 12, 12, 12, 12, 12, 12])
    for i, (name, waves, crew, gold, wood, metals, seconds) in enumerate(EXPEDITIONS, start=4):
        ws.cell(row=i, column=1, value=name)
        ws.cell(row=i, column=2, value=waves)
        ws.cell(row=i, column=3, value=crew)
        ws.cell(row=i, column=4, value=gold)
        ws.cell(row=i, column=5, value=wood)
        ws.cell(row=i, column=6, value=metals)
        ws.cell(row=i, column=7, value="=INT(D%d*%s)" % (i, P["远征重复奖励系数"]))
        ws.cell(row=i, column=8, value="=INT(E%d*%s)" % (i, P["远征重复奖励系数"]))
        ws.cell(row=i, column=9, value=seconds)
        for col in range(1, 10):
            body(ws.cell(row=i, column=col), "0" if col > 1 else None)
    note(ws, 8, "秘银是唯一不能挂机刷的资源：首通才给。重复挑战按 55% 结算且不再给秘银，鼓励往前推而不是刷第一关。", 9)
    note(ws, 9, "整关秒数是实测值（一波 30 秒上限）。远征的实际收益不如营地挂机稳定，它的价值在那 1 枚秘银。", 9)

    # ── 收入 · 挂机关卡 ───────────────────────────────────────────────────
    ws = wb.create_sheet("收入·挂机关卡")
    sheet_title(ws, "收入 · 普通挂机关卡的战利品", 7)
    header_row(ws, 3, ["区域", "关卡", "金币", "木材", "首领关", "金币(首领)", "木材(首领)"],
               [16, 8, 12, 12, 10, 14, 14])
    r = 4
    for name, gold_base, wood_base in REGIONS:
        for stage in range(1, 6):
            boss = stage == 5
            ws.cell(row=r, column=1, value=name)
            ws.cell(row=r, column=2, value=stage)
            ws.cell(row=r, column=3, value="=%d+%s*%s" % (
                gold_base, stage, P["普通关卡每关金币加成"]))
            ws.cell(row=r, column=4, value="=%d+%d" % (wood_base, stage))
            ws.cell(row=r, column=5, value="是" if boss else "")
            ws.cell(row=r, column=6, value="=C%d*%s" % (r, P["首领关倍率"]) if boss else "")
            ws.cell(row=r, column=7, value="=D%d*%s" % (r, P["首领关倍率"]) if boss else "")
            for col in range(1, 8):
                body(ws.cell(row=r, column=col), "#,##0" if col in (3, 4, 6, 7) else None)
            r += 1
    note(ws, r + 1, "挂机战斗的收益是纯附属：一遍循环约 10 秒，主要作用是推进区域解锁，不是主要收入来源。", 7)

    # ── 开销 · 角色升级 ───────────────────────────────────────────────────
    ws = wb.create_sheet("开销·角色升级")
    sheet_title(ws, "开销 · 角色升级（指数曲线）", 6)
    header_row(ws, 3, ["当前等级", "升到下一级", "单价金币", "累计金币", "占累计比", "备注"],
               [12, 12, 14, 16, 12, 26])
    for i in range(40):
        r = 4 + i
        ws.cell(row=r, column=1, value=i + 1)
        ws.cell(row=r, column=2, value=i + 2)
        ws.cell(row=r, column=3, value="=ROUND(%s*%s^(A%d-1),0)" % (
            P["角色升级底数"], P["角色升级公比"], r))
        ws.cell(row=r, column=4, value="=SUM(C$4:C%d)" % r)
        ws.cell(row=r, column=5, value="=C%d/SUM(C$4:C$43)" % r)
        ws.cell(row=r, column=6, value="突破（专精）" if i + 1 == 5 else ("觉醒" if i + 1 == 10 else ""))
        for col in range(1, 7):
            body(ws.cell(row=r, column=col), "0.0%" if col == 5 else ("#,##0" if col in (3, 4) else None))
    note(ws, 45, "底数 7、公比 1.6：Lv.1→10 累计约 790 金币，Lv.10→20 再要 5.8 倍。"
                 "原来是 1.92，涨得太快，10 级之后每级都是天文数字。", 6)
    ws.freeze_panes = "A4"

    # ── 开销 · 强化 ───────────────────────────────────────────────────────
    ws = wb.create_sheet("开销·强化")
    sheet_title(ws, "开销 · 装备强化（材料 + 金币双扣）", 7)
    header_row(ws, 3, ["当前强化", "材料(木材线)", "材料(专属线)", "金币", "材料累计(木材线)",
                       "材料累计(专属线)", "金币累计"],
               [12, 14, 14, 12, 16, 16, 14])
    for i in range(10):
        r = 4 + i
        ws.cell(row=r, column=1, value=i)
        ws.cell(row=r, column=2, value="=ROUND(%s*%s^A%d,0)" % (
            P["强化材料底数"], P["强化材料公比"], r))
        ws.cell(row=r, column=3, value="=ROUND(B%d*%s,0)" % (r, P["专属料强化倍率"]))
        ws.cell(row=r, column=4, value="=ROUND(%s*%s^A%d,0)" % (
            P["强化金币底数"], P["强化材料公比"], r))
        ws.cell(row=r, column=5, value="=SUM(B$4:B%d)" % r)
        ws.cell(row=r, column=6, value="=SUM(C$4:C%d)" % r)
        ws.cell(row=r, column=7, value="=SUM(D$4:D%d)" % r)
        for col in range(1, 8):
            body(ws.cell(row=r, column=col), "#,##0" if col >= 2 else "0")
    note(ws, 15, "同一次强化同时扣「材料」和「金币」：材料决定走哪条线，金币是通用门票。", 7)
    note(ws, 16, "游侠走木材线（营火直接产），其余五个职业走各自的专属料线，材料再贵 35%。", 7)

    # ── 开销 · 营火 ───────────────────────────────────────────────────────
    ws = wb.create_sheet("开销·营火")
    sheet_title(ws, "开销 · 营火扩建（三条资源同时扣）", 8)
    header_row(ws, 3, ["当前等级", "升到", "金币", "木材", "铁锭", "金币累计", "木材累计", "铁锭累计"],
               [12, 10, 14, 12, 10, 16, 14, 14])
    for i in range(30):
        r = 4 + i
        ws.cell(row=r, column=1, value=i + 1)
        ws.cell(row=r, column=2, value=i + 2)
        ws.cell(row=r, column=3, value="=ROUND(%s*%s^(A%d-1),0)" % (
            P["营火扩建金币底数"], P["营火扩建公比"], r))
        ws.cell(row=r, column=4, value="=ROUND(%s*%s^(A%d-1),0)" % (
            P["营火扩建木材底数"], P["营火扩建公比"], r))
        ws.cell(row=r, column=5, value="=MAX(1,ROUND(%s*%s^(A%d-1),0))" % (
            P["营火扩建铁锭底数"], P["营火扩建公比"], r))
        ws.cell(row=r, column=6, value="=SUM(C$4:C%d)" % r)
        ws.cell(row=r, column=7, value="=SUM(D$4:D%d)" % r)
        ws.cell(row=r, column=8, value="=SUM(E$4:E%d)" % r)
        for col in range(1, 9):
            body(ws.cell(row=r, column=col), "#,##0" if col >= 3 else "0")
    note(ws, 35, "公比 1.7 比角色升级（1.6）更陡：营火是主轴消费，想练高级必须先扩营火。", 8)
    note(ws, 36, "铁锭这条是硬约束：不养一个守卫，营火就扩不动。", 8)

    # ── 开销 · 招募与秘银 ─────────────────────────────────────────────────
    ws = wb.create_sheet("开销·招募与秘银")
    sheet_title(ws, "开销 · 招募 / 突破 / 洗点 / 天赋", 6)
    header_row(ws, 3, ["项目", "数量/等级", "金币", "秘银", "累计金币", "说明"], [22, 12, 12, 10, 14, 40])
    rows = [
        ("招募第 4 人", "=INT(%s)+1" % P["招募免费名额"], "=%s+(B4-%s)*%s" % (
            P["招募底价"], P["招募免费名额"], P["招募每多一人加价"]), 0, "第 4 个成员的价格"),
        ("招募第 5 人", "=INT(%s)+2" % P["招募免费名额"], "=%s+(B5-%s)*%s" % (
            P["招募底价"], P["招募免费名额"], P["招募每多一人加价"]), 0, "第 5 个成员的价格"),
        ("招募第 6 人", "=INT(%s)+3" % P["招募免费名额"], "=%s+(B6-%s)*%s" % (
            P["招募底价"], P["招募免费名额"], P["招募每多一人加价"]), 0, "第 6 个成员的价格"),
        ("突破（Lv.5，含专精）", "5", 0, "=%s" % P["突破消耗秘银"], "一次性，不可撤销"),
        ("觉醒（Lv.10）", "10", 0, "=%s" % P["觉醒消耗秘银"], "一次性"),
        ("专精洗点", "", 0, "=%s" % P["洗点消耗秘银"], "改选另一个专精"),
        ("天赋刷新", "", "=%s" % P["天赋刷新价"], 0, "未入队角色可反复测；入队后锁定"),
    ]
    for i, (name, qty, gold, metals, desc) in enumerate(rows, start=4):
        ws.cell(row=i, column=1, value=name)
        ws.cell(row=i, column=2, value=qty)
        ws.cell(row=i, column=3, value=gold if gold != 0 else 0)
        ws.cell(row=i, column=4, value=metals if metals != 0 else 0)
        ws.cell(row=i, column=5, value="=SUM(C$4:C%d)" % i)
        ws.cell(row=i, column=6, value=desc)
        for col in range(1, 7):
            body(ws.cell(row=i, column=col), "#,##0" if col in (3, 5) else None)
            if col == 6:
                ws.cell(row=i, column=col).alignment = Alignment(horizontal="left", vertical="center")
    note(ws, 12, "秘银 12 小时 1 枚、最多存 3 枚：突破 + 觉醒 = 2 枚 = 一整天挂机。", 6)

    # ── 天赋 ─────────────────────────────────────────────────────────────
    ws = wb.create_sheet("天赋")
    sheet_title(ws, "招募天赋：三项独立、按档抽签", 7)
    header_row(ws, 3, ["档位", "区间下界", "区间上界", "权重", "占比", "说明"], [14, 12, 12, 10, 10, 40])
    bands = [
        (0.95, 0.97, 12.0, "偏弱：明显低于基准"),
        (0.97, 1.00, 33.0, "略低：最常见的一档"),
        (1.00, 1.03, 27.0, "合格：基准附近"),
        (1.03, 1.06, 15.0, "良好"),
        (1.06, 1.10, 9.0, "优秀"),
        (1.10, 1.15, 3.4, "出众：已经很少见"),
        (1.15, 1.20, 0.6, "绝世：一整队也未必有一个"),
    ]
    for i, (low, high, weight, desc) in enumerate(bands, start=4):
        ws.cell(row=i, column=1, value="%.2f ~ %.2f" % (low, high))
        ws.cell(row=i, column=2, value=low)
        ws.cell(row=i, column=3, value=high)
        ws.cell(row=i, column=4, value=weight)
        ws.cell(row=i, column=5, value="=D%d/SUM(D$4:D$10)" % i)
        ws.cell(row=i, column=6, value=desc)
        for col in range(1, 7):
            body(ws.cell(row=i, column=col), "0.00" if col in (2, 3) else ("0.0%" if col == 5 else None))
            if col == 6:
                ws.cell(row=i, column=col).alignment = Alignment(horizontal="left", vertical="center")
    note(ws, 11, "体质 / 力量 / 敏捷三项各自独立抽签，范围 0.95~1.20，因此三项同时很高的概率是三者相乘。", 7)
    note(ws, 12, "三条都低于 1.00 时有「三低保底」：把最高的一项直接抬到 1.00。"
                 "因此实测低于 1 的占 37.3%、不低于 1 的占 62.7%。", 7)
    note(ws, 13, "实测（6 角色 × 4000 次 = 72,000 样本）：中位数 1.01、均值 1.014、"
                 "≥1.10 占 5.07%、≥1.15 占 0.83%、三项全 ≥1.10 是 1/24,000。", 7)
    note(ws, 14, "天赋随人：同一个角色 + 同一个刷新次数总是得到同一组倍率；入队后锁定，高等级也不衰减。"
                 "刷新一次 10 金币（见「开销·招募与秘银」页）。", 7)

    # ── 汇总 · 吃满时间 ───────────────────────────────────────────────────
    ws = wb.create_sheet("汇总·吃满时间")
    sheet_title(ws, "汇总 · 参考水位下的「吃满」时间", 8)
    note(ws, 2, "参考水位：营火 Lv.10，3 人队伍练到 Lv.10（觉醒），每人 +10 强化。改上面的参数，这张表跟着动。", 8)
    header_row(ws, 3, ["项目", "需要数量", "单位", "产出速率", "单位", "约需小时", "约需天", "备注"],
               [22, 14, 10, 14, 10, 12, 10, 34])

    # D12 = 练到 Lv.10 的累计（第 12 行是 Lv.9→10 那一格）
    lv10 = "'开销·角色升级'!D12"
    # F12 / G12 = 营火从 Lv.1 扩到 Lv.10 的金币 / 木材累计
    camp10 = "'开销·营火'!F12"
    wood_camp = "'开销·营火'!G12"
    # G13 / E13 / F13 = 强化到 +10 的金币 / 木材线 / 专属线累计
    forge_gold = "'开销·强化'!G13"
    wood_forge = "'开销·强化'!E13"
    spec_forge = "'开销·强化'!F13"
    gold_rate = "'收入·营地'!E13"     # 营火 Lv.10 金币/小时
    wood_rate = "'收入·营地'!F13"
    mat_rate = "'收入·营地'!G13"

    rows = [
        ("金币 · 3 人练满 Lv.10", "=3*%s" % lv10, "金币", "=%s" % gold_rate, "金币/小时", "三人觉醒的升级钱"),
        ("金币 · 营火扩到 Lv.10", "=%s" % camp10, "金币", "=%s" % gold_rate, "金币/小时", "只算金币那一半"),
        ("金币 · 3 人各 +10", "=3*%s" % forge_gold, "金币", "=%s" % gold_rate, "金币/小时", "强化的金币门票"),
        ("木材 · 营火扩到 Lv.10", "=%s" % wood_camp, "木材", "=%s" % wood_rate, "木材/小时", ""),
        ("木材 · 游侠 +10", "=%s" % wood_forge, "木材", "=%s" % wood_rate, "木材/小时", "游侠走木材线"),
        ("专属料 · 另外两人各 +10", "=2*%s" % spec_forge, "份", "=%s" % mat_rate, "份/小时", "铁锭/圣灰等专属线"),
        ("金币 · 合计", "=B4+B5+B6", "金币", "=%s" % gold_rate, "金币/小时", "升级 + 营火 + 强化"),
        ("木材 · 合计", "=B7+B8", "木材", "=%s" % wood_rate, "木材/小时", "营火 + 强化"),
        ("专属料 · 合计", "=B9", "份", "=%s" % mat_rate, "份/小时", "两人份"),
    ]
    for i, (name, need, unit, rate, rate_unit, desc) in enumerate(rows, start=4):
        ws.cell(row=i, column=1, value=name)
        ws.cell(row=i, column=2, value=need)
        ws.cell(row=i, column=3, value=unit)
        ws.cell(row=i, column=4, value=rate)
        ws.cell(row=i, column=5, value=rate_unit)
        ws.cell(row=i, column=6, value="=B%d/D%d" % (i, i))
        ws.cell(row=i, column=7, value="=F%d/24" % i)
        ws.cell(row=i, column=8, value=desc)
        for col in range(1, 9):
            body(ws.cell(row=i, column=col), "#,##0" if col in (2, 4) else ("0.0" if col in (6, 7) else None))
            if col in (1, 8):
                ws.cell(row=i, column=col).alignment = Alignment(horizontal="left", vertical="center")
    note(ws, 14, "这张表就是「一条线要多久吃满」的答案。改参数后如果某一行从几十小时掉到几小时，就是调崩了。", 8)

    # ── 校验 ─────────────────────────────────────────────────────────────
    ws = wb.create_sheet("校验")
    sheet_title(ws, "校验 · 公式与 GDScript 的实际数值对账", 6)
    note(ws, 2, "左列是 GDScript / economy_model.py 实跑出来的值，中间是本表公式算的值。"
                "两列一致说明公式口径没错；改动参数后中间列会跟着变，左列不变，出现不一致是正常的。", 6)
    header_row(ws, 3, ["项目", "代码实际值", "本表公式值", "差额", "结论"], [30, 14, 14, 12, 16])
    checks = [
        ("练到 Lv.10 单人（金币）", 790, "='开销·角色升级'!D12"),
        ("营火 1→10 金币", 3360, "'开销·营火'!F12"),
        ("营火 1→10 木材", 1680, "'开销·营火'!G12"),
        ("强化 0→10 金币", 380, "'开销·强化'!G13"),
        ("强化 0→10 木材线材料", 818, "'开销·强化'!E13"),
        ("强化 0→10 专属线材料", 1104, "'开销·强化'!F13"),
        ("营火 Lv.10 金币/小时", 240, "'收入·营地'!E13"),
        ("营火 Lv.10 木材/小时", 120, "'收入·营地'!F13"),
        ("营火 Lv.10 专属料/小时", 80, "'收入·营地'!G13"),
    ]
    for i, (name, actual, formula) in enumerate(checks, start=4):
        ws.cell(row=i, column=1, value=name)
        ws.cell(row=i, column=2, value=actual)
        ws.cell(row=i, column=3, value="=" + formula)
        ws.cell(row=i, column=4, value="=C%d-B%d" % (i, i))
        ws.cell(row=i, column=5, value='=IF(ABS(D%d)<0.5,"一致","不一致")' % i)
        for col in range(1, 6):
            body(ws.cell(row=i, column=col), "#,##0.0" if col in (2, 3, 4) else None)
            if col == 1:
                ws.cell(row=i, column=col).alignment = Alignment(horizontal="left", vertical="center")

    # ── 页签顺序 ─────────────────────────────────────────────────────────
    order = ["参数", "节奏", "收入·营地", "收入·远征", "收入·挂机关卡",
             "开销·角色升级", "开销·强化", "开销·营火", "开销·招募与秘银", "天赋",
             "汇总·吃满时间", "校验"]
    wb._sheets = [wb[name] for name in order]

    # 全表都是公式、没有缓存值：让 Excel / WPS 打开时先整体重算一遍，
    # 否则某些阅读器会把公式格子显示成 0。
    wb.calculation.fullCalcOnLoad = True

    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)
    print("saved:", path)


if __name__ == "__main__":
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / ".local/artifacts/经济系统数值总表.xlsx"
    build(target)
