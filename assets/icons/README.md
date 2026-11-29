# 图标素材

界面用稳定 ID 取图。每个用途有一个目录，同一枚图标可以出现在多个页面。

## 新增普通图标

1. 在 `assets/icons/<用途>/<名字>/` 放入 `icon.svg` 或 `icon.png`。例如 `controls/close/icon.svg` 的 ID 是 `controls/close`。名字使用小写英文和下划线。
2. 需要悬停动作时，在旁边放 `hover.png`。默认按行读取 16 格 48×48 像素，总时长 0.8 秒。自定义参数写在同目录的 `icon.json`，如 `{"frame_size": 32, "frames": 8, "duration": 0.6}`。首尾帧与静态图对齐。已有图标的 `alias` 保留旧调用。
3. 运行 `python3 tools/icons/build_icon_index.py`，一起提交素材、导入设置和生成结果。QA 自动检查索引是否最新。
4. 页面调用 `UIIcons.texture("controls/close")` 或 `UIIcons.bind_button(button, "controls/close")`。普通按钮交给现有 UIMotion 绑定悬停和减少动态效果偏好。

## 用途与图集

| 用途 | 例子或数据来源 |
| --- | --- |
| controls、system | 关闭、上一步、设置、保存 |
| camp、combat、expedition | 营地操作、战斗属性、远征操作。地标按 landmarks/landmarks.json 的裁切区域取图 |
| resources | `UIIcons.texture("resources/gold")`。行囊使用第三个参数 `&"inventory"` |
| items | 32 像素物品登记在同目录的 pack.json，坐标以格为单位。例如 `items/uji_tea_box` |
| keepsakes | `keepsakes/ks_…` 复用邻里信物的程序绘图 |
| achievements | 徽章按 PNG 文件名取图，分类徽章通过 categories/manifest.json 指定运行图与原稿 |
| almanac | 例如 `UIIcons.texture("almanac/terms:0", &"light", &"current")` 取当前节气印章。气象用 almanac/weather_0 至 weather_16，可选 night |
| application | 应用和菜单栏图标，多平台导出文件同包维护 |

`_generated/` 存放运行索引、动画库及工具查询清单。游戏通过 Godot 资源引用加载，页面不扫描文件系统。界面装饰、面板材质和字体按各自的资产规范维护。


## 增加共享图集或程序绘图

任一用途目录可放置 `pack.json` 和 PNG 图集。多个包可放入各自的子目录。例如在 `combat/` 的包内登记 `{"atlas":"marks.png","tile":32,"cells":{"counter":[1,0]}}`，界面即可通过 `combat/counter` 取第二列第一格。生成器检查 ID 冲突和坐标越界。

程序图标在对应用途的 `provider.json` 中指定同目录脚本。脚本通过 `has_icon(key)` 判断支持的 ID，通过 `icon_texture(key, surface, variant)` 提供纹理。新增同一系列的图形时只维护该系列的源数据。
