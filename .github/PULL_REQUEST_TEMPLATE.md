## 改动内容

<!-- 一句话说明这个 PR 做了什么，以及为什么需要它 -->

- 关联 issue：#

## 改动类型

- [ ] 缺陷修正（fix）
- [ ] 新功能（feat）
- [ ] 文档（docs）
- [ ] 构建 / 工具 / 依赖（chore）

## 影响范围

<!-- 勾选被这次改动影响到的模块，便于评审者定位 -->

- [ ] 战斗逻辑（`scripts/game_model.gd`）
- [ ] 数值 / 职业 / 地区数据（`scripts/game_data.gd`）
- [ ] 存档格式或读写（`scripts/save_store.gd`）
- [ ] 界面 / 输入 / 窗口模式（`scripts/main.gd`、`scripts/battle_view.gd`）
- [ ] 工具与启动脚本（`tools/`、`Start-Game.cmd`）
- [ ] 文档与仓库配置（`README.md`、`docs/`、`.github/`）

## 自查清单

- [ ] 目标分支是 **`v0.0`**（本 PR 的 base 已手动设为 `v0.0`，不是默认的 `main`）
- [ ] 已本地跑 `.\tools\Start-Game.ps1 -Test`，结果为 `46 checks, 0 failures`
      （若 `FAIL: save write succeeds` 是因本机 `%APPDATA%\Godot` 不可写，请在此说明：此时只会有 `41 checks, 1 failures`）
- [ ] 涉及界面或窗口的改动，已跑 `.\tools\Start-Game.ps1 -SmokeTest` 并附截图
- [ ] 改动经济数值时，已跑回归检查（`-Test`）
- [ ] **改动了存档结构时，已增加版本迁移**，旧存档仍可读取、不会被新版本破坏
- [ ] 未提交 `.tools/`、`.godot/`、`build/`、`artifacts/` 等被忽略的内容
- [ ] 保留了 `.gitattributes` 的换行符策略（新增文本文件为 LF）

## 验证方式

<!-- 你实际怎么验证的：跑了哪些命令、点了哪些按钮、观察到什么结果 -->

```
粘贴命令输出（例如 RESULT: 41 checks, 0 failures）
```

## AI 参与说明

<!-- v0.0 原型的代码由 AI 辅助生成；本 PR 若包含 AI 生成的代码，请如实说明 -->

- [ ] 本 PR 包含 AI 生成的代码，已在下方说明范围与验证情况

<!-- 说明：哪些文件/函数由 AI 生成，你做了哪些阅读与验证 -->

## 截图或录屏

<!-- 界面改动请附图；可直接把 PNG 拖进输入框 -->
