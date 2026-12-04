const goals = {
  icons: "补充图标",
  video: "制作演示视频",
  refine: "完善内容",
};

function block(language, text) {
  const longest = Math.max(
    0,
    ...Array.from(text.matchAll(/`+/g), (m) => m[0].length),
  );
  const fence = "`".repeat(Math.max(3, longest + 1));
  return [fence + language, text, fence].join("\n");
}

export function buildHandoff(entries, selected, notes) {
  if (!entries.length || !selected.length)
    throw new Error("至少加入一个条目并选择一项任务。");

  const lines = [
    "# 远征旅团 · 内容制作任务书",
    "",
    "请在《远征旅团》的项目工作区继续制作。先核对条目 ID、改动前后值、源文件与校验结果。作者要求和缺失依赖列在各条目中。若工作区已有更新，先核对差异。草稿是制作输入，补齐并通过验证后再写入正式配置。",
    "",
    "## 工作范围",
    "",
    ...selected.map((goal) => "- " + goals[goal]),
    "",
    "## 条目与源文件",
    "",
    block("json", JSON.stringify(entries.map(({ baseline, ...task }) => task), null, 2)),
  ];
  if (notes.trim())
    lines.push("", "## 作者补充要求", "", block("text", notes.trim()));

  lines.push(
    "",
    "## 项目参考",
    "",
    "- 阅读 `AGENTS.md`、`docs/development/content-registration.md` 和 `docs/development/glossary.md`，按现有 ID 和术语登记。",
    "- 更新玩家可见文字时保留模板参数、玩法条件、费用和后果。情谊点数、增减量和倍率留给玩家探索。",
  );

  if (selected.includes("icons")) {
    lines.push(
      "",
      "## 图标",
      "",
      "- 用条目的名称、用途、说明和现用图标 ID 确定图案。存在明确图标任务时按任务中的 ID、路径、尺寸及绑定关系制作。需要新图时，用可用的图像生成工具做候选，保留原图并检查透明背景、和风像素风格及实际使用尺寸。以 `docs/animation/assets.md`、`assets/icons/README.md` 和对应素材包为准。",
      "- 物品图标按 32×32 预览，按稳定的 `icon_id` 绑定。新增后运行 `python3 tools/icons/build_icon_index.py`。物品选择器可预览普通图片和图集切片。",
      "- 通用 SVG 及帧图可复用 `tools/icons/generate_samurai_icons.py` 和 `tools/icons/build_samurai_icon_animations.py`。功绩徽章、历书印章与远征地标先核对各自清单和生成器。",
    );
  }
  if (selected.includes("video")) {
    lines.push(
      "",
      "## 演示视频",
      "",
      "- 按条目的实际玩法拟定短分镜，录下入口、关键操作和结果。用隔离存档和实机画面核对文字、图标和效果。可用的生成式视频工具可用于额外镜头，游戏操作以实机为准。",
      "- 以下脚本提供界面录制和逐帧编码的起点。先把录制步骤对准本次条目。录制在原生 Godot 窗口运行，编码脚本需要 Pillow，并输出 GIF 供审阅。按需要从同一组帧导出 MP4。",
      "",
      block(
        "sh",
        [
          "godot --path . --script tools/ui/capture/record_ui_motion.gd -- --smoke-test",
          "python3 tools/ui/capture/encode_ui_motion.py --source .local/artifacts/ui-motion-frames --out .local/artifacts/content-handoff-preview.gif",
        ].join("\n"),
      ),
    );
  }
  if (selected.includes("refine")) {
    lines.push(
      "",
      "## 内容完善",
      "",
      "- 从条目 ID 查实际引用，核对获取或解锁条件、展示位置、变更影响和缺失关联。沿正常游戏流程复核改动。",
    );
    if (entries.some(({ module }) => ["humans", "monsters"].includes(module))) {
      lines.push(
        "- 正式名与职业归属在 data/characters.json 中维护，改后运行 `python3 tools/check_characters.py`。动作预览可复用 `tools/sprite_cleanup/render_qa_sheet.py`。",
      );
    }
  }
  lines.push(
    "",
    "## 交付与验收",
    "",
    "- 给出本次制作的素材、视频或变更文件，说明各条目如何验证。中间产物和评审视频放 `.local/artifacts/`。",
    "- 改文案后跑 `python3 tools/check_glossary.py --docs`。改素材后先跑 `python3 tools/check_asset_layout.py`，再用 `godot --headless --path . --editor --import --quit` 导入。完成后跑 `python3 tools/run_qa.py --full` 和 `git diff --check`。",
  );
  return lines.join("\n") + "\n";
}

export function downloadHandoff(entries, video = false) {
  const selected = ["refine"];
  if (entries.some((entry) => entry.icon)) selected.push("icons");
  if (video) selected.push("video");
  const content = buildHandoff(entries, selected, "");
  const url = URL.createObjectURL(new Blob([content], { type: "text/markdown;charset=utf-8" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = "远征旅团-模型任务书.md";
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
