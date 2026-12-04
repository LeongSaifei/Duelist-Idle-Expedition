"""Read the 25-character design, verify budgets and draw its local balance report."""
from __future__ import annotations

from itertools import accumulate
from pathlib import Path
import html
import json
import math
import re

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "docs/gameplay/FIVE_CLASS_DESIGN.md"
OUT = SOURCE.parent / "balance_curves"
TEXT = SOURCE.read_text(encoding="utf-8")
CLASSES = {"战": "战士", "坦": "坦克", "法": "法师", "牧": "牧师", "射": "射手"}
COLORS = ["#9b493e", "#356ba0", "#7752a1", "#297052", "#966214"]
SHADES = ["#3373a0", "#b2592a", "#2b7958", "#894e8b", "#544e45"]
RATE = re.compile(r"(\d+(?:\.\d+)?)→(\d+(?:\.\d+)?)%([AH]?)")
LEVELS = list(range(1, 31))


def tables(text):
    groups = re.findall(r"(?:^\|[^\n]+\n?)+", text, re.M)
    result = []
    for group in groups:
        rows = [[v.strip() for v in row.strip("|").split("|")] for row in group.splitlines()]
        assert len(rows) >= 3 and all(len(r) == len(rows[0]) for r in rows)
        result.append((rows[0], rows[2:]))
    return result


TABLES = tables(TEXT)


def table(header):
    matches = [rows for labels, rows in TABLES if labels[0] == header]
    assert len(matches) == 1, header
    return matches[0]


def nums(s):
    return [int(n.replace(",", "")) for n in re.findall(r"\d[\d,]*", s)]


def numeric_rows(header):
    return {row[0]: [int(x) for x in row[1:]] for row in table(header)}


def rounded(n):
    return math.floor(n + 0.5 + 1e-10)


def cumulative(seq):
    return [0, *accumulate(seq)]


STATS = {
    r[0]: dict(role=CLASSES[r[0][0]], duty=r[1], hp=int(r[2]), atk=int(r[3]),
               armor=int(r[4]), interval=float(r[5]), reach=int(r[6]))
    for h,rows in TABLES if h[:2]==["编号","分工"] for r in rows}
KITS = {r[0]: dict(basic=r[1], tech=r[2], ult=r[3], passive=r[4])
        for h,rows in TABLES if h[:2]==["编号","普攻"] for r in rows}
ARMOR_STEP = {
        r[0]: int(r[2]) for h,rows in TABLES if "每 3 级加甲" in h for r in rows}
XP = [n for r in table("当前等级 L") for n in nums(r[1])]
XP_SUM = cumulative(XP)
SKILL = {row[0]: [int(v) for v in row[1:6]] for row in table("目标阶 k")}
SLOTS = numeric_rows("升到 e")
STARS = [(float(r[3]),float(r[4])) for r in table("星级")]
BLD = {r[0]: nums(r[1].replace("已有","0")) for r in table("建筑")}
QUALITY = list(zip(accumulate(int(r[2]) for r in table("成品")),accumulate(int(r[5]) for r in table("成品"))))
SOURCES = {r[0]:r[1:] for r in table("模块")}
IDLE_G = nums(SOURCES["营地挂机"][0])
IDLE_W = nums(SOURCES["营地挂机"][1])
BOOK = json.loads((ROOT/"data/five_class.json").read_text(encoding="utf-8"))
BREAKS = BOOK["breakthrough"]["gold"]
CLEAR_G = BOOK["income"]["clear"]
MAT = ["金币","铁锭","兽皮","星尘"]


def panel(key, level, star=1, weapon_pct=0, armor_pct=0, armor_add=0):
    row = STATS[key]
    n = level-1
    growth = min(n,9)+1.25*min(max(n-9,0),10)+1.5*max(n-19,0)
    hp = rounded(row["hp"]*(1+0.065*growth))
    atk = rounded(row["atk"]*(1+0.06*growth))
    h, a = STARS[star-1]
    return (rounded(hp*h*(1+armor_pct/100)), rounded(atk*a*(1+weapon_pct/100)),
            row["armor"] + (n//3)*ARMOR_STEP[row["role"]] + armor_add)


def caps(skill, level):
    return sum(level >= cap for cap in SKILL[skill+"所需角色等级"])


def coeff(key, slot, rank, index=0):
    x,y,unit = RATE.findall(KITS[key][slot])[index]
    return float(x) + (float(y)-float(x))*(rank-1)/4, unit


def value(key, slot, level, rank, index=0):
    if not rank:
        return 0
    rate, unit = coeff(key,slot,rank,index)
    hp, atk, _ = panel(key,level)
    return rate*({"A":atk, "H":hp}.get(unit,100))/100


def verify():
    assert len(STATS)==25 and STATS.keys()==KITS.keys()
    assert all([k for k in STATS if k[0]==c]==[c+f"{i:02}" for i in range(1,6)] for c in CLASSES)
    assert [sum(XP[:9]), sum(XP[9:19]), sum(XP[19:])]==[360,1680,4960]
    assert len(XP)==29 and XP_SUM[-1]==7000
    for k,kit in KITS.items():
        assert all(kit.values()) and re.match(r"\d+ 秒；",kit["tech"])
        for slot in ("tech","ult"):
            effects = RATE.findall(kit[slot])
            assert effects and all(0 < float(x) <= float(y) for x,y,_ in effects)
        for lv in LEVELS[1:]:
            assert all(new>=old for new,old in zip(panel(k,lv),panel(k,lv-1)))
    for slot in ["战技","大招"]:
        assert list(accumulate(SKILL[slot+"本次金币"]))==SKILL[slot+"累计金币"]
    assert list(accumulate(SLOTS["本次金币"])) == SLOTS["累计金币"]
    assert IDLE_G == BOOK["income"]["gold"] and IDLE_W == BOOK["income"]["wood"]
    assert BLD == {row[0]: row[1:] for row in BOOK["buildings"].values()}
    assert sum(map(sum,BLD.values())) == 14040
    material = BOOK["materials"]
    for source,targets in material["exchange"].items():
        for target,(paid,received) in targets.items():
            assert received*material["yield_factor"][source]*2 == paid*material["yield_factor"][target]
    assert QUALITY == list(zip(accumulate(BOOK["gear_recipe"]["gold"]),accumulate(BOOK["gear_recipe"]["material"])))
    assert SLOTS["本次金币"] == BOOK["enhance"]["gold"]
    for col,(label,raw) in enumerate([("武器本次铁锭","iron"),("护具本次兽皮","hide"),("饰品本次星尘","dust")],3):
        factor = BOOK["materials"]["recipe_factor"][raw]
        assert SLOTS[label] == [factor*n for n in BOOK["enhance"]["material"]]
        assert [int(row[col]) for row in table("成品")] == [factor*n for n in BOOK["gear_recipe"]["material"]]
    for name,key in [("战技","tech"),("大招","ult")]:
        assert SKILL[name+"本次金币"] == BOOK["skill"][key]["gold"]
        assert SKILL[name+"本次星尘"] == BOOK["skill"][key]["dust"]
    assert all(cost[1]>returned for cost,returned in zip(QUALITY,BOOK["gear_recipe"]["salvage"]))
    assert [round((.8)**3,3), sum(x*y for x,y in zip([10,20,20],CLEAR_G))]==[.512,39000]
    assert 32*20+40==680 and XP_SUM[11]<=640<680<XP_SUM[12]
    assert 2*CLEAR_G[0]+8*IDLE_G[0] - (BOOK["market"]["recruit"]+3*(BREAKS[0]+SKILL["战技本次金币"][1]+SKILL["大招本次金币"][1])) == 480
    assert 8*BOOK["materials"]["gather"][0] - 3*BOOK["breakthrough"]["dust"][0] == 1
    assert 8*IDLE_W[0]==BLD["营火"][1]+BLD["训练场"][0]
    # Columns: gold, wood, iron, hide, dust. Gifts offset the base item, never slot levels.
    def team_budget(copies, skill_rank, steps, buildings, gear, gifts):
        factor = [0,0]+[BOOK["materials"]["recipe_factor"][k] for k in ("iron","hide","dust")]
        bill=[(3+5*(copies-1))*BOOK["market"]["recruit"], sum(buildings), 0, 0, 0]
        for key in ["tech","ult"]:
            bill[0]+=5*sum(BOOK["skill"][key]["gold"][:skill_rank])
            bill[4]+=5*sum(BOOK["skill"][key]["dust"][:skill_rank])
        for field,col in [("gold",0),("dust",4)]:
            bill[col]+=5*sum(BOOK["breakthrough"][field][:steps])
        for slot,q,e in gear:
            bill[0]+=5*(QUALITY[q][0]+sum(BOOK["enhance"]["gold"][:e]))
            bill[slot]+=5*factor[slot]*(QUALITY[q][1]+sum(BOOK["enhance"]["material"][:e]))
        for slot,q in gifts:
            bill[0]-=QUALITY[q][0]
            bill[slot]-=factor[slot]*QUALITY[q][1]
        return bill
    mid=team_budget(3,3,1,BLD["营火"]+BLD["锻造坊"][:2],[(2,1,2),(3,0,2)],[(2,0),(3,0)])
    late=team_budget(9,5,2,BLD["营火"]+BLD["锻造坊"],[(i,2,6) for i in (2,3,4)],[(2,0),(3,0),(2,1),(3,1),(4,2)])
    assert mid == [31200,4200,303,82,65] and late == [238100,6600,1500,1000,983]
    assert (panel("法01",20)[1],panel("坦05",20)[0])==(76,731)
    assert abs(value("牧01","tech",20,3)-88.35)<0.001
    assert abs(2*value("牧02","tech",20,3)-89.04)<0.001
    damage_factor = 100 / 125
    solo = value("法01","ult",20,3)
    mark = value("法01","ult",20,3,1)
    area = value("法02","ult",20,3)
    splash = value("法02","ult",20,3,1)
    assert [round(v*damage_factor,2) for v in [solo,solo+3*mark,area,area+splash,area+2*splash]] == [127.68,228,113.16,198.72,284.28]
    shield = value("坦05","ult",20,3)
    removal = value("射04","tech",20,3)
    hit = value("射04","tech",20,3,1) * damage_factor
    assert round(max(0, hit-max(0,shield-removal)),2) == 32.92
    for target, expected in [("法01",[7,7,7,8]),("坦01",[18,20,22,23])]:
        hits = []
        for level in [1,10,20,30]:
            hp, _, armor = panel(target,level)
            per_shot = .95 * panel("射01",level)[1] * 100 / (100+armor)
            hits.append(math.ceil(hp/per_shot))
        assert hits == expected
    return {"mid":mid,"late":late}


def style():
    names = {font.name for font in font_manager.fontManager.ttflist}
    font = next((n for n in ["Microsoft YaHei","Noto Sans CJK SC","PingFang SC"] if n in names), None)
    if font is None:
        path=ROOT/"assets/fonts/wenkai/LXGWWenKai-Regular.ttf"
        font_manager.fontManager.addfont(path)
        font=font_manager.FontProperties(fname=path).get_name()
    plt.rcParams.update({"font.family":font,"font.size":10,"axes.unicode_minus":False,
                         "axes.spines.top":False,"axes.spines.right":False,
                         "figure.facecolor":"#faf9f4","axes.facecolor":"#faf9f4",
                         "axes.edgecolor":"#b3bfbc","text.color":"#21363b","axes.labelcolor":"#334d50",
                         "legend.frameon":False, "axes.titlelocation":"left"})


def save(fig,name):
    for ax in fig.axes:
        ax.grid(axis="y",alpha=.19)
        ax.set_axisbelow(True)
    fig.savefig(OUT/name,dpi=145,bbox_inches="tight",pad_inches=.22)
    plt.close(fig)


def draw_growth():
    fig,axes=plt.subplots(5,2,figsize=(10,12),layout="constrained")
    for i,(prefix,role) in enumerate(CLASSES.items()):
        for column,field in enumerate(["生命","攻击"]):
            ax=axes[i,column]
            for j in range(5):
                k=prefix+f"{j+1:02}"
                ax.plot(LEVELS,[panel(k,l)[column] for l in LEVELS],label=k,color=SHADES[j],lw=1.8,ls=["-","--","-.",":","-"][j],
                        marker="o" if j==4 else None,markevery=6,ms=2.5)
            ax.set_title(role+" · "+field)
            ax.set_xticks([1,5,10,15,20,25,30])
            if column==0: ax.legend(ncol=5,fontsize=7,loc="upper left",columnspacing=.6,handlelength=1.2)
            if i==4: ax.set_xlabel("角色等级")
    fig.suptitle("25 人裸属性　|　一星、空装备",fontsize=17)
    save(fig,"growth.png")


def draw_costs():
    fig,axs=plt.subplots(2,2,figsize=(10,6.4),layout="constrained")
    for ax,seq,title,label in [(axs[0,0],XP,"下一级需要多少经验","经验"),(axs[0,1],XP_SUM,"升到该级累计经验","经验")]:
        ax.plot(range(1,len(seq)+1),seq,color=COLORS[1],marker=".",ms=3)
        ax.set(xlabel="角色等级",ylabel=label,title=title)
    ax=axs[1,0]
    for i,slot in enumerate(["战技","大招"]):
        ax.step(LEVELS,[sum(SKILL[slot+"本次金币"][:caps(slot,l)]) for l in LEVELS],where="post",label=slot,color=COLORS[i])
    ax.step(LEVELS,[sum(x for node,x in zip([11,21],BREAKS) if l>=node) for l in LEVELS],where="post",label="突破",color=COLORS[3])
    ax.set(xlabel="角色等级",ylabel="累计金币",title="立即购买已解锁的升阶");ax.legend()
    ax=axs[1,1]
    for i,rate in enumerate(IDLE_G):
        ax.plot(range(13),[rate*min(h,8) for h in range(13)],label=["1～2 区","3～6 区","7～10 区"][i],color=COLORS[i])
    ax.set(xlabel="单次离线小时",ylabel="金币",title="营地离线收入 · 8 小时封顶");ax.legend()
    save(fig,"level-costs.png")
    fig,axs=plt.subplots(1,2,figsize=(10,3.8),layout="constrained")
    for name,key,color in [("战技","tech",COLORS[1]),("大招","ult",COLORS[0])]:
        axs[0].step(LEVELS,[sum(BOOK["skill"][key]["dust"][:caps(name,l)]) for l in LEVELS],where="post",label=name,color=color)
    axs[0].step(LEVELS,[sum(v for node,v in zip([11,21],BOOK["breakthrough"]["dust"]) if l>=node) for l in LEVELS],where="post",label="突破",color=COLORS[3])
    axs[0].set(xlabel="角色等级",ylabel="累计星尘",title="每人按可用最高阶培养");axs[0].legend()
    for i,(raw,name) in enumerate([("iron","铁锭"),("hide","兽皮"),("dust","星尘")]):
        rates=[n*BOOK["materials"]["yield_factor"][raw] for n in BOOK["materials"]["gather"]]
        axs[1].plot([1,2,3],rates,marker="o",color=COLORS[i],label=name)
    axs[1].set(xticks=[1,2,3],xticklabels=["区域 1～2","区域 3～6","区域 7～10"],ylabel="每小时采集量",title="同一营地，每次选一种原料");axs[1].legend()
    save(fig,"materials.png")


def draw_skills():
    fig,axs=plt.subplots(2,3,figsize=(11,6),layout="constrained")
    samples=[("战01","主目标直接伤害"),("坦01","给自身的盾"),("法01","主目标伤害 · 无印"),("牧01","第一段单体治疗"),("射02","单发伤害")]
    for ax,(key,effect) in zip(axs.flat,samples):
        for slot,label,color in [("tech","战技",COLORS[1]),("ult","大招",COLORS[0])]:
            ax.plot(range(1,6),[value(key,slot,30,r) for r in range(1,6)],marker="o",label=label,color=color)
        ax.set(xticks=range(1,6),xlabel="技能阶数",ylabel="点",title=f"{key}　{effect}")
        ax.legend()
    axs[1,2].axis("off")
    axs[1,2].text(0,.8,"Lv30 · 一星 · 空装备\n\n伤害为扣甲前数值。\n其余 20 人及多段倍率\n可在逐人计算器查看。",va="top",linespacing=1.65)
    save(fig,"skills.png")


def draw_equipment():
    fig,axs=plt.subplots(2,2,figsize=(10,6.4),layout="constrained")
    for i,(q,cap) in enumerate(zip(["白","蓝","紫"],[2,4,6])):
        e=range(cap+1)
        axs[0,0].plot(e,[[3,5,8][i]+2*j for j in e],marker="o",label=q,color=COLORS[i])
    axs[0,0].set(xlabel="生效强化等级",ylabel="主属性加成（%）",title="武器攻击／护具生命");axs[0,0].legend()
    gold_ax = axs[0,1]
    materials_ax = gold_ax.twinx()
    gold_ax.plot(range(1,7), SLOTS["累计金币"], color=COLORS[0], marker="o", label="金币")
    for label,seq,color in zip(MAT[1:],["武器本次铁锭","护具本次兽皮","饰品本次星尘"],COLORS[1:]):
        materials_ax.plot(range(1,7),list(accumulate(SLOTS[seq])),color=color,marker=".",ls="--",label=label)
    gold_ax.set(xlabel="强化等级",ylabel="累计金币",title="单槽强化工费与原料")
    materials_ax.set_ylabel("累计原料")
    gold_ax.set_ylim(bottom=0)
    materials_ax.set_ylim(bottom=0)
    gold_ax.legend(gold_ax.lines + materials_ax.lines, [line.get_label() for line in gold_ax.lines + materials_ax.lines], fontsize=8)
    for i,(title,price) in enumerate([("全从名单买",BOOK["market"]["recruit"]),("全指定购买",BOOK["market"]["direct"])]):
        axs[1,0].plot([1,2,3],[x*price for x in [1,3,9]],marker="o",label=title,color=COLORS[i])
    axs[1,0].set(xticks=[1,2,3],xlabel="目标星级",ylabel="累计金币",title="从零招到同一人 · 不含刷新");axs[1,0].legend()
    for i,(name,seq) in enumerate(BLD.items()):
        axs[1,1].plot([1,2,3],list(accumulate(seq)),ls=["-","--","-.",":","--"][i],marker=["o","s","^","D","x"][i],ms=4,color=COLORS[i],label=name)
    axs[1,1].set(xticks=[1,2,3],xlabel="建筑等级",ylabel="累计木材",title="五种建筑的累计木材");axs[1,1].legend(fontsize=8,ncol=2)
    save(fig,"other-costs.png")


def draw_scenarios():
    fig,axs=plt.subplots(1,2,figsize=(10,3.6),layout="constrained")
    solo= value("法01","ult",20,3)+3*value("法01","ult",20,3,1)
    for name,vs,col in [("法01 · 三印",[solo/1.25]*3,COLORS[0]),
                        ("法02 · 敌人相邻",[(value("法02","ult",20,3)+i*value("法02","ult",20,3,1))/1.25 for i in range(3)],COLORS[1])]:
        axs[0].plot([1,2,3],vs,marker="o",label=name,color=col)
    axs[0].set(xticks=[1,2,3],xlabel="存活敌人数",ylabel="一次大招实际总伤害",title="Lv20 · 对方 25 护甲");axs[0].legend()
    for key,count,c in [("牧01",1,COLORS[0]),("牧02",2,COLORS[1])]:
        raw=value(key,"tech",20,3)
        axs[1].plot([1,2,3],[min(i,count)*raw for i in range(1,4)],marker="o",label=key,color=c)
    axs[1].set(xticks=[1,2,3],xlabel="受伤队友数（各缺 ≥100 血）",ylabel="一次战技有效治疗",title="Lv20 · III 阶 · 无储量");axs[1].legend()
    save(fig,"idle-reference.png")


def write_browser():
    data = {}
    for key,row in STATS.items():
        data[key] = {**row,**KITS[key], "levels":[panel(key,l) for l in LEVELS],
                     "caps":[[caps(s,l) for s in ["战技","大招"]] for l in LEVELS]}
    payload = {"breakGold":BREAKS, "breakDust":BOOK["breakthrough"]["dust"],
               "techDust":list(accumulate(BOOK["skill"]["tech"]["dust"])), "ultDust":list(accumulate(BOOK["skill"]["ult"]["dust"])), "heroes":data, "xp":XP_SUM, "step":XP, "stars":STARS,
               "techCost":SKILL["战技累计金币"], "ultCost":SKILL["大招累计金币"]}
    characters = json.loads((ROOT / "data/characters.json").read_text(encoding="utf-8"))
    names = {hero["label"]: characters[hero["character_id"]]["name"] for hero in BOOK["heroes"].values()}
    options = "".join(f'<option value="{k}">{html.escape(names[k])}　{html.escape(v["duty"])}</option>' for k,v in STATS.items())
    charts = "".join(f'<section><h2>{title}</h2><img src="{file}" alt="{title}" loading="lazy"></section>'
                     for file,title in [("growth.png","25 人生命与攻击"),("level-costs.png","升级与挂机"),
                                        ("materials.png","星尘消耗与定向采集"),("skills.png","技能升阶"),("other-costs.png","装备、升星与营地"),
                                        ("idle-reference.png","单体、群体与有效治疗")])
    page = r"""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>25 人养成曲线</title><style>
*{box-sizing:border-box}body{background:#faf9f4;color:#20363a;font:16px/1.6 system-ui,"Microsoft YaHei",sans-serif;margin:0}
main{max-width:1040px;margin:auto;padding:24px}h1,h2{line-height:1.2}a{color:#216758}section{padding:15px 0;border-top:1px solid #c5cfca}
label{display:inline-flex;gap:7px;align-items:center;margin:3px 13px 6px 0}select,input{font:inherit;accent-color:#216758}select{max-width:100%}
output,strong{font-variant-numeric:tabular-nums}#stats{font-size:18px;font-weight:650}.note{color:#516665;font-size:14px}img{display:block;max-width:100%;height:auto}
table{border-collapse:collapse;width:100%;font-size:14px;font-variant-numeric:tabular-nums}td,th{padding:5px 8px;text-align:right;border-bottom:1px solid #d8ded9}th:first-child,td:first-child{text-align:left}
.copy{margin:6px 0}.scroll{overflow:auto}svg{display:block;width:100%;max-width:780px;height:auto}summary{cursor:pointer}
</style><main><h1>25 人养成曲线</h1><p><a href="../FIVE_CLASS_DESIGN.md">完整设计</a>　<a href="../IDLE_PROGRESSION_REFERENCES.md">定价与验算</a></p>
<section><label>角色 <select id="hero">OPTIONS</select></label><label>等级 <input type="range" min="1" max="30" value="20" id="lv"><output id="level"></output></label>
<label>星级 <select id="star"><option>1</option><option>2</option><option>3</option></select></label>
<label>武器 <select id="weapon"></select></label><label>护具 <select id="armor"></select></label>
<p id="stats"></p><p id="budget" class="note"></p><div id="kit"></div></section>
<section><h2>该角色逐级变化</h2><label>曲线 <select id="metric"><option>生命</option><option>攻击</option><option>护甲</option><option>普攻面板秒伤</option><option>战技首项</option><option>大招首项</option></select></label>
<svg id="curve" viewBox="0 0 640 208" role="img" aria-label="该角色一至三十级曲线"></svg><p class="note">技能按该等级可购买的最高阶；数值只计算技能中第一项箭头倍率，额外段、目标数和触发条件见角色说明。普攻面板秒伤按单次 100% 攻击计算，实际普攻见上。</p>
<details><summary>展开 1～30 级数值表</summary><div class="scroll"><table><thead><tr><th>等级</th><th>生命</th><th>攻击</th><th>甲</th><th>累计经验</th><th>战技阶</th><th>大招阶</th><th>技能累计金</th><th>突破累计金</th><th>突破与技能累计星尘</th></tr></thead><tbody id="levels"></tbody></table></div></details></section>
<section><h2>固定角色等级，查看技能 I～V 阶</h2><label>技能与倍率 <select id="rankEffect"></select></label><svg id="rankCurve" viewBox="0 0 640 190" role="img" aria-label="所选技能倍率随阶数变化"></svg><p class="note">实心表示当前等级能学到的阶数，空心为预览。每一项按一次命中、一名目标计算，扣甲、额外段数和触发条件见技能说明。</p></section>CHARTS
<script type="application/json" id="values">PAYLOAD</script><script>
const d=JSON.parse(document.getElementById("values").textContent);
const el=id=>document.getElementById(id);
for(const id of ["weapon","armor"]){const box=el(id);box.add(new Option("空槽","-1,0"));["白","蓝","紫"].forEach((name,q)=>{for(let e=0;e<=2+2*q;e++)box.add(new Option(name+" +"+e,q+","+e));});}
function gear(id){const [q,e]=el(id).value.split(",").map(Number);return q<0?[0,0]:[[3,5,8][q]+2*e,2+2*q+e];}
function paint(){
const h=d.heroes[el("hero").value],l=+el("lv").value,i=l-1,s=d.stars[+el("star").value-1],w=gear("weapon"),a=gear("armor");
const rows=h.levels.map(([hp,atk,def],j)=>[Math.round(hp*s[0]*(1+a[0]/100)+1e-9),Math.round(atk*s[1]*(1+w[0]/100)+1e-9),def+a[1],...h.caps[j]]);
const row=rows[i];el("level").textContent=l;
function cost(r){return (d.techCost[r[3]-1]||0)+(d.ultCost[r[4]-1]||0);}
function breaks(n,b=d.breakGold){return (n>10?b[0]:0)+(n>20?b[1]:0);}
function dust(r){return (d.techDust[r[3]-1]||0)+(d.ultDust[r[4]-1]||0);}
el("stats").textContent="生命 "+row[0]+"　攻击 "+row[1]+"　护甲 "+row[2]+"　间隔 "+h.interval.toFixed(2)+" 秒　射程 "+h.reach+" 格";
el("budget").textContent="累计经验 "+d.xp[i]+"　"+(l<30?"下一级 "+d.step[i]+" 经验":"满级")+"　至此突破 "+breaks(l)+" 金、"+breaks(l,d.breakDust)+" 尘　两项技能升至当前上限 "+cost(row)+" 金、"+dust(row)+" 尘";
function part(x,y,unit,rank,r){const rate=+x+(+y-x)*(rank-1)/4;return unit==="A"?rate*r[1]/100:unit==="H"?rate*r[0]/100:rate;}
function amount(n){return String(Math.round(n*100)/100);}
function drawRanks(h,row){
  const box=el("rankEffect"), entries=[];
  for(const [slot,label,cap] of [["tech","战技",row[3]],["ult","大招",row[4]]]){
    for(const [j,m] of [...h[slot].matchAll(/([\d.]+)→([\d.]+)%([AH]?)/g)].entries()){
      entries.push({id:slot+j,label:label+" · 第"+(j+1)+"项 · "+m[0],m,cap});
    }
  }
  if(box.dataset.hero!==el("hero").value){
    box.replaceChildren();
    for(const entry of entries)box.add(new Option(entry.label,entry.id));
    box.dataset.hero=el("hero").value;
  }
  const sel=entries.find(e=>e.id===box.value)||entries[0],m=sel.m;
  const values=[1,2,3,4,5].map(k=>part(m[1],m[2],m[3],k,row));
  const max=Math.max(1,...values)*1.18,x=k=>75+k*127,y=v=>153-122*v/max;
  const points=values.map((v,k)=>x(k)+","+y(v)).join(" ");
  const label=m[3]?"点":"%";
  el("rankCurve").innerHTML='<path d="M50 24V153H610" fill="none" stroke="#9aa9a8"/><polyline points="'+points+'" fill="none" stroke="#236b61" stroke-width="3"/>'+
    values.map((v,k)=>'<circle cx="'+x(k)+'" cy="'+y(v)+'" r="4" fill="'+(k<sel.cap?'#236b61':'#faf9f4')+'" stroke="#236b61"/><text text-anchor="middle" x="'+x(k)+'" y="'+(y(v)-10)+'" font-size="13">'+amount(v)+label+'</text><text text-anchor="middle" x="'+x(k)+'" y="177" font-size="13">'+["I","II","III","IV","V"][k]+'</text>').join("");
}
drawRanks(h,row);
const metric=el("metric").selectedIndex;
const points=rows.map((r,j)=>{if(metric<3)return r[metric];if(metric===3)return r[1]/h.interval;const t=metric===4,rank=t?r[3]:r[4];const m=(t?h.tech:h.ult).match(/([\d.]+)→([\d.]+)%([AH]?)/);return rank?part(m[1],m[2],m[3],rank,r):0;});
const firstEffect=metric>=4?(metric===4?h.tech:h.ult).match(/[\d.]+→[\d.]+%([AH]?)/)[1]:null;
const unit=metric===3?"点/秒":firstEffect===""?"%":"点";const top=Math.max(1,...points)*1.12;
const x=j=>46+j*19.3,y=v=>168-137*v/top;
const lines=points.map((v,j)=>x(j).toFixed(1)+","+y(v).toFixed(1)).join(" ");
el("curve").innerHTML='<path d="M46 25V168H612" fill="none" stroke="#9aa9a8"/><polyline points="'+lines+'" fill="none" stroke="#236b61" stroke-width="3"/><circle r="4.5" cx="'+x(i)+'" cy="'+y(points[i])+'" fill="#a0492e"/><text x="48" y="19">Lv'+l+'　'+amount(points[i])+' '+unit+'</text>'+[1,5,10,15,20,25,30].map(n=>'<text x="'+x(n-1)+'" y="193" font-size="12" text-anchor="middle">'+n+'</text>').join("")+[0,.5,1].map(t=>'<text x="40" y="'+(y(t*top)+4)+'" text-anchor="end" font-size="11">'+Math.round(t*top)+'</text>').join("");
el("kit").replaceChildren();for(const [title,text,rank] of [["普攻",h.basic,1],["战技",h.tech,row[3]],["大招",h.ult,row[4]],["被动",h.passive,l>=11?1:0]]){
const p=document.createElement("p");p.className="copy";const b=document.createElement("strong");b.textContent=title+(rank&&(title==="战技"||title==="大招")?" "+rank+" 阶":"")+"　";p.append(b);p.append(document.createTextNode(!rank?"未解锁 · "+text:text.replace(/([\d.]+)→([\d.]+)%([AH]?)/g,(_,x,y,u)=>amount(part(x,y,u,rank,row))+(u?" 点":"%"))));el("kit").append(p);}
el("levels").innerHTML=rows.map((r,j)=>"<tr>"+[j+1,r[0],r[1],r[2],d.xp[j],r[3],r[4],cost(r),breaks(j+1),dust(r)+breaks(j+1,d.breakDust)].map(v=>"<td>"+v+"</td>").join("")+"</tr>").join("");
}
for(const id of ["hero","lv","star","weapon","armor","metric","rankEffect"])el(id).addEventListener("input",paint);paint();
</script></main></html>"""
    (OUT/"index.html").write_text(page.replace("OPTIONS",options).replace("CHARTS",charts).replace(
        "PAYLOAD",json.dumps(payload,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")),encoding="utf-8")


def main():
    report=verify()
    style()
    OUT.mkdir(exist_ok=True)
    draw_growth()
    draw_costs()
    draw_skills()
    draw_equipment()
    draw_scenarios()
    write_browser()
    print("25 heroes, 50 ranked skills, 750 level rows; budgets", report)


if __name__=="__main__":
    main()
