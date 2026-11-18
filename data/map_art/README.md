# 关卡外观配置

`themes.json` 保存可组合主题；`assignments.json` 用稳定关卡 ID 保存外观。二者都不持有地图尺寸、地形或通行规则。每关配置相互独立，同一逻辑地图可以复用于不同主题。

在 `scenes/dev/battle/map_art_editor.tscn` 按 F6，选择关卡后“保存到此关卡”。新增关卡从正式目录自动列入；未知 ID 在无配置时沿用源图/默认外观。原始地图文件始终是几何规格的唯一来源。

字段和完整流程见 [关卡主题说明](../../docs/battle/MAP_THEMES.md)。
