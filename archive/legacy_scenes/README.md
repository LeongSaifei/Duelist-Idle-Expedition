# 旧战斗工具场景归档

整理 `scenes/` 时发现以下三个场景引用的脚本已不存在，且没有当前运行入口引用它们，因此原样移入归档保留。

| 原场景 | 缺失的脚本 |
| --- | --- |
| `scenes/battle_lab.tscn` | `scripts/battle_lab/battle_lab.gd` |
| `scenes/pve_editor.tscn` | `scripts/pve/pve_editor.gd` |
| `scenes/pve_tester.tscn` | `scripts/pve/pve_tester.gd` |

这里保留原文件内容和 UID；SHA-256 记录在 `manifest.json`。父目录的 `.gdignore` 使归档不参与 Godot 导入。这些文件目前不能作为可运行工具使用；将来恢复对应脚本时，可把场景放回 `scenes/dev/battle/` 并更新资源路径。

后续同步远端 main 时恢复了对应工具脚本；当前可运行入口已整理到 `scenes/dev/battle/`。本目录继续保留整理前快照。
