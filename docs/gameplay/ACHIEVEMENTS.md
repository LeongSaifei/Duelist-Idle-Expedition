# 成就系统

---

## 定位

[玩法导航](README.md) · [历史调整](../releases/2026-10-28.md)

成就读取状态判定达成，首次解锁发放金币、木材或秘银奖励；不直接提高战斗属性，也不赠送成员或等级。条件、分级与奖励来自 `scripts/models/game_data.gd::ACHIEVEMENTS`，判定在 `scripts/models/achievements.gd`，发奖在 `GameModel._check_achievements()`。

设计原则来自游戏设计师的基本要求：每个系统都要回答"玩家在做什么决定"。
成就的回答是**它不制造决定，它标记决策的结果**——让玩家知道自己走到哪一步了。

---

## 判定口径

全量重算，不做事件订阅。原因：成就数量在两位数，重算成本可以忽略；
事件订阅一旦漏接就会永久漏发，而重算不会出错。

| kind | 口径 | 例子 |
| --- | --- | --- |
| `roster` | 已招募人数 | 初结旅团（4 人） |
| `any_level` | 所有成员里的最高等级 | 独当一面（Lv.10） |
| `any_gear` | 所有成员里的最高强化 | 百炼成钢（+10） |
| `all_level` | 所有成员里的最低等级，队伍为空时不算 | 齐头并进（全员 Lv.10） |
| `camp` | 营地等级 | 灯火通明（Lv.20） |
| `gold` | 当前金币余额 | 小有积蓄（10,000） |

进度值在展示时截断到目标值（`min(progress, goal)`），避免出现"12000/10000"这种读数。

---

## 公开成就（15 条）

| 成就 | 条件 |
| --- | --- |
| 初结旅团 | 招募第 4 名成员 |
| 群英荟萃 | 集齐全部 6 名成员 |
| 小有所成 / 独当一面 / 登峰造极 | 任意成员 Lv.5 / 10 / 20 |
| 初破桎梏 | 首次完成突破 |
| 道有专攻 / 博采众长 | 首次选定专精 / 集齐 8 种专精 |
| 初试锋芒 / 百炼成钢 | 任意成员强化 +5 / +10 |
| 薪火渐旺 / 灯火可亲 / 灯火通明 | 营地 Lv.5 / 10 / 20 |
| 小有积蓄 | 同时持有 10,000 金币 |
| 齐头并进 | 所有已招募成员 Lv.10 |

阈值刻意对齐**现有的成长节点**（等级上限、强化上限、营地等级），
所以玩家看到的不是一堆随机数字，而是"系统允许我到的位置"。

成就条件的运行定义以 `scripts/models/game_data.gd` 的 `ACHIEVEMENTS` 为准。

## 秘闻与奖励

另有 9 条隐藏秘闻，未解锁时遮蔽名字、描述与奖励文案；复合条件由 `Achievements._condition()` 判定。公开成就的完成率不把未发现的秘闻计入分母，秘闻单独显示已发现数量。

解锁列表保存在存档中，同一 ID 的奖励只发一次。数值进度不能代替历史解锁记录：金币花掉后，“曾攒到一万”仍算完成。具体条件、资源奖励与当次设计理由见 [2026-10-28 记录](../releases/2026-10-28.md)。

---

## 存档

新增字段 `achievements: [成就 id]`，**旧存档没有这个字段也能读**——
校验时缺失按空数组处理，不判损坏。这一点必须在 `save_store.validate()` 里显式写，
因为它是白名单校验，漏写就会把老存档判成损坏。

未知的成就 id 会被拒绝写入，防止手改存档注入进度。

---

## 界面与动效

营地通过「功绩阁」建筑打开成就册，复用背景素材中的金阁与绘马架，悬停显示已解锁数量，整备窗口标题栏不再保留重复的成就入口；快捷键 `6` 打开独立成就册，`Esc` 返回营地。设置页不再承载成就列表。五组建筑通过缩小横向间距排布，原有四组建筑保持原绘制尺寸；透明背景和牌匾图标动画保持一致。建筑和花草已拆为 `.tscn` 中的独立节点，可在 2D 编辑器拖动；详见 [场景编辑说明](../UI/scene-editing.md)。

成就册使用统一的紧凑网格，按窗口宽度排列 1–5 列；标准桌面宽度下为四列，一屏可完整显示约 16 张卡片。阶段使用五枚专属像素图标：功绩家纹、营建殿门、交叉练剑、远行山径和封缄密函，分别代表全部、扎下营盘、磨砺自身、远行千里和秘闻。分类名与分类进度保留在悬浮说明中；已删除右侧分类文字、重复短条和全部/已解锁/未解锁下拉框。选中分类使用朱红底、金色下沿及原生按下状态；键盘聚焦有独立轮廓。公开成就总进度集中在左侧，以进度条和紧凑的「0/15」数字表示，条件、奖励和逐项进度在卡片中展示，较长条件可悬浮查看全文。当前使用 15 枚简约日本武士像素图标：军旗、木刀、武士兜、破锁环、卷轴、战扇、太刀、锻锤、火焰、纸灯笼、营门、金币与齐列刀锋。每枚只有一个主题符号，取消复杂的勋章边框和背景场景。

`assets/ui/icons/source/achievements/originals/` 保留内置 `image_gen` 原图；正式运行图为上一层的 96×96 PNG。编译器将主体最长边统一为 80 像素、居中留白至少 8 像素，继续使用同一 11 色色板与清晰透明边缘。通知使用 64×64 区域，紧凑成就卡使用 48×48 区域，均完整利用显示槽位并采用线性过滤；原有向下取整到 32px 的显示规则已删除。未解锁图案保持可辨识并配合锁标记，不再压成难认的灰色块。奖励通过公共资源组件显示「图标 × 数量」，悬浮说明保留资源全称。提示词和原图 / 运行图哈希仍在原位置。

未解锁图标压暗并显示锁，已解锁图标只有轻微 1 像素浮动，解锁时短暂散发光芒；取消常驻环绕星芒。窗口隐藏、卡片筛掉和「减少动态效果」会暂停动画。旧复杂勋章保存在 `archive/achievement_art/ornate/`。

重建图标与预览（不加载玩家存档）：

```sh
Godot --headless --path . --script tools/icons/build_achievement_icons.gd
Godot --headless --path . --editor --import --quit
Godot --path . --script tools/icons/preview_achievement_icons.gd
```

预览保存为 `artifacts/achievement-icons-simple.png`。

新解锁以独立提示依次展示，每项默认停留 4 秒；悬停、键盘聚焦及窗口隐藏时暂停计时，可以点击进入成就册或关闭后查看下一项。提示随营地、管理窗口和精简模式切换，多个同时达成不会互相覆盖。第一次展示存档和恢复备份时建立基线，不重播历史成就；重置前清空队列。

已写入存档的成就永久保留，金币花掉也不会重新变为未解锁；重复检查不会重复发放资源奖励。

## 卡片悬浮与材质

`achievement_page.gd` 负责统一网格、专属分类、公开总进度和实时数据。`achievement_card.gd` 提供独立的纸面与软阴影，复用 `floating_card_stock.gdshader` 和 `floating_card_shadow.gdshader`。悬浮/键盘聚焦只抬升视觉纸面，输入矩形不变；指针影响光照和背板的轻微透视，文字与徽记不缩放、不扭曲。

减少动态效果会停止抬升过渡、指针跟随、Shader 时间变化和徽章动画，保留静态明暗。隐藏窗口不运行卡片反馈。未发现秘闻的名称、条件、奖励和进度在卡片及悬浮说明中继续遮蔽，顶部仍只统计公开成就，秘闻标签只显示已发现数量。

原生预览使用隔离存档：

```sh
Godot --path . --script tools/ui/preview_achievement_page.gd -- --smoke-test
```

截图位于 `.local/artifacts/achievements-redesign/`，包含桌面、悬浮与小窗口。`tests/ui/test_achievement_layout.gd` 检查同屏密度、分类筛选、头部精简、选中对比、专属图标、秘闻遮蔽、固定命中范围、减少动态效果与窄窗口换列，已纳入主测试入口。

## 验证

```sh
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . -- --smoke-test --keyboard-smoke
# 仅运行成就交互回归与截图，使用隔离存档
Godot --path . -- --smoke-test --keyboard-smoke --achievements-only
```

成就专项检查包括全部徽章覆盖、常驻入口、筛选、队列顺序、防重复、永久解锁、减少动态效果、窗口隐藏暂停及会话切换。截图输出到 `artifacts/ui-achievements.png` 与 `artifacts/ui-achievement-unlock.png`。

## 专属分类图标与当前头部

2026-11-09 新分类图标使用内置 image_gen 分别生成，原图在 `assets/ui/icons/source/achievement_{all,camp,training,journey,secret}.png`，完整提示词与参考路径在同目录 `achievement_categories.prompts.json`。编译结果在 `assets/ui/icons/frames/` 对应同名 PNG，清单为 `achievement_categories.json`。每张为 96×96 RGBA，按同一 48px 设计网格归一化，以 26px 图标显示在 40px 分类按钮中。没有改变原有 15 枚成就徽记，也没有给分类图标新增动画。

```sh
# 需要 Pillow，仅裁去透明留白、最近邻归一化与打包元数据
python3 tools/icons/build_achievement_categories.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
```

左右分组在标准和 760×300 逻辑窗口中保持一行。左侧数字与进度条始终读取公开成就的实际 unlocked/total，切换秘闻不泄露隐藏总数。右侧五枚图标保留分类切换和键盘操作，成就卡片布局、解锁条件与奖励不变。原生实机截图在 `.local/artifacts/achievement-header-20261109/`（`overview.png`、`training.png`、`secrets.png`、`minimum.png`、`progress.png`）。

本轮验收：1280 项全量检查、42 项原生鼠标成就交互、14 项紧凑布局检查通过；素材目录检查与 Godot 导入通过。完整原生冒烟 538 项仍有与修改前相同的 11 项失败，无新增，详情在上述截图目录的 `verification.json` 和 `native-smoke.log`。
