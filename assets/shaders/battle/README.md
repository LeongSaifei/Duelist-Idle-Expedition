# 战斗背景 Shader

运行入口：`scenes/dev/battle/map_art_editor.tscn`（F6），以及正式远征战斗。参数、JSON 格式与操作见 [地图美术编辑器](../../../docs/battle/MAP_ART_EDITOR.md)。

| 资源 | 职责 |
| --- | --- |
| `atmosphere.gdshader` | 晨光和纸的等比例覆盖采样、轻微远景视差、慢速雾带，避免宽屏边缘条纹 |
| `island_mass.gdshader` | 青墨大石面、檐下阴影、下部空气透视、沿真实出口投下的水幕与末端渐隐 |
| `lighting.gdshaderinc` | 地图坐标、柔和树影、云影、灯笼距离衰减与闪烁、共用噪声 |
| `ground.gdshader`、`fieldwork.gdshaderinc`、`marsh.gdshaderinc` | 木纹/暖灰砂砾过渡、各生态方案地表沉积与石板质感（`fieldwork`）、苇沼渡口栈道与湿岸（`marsh`）、估计法线与环境/局部光 |
| `surface.gdshader` | 河岸、桥、固定景物的纹理光照 |
| `water.gdshader`、`river_water.gdshaderinc`、`river_material.gdshaderinc` | 连通水格的流向与沿河距离、23 种水面题材常量与共享流向参数、各方案水面材质、岸边反光与崖口收光 |
| `foliage.gdshader` | 根部固定的顶点风动、植被光照 |
| `air.gdshader` | 外围薄雾和漂浮微粒，边缘平滑淡出 |
| `actor.gdshader` | 角色沿场景主光提亮向光侧一个原画像素，区分衣甲折面与背光边，受击闪光沿用独立材质。脚下短影由战斗视图投影当前动画帧 |
| `glow.gdshader` | 叠加式局部暖光晕 |
| `samurai_spring.gdshader` | 2.5D 武士空岛参考预览场景（`samurai_floating_island.tscn`）专用水纹与云雾 Shader |

控制器 `scripts/battle_art/board_art_effects.gd` 为每张地图创建独立 ShaderMaterial，共享 Shader 代码。图层置于宿主背景之后、单位和界面之前；不开全屏后处理，不改变角色贴图或 UI 颜色。依据地图生成的R 水域 / G 软阴影 / B 材质过渡场 / A 材质与变体编码 ImageTexture 只存在内存，随地形缓存更新，不生成正式图片素材。

`board_origin`、`cell_size`、`map_size` 把图元统一转换为逻辑格坐标；灯光、波纹、湿润与阴影不随缩放漂移。每图最多 32 个局部灯源，手动灯笼优先，外围按长度增加灯笼。Shader 使用显式 `clock_seconds`，不用内置 TIME；关闭动态、减少动态或测试设置固定时间时全部动态同时冻结。隐藏宿主暂停推进时间。关光影时回退现有贴图绘制。

风动植被的顶点 COLOR.a 编码根部权重，顶点阶段恢复可见 alpha；贴图透明度保留。`primitive_tint` 从顶点传递，fragment 单独读取原始 TEXTURE，避免重复乘纹理。有关 CanvasItem 的 COLOR/TEXTURE 行为参考 [Godot 官方文档](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html)。

这些效果用 2D 贴图和估计法线表现立体感，未增加真实高度、物理流体或实时遮挡几何。水面不改变实际河形；手动装饰不创建碰撞。当前已在 macOS Apple M3 / Godot 4.7.2 Compatibility 原生渲染验证，其他设备性能需实测。

验证入口：`tests/battle_art/test_board_effects.gd`（材质隔离、开关、时钟、缓存、遮罩与保存），`tools/backgrounds/capture_board_shaders.gd`（原生编译、实际画面与冻结帧像素一致性）。截图、动态帧和采样性能存于 `.local/artifacts/board-shaders/`，不作为运行依赖。

正式远征镜头改变 `board_origin` 与 `cell_size`，不重建地图计划或遮罩；水面、投影、装饰共享该变换，粒子在格坐标中运动。HUD 独立于世界坐标，摄像机输入与验收见 [战斗表现说明](../../../docs/battle/COMBAT_PRESENTATION.md)。

材质过渡使用现有地面图集，蓝通道是按材质接缝缓存生成的平滑距离场，alpha 通道在格中心采样以读取材质与变体。木纹与砂砾在约一格宽的区域互相渗透，上下边缘与外围也衔接。静态世界坐标扰动避免直边和重复锯齿，颜色不再依赖亮度阈值把中心涂成整片浅色。`test_board_effects.gd` 检查连续过渡、干净的材质内部及上下端衔接。
