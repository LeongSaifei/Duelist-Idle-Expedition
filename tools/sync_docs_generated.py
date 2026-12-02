#!/usr/bin/env python3
"""Synchronize code-driven auto-generated Markdown blocks in docs/.

Each managed block is delimited by:
    <!-- GENERATED:BEGIN:<block_id> -->
    ...
    <!-- GENERATED:END:<block_id> -->

Usage:
    python3 tools/sync_docs_generated.py          # Update all managed blocks in place
    python3 tools/sync_docs_generated.py --check  # Fail (exit 1) if any block is stale
"""
from __future__ import annotations

import argparse
import glob
import json
from pathlib import Path
import re
import sys

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import api_doc_extractor as api_docs  # type: ignore

ROOT = Path(__file__).resolve().parents[1]
REGEN_CMD = "python3 tools/sync_docs_generated.py"


def _md_table(headers: list[str], rows: list[list[str]]) -> str:
    def _esc(cell: object) -> str:
        return str(cell).replace("|", r"\|").replace("\n", " ").strip()

    lines = [
        "| " + " | ".join(_esc(h) for h in headers) + " |",
        "| " + " | ".join("---" for _ in headers) + " |",
    ]
    for row in rows:
        lines.append("| " + " | ".join(_esc(c) for c in row) + " |")
    return "\n".join(lines)


def _gd_doc_summary(path: Path) -> str:
    """Extract the first `##` summary line from the top 20 lines of a GDScript file."""
    for line in path.read_text(encoding="utf-8", errors="ignore").splitlines()[:20]:
        s = line.strip()
        if s.startswith("##"):
            text = s.lstrip("#").strip()
            if text:
                return text
    return "—"


def _parse_save_version() -> str:
    sf = ROOT / "scripts/services/save_format.gd"
    if not sf.exists():
        return "?"
    m = re.search(r"CURRENT_VERSION\s*:?=\s*(\d+)", sf.read_text(encoding="utf-8"))
    return f"v{m.group(1)}" if m else "?"


def _parse_project_godot_globals() -> list[tuple[str, str, str]]:
    pg = (ROOT / "project.godot").read_text(encoding="utf-8")
    sec = re.search(r"^\[shader_globals\]\s*\n([\s\S]*?)(?=^\[|\Z)", pg, re.M)
    if not sec:
        return []
    out: list[tuple[str, str, str]] = []
    block_rx = re.compile(r'^([a-zA-Z0-9_]+)=\{\s*\n([\s\S]*?)\n\}', re.M)
    for m in block_rx.finditer(sec.group(1)):
        name = m.group(1)
        body = m.group(2)
        tm = re.search(r'"type"\s*:\s*"([^"]+)"', body)
        vm = re.search(r'"value"\s*:\s*(.+)', body)
        gtype = tm.group(1) if tm else "?"
        gval = vm.group(1).strip().rstrip(",") if vm else "?"
        out.append((name, gtype, gval))
    return out


def _render_qa_gates() -> str:
    sys.path.insert(0, str(ROOT / "tools"))
    import run_qa  # type: ignore

    static_gates = run_qa._static_gates()
    std_runtime = run_qa._runtime_gates(["Godot", "--path", "."], "Godot", False, Path(".local/artifacts/qa"))
    full_runtime = run_qa._runtime_gates(["Godot", "--path", "."], "Godot", True, Path(".local/artifacts/qa"))
    std_names = {g.name for g in std_runtime}

    rows: list[list[str]] = []
    for g in static_gates:
        rows.append([f"`{g.name}`", "静态（`--static` / 默认）", f"`{g.timeout}s`"])
    for g in std_runtime:
        rows.append([f"`{g.name}`", "核心运行（默认）", f"`{g.timeout}s`"])
    for g in full_runtime:
        if g.name not in std_names:
            rows.append([f"`{g.name}`", "全量运行（`--full`）", f"`{g.timeout}s`"])

    note = (
        f"> 以下清单由 `{REGEN_CMD}` 直接读取 `tools/run_qa.py` 生成"
        f"（当前共 **{len(static_gates)}** 项静态门禁、**{len(std_runtime)}** 项默认运行时门禁、"
        f"**{len(full_runtime) - len(std_runtime)}** 项 `--full` 扩展运行时门禁）。\n\n"
    )
    return note + _md_table(["门禁 ID", "执行阶段", "超时上限"], rows)


def _render_repo_facts() -> str:
    def _count(pattern: str) -> int:
        return len(glob.glob(str(ROOT / pattern), recursive=True))

    chars = json.loads((ROOT / "data/characters.json").read_text(encoding="utf-8"))
    char_count = len(chars.get("characters", chars) if isinstance(chars, dict) else chars)
    npcs = json.loads((ROOT / "data/camp_npcs.json").read_text(encoding="utf-8"))
    npc_count = len(npcs.get("neighbors", npcs) if isinstance(npcs, dict) else npcs)
    occasions = json.loads((ROOT / "data/occasions.json").read_text(encoding="utf-8"))
    occ_count = len(occasions.get("occasions", occasions) if isinstance(occasions, dict) else occasions)
    stages = _count("data/expedition/stages/stage_*.json")
    copy_tables = _count("data/copy/**/*.json")
    scripts = _count("scripts/**/*.gd")
    scenes = _count("scenes/**/*.tscn")
    shaders = _count("assets/**/*.gdshader")
    docs = _count("docs/**/*.md")
    shader_globals = len(_parse_project_godot_globals())

    rows = [
        ["存档格式版本", f"`SaveStore.CURRENT_VERSION` = **{ _parse_save_version() }**", "`scripts/services/save_format.gd`"],
        ["运行时脚本 / 场景", f"**{scripts}** 份 `.gd` / **{scenes}** 份 `.tscn`", "`scripts/` · `scenes/`"],
        ["着色器 / 全局参数", f"**{shaders}** 份 `.gdshader` / **{shader_globals}** 个 `[shader_globals]`", "`assets/` · `project.godot`"],
        ["角色 / 邻里 / 节庆", f"**{char_count}** 角色 / **{npc_count}** 邻里 / **{occ_count}** 节庆事件", "`data/characters.json` · `camp_npcs.json` · `occasions.json`"],
        ["远征关卡 / 文案表", f"**{stages}** 关 / **{copy_tables}** 份 JSON 文案表", "`data/expedition/stages/` · `data/copy/`"],
        ["活跃与历史文档", f"**{docs}** 份 Markdown 文档", "`docs/`"],
    ]
    return (
        f"> 以下指标由 `{REGEN_CMD}` 直接扫描源码与数据文件生成，严禁手工修改。\n\n"
        + _md_table(["维度", "当前实测规模", "唯一真相源"], rows)
    )


def _render_service_catalog() -> str:
    rows: list[list[str]] = []
    for folder, label in (("scripts/services", "服务层"), ("scripts/contracts", "契约层")):
        for path in sorted((ROOT / folder).glob("*.gd")):
            rel = path.relative_to(ROOT).as_posix()
            rows.append([label, f"`{rel}`", _gd_doc_summary(path)])
    return (
        f"> 以下目录由 `{REGEN_CMD}` 直接读取各脚本顶部 `##` 文档注释生成。\n\n"
        + _md_table(["分层", "脚本路径", "职责摘要（来自顶部 `##` 注释）"], rows)
    )


def _render_shader_globals() -> str:
    rows = [
        [f"`{name}`", f"`{gtype}`", f"`{gval}`"]
        for name, gtype, gval in _parse_project_godot_globals()
    ]
    return (
        f"> 以下全局着色器参数由 `{REGEN_CMD}` 直接从 `project.godot` `[shader_globals]` 提取。\n\n"
        + _md_table(["参数名", "GLSL 类型", "默认值"], rows)
    )


def _render_action_domains() -> str:
    rows: list[list[str]] = []
    for path in sorted((ROOT / "scripts/models/actions").glob("*_actions.gd")):
        rel = path.relative_to(ROOT).as_posix()
        txt = path.read_text(encoding="utf-8", errors="ignore")
        actions = sorted(set(re.findall(r'registry\.register\([^,]+,\s*"([^"]+)"', txt)))
        if not actions:
            actions = sorted(set(re.findall(r'"([a-z0-9_]+)"\s*:\s*Callable', txt)))
        sample = "、".join(f"`{a}`" for a in actions[:8]) + (" 等" if len(actions) > 8 else "")
        rows.append([f"`{rel}`", _gd_doc_summary(path), f"{len(actions)} 项：{sample}" if actions else "见源码"])
    return (
        f"> 以下业务动作域清单由 `{REGEN_CMD}` 自动扫描 `scripts/models/actions/*_actions.gd` 生成。\n\n"
        + _md_table(["动作模块", "职责摘要", "已注册动作"], rows)
    )


def _render_ui_module_map() -> str:
    domain_labels = {
        "camp": "营地、本阵、历书、邻里与天气",
        "codex": "图鉴与功绩阁",
        "expedition": "远征地图、双队整备、战场与演武沙盘",
        "forge": "锻造坊与近景工位",
        "residence": "居所大厅与角色名册",
        "shared": "界面组合根、设置、窗口、主题与音频",
        "shop_bag": "行囊案几与商铺特写",
    }
    rows: list[list[str]] = []
    views_root = ROOT / "scripts/views"
    for sub in sorted(p for p in views_root.iterdir() if p.is_dir()):
        gd_count = len(list(sub.glob("*.gd")))
        shader_dir = ROOT / "assets" / sub.name
        shaders = sorted(p.relative_to(ROOT).as_posix() for p in shader_dir.rglob("*.gdshader")) if shader_dir.exists() else []
        if sub.name == "shop_bag":
            shaders = sorted(
                p.relative_to(ROOT).as_posix()
                for d in ("assets/bag", "assets/shop")
                if (ROOT / d).exists()
                for p in (ROOT / d).rglob("*.gdshader")
            )
        elif sub.name == "shared":
            shaders = sorted(
                p.relative_to(ROOT).as_posix()
                for d in ("assets/ui/materials", "assets/settings")
                if (ROOT / d).exists()
                for p in (ROOT / d).rglob("*.gdshader")
            )
        elif sub.name == "camp":
            shaders = sorted(
                p.relative_to(ROOT).as_posix()
                for d in ("assets/camp", "assets/almanac")
                if (ROOT / d).exists()
                for p in (ROOT / d).rglob("*.gdshader")
            )
        shader_cell = f"**{len(shaders)}** 份" if shaders else "—"
        rows.append([
            f"`scripts/views/{sub.name}/`",
            domain_labels.get(sub.name, sub.name),
            f"**{gd_count}** 份脚本",
            shader_cell,
        ])
    pages = sorted(p.name for p in (ROOT / "scenes/ui/pages").glob("*.tscn"))
    page_note = f"\n\n现行页面场景（`scenes/ui/pages/`，共 **{len(pages)}** 份）：" + "、".join(f"`{p}`" for p in pages) + "。"
    return (
        f"> 以下界面模块分布由 `{REGEN_CMD}` 直接扫描 `scripts/views/`、`scenes/ui/pages/` 与 `assets/` 生成。\n\n"
        + _md_table(["视图目录", "职责域", "脚本数", "关联着色器"], rows)
        + page_note
    )


def _resolve_terms(text: str, terms: dict[str, str]) -> str:
    return re.sub(r"\[\[term:([^\]]+)\]\]", lambda m: terms.get(m.group(1), m.group(0)), text)


def _render_camp_npcs_roster() -> str:
    sys.path.insert(0, str(ROOT / "tools"))
    import copy_terms  # type: ignore

    terms = copy_terms.read_terms(ROOT)
    data = json.loads((ROOT / "data/camp_npcs.json").read_text(encoding="utf-8"))
    ks_by_npc = {str(k["npc_id"]): k for k in data.get("keepsakes", [])}
    group_names = {
        k.partition("/")[2]: v
        for k, v in terms.items()
        if k.startswith("NPC_GROUP_NAMES/")
    }
    rows: list[list[str]] = []
    for idx, npc in enumerate(data.get("neighbors", []), 1):
        nid = str(npc["id"])
        name = _resolve_terms(str(npc.get("name", nid)), terms)
        title = _resolve_terms(str(npc.get("title", "")), terms)
        group = group_names.get(str(npc.get("group", "")), str(npc.get("group", "")))
        unlock_lv = f"Lv\u2004{int(npc.get('unlock_camp', 1))}"
        facility = _resolve_terms(str(npc.get("facility_label", "")), terms)
        ks = ks_by_npc.get(nid)
        if ks:
            ks_id = str(ks["id"])
            ks_name = _resolve_terms(str(ks.get("name", ks_id)), terms)
            p_txt = _resolve_terms(str(ks.get("passive_text", "")), terms)
            e_txt = _resolve_terms(str(ks.get("equip_text", "")), terms)
            ks_cell = f"**{ks_name}**<!-- term:KEEPSAKES/{ks_id} -->（常驻：{p_txt}；佩带：{e_txt}）"
        else:
            ks_cell = "—"
        rows.append([f"{idx:02d}", f"`{nid}`", f"{name} · {title}", group, unlock_lv, facility, ks_cell])
    note = f"> 以下 {len(rows)} 位邻里与信物总表由 `{REGEN_CMD}` 直接读取 `data/camp_npcs.json` 生成，严禁手工修改。\n\n"
    return note + _md_table(
        ["序号", "NPC ID", "姓名 · 头衔", "派系", "解锁", "常驻建筑", "Lv\u20045 亲赠挚友信物（收录常驻 / 随身佩带）"],
        rows,
    )


def _render_expedition_drops_summary() -> str:
    drops = json.loads((ROOT / "data/expedition/drops.json").read_text(encoding="utf-8"))
    bag = json.loads((ROOT / "data/bag_shop.json").read_text(encoding="utf-8"))
    items = bag.get("items", [])
    spoils_count = sum(1 for it in items if isinstance(it, dict) and it.get("category") == "spoils")
    normal_n = len(drops.get("normal_enemies", {}))
    boss_n = len(drops.get("bosses", {}))
    reg_tbl = drops.get("regional", {})
    reg_regions = reg_tbl.get("regions", reg_tbl) if isinstance(reg_tbl, dict) else {}
    reg_n = len(reg_regions) if isinstance(reg_regions, (dict, list)) else 0
    rows = [
        ["掉落配置版本 / 判定范围", f"Schema v{drops.get('schema_version', '?')} / `{drops.get('roll_scope', '')}`", "`data/expedition/drops.json`"],
        ["普通魔物 / 首领掉落配置", f"**{normal_n}** 种普通魔物 / **{boss_n}** 种首领", "`normal_enemies` · `bosses`"],
        ["区域共享拾遗", f"**{reg_n}** 个区域（每区 3 档）", "`regional`"],
        ["物品目录 / 战利品总数", f"总计 **{len(items)}** 件物品（其中 `spoils` **{spoils_count}** 件）", "`data/bag_shop.json`"],
    ]
    note = f"> 以下实时规模由 `{REGEN_CMD}` 直接读取 `data/expedition/drops.json` 与 `data/bag_shop.json` 生成。\n\n"
    return note + _md_table(["维度", "当前实测配置", "数据来源"], rows)


def _render_test_coverage_matrix() -> str:
    """Render live functional-domain <-> automated test coverage matrix."""
    import run_qa  # type: ignore

    std_runtime = run_qa._runtime_gates(["Godot", "--path", "."], "Godot", False, Path(".local/artifacts/qa"))
    full_runtime = run_qa._runtime_gates(["Godot", "--path", "."], "Godot", True, Path(".local/artifacts/qa"))
    std_names = {g.name for g in std_runtime}
    default_qa_part = "\n".join(" ".join(str(x) for x in g.command) + " " + g.name for g in std_runtime)
    full_qa_part = "\n".join(
        " ".join(str(x) for x in g.command) + " " + g.name for g in full_runtime if g.name not in std_names
    )
    runner_text = (ROOT / "tests/test_runner.gd").read_text(encoding="utf-8")
    battle_text = (
        (ROOT / "tools/check_battle_integration.py").read_text(encoding="utf-8")
        if (ROOT / "tools/check_battle_integration.py").is_file()
        else ""
    )
    reg_raw = json.loads((ROOT / "tests/test_registry.json").read_text(encoding="utf-8"))
    native_set = set(str(x) for x in reg_raw.get("native", []))
    bench_set = set(str(x) for x in reg_raw.get("manual_bench", []))

    def _gd_channel(rel: str) -> str:
        sub = rel.removeprefix("tests/")
        stem = Path(rel).stem
        if rel in native_set:
            return "原生桌面（`--native`）"
        if rel in bench_set:
            return "手工基准（`manual_bench`）"
        if sub in default_qa_part or stem in default_qa_part:
            return "默认回归（`run_qa`）"
        if sub in full_qa_part or stem in full_qa_part:
            return "全量运行（`--full`）"
        if sub in runner_text or stem in runner_text:
            return "`test_runner`（`--full`）"
        if sub in battle_text or stem in battle_text:
            return "`battle_integration`（`--full`）"
        return "独立入口"

    domain_specs: list[tuple[str, str, str]] = [
        ("核心服务、编译与性能", "tests/architecture/", "全脚本静态编译、AppServices/SaveStore v5–v16 迁移与损坏档、性能预算"),
        ("玩法模型与成长经济", "tests/gameplay/,tests/models/", "本阵、招贤、锻造坊、行囊/商铺、采集、战利品掉落与功能补给"),
        ("综合回归主控与基建（5,404+ 断言）", "tests/test_runner.gd,tests/test_framework.gd", "断言基建与经济、养成、编队、图鉴、功绩阁、邻里、排版与布局端到端串联回归"),
        ("营地与邻里界面", "tests/ui/camp/", "本阵大厅、桌面营地条、36 邻里互动、历书与天气表现"),
        ("远征与编队界面", "tests/ui/expedition/", "双队远征、编队拖放、备战成长面板、角色预览与地标"),
        ("商铺、行囊、锻造与图鉴界面", "tests/ui/shop_codex/", "行囊、商铺、锻造坊、图鉴分卷、功绩阁排版与徽章像素验收"),
        ("共享 UI 架构、排版、图标与设置", "tests/ui/shared/", "1120 × 700 几何不变量、字库覆盖、混排、图标动效、设置页与主题"),
        ("战斗核心与 PVE 关卡", "tests/battle_core/,tests/pve/", "点圆碰撞、地形导航、预计算缓冲、技能数值与关卡集成"),
        ("战斗表现与地图主题", "tests/battle_art/", "镜头追踪、受击特效、抛射物、地图岛屿、桥梁落脚与 30 套主题"),
        ("角色精灵与背景资产", "tests/sprites/,tests/backgrounds/", "高清角色帧、动作样式、行走周期、背景图层与动态动画"),
    ]

    gd_tests = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "tests").rglob("test_*.gd"))
    rows: list[list[str]] = []
    counted_gd: set[str] = set()
    for label, prefixes, scope in domain_specs:
        pref_list = [p.strip() for p in prefixes.split(",")]
        matched = [
            rel
            for rel in gd_tests
            if any((rel == p if p.endswith(".gd") else rel.startswith(p)) for p in pref_list)
        ]
        counted_gd.update(matched)
        channels = sorted({_gd_channel(rel) for rel in matched})
        rows.append(
            [
                label,
                f"`{prefixes.replace(',', '` · `')}`",
                str(len(matched)),
                " / ".join(channels) if channels else "—",
                scope,
            ]
        )

    py_tests = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "tools").rglob("test_*.py"))
    agents_dir = ROOT / ".agents"
    if agents_dir.is_dir():
        py_tests.extend(sorted(p.relative_to(ROOT).as_posix() for p in agents_dir.rglob("test_*.py")))
    rows.append(
        [
            "静态门禁、文档与内容编辑器（Python）",
            "`tools/**/test_*.py` · `.agents/**/test_*.py`",
            str(len(py_tests)),
            "静态门禁（`--static` / CI）",
            "QA 契约、工程红线、棘轮单调性、文档健康、术语、图标、精灵与编辑器",
        ]
    )

    note = (
        f"> 以下实时覆盖矩阵由 `{REGEN_CMD}` 直接扫描 `tests/`、`tools/`、`tools/run_qa.py` 与 `tests/test_registry.json` 生成"
        f"（共 **{len(gd_tests)}** 份 GDScript 测试、**{len(py_tests)}** 份 Python 测试，其中 **{len(native_set)}** 份原生桌面测试、**{len(bench_set)}** 份手工基准，`check_test_wiring.py` 强制 0 孤儿）；严禁手工修改生成区。\n\n"
    )
    main_table = _md_table(["功能域", "测试路径", "文件数", "自动执行通道", "核心验证范围"], rows)

    reg_rows: list[list[str]] = []
    for rel in sorted(native_set):
        reg_rows.append(["原生桌面（`native`）", f"`{rel}`", "需真实窗口 / 音频上下文，由 `run_qa.py --full --native` 或本机桌面运行"])
    for rel in sorted(bench_set):
        reg_rows.append(["手工基准（`manual_bench`）", f"`{rel}`", "性能基准或桌面冒烟入口，按需手工执行"])
    reg_section = "\n\n### 非无头原生与基准测试登记表（`tests/test_registry.json`）\n\n" + _md_table(
        ["类别", "测试脚本", "运行条件"], reg_rows
    )
    return note + main_table + reg_section


def _md_title_and_blurb(path: Path) -> tuple[str, str]:
    """Extract first H1 title and a compact one-line summary from a Markdown doc."""
    lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
    title = path.stem
    blurb = ""
    seen_title = False
    for line in lines[:30]:
        s = line.strip()
        if not s or s.startswith(("<!--", "---", "|", "```", "[")):
            continue
        if s.startswith("# ") and not seen_title:
            title = s[2:].strip()
            seen_title = True
            continue
        if seen_title and not s.startswith("#"):
            clean = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
            clean = clean.lstrip("> ").strip()
            if clean:
                blurb = clean[:96].rstrip("，、； ") + ("…" if len(clean) > 96 else "")
                break
    return title, blurb


def _render_llms_index() -> str:
    """Render a compact, zero-drift llms.txt navigation map for AI agents."""
    sections: list[tuple[str, list[str]]] = [
        (
            "Core Constitution & Workflows",
            [
                "AGENTS.md",
                "CONTRIBUTING.md",
                "docs/README.md",
                "docs/INTERFACES.md",
                "docs/GLOSSARY.md",
                "docs/ASSET_ORGANIZATION.md",
                "docs/doc_map.json",
            ],
        ),
        (
            "Auto-Generated API Reference (Zero-Drift)",
            sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "docs/api").glob("*.md")),
        ),
        (
            "Development, Coding Style & Testing",
            sorted(
                p.relative_to(ROOT).as_posix()
                for p in (ROOT / "docs/development").glob("*.md")
                if "status=historical" not in p.read_text(encoding="utf-8", errors="ignore").splitlines()[0]
            ),
        ),
        (
            "Gameplay & Battle Specs",
            sorted(
                p.relative_to(ROOT).as_posix()
                for folder in ("docs/gameplay", "docs/battle")
                for p in (ROOT / folder).glob("*.md")
                if p.name != "README.md"
            ),
        ),
        (
            "UI & Visual Specs",
            sorted(
                p.relative_to(ROOT).as_posix()
                for p in (ROOT / "docs/UI").glob("*.md")
                if p.name != "README.md"
            ),
        ),
        (
            "Project Skills (.agents/skills/)",
            sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / ".agents/skills").glob("*/SKILL.md")),
        ),
    ]

    out: list[str] = [
        f"> Auto-generated by `{REGEN_CMD}`. Read this ~90-line map first, then use `python3 tools/doc_context.py <path-or-keyword>` for 1-step targeted retrieval instead of scanning `docs/`.",
        "",
    ]
    for heading, rels in sections:
        out.append(f"## {heading}")
        for rel in rels:
            p = ROOT / rel
            if not p.is_file():
                continue
            if rel.endswith(".json"):
                out.append(f"- `{rel}`: Code/data glob -> authoritative docs mapping (`check_docs_health.py --changed`).")
            elif rel.endswith("SKILL.md"):
                txt = p.read_text(encoding="utf-8", errors="ignore")
                dm = re.search(r"^description:\s*(.+)$", txt, re.M)
                desc = dm.group(1).strip() if dm else p.parent.name
                out.append(f"- `{rel}`: {desc}")
            else:
                title, blurb = _md_title_and_blurb(p)
                if blurb:
                    out.append(f"- `{rel}` — **{title}**: {blurb}")
                else:
                    out.append(f"- `{rel}` — **{title}**")
        out.append("")
    return "\n".join(out).rstrip()


def _render_agent_guardrails() -> str:
    """Single-source machine-enforced red lines synced across CLAUDE.md, Cursor, and Copilot."""
    return "\n".join(
        [
            "1. **Zero Autoloads & 6-Layer DAG**: never add `[autoload]` entries in `project.godot`; access services via `AppServices.of(self)`. Enforce strict one-way dependencies (`battle_core`/`services`/`models`/`contracts` never depend on `views`/`controllers`; `views` never preload `scripts/models/` directly — route read-only catalog reads through `GameCatalogView` / `scripts/contracts/`).",
            "2. **Never Tamper with Gates or Ratchets**: never bypass hooks (`--no-verify` / `-n`), weaken `tools/check_*.py`, or raise ceilings in `tools/standards_ratchet.json` (`--allow-increase` is human-only). Keep `views_hardcoded_cjk_max = 0`, `scripts_untyped_params_max = 0`, `scripts_untyped_return_max = 0`, and zero unused variables.",
            "3. **Paired `.gd.uid` & Zero Duplicate/Orphan UIDs**: every new or moved `.gd` / `.gdshader` under `scripts/`, `tests/`, `addons/`, `tools/`, or `assets/` must run `Godot --headless --path . --import` and commit its sibling `.uid`.",
            "4. **Copy, Typography, Data & Docs SSOT**: set player-facing text via `UI.set_copy()`, `UI.Typography`, `Glossary`, `CopyFormat`, and `data/copy/*.json` (2-space LF JSON checked by `tools/format_data_json.py --check`). Sync code-driven doc blocks with `python3 tools/sync_docs_generated.py`, validate `python3 tools/check_docs_health.py --check-generated` and `python3 tools/check_glossary.py --docs`, and rebuild font subsets via `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime` if `test_font_coverage` reports missing glyphs.",
            "5. **Isolated QA & Receipt Before Delivery**: always verify with isolated saves via `python3 tools/run_qa.py` (or `--changed` during inner-loop iteration, `--full` before merge) and attach the generated `receipt.md` summary for the current `HEAD`. Never touch real player saves.",
        ]
    )


BLOCKS: dict[str, tuple[str, object]] = {
    "qa_gates": ("docs/development/testing.md", _render_qa_gates),
    "repo_facts": ("docs/development/project-structure.md", _render_repo_facts),
    "service_catalog": ("docs/development/project-structure.md", _render_service_catalog),
    "shader_globals": ("docs/INTERFACES.md", _render_shader_globals),
    "action_domains": ("docs/INTERFACES.md", _render_action_domains),
    "ui_module_map": ("docs/UI/README.md", _render_ui_module_map),
    "camp_npcs_roster": ("docs/gameplay/CAMP_NPCS.md", _render_camp_npcs_roster),
    "expedition_drops_summary": ("docs/gameplay/EXPEDITION_DROPS.md", _render_expedition_drops_summary),
    "agent_guardrails_claude": ("CLAUDE.md", _render_agent_guardrails),
    "agent_guardrails_cursor": (".cursor/rules/project-standards.mdc", _render_agent_guardrails),
    "agent_guardrails_copilot": (".github/copilot-instructions.md", _render_agent_guardrails),
    "api_overview": ("docs/api/README.md", api_docs.render_api_overview),
    "api_services": ("docs/api/services.md", api_docs.render_services_api),
    "api_contracts": ("docs/api/contracts.md", api_docs.render_contracts_api),
    "api_actions": ("docs/api/actions.md", api_docs.render_actions_api),
    "api_ui_primitives": ("docs/api/ui-primitives.md", api_docs.render_ui_primitives_api),
    "api_content_editor_http": ("docs/api/content-editor-http.md", api_docs.render_content_editor_http_api),
    "test_coverage_matrix": ("docs/development/test-matrix.md", _render_test_coverage_matrix),
    "llms_index": ("llms.txt", _render_llms_index),
}


def sync_all(check_only: bool = False) -> list[str]:
    """Update or check all generated blocks. Returns list of stale/missing issues."""
    issues: list[str] = []
    by_file: dict[str, list[tuple[str, object]]] = {}
    for block_id, (rel_path, fn) in BLOCKS.items():
        by_file.setdefault(rel_path, []).append((block_id, fn))

    for rel_path, entries in by_file.items():
        file_path = ROOT / rel_path
        if not file_path.exists():
            issues.append(f"{rel_path}: target document missing")
            continue
        original = file_path.read_text(encoding="utf-8")
        updated = original
        for block_id, fn in entries:
            begin = f"<!-- GENERATED:BEGIN:{block_id} -->"
            end = f"<!-- GENERATED:END:{block_id} -->"
            pattern = re.compile(re.escape(begin) + r"[\s\S]*?" + re.escape(end))
            if not pattern.search(updated):
                issues.append(f"{rel_path}: missing markers for generated block '{block_id}'")
                continue
            rendered = fn()
            replacement = f"{begin}\n{rendered}\n{end}"
            updated = pattern.sub(lambda _m: replacement, updated, count=1)
        if updated != original:
            if check_only:
                issues.append(f"{rel_path}: generated block(s) out of date — run `{REGEN_CMD}`")
            else:
                file_path.write_text(updated, encoding="utf-8")
                print(f"UPDATED: {rel_path}")
    return issues


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Sync or check auto-generated doc blocks.")
    parser.add_argument("--check", action="store_true", help="Fail if any generated block is stale.")
    args = parser.parse_args(argv)
    issues = sync_all(check_only=args.check)
    if issues:
        for item in issues:
            print(f"DOC SYNC ERROR: {item}", file=sys.stderr)
        return 1
    if args.check:
        print(f"DOC GENERATED BLOCKS OK: {len(BLOCKS)} blocks in sync.")
    else:
        print(f"DOC GENERATED BLOCKS SYNCED: {len(BLOCKS)} blocks up to date.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
