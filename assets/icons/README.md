# 图标素材

界面用稳定 ID 取图。每个用途有一个目录，同一枚图标可以出现在多个页面。

## 新增普通图标

1. 在 `assets/icons/<用途>/<名字>/` 放入 `icon.svg` 或 `icon.png`。例如 `controls/close/icon.svg` 的 ID 是 `controls/close`。名字使用小写英文和下划线。
2. 需要悬停动作时，在旁边放 `hover.png`。默认按行读取 16 格 48×48 像素，总时长 0.8 秒。自定义参数写在同目录的 `icon.json`，如 `{"frame_size": 32, "frames": 8, "duration": 0.6}`。首尾帧与静态图对齐。已有图标的 `alias` 保留旧调用。
3. 在安装 Pillow 的 Python 环境运行 `python3 tools/icons/build_icon_index.py --rebuild-sizes`，一起提交素材、导入设置和生成结果。QA 自动检查索引是否最新。
4. 页面调用 `UIIcons.texture_at("controls/close", 16)` 或 `UIIcons.bind_button(button, "controls/close")`。场景的纹理属性可在 Inspector 新建 `RegisteredIcon`，填写同一个 `icon_id`、适配好的 `size_px` 和可选的 `variant`，编辑器直接预览。普通按钮交给现有 UIMotion 绑定悬停和减少动态效果偏好。

## 显示尺寸

生成结果在 `_generated/sizes/`。每个数字命名的 PNG 是该档全部通用图标的共享图集，每行对应一枚图标，第一格是静态图，其余格存放可用的悬停帧。`manifest.json` 记录每枚图标的行号，`items-<尺寸>.png` 是物品图集。单图标目录保存原稿及需要单独维护的尺寸覆盖稿。

- 通用图标提供 12、14、16、18、20、22、24 像素七档。编译器按目标网格重算轮廓和像素配色，允许用同包 `sizes/<尺寸>.png` 覆盖静态稿，用 `sizes/<尺寸>-hover.png` 覆盖横排动画帧。首尾帧采用同尺寸静态稿。
- 审核各档通用图标时，在原尺寸检查浅底、深底和形近图标。方向、状态或器物特征辨识困难时，在受影响的档位重绘关键轮廓和留白。若重绘改变了轮廓，悬停稿同步适配，保留透明安全边，避免悬停时跳回原稿造型。
- 特殊尺寸在原 `icon.json` 的 `display_sizes` 登记，例如 `{"display_sizes":[26]}`，并放入对应静态稿。原图标带悬停动画时也必须提交同尺寸帧稿。通用图标的额外尺寸单独登记，索引会检查该尺寸属于本图标。
- 专题图标按布局用途适配。条目尺寸与程序图标尺寸按 `size_policy.json` 汇总，物品图集按格编译为实际显示尺寸。程序徽章、队旗保留自己的取色和状态变体。资源可通过 `supports_size()` 查询登记的尺寸。
- 新增或改稿后先导入 Godot 再复核。看浅底和深底的边缘、对齐和动画首尾帧。在 100% 和应用提供的适配缩放下检查其可读性。七档预览由生成器写到 `.local/artifacts/icon-sizes.png`。

天气、季节、月相、晴天娃娃和队旗在各自的 `provider.json` 登记尺寸。天气和季节按目标网格绘制，12、14 像素的雨雪与冬季雪花保留明确的形状。队旗的 26、32 像素稿直接绘制，其它档位复用同尺寸通用图集。历书印章保留 24 像素原档，14 像素使用带淡墨透明度的专用图集。信物的算盘、猫铃、扇子、簪子和钥匙在 18、20、22 像素使用专用轮廓。功绩徽章、分类图标和远征地标在各自的 `display.json` 登记尺寸，由编译器生成图集。地标图集另有对齐的法线图集，供地图光照使用。

复核用量时运行 `python3 tools/run_qa.py --native --icon-size-audit-dir .local/artifacts/icon-audit`。目录中的 `icon-size-usage.csv` 按 ID、变体和逻辑像素合并固定登记及成功的运行时取图请求。图文字号衍生的 13、15 像素等也逐一记入，并标明源稿尺寸。请求计数包含经过统一接口的预建和画面刷新，覆盖范围由参与采集的流程决定。复核额外场景时，可在隔离运行的 Godot 用户参数追加 `--icon-size-audit=/绝对路径/场景名.json`，正常退出后用 `tools/icons/report_icon_sizes.py` 将采集文件并入同一份表。

## 用途与图集

| 用途 | 例子或数据来源 |
| --- | --- |
| controls、system | 关闭、上一步、设置、保存 |
| camp、combat、expedition | 营地操作、战斗属性、远征操作。地标按 landmarks/landmarks.json 的裁切区域取图 |
| resources | `UIIcons.texture_at("resources/gold", 16)`。行囊使用第四个参数 `&"inventory"` |
| items | 32 像素常规物品登记在 `pack.json`（坐标以格为单位，如 `items/uji_tea_box`）；闲趣小物、节庆限定物品与同心红线结由同目录 `provider.json` + `trinket_icons.gd` 登记（如 `items/trinket_fest_new_year`、`items/red_string_knot`） |
| items/spoils | 180 件远征战利品的 32 像素精修图集，由 `tools/icons/generate_spoil_icons.py`、`spoil_icon_refinement.py` 与 `regional_spoil_icons.py` 生成 10 × 18 图集；按器物轮廓、专属纹样和材质区分，物品记录用 `icon_id` 绑定正式切片 ID |
| items/expedition_supplies | 救伤药包、行商货签、花见食盒的 32 像素图集，由 `tools/icons/generate_expedition_supply_icons.py` 生成 |
| keepsakes | `keepsakes/ks_…` 复用邻里信物的程序绘图 |
| achievements | 徽章按 PNG 文件名取图，分类徽章通过 categories/manifest.json 指定运行图与原稿 |
| almanac | 例如 `UIIcons.texture_at("almanac/terms:0", 48, &"light", &"current")` 取当前节气印章。气象用 almanac/weather_0 至 weather_27，可选 night。营地四季小图标用 almanac/season_0 至 season_3，与岁时印章分别登记 |
| application | 应用和菜单栏图标，多平台导出文件同包维护 |

`_generated/` 存放运行索引、动画库及工具查询清单。游戏通过 Godot 资源引用加载，页面不扫描文件系统。界面装饰、面板材质和字体按各自的资产规范维护。


## 增加共享图集或程序绘图

任一用途目录可放置 `pack.json` 和 PNG 图集。多个包可放入各自的子目录。例如在 `combat/` 的包内登记 `{"atlas":"marks.png","tile":32,"cells":{"counter":[1,0]}}`，界面即可通过 `combat/counter` 取第二列第一格。生成器检查 ID 冲突和坐标越界。

程序图标在对应用途的 `provider.json` 中指定同目录脚本。脚本通过 `has_icon(key)` 判断支持的 ID，通过 `icon_texture(key, surface, variant)` 提供纹理。系列通过 `series` 声明编号范围（`prefix` 和 `count`）、显式 ID 列表（`keys`）或业务数据表（`table`、`field` 与可选过滤条件 `where`），生成器从中枚举正式 ID。

## 界面与内容编辑器

所有来源共享一个 ID 空间。重名会中止生成，错误列出两处来源。Godot 资源索引和供工具读取的 `_generated/directory.json` 同次生成。旧的短名继续用于读取历史数据；新物品和重新选择的图标保存正式 ID。物品选择器展示 `items/` 下的普通图片和所有图集切片。预览会使用该 ID 对应的图片及裁切区域。

系统和操作图标默认采用深色表面象牙配色，其余用途默认保留彩色。需要例外时在图标自己的 `icon.json` 中设置 `dark_surface` 为 `dark_color` 或 `dark_ivory`。平台启动和导出配置按 Godot 的要求引用应用图标文件。页面与场景使用 ID；QA 检查图片直引、重名及生成结果是否过期。

## 图标索引

目录和尺寸表由 `tools/icons/build_icon_index.py` 生成。变更源图后运行 `python3 tools/icons/build_icon_index.py --rebuild-sizes`。

## 功绩徽章

徽章与分类分别放在 `achievements/` 和 `achievements/categories/`。原图保留在对应的 `originals/`，运行图、尺寸和稳定 ID 以索引为准。

## 功绩分类

分类使用独立 ID 与原图。原图和运行图的对应关系见 [catalog.json](_generated/source/catalog.json)。

## 应用图标

应用图标、菜单栏图标与制作来源放在 [application/](application/)。替换后运行 `python3 tools/check_asset_layout.py` 并分别核对窗口和系统菜单的显示。

## 远征地标

50 个地标由 [landmarks.json](expedition/landmarks/landmarks.json) 对应关卡与原图。图集 5 列 × 10 行，每格 192 × 192，脚底锚点 (96, 176)。地图常规与紧凑显示分别为 96 和 32 逻辑像素。重建使用 `python3 tools/icons/build_expedition_landmarks.py`。
