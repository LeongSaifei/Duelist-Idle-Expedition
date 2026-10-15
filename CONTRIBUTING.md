# 贡献指南

本文件说明本项目的开发分支、提交流程和验证要求。游戏运行方式见 [README.md](README.md)。

## 分支与版本

- `v0.0` 是当前开发分支，日常功能、缺陷修正和文档改动默认以它为 PR 的目标分支。
- `main` 是当前默认分支，用于合入经过验证的开发成果。发布合并由维护者安排；其他目标分支应在 PR 中说明原因。
- 从开发分支创建短期工作分支，例如 `feat/equipment-slots`、`fix/battle-speed-button`、`docs/contribution-guide` 或 `chore/update-tools`。
- 已发布版本使用 tag / GitHub Release 记录。现有 `v0.0` 分支继续用于开发，后续工作分支使用上述命名方式。

合并前应更新远程引用并检查双方历史。仅在目标分支是待合入分支的祖先时，才能使用 `git merge --ff-only`；若无法快进，应由维护者选择合并方式。

GitHub 的默认入口和模板自动加载取决于仓库的默认分支设置，不取决于分支是否叫 `main`。Issue 和 PR 模板更新需要合入默认分支才能自动生效，参见 [Issue 模板说明](https://docs.github.com/en/communities/using-templates-to-encourage-useful-issues-and-pull-requests/about-issue-and-pull-request-templates)和 [PR 模板说明](https://docs.github.com/en/communities/using-templates-to-encourage-useful-issues-and-pull-requests/creating-a-pull-request-template-for-your-repository)。

## 开始工作

在本地仓库根目录执行。切换分支前先检查工作区，并提交或妥善保存已有改动。

```powershell
git status
git switch v0.0
git pull --ff-only
git switch -c fix/battle-speed-button
```

没有仓库写入权限时，可先 fork，再从自己的 fork 提交 PR；PR 的目标仓库选择本项目，日常开发的 base 选择 `v0.0`。

## 提交与 PR

提交信息使用 `<类型>: <摘要>`，例如：

```text
feat: 增加装备槽位与品质
fix: 修正速度按钮在暂停时的显示
docs: 补充贡献与合并流程
```

一次提交聚焦一项改动。完成适用的验证后，明确暂存相关文件并检查差异：

```powershell
# 将占位路径替换为本次要提交的文件；新文件也需要暂存
git add -- '<相关文件路径>'
git diff --cached
git commit -m "fix: 修正速度按钮在暂停时的显示"
git push -u origin fix/battle-speed-button
```

创建 PR 时确认 base 分支，并按模板说明改动、影响范围和实际验证结果。功能分支通过 PR 合并，以保留评审记录。

## 验证要求

代码和运行配置改动应运行相关检查。纯文档改动可不运行游戏测试，但应检查文字、链接、命令与项目实现是否一致，并在 PR 中说明。

在项目根目录执行：

```powershell
# 战斗、经济、阵容、离线收益和存档回归检查
.\tools\Start-Game.ps1 -Test

# 界面与窗口自检，截图生成到 artifacts/，使用独立测试存档
.\tools\Start-Game.ps1 -SmokeTest
```

- 修改游戏逻辑或经济数值时运行 `-Test`，确认进程退出码为 0、结果为 0 failures，并记录实际检查数；检查数会随测试增删而变化。
- 修改界面、输入或窗口模式时补跑 `-SmokeTest`，检查截图和相关交互；自检无法替代所有手动验证。
- 修改存档结构时应提供兼容或迁移方案，并验证旧存档读取、备份恢复及较新版本存档的覆盖保护。
- 任何检查失败都应报告实际错误并调查原因。存档写入失败时可检查实际 `user://` 目录的权限和相关日志，不应仅凭错误文字认定是环境问题。

CI 定义见 [validate.yml](.github/workflows/validate.yml)。当前在 push 和 pull_request 时运行，使用固定版本 Godot、校验下载文件、导入项目并执行 `tests/test_runner.gd`；它不执行图形自检。CI 结果应以对应提交的实际运行记录为准。

## 开发环境与文件

- 工具脚本当前使用 Godot 4.7.2。引擎查找和安装方式见 README 与 `tools/`；项目内 `.tools/` 不提交到 Git。
- 若 PowerShell 执行策略阻止脚本，可使用 `Start-Game.cmd` 启动游戏；运行测试可在可信的本地项目中使用：

  ```powershell
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\Start-Game.ps1 -Test
  ```

- 不要提交 `.tools/`、`.godot/`、`build/`、`artifacts/` 等生成内容，忽略规则见 `.gitignore`。
- 保留 `.gitattributes` 的换行符策略，新增文本文件使用 LF。

## AI 辅助改动

使用 AI 辅助时，提交者应阅读并能解释改动，验证行为，并在 PR 中说明参与范围和验证情况。战斗公式、经济结算与存档迁移需要重点检查。

## 提交署名

提交作者由 Git 的 `user.name` 与 `user.email` 记录，和 push 时使用的登录账号是两回事。使用关联到自己 GitHub 账号的邮箱，或从 GitHub 邮箱设置中复制自己的 noreply 地址。

以下配置仅作用于当前仓库；请将占位符替换为自己的信息：

```powershell
git config --local user.name '<你的署名>'
git config --local user.email '<你自己的已关联邮箱或 noreply 地址>'
```

邮箱关联是 GitHub 提交归属的重要条件。个人贡献图还受默认分支、仓库类型等条件影响，详见 [GitHub 贡献统计说明](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions)。

## 问题反馈

缺陷报告使用 Issues 中的缺陷模板，填写实际环境、代码版本和复现步骤。功能建议说明使用场景和期望行为。安全问题应通过维护者提供的私下渠道反馈，避免在公开 Issue 中披露敏感细节。

项目规划见 [docs/ROADMAP.md](docs/ROADMAP.md)。发现文档与实现不一致时，请在相关改动中同步修正文档。
