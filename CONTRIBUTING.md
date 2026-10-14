# 贡献指南

本文件说明如何在本仓库里修改代码、如何把改动合并进 `v0.0` 与 `main`，以及提交署名如何计为贡献。
（现有 `README.md` 只覆盖「怎么玩和怎么跑」，不涉及协作流程；文档说明见文末。）

## 分支模型

仓库目前有两条长期分支，职责不同：

| 分支 | 定位 | 现状 |
| --- | --- | --- |
| `v0.0` | **当前开发线**。v0.1 可玩原型（Godot 项目、`scripts/`、`tests/`、`tools/`、`docs/`、`.github/`）全部在这条分支上 | 领先 `main` 24 个文件 / 约 1700 行；`main` 是它的直接祖先，可 fast-forward |
| `main` | **稳定线 / 默认分支**。用于沉淀经过验证的版本 | 目前只有 `Initial commit`（仅 `LICENSE` 与一行 `README.md`） |

### 改动应该合到哪里

1. **日常小修正、新功能** → 合进 **`v0.0`**。这是当前的活跃开发线，绝大多数工作都落在这里。
2. **`v0.0` 稳定一批之后** → 由维护者把 `v0.0` 合进 **`main`**。因为 `v0.0` 是 `main` 的后继，这一步是 fast-forward，不会产生冲突或额外合并提交。

```powershell
# 把已稳定的 v0.0 收敛到 main（由维护者执行）
git checkout main
git merge --ff-only v0.0
git push origin main
```

> 注意：本仓库**没有配置分支保护规则，也没有 ruleset**，所以技术上直接推 `main` 是可行的。但请遵循上面的顺序，不要在 `v0.0` 尚未稳定时把 `main` 拉走。

## main 的作用

`main` 不是 `v0.0` 的重复品，也不是「存档点装饰」。它承担四件 `v0.0`、`v0.1` 这类开发分支都不具备的职责：

1. **GitHub 的默认入口**：新访客打开仓库、clone 时，默认看到和拿到的是 `main`。目前 `main` 上的 `README.md` 只有一行标题，所以第一次来的人看不到任何玩法或启动说明，必须先想到切到 `v0.0`。
2. **仓库门面**：`main` 上的 `README.md`、`LICENSE` 构成对外的第一印象。把稳定的说明留在 `main`，比藏在开发分支里更有用。
3. **模板与协作配置的生效位置**：GitHub 只读取**默认分支**上的 `.github/ISSUE_TEMPLATE/` 与 `.github/PULL_REQUEST_TEMPLATE.md`。因此这三个文件虽然已经进了 `v0.0`，但在 `main` 上没有对应文件之前，新建 issue 和 PR 时**不会**自动套用模板。
4. **稳定发布点与回滚锚点**：把 `v0.0` 稳定后的状态收敛到 `main`，再打 tag，就得到「哪一版是交付过的」的权威记录；出问题时 `main` 是可靠的回退基准。

### 为什么不建议只保留 v0.0、v0.1、v0.2……

「每个版本一条分支、不用 main」的代价：

- 默认分支仍然存在，仓库只会从 `v0.1` 变成 `v0.2` 而 main 长期空白，门面一直是空的；
- 「发布快照」本该用 **tag** 表达（不可变、体积极小）。用分支承担版本号，会让分支越堆越多，且每条都还能被推着往前走，语义不清；
- 协作者需要不断确认「当前该改哪条分支」，而 main 作为单一稳定线能把这个问题消掉。

### 推荐做法

- `v0.0` 继续当**当前开发线**；新版本开发可以从 `v0.0` 拉 `v0.1` 分支，或继续在 `v0.0` 上迭代；
- 每稳定一批，就把开发线合并进 `main`（`--ff-only`，因为开发线总是 `main` 的后继），并打 tag：

```powershell
git checkout main
git merge --ff-only v0.0
git tag -a v0.1 -m "v0.1 可玩原型"
git push origin main --follow-tags
```

- 想改名或删除默认分支是可以的，但需要先在仓库设置里改默认分支，且会失去上面第 1–4 条的好处——除非团队另有约定，不建议。

## 分支命名

从 `v0.0` 切出**短生命周期**工作分支，用完即删。命名格式 `<类型>/<简短描述>`，用小写英文与连字符：

| 类型 | 用途 | 示例 |
| --- | --- | --- |
| `feat/` | 新功能 | `feat/equipment-slots` |
| `fix/` | 缺陷修正 | `fix/battle-speed-button` |
| `docs/` | 文档 | `docs/contribution-guidelines` |
| `chore/` | 构建、工具、依赖 | `chore/pin-godot-4.7.3` |

**不要把版本号当分支名。** `v0.0`、`v0.1` 这类名字会被读成「已冻结的发行版本」，而分支是会继续移动的；版本快照应该用 **tag / GitHub Release** 标记：

```powershell
# 版本点用 tag 记录，不要开新分支
git tag -a v0.1 -m "v0.1 可玩原型"
git push origin v0.1
```

### 开始工作

```powershell
$repo = 'D:\notes\session5\practice\Duelist-Idle-Expedition'
git -C $repo checkout v0.0
git -C $repo pull
git -C $repo switch -c fix/battle-speed-button
```

## 提交信息

沿用仓库现有的风格：`<类型>: <中文摘要>`，一行说清做了什么。类型与分支前缀保持一致（`feat` / `fix` / `docs` / `chore`）。

```
feat: 增加装备槽位与品质
fix: 修正速度按钮在暂停时的显示
docs: 补充贡献与合并流程
```

一次提交只做一件事；涉及多个模块时拆成多个提交，便于 `git revert` 和回溯。

## 改动流程与合并

```powershell
# 1. 在短分支上完成改动
# 2. 提交前自检（见下节「验证要求」）
# 3. 提交
git -C $repo commit -am "fix: 修正速度按钮在暂停时的显示"

# 4. 推送并开 PR
git -C $repo push -u origin fix/battle-speed-button
```

**PR 的 base 分支要手动选 `v0.0`。** 仓库默认分支是 `main`，GitHub 会默认把 base 设为 `main`；如果不改，改动会被引向稳定线而不是开发线。

- 有 write 权限的协作者可直接推 `v0.0`；但按本项目的既定做法，**功能分支通过 PR 合并**，便于留下评审记录。
- 目前协作者：`LeongSaifei`（admin，仓库所有者），`f013396`、`constexpr-git`、`anilynwang`（write）。
- 只推 `v0.0` 不会自动产生 PR（默认分支是 `main`），需要手动创建并指定 base。

## 验证要求

CI（`.github/workflows/validate.yml`）在 **push 和 pull_request** 时都会跑：下载固定版 Godot 4.7.2（校验 SHA-256）、导入项目、执行 `tests/test_runner.gd`。请在推送前本地先跑一遍，避免让 CI 红。

```powershell
# 逻辑回归（CI 跑的就是这条，无图形窗口）
.\tools\Start-Game.ps1 -Test

# 渲染与按钮自检：生成截图到 artifacts/，使用独立测试存档，不影响玩家进度
.\tools\Start-Game.ps1 -SmokeTest
```

- `-Test` 在健康环境下输出 `RESULT: 46 checks, 0 failures`（CI 的实测值）。
  - 若出现 `FAIL: save write succeeds`，先检查 `%APPDATA%\Godot` 是否可写；这是本机环境问题，不是代码问题。此时检查会在存档环节中断，只会打印 `RESULT: 41 checks, 1 failures`，存档相关的后 5 项不会执行。
  - 需要图形验证的改动（UI、窗口模式、桌面停靠）请补跑 `-SmokeTest` 并附上截图。
- **改动经济数值或存档结构时必须跑回归检查。**
- **改存档结构必须增加版本迁移**，不得直接破坏已有玩家存档：`scripts/save_store.gd` 有版本字段与 `.bak` 备份机制，新版本存档会阻止旧版本覆盖，请沿用这套保护。

### 环境注意

- 引擎由 `tools/Install-Godot.ps1` 安装到项目内 `.tools/Godot-4.7.2/`（首次约 86 MB，校验 SHA-256），`.tools/` 不进版本库。
- 直接用 PowerShell 调用 `.ps1` 若被执行策略拦下，用 `Start-Game.cmd`（内部已 `-ExecutionPolicy Bypass`），或：
  ```powershell
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\Install-Godot.ps1
  ```
- 编辑器缓存 `.godot/`、`build/`、`artifacts/`、`*.tmp`、`*.log` 已在 `.gitignore` 中忽略，不要提交。
- 仓库统一的换行符策略见 `.gitattributes`（`* text=auto eol=lf`，二进制文件按扩展名标记），请保留。

## 关于 AI 生成的代码

`v0.0` 原型分支的代码由 AI 辅助（GPT）生成。这没问题，但引入时必须做到：

- 你**自己读过并能解释**改动的逻辑，不要提交自己看不懂的代码。
- 在 PR 描述里说明哪些部分由 AI 生成、你做了哪些验证。
- 评审者默认按「需要逐行验证」对待 AI 生成的改动，尤其是战斗公式、经济结算与存档迁移。

## 贡献如何计入统计

- 本项目**没有单独的贡献统计文件**，贡献由 GitHub 按**提交邮箱**自动归属到账号。
- 结论：**邮箱决定归属，名字不影响**。仓库已有两个署名（`Saifei Leong` 与 `Saifei Liang`）因为邮箱相同，都正确归到同一个账号。
- 因此，请把本机提交邮箱设成你 GitHub 账号下的邮箱，否则你的提交**不会**出现在你的贡献里，也无法从提交追溯到人。

```powershell
# 用账号邮箱
git config --global user.email '<你的 GitHub 账号邮箱>'
# 或用 noreply 马甲邮箱（不公开真实邮箱，格式为 <用户ID>+<登录名>@users.noreply.github.com）
git config --global user.email '209054737+constexpr-git@users.noreply.github.com'
git config --global user.name '<你的 GitHub 登录名>'
```

## 问题反馈

- 缺陷与功能建议：使用仓库的 **Issues**（已开启，模板见 `.github/ISSUE_TEMPLATE/bug_report.md`）。
- 安全问题：不要开公开 issue，直接联系维护者 `LeongSaifei`。

## 文档说明

| 文件 | 内容 |
| --- | --- |
| `README.md` | 怎么玩、怎么跑、目录职责、导出方式、当前边界 |
| `docs/ROADMAP.md` | 已完成里程碑与 M1–M3 规划 |
| `CONTRIBUTING.md`（本文件） | 分支模型、命名、提交、验证与署名 |
| `.github/ISSUE_TEMPLATE/bug_report.md` | 缺陷报告模板 |
| `.github/PULL_REQUEST_TEMPLATE.md` | PR 自查清单 |

若文档与代码不一致，以代码和 CI 的实际情况为准，并顺手修正文档。
