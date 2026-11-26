# 武士风界面动效与程序化音效

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [统一主题](samurai-theme.md)

动效与音效以克制的物理材质反馈为核心：不延迟操作、不改变按钮命中区域或文字缩放，遵循 [设计理念与视觉规范](design-principles.md)。

## 界面反馈与过渡

| 触发 | 表现 | 时长 / 约束 |
| --- | --- | --- |
| 鼠标进入 / 键盘聚焦 | 顶沿 `2px` 克制受光高光 / 无障碍焦点环（弃用科技扫光与外描边） | 约 120 ms |
| 按下有效按钮 | 顶部内凹压暗阴影 + `1.5px` 垂直物理沉降（朱泥主按钮附加 `0.15s` 印边压实感，禁止白闪/波纹） | 约 150–180 ms |
| 页面 / 角色切换 / 抽屉开关 | 障子门淡入或平滑滑入 | 约 160 ms |
| 绘马悬停 / 历书翻页 | 绕顶部挂绳孔轻摆 / 和纸翻页过渡 | 连续微摆 / 短过渡 |
| 弹窗打开 / 提示出现 | 内部纸面或悬浮提示条淡入，外层底色保持稳定 | 120–140 ms |
| 资源更新 / 库房入库 | 数字与图标微亮；库房货格弹跳与木牌 `+N` 浮字 | 220 ms |

营地建筑保持固定布局与透明点击区，禁用按钮不播放按下反馈。**减少动态效果**开启后会立即停止 Tween、冻结环境时钟与Shader动态、静默装饰过渡并恢复稳定静态层次；隐藏窗口不推进动画。

## 程序化和风微音效与自然环境音

全部音频均由代码实时/按需合成 PCM 缓冲，**零外部音频文件**，受 **设置 → 显示偏好** 的 **主音量（`0%–100%`，点击古铜铃可一键静音/恢复，松手轻鸣试音）** 统一控制；无头测试与隐藏窗口自动静默：

- **界面与战斗微音效（`scripts/views/ui_audio.gd`）**：22.05kHz 短音，含桧木轻叩（`wood`）、宣纸翻页（`paper`）、朱漆落印、绘马轻碰（`ema_hover`）、功绩领奖五音递进轻铃（`CLAIM_PITCHES`）及战斗刀锋/箭矢/重击/火球/倒地/战鼓音效，带独立防抖冷却，可在设置页「微音效」单独开关。
- **自然白噪音环境音（`scripts/views/camp_ambient_audio.gd`）**：11.025kHz 无缝循环合成檐下雨声、竹松微风/寒风与平静夏夜虫鸣，按营地实时降水、风力、季节与昼夜平滑混音，可在设置页「环境声」单独开关。

## 帧率策略与图标动画

- **帧率控制**：可在设置页通过分段木牌切换 `60 FPS` 或 `30 FPS 节能`；默认交互、管理窗口或弹窗打开时使用 60 FPS，返回仅显示营地条且 400ms 无交互后自动降至 30 FPS 节能。
- **62 枚图标专属动画**：每枚 16 帧（共 992 帧），由 `icon_animation_player.gd` 按按钮独立时钟播放，采用 `TEXTURE_FILTER_NEAREST` 近邻像素采样，不移动文字与点击区；编译与资产说明见 [图标动画资源](../../assets/animations/icons/README.md)。
- **浮纸卡片与远征绘卷**：浮纸卡片由 `character_card.gd` 通过 `ui_custom_feedback` 独立处理微倾与软阴影；远征绘卷的显式时钟与冻结机制见 [远征整备](expedition-preparation.md)。

## 实现入口与验证

核心脚本：`scripts/views/ui_motion.gd`、`ui_button_feedback.gd`、`ui_audio.gd`、`camp_ambient_audio.gd`。

```sh
Godot --headless --path . --script tests/ui/test_ui_motion.gd
Godot --headless --path . --script tests/ui/test_icon_animations.gd
Godot --path . --script tools/ui/probe_ui_responsiveness.gd -- --smoke-test
```

早期原生动效参考录屏已归档至 `archive/ui/legacy_doc_previews_20261127/docs/UI/ui-motion-preview.gif`（如需按现行界面重录，可运行 `tools/ui/record_ui_motion.gd` 与 `encode_ui_motion.py`）。
