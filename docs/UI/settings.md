# 设置页面

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [营地天气与四季](../gameplay/CAMP_WEATHER.md)

「旅途设置」在 `1120 × 700` 无顶栏管理窗口中采用全画幅 **「像素书斋案台 + 左右对开精装和纸手记」**：底层由 `560 × 350` 整数像素精绘胡桃木拼板书案、左上角画外行灯暖晕、青瓷双峰笔山与竹毫毛笔、包浆黄铜镇纸、硬封布面与隅金具铜角、多层书口叠页、中缝和綴じ丝线与赤锦书签流苏，以及右下隅角篆文「旅」朱印落款与衬线卷号（`卷一`～`卷五`），并叠加随营地昼夜与雨雪实时响应的像素光影着色器（`settings_desk.gdshader`）。全页遵循 [视觉设计规范](design-principles.md)，零外框描边，双字族排版（Noto Serif SC 标题与 Noto Sans SC 正文），全站图标与像素场景统一使用 `TEXTURE_FILTER_NEAREST`。

## 左右对开结构与五卷内容

手记左页承载克制的「旅途设置」卷首标题、织锦和纸目签、直接落于手工和纸上的 **2× 整数像素案头器物图鉴（`SettingsFolioIllustration`）**（无外框色盒、无重复文案），以及底部的浅古铜朱印「开发者模式」机关扣；右页彻底去除多层卡片套盒，直接以朱点与淡墨栏线在手工和纸上排版，配置行带微弱和纸暖晕悬停反馈，切卷配轻量纸页过渡动画与 `UIAudio` 纸声/木栓声（开启「减少动态效果」时自动静默）：

- **显示偏好**（左页 `视窗示意`：2× 像素微缩屏，实时联动桌面视窗比例、置顶朱针与飘叶动效）：
  - 画面与常驻：营地尺寸（`100%` / `85%` / `70%` / `50%` 雕木下拉牌）、帧率一键双档分段木牌（`60 | 30 节能`）、窗口置顶（双木栓并排：`营地` / `管理窗`）、减少动态效果（杉木/朱砂推栓开关）。
  - 声响与微音：主音量（可点击一键静音/恢复原音量的 2× 像素古铜铃 + 古铜游标滑块 `0%–100%`，松手自动轻鸣试音并统一控制全局总线）、音效通道（双木栓并排：`微音效` 与四季 `环境声`）。
  - 窗口收纳：恢复窗口布局、收为小悬浮窗、隐藏到托盘，以及右上角轻印章链接「恢复默认偏好」（重置显示、帧率、置顶、声响与环境声偏好，不影响旅团存档）。所有偏好即时生效并独立写入 `PreferencesStore`，整页零滚动一屏呈现。
- **天象气候**（左页 `观象仪盘`：2× 像素实时日晷天弧 + 随风速风向摆动的案头风旗）：
  - 今日历候：撕页日历卡、实时气候与风况、像素气象图标（`20 分/日`），以及右上角轻印章链接态直达第 7 页的「完整历书」入口（底线贯通不割裂）；下方为默认开启的「雷声与闪电」杉木推栓开关。
  - 天象校准（开启「开发者模式」后展开）：日期、季节/17 种天气/风向（统一以「自动」恢复默认），右上角「全部恢复自动」一键重置，以及 5 组定制 2× 像素古铜游标指针与光谱轨（带刻度的风/雨/雪轨、含 `0°C` 刻度的冷暖色温气温轨、含 `卯/午/酉` 刻度的 24 小时天色时刻轨）。天气规则见 [营地天气与四季](../gameplay/CAMP_WEATHER.md)。
- **旅团档案**（左页 `封缄卷宗`：2× 像素二重菱纹朱印卷轴，实时反映自动保存/暂停/异常与旧档卷轴状态）：
  - 当前进度顶栏右侧集成克制的「导出 · 导入 · 目录」印章工具链（导入需二次确认并严格校验/迁移，覆盖前自动留存旧档备份），下方为内凹和纸存档摘要条、保存状态，以及主行动排仅留的 `立即保存`（朱印主钮）与 `保存并退出`（象牙木牌次钮）。
  - 下方并排齐平的「旧档回溯」（展示最近留存的本地时间戳）与朱砂洗底的「重新启程」（保留原有二次确认、旧档留存与控制器命令）。
- **操作指南**（左页 `案头捷径`：2× 像素象牙鼠标与微缩窗口收起示意）：
  - 界面切换（1～8 等比例正方形实体键帽，完整覆盖远征至异闻图鉴）、战场镜头（滚轮/中键/`F`）、窗口操作（`Esc` 与像素图标键帽：`拖动桌面窗口`、`切换小悬浮窗`）。
- **开发工具**（左页 `大福算盘`：2× 像素菱珠和式木算盘，随经济测试状态拨珠演算；开启「开发者模式」后显现）：
  - 经济模拟（开启态转为古铜金漆高亮）、打开账单目录、清理测试补给，以及落于行距对齐的和风红栏大福账纸面上的「账目流水」。

全页面统一锁定 `1120 × 700` 单一标准画布比例，各分类独立保存滚动位置，切换与快照刷新均不重建控件。

## 文件与绑定

| 文件 | 职责 |
| --- | --- |
| `scripts/views/settings_desk_art.gd` | `560 × 350` 像素胡桃木案台、文房边景、精装手记、隅金具、叠页、书签带与篆文朱印绘制 |
| `assets/ui/shaders/settings_desk.gdshader` | 像素网格量化窗光、角落行灯暖晕、飘尘与昼夜/雨雪色温响应 |
| `scripts/views/settings_folio_art.gd` | 左页五卷实时器物预览（视窗比例、观象仪、封缄印谱、捷径图谱、大福账算盘） |
| `scenes/ui/pages/settings_page.tscn` | 五卷控件树、统一文案与等比例键帽、`game_ref` / `game_action` 绑定 |
| `scripts/views/settings_page.gd` | 双页排版、织锦目签、黄铜启封扣、雕木下拉、光谱游标、大福账样式与 `reveal_control` 深链接 |
| `scripts/views/game_view.gd` | 全幅案台窗口适配、偏好/存档/经济实时预览联动、音效与动效绑定 |

页面保留原有关键节点路径与元属性绑定（`UiScale`、`Pinned`、`Motion`、`ResetWindows`、`SetCompactButton`、`EmitSaveButton`、`ConfirmNewGameButton`、`RequestQuitButton`、`EconomyToggle`、`EconomyLog`、`EconomyRepair`、`AdvancedToggle`）。

## 验证

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . --script tests/ui/test_settings_redesign.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/ui/test_settings_redesign.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/ui/test_ui_refinement.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/test_runner.gd
python3 tools/check_asset_layout.py
```
