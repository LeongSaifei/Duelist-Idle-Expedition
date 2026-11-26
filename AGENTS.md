# 素材整理与归档约定

新增、移动、重命名、归档或重新生成素材之前，先阅读 [素材整理规范](docs/ASSET_ORGANIZATION.md)，并检查仓库现有目录与资源引用。

- **目录与职责分离**：动画资源根目录必须是 `assets/animations/`（复数），禁止创建单数 `assets/animation/`。图标图片按用途分放于 `assets/ui/icons/source/`（原图）和 `assets/ui/icons/frames/`（PNG 帧图集/序列帧），并在 `source/catalog.json` 登记路径，禁止新增 `icons/samurai/` 等风格前缀层。
- **图片与 Godot 资源隔离**：图标 Godot 动画资源放在 `assets/animations/icons/`，PNG/SVG 不得混入；Theme、StyleBox、字体与 Shader 仍留在各自业务目录（`assets/ui/`、`assets/fonts/`、`assets/shaders/`）。
- **现行唯一真相源**：角色现役类别仅限 `Humans` / `Monsters`（灵宠已归档，不得恢复），正式名唯一来源为 `docs/animation/sprite/sprite_list.xlsx`（改动后运行 `tools/sprite_cleanup/sync_character_names.py`）；UI 字体仅使用 `assets/fonts/numerals/`（Crimson Pro / IBM Plex Sans）、`assets/fonts/noto/`（Noto Serif / Sans SC）与 `assets/fonts/runtime/` 封装，禁止回退已归档像素字体。
- **路径变更同步**：移动资源须保留 `.import` / `.uid` 身份，同步更新生成器输出、运行引用、清单、测试与文档，并由 Godot 重新导入；不得改变帧顺序、循环、速度、像素密度、锚点或透明背景（营地建筑保持透明，图标动画只作用于图标）。
- **过时素材归档**：经全仓脚本、场景、测试与 UID 核验零引用的过时素材，应连同 `.import` / `.uid` 按原相对路径归档至 `archive/<category>/<name>_YYYYMMDD/`，并附 `README.md`、SHA-256 `archive_manifest.json`（排除 `.DS_Store`）及更新 [archive/README.md](archive/README.md)。禁止改动受哈希验证保护的历史归档（`archive/character_assets_20261026/`、`archive/retired_familiars_20261111/`）。
- **仓库清洁**：`docs/` 与 `archive/` 均含 `.gdignore`，禁止在 `docs/` 中残留 `.import` / `.uid`；本地缓存、截图与构建产物统一放 `.godot/`、`.tools/`、`.local/`，严禁提交。

# 界面设计与视觉约定

修改或设计任何游戏界面之前，先阅读 [界面设计理念与视觉规范](docs/UI/design-principles.md)，并在后续开发中持续遵守：

- **禁止显性外描边边框**：不要给面板、抽屉、卡片、按钮、木牌、输入框加外线框、像素边框、双线内框或卡片顶部粗横条（仅保留键盘焦点的无障碍高亮环）。层次感必须通过 **物理材质（和纸肌理/木纹）、明度沉降、多层柔和环境光遮蔽（AO）投影与顶部方向高光** 表达。
- **明亮克制、低视觉疲劳**：阅读与交互承载面优先使用暖米和纸配深墨褐字色，避免漆黑底板加高饱和亮色线框；夜景氛围保持通透明度。
- **唯一固定标准窗口尺寸**：所有管理界面统一锁定为唯一固定画布尺寸 `1120 × 700`（管理窗口 `unresizable = true`，小屏显示器按比例整体缩放画布而非重排布局），**不再适配 `760×300` 等最小/窄窗口**，禁止在页面或测试中新增最小窗口/紧凑窗口重排分支。
- **无顶栏纯净窗口**：管理窗口不设顶部标题栏、左侧标题文案与顶部页签按钮条；页面自顶边通铺展示，靠顶沿隐形拖带拖动、桌面营地条（「营地 | 战斗 | 图鉴」顶栏与建筑入口）或数字快捷键 `1–8`（远征 / 居所 / 本阵 / 对战 / 设置 / 功绩阁 / 营地历书 / 异闻图鉴）切页、`Esc` 逐层返回或角部悬停收合关闭。
- **双轨字体与无形拟物**：`display`/`heading`/`section` 由 Crimson Pro（580，`lnum=1`/`tnum=1`）承接数字与拉丁并回退 Noto Serif SC（550），`body`/`action`/`caption` 由 IBM Plex Sans（480，`tnum=1`）承接数字与拉丁并回退 Noto Sans SC（450）；通过昼夜与天气色温穿透、材质专属微动效（绘马轻摆/障子淡入/道场像素展台/木栓开关）与零外部音频文件的程序化微音效（`ui_audio.gd`）/ 自然白噪音（`camp_ambient_audio.gd`）营造沉浸感，且严格响应「减少动态效果」、隐藏窗口静默与 60/30 FPS 节能策略。
- **底层原语与全像素图标统一**：所有颜色、五级按钮（`PrimaryButton`/`Button`/`QuietButton`/`TabButton`/`DangerButton`）、无描边木栓开关（`CheckButton`）、内凹输入框（`LineEdit`）与滑块/滚动条必须走 `scripts/views/ui_theme.gd` + `assets/ui/game_theme.tres`（由 `tools/ui/build_codex_theme.gd` 重建）唯一真相源，禁止页面私造内联 SVG 或散落色号；全站 UI 图标（24×24 像素 SVG + 16 帧像素图集）与气象/季节图标（16×16 像素）统一采用和风器物意象与 `TEXTURE_FILTER_NEAREST` 近邻采样。
- **场景沉浸与职责清晰**：拒绝「统一背景 + 顶部标题栏 + 四宫格表单」的办公软件排版；本阵保持全屏活态庭院 + 底部檐廊条 + 室内三厅/按需悬浮抽屉，居所专注多楼层町家旅团整备（图鉴统一归口独立「异闻图鉴」），文案精简（如纯「招贤」「来访者」，不加多余数量尾缀）。
- **像素风格与透视统一**：场景与道具不必强行复用不合比例或语义的旧素材（可用代码程序化绘制或制作更贴合的专属像素素材），保持近景围合透视、整数倍近邻像素质感与人物等比协调。

# 架构、存档与验收约定

- **MVC 边界与交互安全**：View 只读取 `snapshot()` 副本并发出信号，不直接修改模型或读写存档；所有状态变更经控制器调用 `GameModel.execute()` 并重新校验。启动、读档、切页与调整成员绝不自动触发战斗。
- **存档演进与隔离**：游戏进度现行格式为 `SaveStore.CURRENT_VERSION = 11`（`user://expedition_v1.json`，界面与音频偏好独立存于 `user://interface_settings.cfg`）；新增持久字段须同步更新 `scripts/services/save_store.gd` 白名单校验与旧档平滑迁移。测试、预览与截图工具一律使用隔离存档，禁止读写或覆盖玩家真实存档。
- **变更验证与文档同步**：
  - 素材或路径变更后依次执行 `python3 tools/check_asset_layout.py`、Godot 无头导入（`--headless --path . --editor --import --quit`）与全量回归（`--headless --path . --script tests/test_runner.gd`）；涉及历史归档或角色目录时同步运行 `python3 tools/sprite_cleanup/verify_current.py --archive`。
  - UI 改动须截取实机运行图逐页复核光影、对比度与排版，并通过相应原生/无头回归测试（完整命令见 [检查与验收](docs/development/testing.md)）。
  - 功能、接口、存档版本或目录结构变更后，同步更新对应文档（入口见 [文档导航](docs/README.md)），并确认相对链接有效且 `git diff --check` 无告警。
