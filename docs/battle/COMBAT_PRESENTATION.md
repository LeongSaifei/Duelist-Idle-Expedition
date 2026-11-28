# 正式远征角色与战斗表现

[战斗导航](README.md) · [远征布局与美术手册](MAP_THEMES.md) · [关卡美术编辑器](MAP_ART_EDITOR.md)

在 Godot 打开 `scenes/dev/battle/combat_preview.tscn` 按 **F6** 可直接预览（空格暂停、R 重播）；预览使用正式 `expedition_battle.gd` 与固定种子远征模型，独立初始化队伍，不读写玩家存档。

## 战场 HUD、镜头与五拍捷报结算

- **纯净战势 HUD（`scripts/views/expedition/expedition_battle_layer.gd`）**：开战后隐藏准备区并占满 `1120 × 700` 无顶栏视口；移除四角黑框与重复血条，仅顶部中央悬一条 6px 朱砂 vs 靛青/鎏金战势拉锯条（双队并行远征时随队名与参战名单 `roster_line` 区分甲队/乙队，见 [双队并行远征](../gameplay/parallel-teams.md)）；波次切换采用无缝干刷水墨波次带；右上角三键控条（倍速 / 暂停 / 防误触二次确认撤退）常态淡隐（`0.42`），悬停、聚焦、暂停或倍速时自然显亮。
- **镜头操作**：
  - 滚轮：围绕光标缩放（65%～300%）；初始以 225% 为目标并按交战单位包围盒与北侧最高物件自动适配留白。
  - 中键拖动：平移战场；松开、失焦或进入结算时停止。
  - `F` 键：按当前存活单位重新取景；玩家手动缩放与拖动在快照刷新与切波期间保留。
  - 地面、岛体、桥、建筑、角色、投影、飘叶与水面共享同一棋盘变换；远景富士与前景云海保持弱视差，HUD 独立于世界缩放。
- **五拍电影感双轴凯旋捷报结算**：
  1. 战场升起金色凯旋光柱与暖金光屑；
  2. 左右胡桃木卷轴由中央向两侧真实展卷（`clip_contents`，不拉伸文字）；
  3. 实体朱泥/墨泥大印（「胜」「惨」「败」）1.85× 砸落盖印，伴随卷轴微震、飞墨微粒与木印音效；
  4. 活体像素队员列阵木台依次挥刃致意，最高输出冠以金穗「殊勋」签并滚数展示输出；
  5. 战利品木盘随落印轻弹浮现（若本场有新遭遇或新击败魔物，附「图鉴新收录」按钮直达 [异闻图鉴](../UI/codex-system-design.md)），下方提供返回地图 / 编队 / 重玩 / 下一关出口。

## 角色尺度、受击反馈与地表衔接

- **统一体型标尺**：依据实际非透明 `idle` 轮廓计算（不受原画留白或分辨率影响，不改核心碰撞体）；人物基准为 0.95 格，魔物读取图录标定的逻辑身体高度，保留小型单位（如鼠类 0.26×、蝙蝠 0.40×）、悬浮单位与巨兽体型差异，同一造型不因阵营或首领标记改变缩放。
- **遮挡、材质与血条**：角色脚底固定于逻辑地面坐标并按统一 Y 排序遮挡；`assets/shaders/battle/actor.gdshader` 为每名角色独立采样棋盘主光/环境色与向光边提亮。血条采用玉绿 / 灰蓝与暗墨槽，前端以方印（友方）/ 尖印（敌方）在低血变红时仍保持阵营辨识；扣血保留砂金残影，拥挤时自动上移并附细引线，小型敌军配有脚底阵营提示。
- **精准轮廓受击与反馈**：
  - `scripts/battle_art/impact_silhouette.gd` 按帧缓存目标精灵 Alpha 位图轮廓，使箭矢与近战落点精准贴合目标真实像素边缘；火球按爆炸半径在落点展开光圈。
  - 受击触发不透明像素暖白闪光（跨快照去重）与脚底为轴的短促后仰；`expedition_battle.gd` 展示错落跳字伤害（上限 `14` 条，不修改镜头或数值），并经 `scripts/views/shared/ui_audio.gd` 播放程序化战斗音效（刀锋、箭矢、重击、火球、倒地、波次战鼓）。
  - 切换波次时在新波敌人入场点留下约半秒地表痕迹（苇沼湿纹 / 霜地碎雪 / 常规尘粒）。开启「减少动态效果」会收住后仰与入场痕迹，保留清晰命中光点与波次文字更新。
- **地面过渡与河道**：木地与砂地通过每格 12 采样的静态有符号距离场做窄幅曲线过渡，溪流沿纵向柔和摆动并配稀疏卵石簇与独立石桥；30 套美术方案与 13 张正式布局的详细规则见 [远征布局与美术手册](MAP_THEMES.md)。

## 验证与录制

```sh
Godot --headless --path . --script tests/battle_art/test_battle_camera.gd
Godot --headless --path . --script tests/battle_art/test_combat_presentation.gd
Godot --headless --path . --script tests/battle_art/test_board_art.gd
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/backgrounds/capture_combat_presentation.gd
Godot --path . --script tools/backgrounds/capture_battle_camera.gd
```

专项检查覆盖镜头缩放平移与 HUD 隔离、像素体型比例、镜像脚底、拥挤血条、命中去重、跨波换造型、死亡淡出与清理；原生录制输出至 `.local/artifacts/`，不作为运行资源。
