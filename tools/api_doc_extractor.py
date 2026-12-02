#!/usr/bin/env python3
"""Zero-dependency GDScript & HTTP API documentation extractor.

Parses public GDScript symbols (class_name, extends, signal, public func/static func,
and preceding `##` doc comments), ActionRegistry domain registrations, and
tools/content_editor/server.py HTTP endpoints into clean Markdown tables for
tools/sync_docs_generated.py.
"""
from __future__ import annotations

import ast
from dataclasses import dataclass, field
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
REGEN_CMD = "python3 tools/sync_docs_generated.py"

UI_PRIMITIVE_FILES: tuple[str, ...] = (
    "scripts/views/shared/widgets/ui_theme.gd",
    "scripts/views/shared/icons/ui_icons.gd",
    "scripts/views/shared/rendering/ui_motion.gd",
    "scripts/views/shared/rendering/tween_slots.gd",
    "scripts/views/shared/widgets/typography.gd",
)

CLASS_RE = re.compile(r"^\s*class_name\s+([A-Za-z_][A-Za-z0-9_]*)")
EXTENDS_RE = re.compile(r"^\s*extends\s+(.+)$")
SIGNAL_RE = re.compile(r"^\s*signal\s+([A-Za-z_][A-Za-z0-9_]*(?:\([^)]*\))?)")
FUNC_START_RE = re.compile(r"^\s*(static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(")
DOMAIN_RE = re.compile(r'const\s+DOMAIN\s*:?=\s*&"([^"]+)"')
ACTION_STR_RE = re.compile(r'"([a-z0-9_]+)"')

HTTP_ROUTE_NOTES: dict[tuple[str, str], tuple[str, str]] = {
    ("GET", "/api/catalog"): ("`?module=<name>`（可选）", "返回指定模块或全量可编辑目录记录、修订版本与工作区路径"),
    ("GET", "/api/ai-tasks"): ("无", "返回待处理的「交给 AI 完善」任务书列表"),
    ("GET", "/icon-image/<id>"): ("路径参数 `id`", "返回已登记图标的原始 SVG/PNG 预览字节"),
    ("GET", "/resource-icon/<id>"): ("路径参数 `id`", "返回资源图标（`resources/<id>`）的原始预览字节"),
    ("POST", "/api/editor-session"): ("`{id, active}`", "上报编辑器浏览器标签页心跳/关闭状态，用于空闲自动退出"),
    ("POST", "/api/ai-save"): ("任务书保存载荷", "保存并更新 AI 待补全任务草稿"),
    ("POST", "/api/actor-clip"): ("`{key, action}`", "导出指定角色动作预览帧片段"),
    ("POST", "/api/references"): ("`{module, key}`", "查询指定记录在全仓配置与文案中的反向引用列表"),
    ("POST", "/api/stage-art"): ("关卡编辑载荷 `{key, ...}`", "调用无头 Godot 渲染并返回 Base64 PNG 关卡预览图"),
    ("POST", "/api/verify"): ("`{module, key, ...}`", "按模块分派执行发布前校验（文案/人物/关卡/无头物品验证）"),
    ("POST", "/api/preview"): ("编辑提交载荷", "执行发布校验与差异预演，返回 `{diff, files}` 不落盘"),
    ("POST", "/api/save"): ("编辑提交载荷", "通过发布校验与并发修订检查后原子写入磁盘（冲突返回 409）"),
}


@dataclass
class MethodDoc:
    name: str
    signature: str
    is_static: bool
    doc: str = ""


@dataclass
class SignalDoc:
    signature: str
    doc: str = ""


@dataclass
class ScriptApiDoc:
    rel_path: str
    class_name: str
    extends: str
    summary: str
    signals: list[SignalDoc] = field(default_factory=list)
    methods: list[MethodDoc] = field(default_factory=list)


def _clean_cell(text: str) -> str:
    clean = " ".join(text.strip().split())
    clean = clean.replace("|", "\\|")
    # Avoid introducing retired/legacy Lv.N prose inside generated markdown
    clean = re.sub(r"\bLv\.(\d)", "Lv\u2004\\1", clean)
    return clean


def _collect_header_doc(lines: list[str]) -> str:
    parts: list[str] = []
    for line in lines[:24]:
        s = line.strip()
        if s.startswith("##"):
            text = s.lstrip("#").strip()
            if text:
                parts.append(text)
            elif parts:
                break
        elif parts and not s.startswith(("@tool", "class_name", "extends")):
            break
    return _clean_cell(" ".join(parts[:6])) if parts else "—"


def _extract_multiline_signature(lines: list[str], start_idx: int) -> str:
    """Join a GDScript func signature (supporting multiline params) up to the trailing ':'."""
    buf: list[str] = []
    depth = 0
    for idx in range(start_idx, min(len(lines), start_idx + 12)):
        raw = lines[idx].split("#", 1)[0].strip()
        if not raw:
            continue
        buf.append(raw)
        depth += raw.count("(") - raw.count(")")
        if depth <= 0 and raw.endswith(":"):
            break
    sig = " ".join(buf).rstrip(":").strip()
    sig = re.sub(r"\s*,\s*", ", ", sig)
    sig = re.sub(r"\(\s+", "(", sig)
    sig = re.sub(r"\s+\)", ")", sig)
    return sig


def parse_gdscript_api(path: Path, root: Path = ROOT) -> ScriptApiDoc:
    rel = path.relative_to(root).as_posix()
    lines = path.read_text(encoding="utf-8").splitlines()
    cname = ""
    extends = "RefCounted"
    for line in lines[:12]:
        if not cname:
            mc = CLASS_RE.match(line)
            if mc:
                cname = mc.group(1)
        me = EXTENDS_RE.match(line)
        if me:
            extends = me.group(1).strip().strip('"')
    summary = _collect_header_doc(lines)
    signals: list[SignalDoc] = []
    methods: list[MethodDoc] = []

    pending_doc: list[str] = []
    in_top_header = True
    for idx, line in enumerate(lines):
        stripped = line.strip()
        # Skip inner classes (indented definitions)
        if line.startswith(("\t", " ")):
            continue
        if stripped.startswith("##"):
            if not in_top_header:
                txt = stripped.lstrip("#").strip()
                if txt:
                    pending_doc.append(txt)
            continue
        if stripped == "" or stripped.startswith("#"):
            if stripped == "":
                in_top_header = False
                pending_doc.clear()
            continue
        if stripped.startswith(("@tool", "class_name", "extends")):
            continue
        in_top_header = False

        ms = SIGNAL_RE.match(line)
        if ms:
            signals.append(SignalDoc(signature=ms.group(1), doc=_clean_cell(" ".join(pending_doc))))
            pending_doc.clear()
            continue

        mf = FUNC_START_RE.match(line)
        if mf:
            is_static = bool(mf.group(1))
            fname = mf.group(2)
            if not fname.startswith("_"):
                sig = _extract_multiline_signature(lines, idx)
                methods.append(
                    MethodDoc(
                        name=fname,
                        signature=sig,
                        is_static=is_static,
                        doc=_clean_cell(" ".join(pending_doc)),
                    )
                )
            pending_doc.clear()
            continue

        pending_doc.clear()

    return ScriptApiDoc(
        rel_path=rel,
        class_name=cname or path.stem,
        extends=extends,
        summary=summary,
        signals=signals,
        methods=methods,
    )


def _render_script_section(api: ScriptApiDoc) -> list[str]:
    title = f"`{api.class_name}` (`{api.rel_path}`)" if api.class_name != Path(api.rel_path).stem else f"`{api.rel_path}`"
    out = [f"### {title}", ""]
    out.append(f"- **基类**: `{api.extends}` · **职责**: {api.summary}")
    if api.signals:
        sig_items = ", ".join(f"`{s.signature}`" for s in api.signals)
        out.append(f"- **信号**: {sig_items}")
    out.append("")
    if api.methods:
        out.extend(["| 公开方法签名 | 说明 |", "| --- | --- |"])
        for m in api.methods:
            doc = m.doc or "—"
            out.append(f"| `{_clean_cell(m.signature)}` | {doc} |")
        out.append("")
    else:
        out.append("_无公开顶层方法（常量/结构定义见源码）。_\n")
    return out


def render_gd_api_group(files: list[Path], *, root: Path = ROOT, intro: str) -> str:
    apis = [parse_gdscript_api(p, root) for p in files if p.is_file()]
    total_methods = sum(len(a.methods) for a in apis)
    total_signals = sum(len(a.signals) for a in apis)
    lines = [
        f"> 以下接口文档由 `{REGEN_CMD}` 直接解析源码强类型签名与 `##` 注释生成（共 **{len(apis)}** 份模块、**{total_signals}** 个信号、**{total_methods}** 个公开方法）；严禁手工修改生成区。",
        "",
        intro,
        "",
    ]
    for api in apis:
        lines.extend(_render_script_section(api))
    return "\n".join(lines).rstrip()


def render_services_api(root: Path = ROOT) -> str:
    files = sorted((root / "scripts/services").glob("*.gd"))
    val_count = len(list((root / "scripts/services/save_validation").glob("*.gd")))
    mig_count = len(list((root / "scripts/services/save_migrations").glob("*.gd")))
    intro = (
        f"跨系统基础设施均通过 `AppServices.of(self)` 获取，严禁 Autoload。"
        f"持久化细分校验器（`scripts/services/save_validation/`，{val_count} 份）与版本迁移链（`scripts/services/save_migrations/`，{mig_count} 份）由 `SaveStore` / `SaveSchema` 统一调度。"
    )
    return render_gd_api_group(files, root=root, intro=intro)


def render_contracts_api(root: Path = ROOT) -> str:
    files = sorted((root / "scripts/contracts").rglob("*.gd"))
    intro = "跨层契约、强类型值对象（`scripts/contracts/types/`）与视图只读目录门面（`GameCatalogView`、`CampNpcCatalogView`）。视图层查询静态配置必须走本目录，禁止直接 `preload` `scripts/models/`。"
    return render_gd_api_group(files, root=root, intro=intro)


def render_ui_primitives_api(root: Path = ROOT) -> str:
    files = [root / rel for rel in UI_PRIMITIVE_FILES]
    intro = "界面开发统一复用以下 5 个稳定共享门面，禁止散落 `StyleBoxFlat.new()`、裸 `create_tween()`、直接 `preload` 字体或直接给 `.text` 赋值。"
    return render_gd_api_group(files, root=root, intro=intro)


def render_actions_api(root: Path = ROOT) -> str:
    action_files = sorted((root / "scripts/models/actions").glob("*_actions.gd"))
    summary_rows: list[list[str]] = []
    detail_lines: list[str] = []
    total_actions = 0

    for af in action_files:
        rel = af.relative_to(root).as_posix()
        txt = af.read_text(encoding="utf-8")
        api = parse_gdscript_api(af, root)
        dm = DOMAIN_RE.search(txt)
        domain = dm.group(1) if dm else af.stem.removesuffix("_actions")
        actions: list[str] = []
        m_arr = re.search(r"const\s+ACTIONS\s*:\s*Array\[String\]\s*=\s*\[(.*?)\]", txt, re.S)
        if m_arr:
            actions = ACTION_STR_RE.findall(m_arr.group(1))
        total_actions += len(actions)
        summary_rows.append([f"`{domain}`", f"`{api.class_name}`", f"`{rel}`", str(len(actions)), api.summary])
        detail_lines.append(f"### 域 `{domain}` · `{api.class_name}`")
        detail_lines.append("")
        detail_lines.append(f"- **源码**: `{rel}` · **说明**: {api.summary}")
        detail_lines.append(f"- **注册动作（{len(actions)}）**: " + ", ".join(f"`{a}`" for a in actions))
        detail_lines.append("")

    lines = [
        f"> 以下动作清单由 `{REGEN_CMD}` 直接扫描 `scripts/models/actions/*_actions.gd` 生成（共 **{len(action_files)}** 个业务域、**{total_actions}** 个已注册动作）；严禁手工修改生成区。",
        "",
        "所有玩家管理操作统一经控制器调用 `GameModel.availability(action, id)`（预检报价）与 `GameModel.execute(action, id)`（执行并向 `AppEventBus.action_executed` 发事件）。",
        "",
        "| 业务域 | 处理器类 | 源码路径 | 动作数 | 职责摘要 |",
        "| --- | --- | --- | ---: | --- |",
    ]
    for row in summary_rows:
        lines.append("| " + " | ".join(row) + " |")
    lines.append("")
    lines.extend(detail_lines)
    return "\n".join(lines).rstrip()


def _extract_server_routes(server_path: Path) -> list[tuple[str, str]]:
    """Extract (METHOD, route) pairs from tools/content_editor/server.py AST."""
    tree = ast.parse(server_path.read_text(encoding="utf-8"), filename=str(server_path))
    routes: list[tuple[str, str]] = []
    seen: set[tuple[str, str]] = set()

    def add(method: str, route: str) -> None:
        key = (method, route)
        if key not in seen:
            seen.add(key)
            routes.append(key)

    for node in ast.walk(tree):
        if not isinstance(node, ast.FunctionDef) or node.name not in ("do_GET", "do_POST"):
            continue
        method = "GET" if node.name == "do_GET" else "POST"
        for sub in ast.walk(node):
            if isinstance(sub, ast.Compare):
                for comp in sub.comparators:
                    if isinstance(comp, ast.Constant) and isinstance(comp.value, str) and comp.value.startswith("/api/"):
                        add(method, comp.value)
                    elif isinstance(comp, ast.Tuple):
                        for elt in comp.elts:
                            if isinstance(elt, ast.Constant) and isinstance(elt.value, str) and elt.value.startswith("/api/"):
                                add(method, elt.value)
            elif isinstance(sub, ast.Call) and isinstance(sub.func, ast.Attribute) and sub.func.attr == "startswith":
                for arg in sub.args:
                    if isinstance(arg, ast.Tuple):
                        for elt in arg.elts:
                            if isinstance(elt, ast.Constant) and isinstance(elt.value, str) and elt.value.startswith("/"):
                                add(method, elt.value + "<id>")
    return routes


def render_content_editor_http_api(root: Path = ROOT) -> str:
    server_path = root / "tools/content_editor/server.py"
    routes = _extract_server_routes(server_path)
    lines = [
        f"> 以下 HTTP 接口清单由 `{REGEN_CMD}` 直接解析 `tools/content_editor/server.py` AST 生成（共 **{len(routes)}** 条路由）；严禁手工修改生成区。",
        "",
        "### 访问安全与通用响应约定",
        "",
        "- **本地绑定**：仅接受 `Host: 127.0.0.1:<port>` 或 `localhost:<port>`（非本地返回 `403`）。",
        "- **POST 校验头**：所有 `POST` 接口必须携带同源 `Origin`、自定义头 `X-Content-Editor: 1`、`Content-Type: application/json`，且请求体 `0 < Content-Length <= 100000`。",
        "- **通用状态码**：`200` 成功、`403` 来源/请求头非法、`404` 未知地址或图标、`409` 磁盘修订冲突（保留草稿不覆写）、`422` 校验失败或参数非法。",
        "",
        "### 路由清单",
        "",
        "| Method | Endpoint | 请求参数 / 载荷 | 行为与响应 |",
        "| --- | --- | --- | --- |",
    ]
    for method, route in routes:
        req_desc, resp_desc = HTTP_ROUTE_NOTES.get((method, route), ("JSON 载荷", "详见 `tools/content_editor/server.py`"))
        lines.append(f"| `{method}` | `{route}` | {req_desc} | {resp_desc} |")
    return "\n".join(lines)


def render_api_overview(root: Path = ROOT) -> str:
    svc_files = sorted((root / "scripts/services").glob("*.gd"))
    con_files = sorted((root / "scripts/contracts").rglob("*.gd"))
    act_files = sorted((root / "scripts/models/actions").glob("*_actions.gd"))
    ui_files = [root / rel for rel in UI_PRIMITIVE_FILES]
    routes = _extract_server_routes(root / "tools/content_editor/server.py")

    svc_m = sum(len(parse_gdscript_api(p, root).methods) for p in svc_files)
    con_m = sum(len(parse_gdscript_api(p, root).methods) for p in con_files)
    ui_m = sum(len(parse_gdscript_api(p, root).methods) for p in ui_files)
    act_count = 0
    for af in act_files:
        m = re.search(r"const\s+ACTIONS\s*:\s*Array\[String\]\s*=\s*\[(.*?)\]", af.read_text(encoding="utf-8"), re.S)
        if m:
            act_count += len(ACTION_STR_RE.findall(m.group(1)))

    rows = [
        ["[核心服务层 API](services.md)", "`scripts/services/*.gd`", f"**{len(svc_files)}** 份服务 / **{svc_m}** 个公开方法"],
        ["[跨层契约与只读门面 API](contracts.md)", "`scripts/contracts/**/*.gd`", f"**{len(con_files)}** 份契约 / **{con_m}** 个公开方法"],
        ["[玩法动作命令表](actions.md)", "`scripts/models/actions/*_actions.gd`", f"**{len(act_files)}** 个业务域 / **{act_count}** 个动作 ID"],
        ["[共享 UI 原语 API](ui-primitives.md)", "`UI` / `UIIcons` / `UIMotion` / `TweenSlots` / `Typography`", f"**{len(ui_files)}** 份门面 / **{ui_m}** 个公开方法"],
        ["[内容编辑器 HTTP API](content-editor-http.md)", "`tools/content_editor/server.py`", f"**{len(routes)}** 条本地 HTTP 路由"],
    ]
    lines = [
        f"> 以下实时统计由 `{REGEN_CMD}` 自动生成。",
        "",
        "| API 参考手册 | 代码信源 | 当前规模 |",
        "| --- | --- | --- |",
    ]
    for r in rows:
        lines.append("| " + " | ".join(r) + " |")
    return "\n".join(lines)
