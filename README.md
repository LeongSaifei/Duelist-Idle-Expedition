# 远征旅团 / Duelist-Idle-Expedition

《远征旅团》是一款运行在 Windows 与 macOS 上的和风桌面放置远征游戏，基于 **Godot 4.7.2 标准版（GL Compatibility）** 与 GDScript 构建。桌面营地随四季、昼夜与天气实时演变并持续产出；玩家可在居所整备旅团、在本阵经营五厅与 36 位邻里互动、在锻造坊与商铺/行囊调配器物，并派出甲队与乙队并行远征（选关并确认布阵后主动开战）。

---

## 启动游戏

进入远征，点右下方「教学地图」。21 关使用独立练习队，选职业后点部署格放置，再点角色撤下。点「开始练习」开战，按 Esc 返回远征。练习无消耗、无掉落。

| 平台 | 工程根目录入口 |
| --- | --- |
| Windows | 双击 [Start-Game.cmd](Start-Game.cmd)。首次启动缺少固定版本引擎时，会自动准备。 |
| macOS | 将 Godot 4.7.2 放入「应用程序」，双击 [Start-Game.command](Start-Game.command)。 |
| Godot 编辑器 | 导入 [project.godot](project.godot)，按 `F5` 运行主场景 `scenes/main.tscn`。 |

新旅团从两名角色开始，在居所查看角色与技能。旧旅团继续沿用原有成长规则。游戏会在「设置 → 进度 → 开始新旅团」时备份原存档。

## 项目入口

| 要做什么 | 从这里开始 |
| --- | --- |
| 查角色、技能、装备与花费 | [五职业养成](docs/gameplay/progression/design.md) · [数值验算](docs/gameplay/progression/balance.md) · [成长曲线](docs/gameplay/progression/curves/growth.png) · [本地计算器](docs/gameplay/progression/curves/index.html) |
| 编辑人物、物品或关卡 | 内容编辑器 [Windows](tools/content_editor/Start-Content-Editor.cmd) / [macOS](tools/content_editor/Start-Content-Editor.command) · [使用说明](docs/development/content-registration.md#使用本地内容编辑器) |
| 参与开发 | [文档导航](docs/README.md) · [协作指南](CONTRIBUTING.md) · [开发守则](AGENTS.md) |
| 查工程目录或恢复进度 | [工程目录](docs/development/project-structure.md) · [存档修复](docs/development/README.md#存档恢复) |

## 页面与快捷键

管理窗口采用 **1120 × 700** 无顶栏固定逻辑画布（小屏等比缩放），可通过桌面营地条、小悬浮窗漆木匣或数字/字母快捷键切页，按 `Esc` 逐层返回：

| 按键 | 页面 | 按键 | 页面 |
| --- | --- | --- | --- |
| `1` | **远征**<!-- term:PAGE_NAMES/expedition --> | `7` | **历书**<!-- term:PAGE_NAMES/almanac --> |
| `2` | **居所**<!-- term:PAGE_NAMES/roster --> | `8` | **图鉴**<!-- term:PAGE_NAMES/codex --> |
| `3` | **本阵**<!-- term:PAGE_NAMES/camp --> | `9` | **锻造坊**<!-- term:PAGE_NAMES/forge --> |
| `4` | **道场**<!-- term:PAGE_NAMES/pvp -->（联机尚未开放） | `0` | **商铺**<!-- term:PAGE_NAMES/shop --> |
| `5` | **设置**<!-- term:PAGE_NAMES/settings --> | `B` | **行囊**<!-- term:PAGE_NAMES/bag --> |
| `6` | **功绩阁**<!-- term:PAGE_NAMES/achievements --> | | |

## 本地战斗验收

Windows 双击 [tools/launch-expedition-test.cmd](tools/launch-expedition-test.cmd) 启动独立测试档。首次启动会准备引擎和素材。默认 PvE v2，传入 `legacy` 可对照旧核心。

| 管理窗口按键 | 效果 |
| --- | --- |
| `F6` / `F7` / `F8` | 额外结算 1 / 10 / 300 小时的全额金币、木材和当前采集原料。首通后同时结算上阵与训练经验 |
| 战斗中按 `X` | 切换 1× / 2× 播放 |

突破仍需手动支付。加速不代打、不消耗每日额度。普通启动不加载加速键。见[测试档与双队采样](docs/gameplay/battle/integration.md)。
