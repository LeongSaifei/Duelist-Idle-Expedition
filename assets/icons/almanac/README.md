# 历书小徽与岁时印章

## 月历小徽

本目录有 36 枚透明底的 `14 × 14` PNG，供月历和天气预报使用。`solar_00` 至 `solar_23` 对应营历节气顺序，其余文件使用节日或事件 ID。改稿时可直接编辑对应 PNG，保留尺寸、透明通道和旁边的 `.import`。新增小徽后运行 `python3 tools/icons/build_icon_index.py`，月历按文件名取图。

## 岁时卷印章

[PNG 图集](stamps.png) 与 [Godot 资源表](stamps.tres) 配套使用。岁时卷左页、右页特写和部分营地时令通知复用这套 `24 × 24` 印章。当前 144 个状态引用共用 134 个图集格。14 像素档编译到共享图集，保留未收录印章的淡墨透明度。夜景中需要简化的印面按条目 ID 和状态维护在 [14 像素稿](sizes/stamps-14.json)。

[素材生成脚本](../../../tools/icons/build_almanac_stamps.gd) 可将图集拆成独立 PNG，再把改好的原图打包。首次运行前先导入项目，从仓库根目录执行：

```sh
Godot --headless --path . --script tools/icons/build_almanac_stamps.gd -- \
  --extract .local/outputs/almanac-stamps/source
```

在拆出的目录内编辑或添加 `24 × 24` 透明 PNG，文件名由条目 ID 和状态决定：

| 用途 | 路径示例 |
| --- | --- |
| 天象、季候天气、节庆及周期事件 | `phenomena/rainbow/unseen.png`、`spells/plum_rain/collected.png`、`occasions/new_year/collected.png` |
| 节气 | `terms/0/unseen.png`、`terms/0/collected.png`、`terms/0/current.png`。节气索引从 `0` 开始，按营历排序。 |
| 营地时令通知 | `slip_spells/plum_rain/collected.png`、`season/0.png`。季节编号 `0–3` 依次为春、夏、秋、冬。 |

每个条目需要 `unseen` 和 `collected` 两个印面，节气还需 `current`。季候天气另需两份同 ID 的 `slip_spells` 印面。新增条目先在 [岁时卷目录](../../../scripts/models/codex/codex_almanac_catalog.gd) 登记，再添加对应 PNG。工具会按目录校验尺寸和检查缺失状态，并将像素相同的印面合并为同一格。

```sh
Godot --headless --path . --script tools/icons/build_almanac_stamps.gd -- \
  --build .local/outputs/almanac-stamps/source .local/outputs/almanac-stamps/build
```

确认临时输出后，将 `stamps.png` 和 `stamps.tres` 一起替换到本目录。保留现有 `stamps.png.import`，运行 `python3 tools/icons/build_icon_index.py --rebuild-sizes`，重新导入 Godot，再检查小档印面及岁时卷左卡和右页。拆图输出与检查文件留在 `.local/`。再次拆图时使用新目录，以保留已经修改的原图。

导出前的程序化画法和原始导出脚本见 [生成源码归档](../../../archive/ui/almanac_stamp_generators_20261128/README.md)。

常规素材检查会校验归档源码的 SHA-256，并检查本 README 和现行生成脚本是否存在。原始归档是只读的历史基线，后续改稿用上面的工具重建图集。
