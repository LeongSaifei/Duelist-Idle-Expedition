# 存档损坏的修复手册

[返回开发文档](README.md) · [启动与存档位置](getting-started.md) · [存档样本](../../tests/fixtures/saves/README.md)

发现进度异常时，先停止继续游玩并备份**整个存档目录**。游戏仍在运行时，失焦和退出都可能触发保存。可以先复制目录，再关闭游戏，然后另留一份退出后的副本。后续检查和修复只使用副本。

## 文件含义

在设置的「旅团档案」可以打开存档目录。Windows 和 macOS 的默认路径见[启动与存档位置](getting-started.md)。

| 文件 | 用途 |
| --- | --- |
| `expedition_v1.json` | 主存档，当前格式为 v15。 |
| `expedition_v1.json.bak` | 写新主档前保留的上一份经校验主档。主档缺失或校验失败时可读取此副本。 |
| `expedition_v1.json.damaged` | 主档存在且主档、备份均无法读取时，游戏尝试复制的原档。文件是否成功保留取决于实际复制结果。 |
| `expedition_v1.json.before-reset-<unix>-<usec>.json` | 从游戏中重新开始或导入前保留的独立备份。设置页「旧档回溯」读取最近一份。 |
| `interface_settings.cfg` | 独立的界面和音频偏好。 |

主档版本高于当前游戏支持的存档格式时，游戏会暂停写入以保护原档。用支持该版本的游戏打开，并保留原始文件和版本号。

## 选择恢复路径

1. **主档缺失或损坏**。先检查游戏是否已经提示从 `.bak` 恢复。将主档、`.bak`、`.damaged`、重置或导入前的备份按时间及内容核对，确定玩家认可的进度。可以先比较营火等级、已通关关卡、成员与资源；单一数值不足以判断哪份更新。
2. **旧档仍是完整 JSON**。使用能读取该版本的游戏，在隔离目录通过「导入存档…」验证副本。导入会执行现有迁移和校验。确认结果后，再在正式游戏导入同一份副本；成功导入会先把当前进度另存为重置前备份。
3. **重置或导入后想回退**。先在隔离目录验证选定副本。设置「旧档回溯」恢复最近备份，要恢复较早的一份可通过「导入存档…」明确选择文件。
4. **所有副本都读不出来**。保留原始文件，通过只读校验定位失败域并复现到存档样本。修复校验或迁移后再用副本重试。如果只能抢救一部分数据，与玩家确认取舍后，在隔离的新档副本上逐项验证，再决定是否导入正式进度。成员槽位、属性、装备与两队编制有交叉约束，手工改动前先核对对应域规则。

Windows 可用以下命令为目录留底。其他平台也可以用文件管理器把整个目录复制到新的位置。

```powershell
$dir = Join-Path $env:APPDATA 'Godot\app_userdata\远征旅团 · Expedition Guild'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Copy-Item -LiteralPath $dir -Destination "$dir.rescue-$stamp" -Recurse
```

## 核对恢复结果

在隔离目录导入后，核对营火等级、资源、旅团成员、编队、装备与已通关关卡。保存并重新启动一次，确认相同进度能再次载入。遇到写入失败时，保留原副本和故障现场，结合保存状态、错误码与失败阶段排查。

从代码诊断时，[SaveStore](../../scripts/services/save_store.gd) 处理文件读写与版本保护，[SaveSchema](../../scripts/services/save_schema.gd) 负责迁移调度和白名单组装。任一域不通过时会拒绝该候选。运行中的 `AppServices.export_diagnostic_bundle(path)` 可导出最近日志，包含读取、迁移、备份回退和写入失败阶段。使用方式见[接口清单](../INTERFACES.md)。

## 修改存档结构

- 更新 [SaveFormat](../../scripts/services/save_format.gd) 中的格式版本（如需升版）、[分段迁移](../../scripts/services/save_migrations/) 与适用的 [域校验器](../../scripts/services/save_validation/)。旧档缺省字段和新档初始状态都要经过同一现行校验。
- 在 [存档样本](../../tests/fixtures/saves/README.md) 中维护具有历史结构的样本；使用真实读盘入口验证迁移、关键数值、再次写盘和重新载入。现有 v5–v15 样本由核心服务回归覆盖。
- 对未来版本保护、主档损坏回退及写入失败分别回归。所有验证使用隔离目录，操作方法见[检查与验收](testing.md)。

## 历史事故

| 日期 | 现象 | 根因 | 修复 |
| --- | --- | --- | --- |
| 2026-11-25 | 玩家打开游戏变成新旅团（营火 Lv.9 / 51115 金币 / 14 关全没），目录里多出 `expedition_v1.json.damaged` | `Data.SLOTS` 从 6 扩到 12，`_slots_block()` 要求十二个槽位一个不少，而 v6 档只有六个 → 整份判坏 → `read()` 留下 `.damaged` 副本 并起新旅团 → 自动保存覆盖主存档。`_migrate_v6()` 当时只补了 `party_b`，没补槽位 | `_migrate_v6()` 用 `identity_slots()` 补齐 s7–s12 再走 `normalize_slots`；顺带把校验里的 `Data.HEROES.size()` 换成 `Data.ROSTER_LIMIT`（否则招到第 7 个人写盘也会失败） |
