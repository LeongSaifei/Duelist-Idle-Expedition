# 人类角色简约像素重绘

[角色资料说明](README.md) · [动画与美术资料](../README.md) · [素材表](sprite_list.xlsx)

本轮完成后期31位人类角色及41个附属特效资源；原前38号素材与已确认的时灵法师造型保持不变。
正式PNG共1559张：角色动作1332张、附属特效227张。

![正式场景总览](previews/humans_simple_20261110/overview.png)

[待机动画总览](previews/humans_simple_20261110/overview.gif)包含31位本轮角色与时灵法师基准，来自Godot正式场景，共用3倍世界比例。

## 统一标准

- 主动作8个独立姿势、受击4姿势、职业特殊动作6姿势；沿用原动作命名、总时长和循环设置。
- 各角色全动作共享最多18色；透明硬边，无色调、锐化、辉光等后期滤镜。
- 保留各职业原定身体净高38–61逻辑像素；本体162×162逻辑画布、根(81,101)，实际2倍资源、场景scale=0.5。
- 身体标尺、脚底接触点与特效落点均保存在手工标注文件；不按透明包围盒逐帧拉伸。
- 保留14处原有透明结束状态及其不可见停留时长；这些结束帧不是缺图。
- 战斗移动兼容run、walk、runfast、float和hover；没有原移动动作的角色新增Run。

## 素材位置

正式PNG位于`assets/sprites/Humans/<职业>/<角色>/`；Godot资源位于`assets/animations/characters/Humans/<职业>/<角色>/`。
每位角色的母图、实际生图记录、锚点标注、导出清单、正式场景动画预览位于下表的工作目录。

| 编号 | 角色 | 身体净高 | 正式PNG | 工作目录与预览 |
| ---: | --- | ---: | ---: | --- |
| 47 | 重弩士 · Ballista | 48px | 38 | [Ballista](concepts/Ballista/simple_pixel_20261109/README.md) · [动画](concepts/Ballista/simple_pixel_20261109/preview.gif) |
| 48 | 荒原陷捕 · Trapper | 40px | 56 | [Trapper](concepts/Trapper/simple_pixel_20261109/README.md) · [动画](concepts/Trapper/simple_pixel_20261109/preview.gif) |
| 49 | 风行者 · Windrunner | 40px | 45 | [Windrunner](concepts/Windrunner/simple_pixel_20261109/README.md) · [动画](concepts/Windrunner/simple_pixel_20261109/preview.gif) |
| 50 | 剧毒使 · Poisoner | 38px | 55 | [Poisoner](concepts/Poisoner/simple_pixel_20261109/README.md) · [动画](concepts/Poisoner/simple_pixel_20261109/preview.gif) |
| 51 | 决斗家 · Duelist | 48px | 44 | [Duelist](concepts/Duelist/simple_pixel_20261109/README.md) · [动画](concepts/Duelist/simple_pixel_20261109/preview.gif) |
| 66 | 符文魔剑 · Spellblade | 50px | 54 | [Spellblade](concepts/Spellblade/simple_pixel_20261109/README.md) · [动画](concepts/Spellblade/simple_pixel_20261109/preview.gif) |
| 67 | 异端审判 · Inquisitor | 52px | 46 | [Inquisitor](concepts/Inquisitor/simple_pixel_20261109/README.md) · [动画](concepts/Inquisitor/simple_pixel_20261109/preview.gif) |
| 69 | 火炮重手 · Cannoneer | 48px | 43 | [Cannoneer](concepts/Cannoneer/simple_pixel_20261109/README.md) · [动画](concepts/Cannoneer/simple_pixel_20261109/preview.gif) |
| 70 | 训鹰猎侠 · Falconer | 42px | 59 | [Falconer](concepts/Falconer/simple_pixel_20261109/README.md) · [动画](concepts/Falconer/simple_pixel_20261109/preview.gif) |
| 71 | 怪盗幻影 · PhantomThief | 38px | 48 | [PhantomThief](concepts/PhantomThief/simple_pixel_20261109/README.md) · [动画](concepts/PhantomThief/simple_pixel_20261109/preview.gif) |
| 86 | 铁拳武僧 · IronFist | 50px | 54 | [IronFist](concepts/IronFist/simple_pixel_20261109/README.md) · [动画](concepts/IronFist/simple_pixel_20261109/preview.gif) |
| 87 | 狂人药剂 · MadChemist | 42px | 61 | [MadChemist](concepts/MadChemist/simple_pixel_20261109/README.md) · [动画](concepts/MadChemist/simple_pixel_20261109/preview.gif) |
| 88 | 灵风行者 · WindDancer | 40px | 46 | [WindDancer](concepts/WindDancer/simple_pixel_20261109/README.md) · [动画](concepts/WindDancer/simple_pixel_20261109/preview.gif) |
| 89 | 纵火先锋 · Pyromaniac | 48px | 52 | [Pyromaniac](concepts/Pyromaniac/simple_pixel_20261109/README.md) · [动画](concepts/Pyromaniac/simple_pixel_20261109/preview.gif) |
| 97 | 浪人 · Ronin | 50px | 50 | [Ronin](concepts/Ronin/simple_pixel_20261109/README.md) · [动画](concepts/Ronin/simple_pixel_20261109/preview.gif) |
| 98 | 破军 · Kensei | 52px | 50 | [Kensei](concepts/Kensei/simple_pixel_20261109/README.md) · [动画](concepts/Kensei/simple_pixel_20261109/preview.gif) |
| 99 | 禁卫 · Guardian | 52px | 50 | [Guardian](concepts/Guardian/simple_pixel_20261109/README.md) · [动画](concepts/Guardian/simple_pixel_20261109/preview.gif) |
| 100 | 十字军 · Crusader | 52px | 50 | [Crusader](concepts/Crusader/simple_pixel_20261109/README.md) · [动画](concepts/Crusader/simple_pixel_20261109/preview.gif) |
| 101 | 执旗官 · Banneret | 50px | 48 | [Banneret](concepts/Banneret/simple_pixel_20261109/README.md) · [动画](concepts/Banneret/simple_pixel_20261109/preview.gif) |
| 102 | 火炎术士 · Pyromancer | 61px | 54 | [Pyromancer](concepts/Pyromancer/simple_pixel_20261109/README.md) · [动画](concepts/Pyromancer/simple_pixel_20261109/preview.gif) |
| 103 | 雷鸣术士 · Electromancer | 61px | 42 | [Electromancer](concepts/Electromancer/simple_pixel_20261109/README.md) · [动画](concepts/Electromancer/simple_pixel_20261109/preview.gif) |
| 104 | 执政官 · Archon | 61px | 48 | [Archon](concepts/Archon/simple_pixel_20261109/README.md) · [动画](concepts/Archon/simple_pixel_20261109/preview.gif) |
| 105 | 狙击手 · Sharpshooter | 40px | 54 | [Sharpshooter](concepts/Sharpshooter/simple_pixel_20261109/README.md) · [动画](concepts/Sharpshooter/simple_pixel_20261109/preview.gif) |
| 106 | 夜行猎手 · Nightstalker | 38px | 50 | [Nightstalker](concepts/Nightstalker/simple_pixel_20261109/README.md) · [动画](concepts/Nightstalker/simple_pixel_20261109/preview.gif) |
| 107 | 影忍 · Shinobi | 38px | 53 | [Shinobi](concepts/Shinobi/simple_pixel_20261109/README.md) · [动画](concepts/Shinobi/simple_pixel_20261109/preview.gif) |
| 108 | 醉拳宗师 · DrunkenFist | 50px | 56 | [DrunkenFist](concepts/DrunkenFist/simple_pixel_20261109/README.md) · [动画](concepts/DrunkenFist/simple_pixel_20261109/preview.gif) |
| 109 | 禅心尊者 · ZenMaster | 58px | 48 | [ZenMaster](concepts/ZenMaster/simple_pixel_20261109/README.md) · [动画](concepts/ZenMaster/simple_pixel_20261109/preview.gif) |
| 110 | 虎拳煞 · TigerClaw | 50px | 50 | [TigerClaw](concepts/TigerClaw/simple_pixel_20261109/README.md) · [动画](concepts/TigerClaw/simple_pixel_20261109/preview.gif) |
| 111 | 萃毒师 · Toxicologist | 42px | 59 | [Toxicologist](concepts/Toxicologist/simple_pixel_20261109/README.md) · [动画](concepts/Toxicologist/simple_pixel_20261109/preview.gif) |
| 112 | 投弹工匠 · Bapper | 40px | 48 | [Bapper](concepts/Bapper/simple_pixel_20261109/README.md) · [动画](concepts/Bapper/simple_pixel_20261109/preview.gif) |
| 113 | 鸟嘴医者 · PlagueDoctor | 58px | 48 | [PlagueDoctor](concepts/PlagueDoctor/simple_pixel_20261109/README.md) · [动画](concepts/PlagueDoctor/simple_pixel_20261109/preview.gif) |

## 可追溯修复

Windrunner倒地003去除角落杂点、Pyromancer陨石移动005提取真实透明背景，均使用单独记录的内置生图编辑结果。raw原图保持不变，实际采用的母图指向technical_repairs/，并保留编辑前记录、提示词、参考图和SHA256。
Shinobi手里剑和Toxicologist飞瓶循环各使用5个获接受的独立姿势，并保持原循环时长。各有一张候选母图被生图服务拦截，未作为正式帧入库；对应记录保存在generation_failures/，没有用复制帧或变形补齐。

## 历史与复现

上一版正式素材与登记表保存在`archive/character_revisions/humans_simple_20261109/`。Windrunner透明边缘修复前另存于`archive/character_revisions/windrunner_pixel_cleanup_20261110/`。原始素材归档`archive/character_assets_20261026/`保持不变。
重新生成运行资源应从本轮各角色animation.json导出逻辑母版，再通过C流程生成2倍PNG；不要从旧归档重建本轮造型。processing字段记录18色、硬边透明与128阈值，供后续重建沿用。
登记表：[`sprite_list.xlsx`](sprite_list.xlsx)。本轮不修改角色数值、技能实现或职业机制。

## 验证

- 素材目录规范检查通过；2893张全局正式PNG与228个资源引用一致。
- 本轮1559张PNG中14张为原有透明结束状态；所有角色/特效各自共用最多18色，透明度仅0/255。
- 31位角色正式Godot资源：4579项动画、比例、锚点、时长与纹理检查，0失败。
- 游戏回归1280项、图鉴检查1469项、移动兼容27项，均0失败。
- 素材处理与发布35项Python测试通过；发布器拒绝仅大小写不同的纹理路径，防止同名文件误删。
- 从当前母图重建74个资源、1607张PNG（含时灵法师基准），与正式PNG逐字节一致。
- 2982个非本轮运行文件、9212个原始归档文件保持字节一致；登记表保留76个公式及706条无关动画记录与样式。
