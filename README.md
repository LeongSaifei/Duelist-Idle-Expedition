# 远征旅团 / Duelist-Idle-Expedition

《远征旅团》是一款运行在 Windows 和 macOS 上的和风桌面放置游戏，使用 **Godot 4.7.2 标准版**和 GDScript。营地随四季、昼夜和天气变化并持续产出。玩家在居所整备旅团，可派甲队和乙队分别远征。选关并确认布阵后才开始战斗。

## 启动游戏

| 平台 | 工程根目录入口 |
| --- | --- |
| Windows | 双击 [Start-Game.cmd](Start-Game.cmd)。首次启动缺少固定版本的引擎时，会联网准备。 |
| macOS | 将 Godot 4.7.2 放入「应用程序」，打开 [Start-Game.command](Start-Game.command)。 |
| Godot 编辑器 | 导入 [project.godot](project.godot)，按 `F5` 运行主场景。 |

游戏进度与界面偏好分别保存。引擎配置、导出与存档位置见[启动与导出](docs/development/getting-started.md)。恢复旧档或备份见[存档修复手册](docs/development/save-repair.md)。

## 页面快捷键

管理窗口使用 **1120 × 700** 固定逻辑画布，小屏等比缩放。通过桌面营地条或快捷键切页，按 `Esc` 逐层返回。

| 按键 | 页面 | 按键 | 页面 |
| --- | --- | --- | --- |
| `1` | **远征**<!-- term:PAGE_NAMES/expedition --> | `7` | **历书**<!-- term:PAGE_NAMES/almanac --> |
| `2` | **居所**<!-- term:PAGE_NAMES/roster --> | `8` | **图鉴**<!-- term:PAGE_NAMES/codex --> |
| `3` | **本阵**<!-- term:PAGE_NAMES/camp --> | `9` | **锻造坊**<!-- term:PAGE_NAMES/forge --> |
| `4` | **道场**<!-- term:PAGE_NAMES/pvp -->（联机尚未开放） | `0` | **商铺**<!-- term:PAGE_NAMES/shop --> |
| `5` | **设置**<!-- term:PAGE_NAMES/settings --> | `B` | **行囊**<!-- term:PAGE_NAMES/bag --> |
| `6` | **功绩阁**<!-- term:PAGE_NAMES/achievements --> | | |

## 网页内容编辑器

在**要修改的工作树**打开 [Start-Content-Editor.command](Start-Content-Editor.command)（macOS）或 [Start-Content-Editor.cmd](Start-Content-Editor.cmd)（Windows）。也可用 Python 3.9 或更新版本运行：

```sh
python3 tools/content_editor/server.py
```

同一工作树的编辑器已运行时，再次打开启动入口会打开现有页面。关闭最后一个编辑器标签页后，服务会自动退出。浏览器打开本地编辑器后，先核对顶栏的工作树路径。可查找和编辑关卡与美术绑定、人物、魔物、邻里与对白、物品、节庆、成就、图鉴资料、文案和术语。完成后先看变更，再保存并运行验证。配置写入当前工作树，游戏重新启动后读取。

有待补的图标或玩法时，在条目里填写「交给 AI 完善」，再点右下角 **AI**。编辑器保存通过校验的变更，保留待补草稿并下载 Markdown 任务书。把任务书交给能访问该工作树的 AI，就能按条目 ID、目标路径和项目脚本继续做。见[编辑器使用说明](docs/development/content-registration.md#使用本地内容编辑器)。

## 开发入口

1. 开工先看 [AGENTS.md](AGENTS.md)。它定义内容单源、界面边界、存档隔离、工作树合并与验收要求。
2. 增加内容先查[内容注册指南](docs/development/content-registration.md)。每关入口在 [正式关卡目录](data/expedition/stages/)，通过 ID 选择棋盘、波次和美术。角色、邻里和物品的图鉴资料随各自记录维护。
3. 修改文字先查[术语与文案规范](docs/GLOSSARY.md)。公共术语在 [data/terms.json](data/terms.json)，常用文案和模板在 [data/copy/](data/copy/)。词典表由源数据生成。
4. 修改玩法、界面或素材时，从[文档导航](docs/README.md)进入对应专题。提交前按[检查与验收](docs/development/testing.md)准备隔离存档，再运行适用的检查。

```sh
python3 tools/run_qa.py --static
git diff --check
```

日常开发使用 `python3 tools/run_qa.py`，合并及重大改动前使用 `python3 tools/run_qa.py --full`。界面改动还需实机验收。日志、截图和构建产物保存在本地目录。

[版本说明](docs/RELEASE_NOTES.md) · [许可证](LICENSE)
