# 远征旅团 / Duelist-Idle-Expedition

《远征旅团》是一款运行在 Windows 与 macOS 上的和风桌面放置远征游戏，基于 **Godot 4.7.2 标准版（GL Compatibility）** 与 GDScript 构建。桌面营地随四季、昼夜与天气实时演变并持续产出；玩家可在居所整备旅团、在本阵经营五厅与 36 位邻里互动、在锻造坊与商铺/行囊调配器物，并派出甲队与乙队并行远征（选关并确认布阵后主动开战）。

---

## 启动游戏

| 平台 | 工程根目录入口 |
| --- | --- |
| Windows | 双击 [Start-Game.cmd](Start-Game.cmd)。首次启动缺少固定版本引擎时，会自动准备。 |
| macOS | 将 Godot 4.7.2 放入「应用程序」，双击 [Start-Game.command](Start-Game.command)。 |
| Godot 编辑器 | 导入 [project.godot](project.godot)，按 `F5` 运行主场景 `scenes/main.tscn`。 |

游戏进度（`SaveStore v16`：`user://expedition_v1.json`）与界面偏好（`user://interface_settings.cfg`）分离存储。引擎配置、导出与存档路径见 [启动与导出](docs/development/getting-started.md)，旧档恢复与备份救援见 [存档修复手册](docs/development/save-repair.md)。

---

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

---

## 网页内容编辑器

在**要修改的工作树**打开 [Start-Content-Editor.command](Start-Content-Editor.command)（macOS）或 [Start-Content-Editor.cmd](Start-Content-Editor.cmd)（Windows），或运行：

```sh
python3 tools/content_editor/server.py
```

同一工作树的编辑器已运行时，再次启动会直接打开现有页面；关闭最后一个标签页后服务自动退出。打开后先核对顶栏工作树路径，即可查找、编辑并校验关卡、人物、魔物、邻里与对白、物品、节庆、成就、图鉴资料、文案与术语。有待补的图标或玩法时，可在条目填写「交给 AI 完善」并导出 Markdown 任务书，详见 [编辑器使用说明](docs/development/content-registration.md#使用本地内容编辑器)。

---

## 开发与验收入口

1. **开工必读**：先读 [AGENTS.md](AGENTS.md)（全仓开发守则、内容单源、界面红线、存档隔离与工作树合并规范），并安装共享 Git 钩子（对主仓库及全部 `git worktree` 生效）：
   ```sh
   python3 tools/install_hooks.py
   ```
2. **定位权威文档**：从 [文档导航](docs/README.md) 按任务直达专题；核心架构入口见 [工程目录](docs/development/project-structure.md)、[工程性能与统一服务规范](docs/development/engineering-standards.md)、[成员对接接口清单](docs/INTERFACES.md) 与 [内容注册指南](docs/development/content-registration.md)。
3. **术语与代码驱动文档同步**：
   - 修改公共术语（[data/terms.json](data/terms.json)）或实体正式名后，运行 `python3 tools/check_glossary.py --write-docs` 更新 [术语词典](docs/GLOSSARY.md)；
   - 修改 QA 门禁、服务/契约注释、`shader_globals`、邻里或掉落数据后，运行 `python3 tools/sync_docs_generated.py` 刷新自动生成区块，写作规范见 [文档编写与自动化维护指南](docs/development/documentation-guide.md)。
4. **一键验收与协同（全程隔离存档，不读写玩家真实进度）**：
   ```sh
   python3 tools/run_qa.py --static          # 快速静态门禁（工程红线、棘轮、JSON 格式、测试接线、术语、文档健康、内容管线、编辑器单测）
   python3 tools/run_qa.py --changed         # 智能增量验收（全静态 + 受影响运行时测试）
   python3 tools/run_qa.py                   # 日常开发默认全套门禁 + 生成防篡改 Receipt 2.0
   python3 tools/run_qa.py --full            # 合并/发版前冷导入 + 全量扩展回归
   python3 tools/worktree_sync.py --status   # 多 worktree 状态与双分支合并语义预检
   python3 tools/check_docs_health.py --changed  # 查看本次改动影响的权威文档清单
   git diff --check
   ```

界面改动另须在隔离存档下进行实机目检。日志、截图、QA 回执与构建产物统一输出至 `.local/`，不纳入版本控制。

[文档导航](docs/README.md) · [开发守则](AGENTS.md) · [协作指南](CONTRIBUTING.md) · [检查与验收](docs/development/testing.md) · [版本说明](docs/RELEASE_NOTES.md) · [许可证](LICENSE)
