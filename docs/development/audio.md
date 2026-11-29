# 游戏音频：分轨、配乐与招式声音

## 在游戏里试听

按 `8` 打开图鉴，进入已解锁的角色条目，点击右页角色或动作签。同一招在图鉴和远征中使用同一份合成配方。图鉴试听受「微音效」控制，远征出手与命中受「战斗声」控制。想听清出手的第一下，可在设置中调低「背景音乐」，保留主音量。[声音设置](../UI/settings.md#配乐与混音)

| 对照 | 听什么 |
| --- | --- |
| 重弩士、风行者、训鹰猎侠 | 重弩士有低弦和木机落响。风行者的第二式用更紧凑的连矢节奏。训鹰猎侠的弓击中夹有短促鹰鸣。 |
| 地狱恶犬、天灾巫妖 | 分别比较各自的普通攻击和冥火吐息、极寒风暴。恶犬保留低吼并延长火息，巫妖保留高音碎冰并在施法末尾追加冰裂。 |
| 本阵、历书、远征 | 用 `3` 和 `7` 对照庭院管乐与历书钟音。舆图按视口所在地域选曲，布阵和结算按关卡所属地域选曲。正在观看的战斗使用共用战斗曲。战场美术方案暂不参与配乐选择。 |

## 分轨与播放入口

四条子总线汇入 `Master`。设置里的主音量滑块松手试音直接走 `Master`，可用它判断总输出是否正常。音频偏好单独保存在 `user://interface_settings.cfg`。[总线布局](../../assets/audio/default_bus_layout.tres) · [AudioService](../../scripts/services/audio_service.gd) · [偏好字段](../../scripts/services/preferences_store.gd)

| 总线 | 输入与控制 | 偏好键 |
| --- | --- | --- |
| `Master` | 全部声音、主音量试音 | `master_volume` |
| `BGM` | 场景配乐与战斗配乐 | `bgm_volume` |
| `UI` | 翻页、材料、成长、领奖、图鉴试招 | `ui_sfx_enabled`、`ui_volume` |
| `SFX` | 战场出手、命中、波次、倒地和结算 | `battle_audio_enabled`、`sfx_volume` |
| `Ambient` | 营地天气、檐滴、雷鸣与远征地域声景 | `ambient_audio_enabled`、`ambient_volume`；雷暴另受 `thunder_enabled` 控制 |

`GameView._sync_audio_context()` 汇总桌面条、管理窗与对话窗的可见状态。所有窗口隐藏或最小化后总输出静默。两窗并存时共享一个配乐播放器组，每首曲目在本次会话内分别记住拍位。夜间和「减少动态效果」会收起部分配器；后者仍保留重击、倒地等听觉反馈。[窗口与音频状态](../../scripts/views/shared/game_view.gd) · [配乐播放与后台音色准备](../../scripts/views/shared/camp_music.gd)

所有场景共用双路配乐播放器。新曲在后台准备好后从旧曲的下一拍接入。两首曲子在约 1.25 秒内同时推进，音量以等功率曲线交叠淡入淡出。连续换页时保留最新的选曲请求。场景无需配乐时传空曲目，旧曲渐弱后停止。非循环曲目播完且没有接续曲目时，余音渐弱收尾。显式静音和窗口隐藏时立即静音。

舆图拖动、滚动和镜头滑行期间继续播放当前曲目。视口停止移动约 350 ms 后，将最后停留的地域交给同一套配乐切换机制。

## 新增或修改角色招式

1. 从角色图录取完整造型 ID 和动画名。例如地狱恶犬的吐息键为 `actor:Monsters/Inferno/Hellhound:flame_breath`。同职业的角色可有不同造型，同一造型的 `attack`、`attack2` 和具名动画也可发出不同声音。中文名用于展示。[角色图录](../../assets/characters/gallery_catalog.json) · [角色名与招式说明](../../data/character_almanac.json)
2. 在 `CharacterFoley.PROFILES` 中登记主音色、副音色、基准频率（Hz）、节奏型，以及可选的进攻动画。地狱恶犬的配置为 `["growl", "flame", 146, "swell", "flame_breath"]`。音色键来自 `TIMBRES`，节奏键来自 `RHYTHMS`。节奏中的三元组依次是起音秒数、相对音高、力度。先让同职业角色在材质或节奏上拉开差别，再调音高。[角色拟音配方与合成](../../scripts/views/shared/character_foley.gd)
3. 战场在模拟出手序号更新后选择攻击动画。配置中的可选进攻动画须存在于该角色的 `SpriteFrames` 才会加入轮换。音效取本次实际动作，在出手时发声；箭击、甲片撞击或火球爆炸由后续命中事件触发。招式配音属于表现层，伤害与命中时机由模拟决定。治疗、格挡等图鉴演示动作可以单独试听。[动画选择](../../scripts/views/expedition/expedition_unit_canvas.gd) · [出手与命中](../../scripts/views/expedition/expedition_battle.gd) · [图鉴演示](../../scripts/views/codex/codex_page.gd)
4. `UiAudio` 按造型与动作首次合成 22.05 kHz PCM，最多缓存 64 个角色动作音色。角色提示按总线与招式键分别冷却 110 毫秒。8 个音效播放器共享优先级：普通出手优先让位，连招或具名动作可压过普通出手，重击、首领提示和倒地更高，胜负提示最高。调整混音时同时试听一次独立演示和一次多人交锋。[播放、缓存与抢占](../../scripts/views/shared/ui_audio.gd)

## 新增场景配乐或器物音效

- **配乐。** 在 `music_scores.gd` 的 `TRACKS` 中编写曲谱，并核对 `GameView._sync_audio_context()` 选用的地点键。每格是一个八分音符。主旋律与应答用正数表示 MIDI 音高，`0` 休止，`-1` 延音；低音表中 `0` 表示根音，`-1` 才是休止。琶音与鼓点的格数要和该曲每小节的脉冲数一致。当前 26 首均以十六小节为一轮，默认循环，可用 `loop: false` 播放一轮后收尾。[乐谱及记谱说明](../../scripts/views/shared/music_scores.gd) · [合奏与打击乐](../../scripts/views/shared/music_ensemble.gd)
- **器物。** 对连续接触的声音，在 `ProceduralFoley.CONTACTS` 编写各次接触的起音秒数、材质、力度和调音倍率。例如 `coin_spill` 有三次依次变轻的钱币碰响。此类音效启动时预生成三个变体。将动作接到页面已有的 `sound_requested`，并核对所属页面契约与路由。战场声音由 `play_expedition()` 分到 `SFX`，远征整备操作走 `UI`。[材质与接触序列](../../scripts/views/shared/procedural_foley.gd) · [本阵事件契约](../../scripts/contracts/camp_contract.gd)
- **环境。** 营地与远征各有环境声后端。天气底噪、檐滴、雷声和地域声景从各自后端进入 `Ambient`，单独调低背景音乐仍能听清环境。[营地环境声](../../scripts/views/camp/camp_ambient_audio.gd) · [雷鸣](../../scripts/views/camp/camp_thunder.gd) · [远征环境声](../../scripts/views/expedition/expedition_ambient_audio.gd)

## 验收

按仓库约定在隔离的 `user://` 下运行。无头测试可检查发声请求、乐谱结构、合成数据和偏好迁移；音量平衡、窗口隐藏与混战中的可辨识度需要在原生窗口试听。[测试环境与完整命令](testing.md)

| 验证目标 | 操作与预期 |
| --- | --- |
| 总线与旧偏好 | 运行 `Godot --headless --path . --script tests/architecture/test_core_services.gd`。再分别关闭微音效和战斗声，对照图鉴试招与战场出手。 |
| 动作同步与去重 | 运行 `Godot --headless --path . --script tests/battle_art/test_combat_presentation.gd`。同一快照重复提交时只响一次；隐藏战场后重新打开，期间的攻击不会补播。 |
| 名册覆盖与音色 | 运行 `Godot --headless --path . --script tests/test_runner.gd`，其中包含图鉴专项。实机先比较两个同职业角色，再比较同角色的两招，最后进多人战斗听首领提示与结算。 |
| 配乐与环境 | 运行原生窗口检查 `Godot --path . --script tests/ui/test_bgm_transitions.gd`，检查交叠播放、连续换曲、无接续曲和显式静音。拖动舆图跨过多个地域，停稳后核对最终地域配乐，进入布阵、交战及结算确认对应曲目。分别测试雨天、雷暴开关及全部窗口隐藏后恢复。 |
