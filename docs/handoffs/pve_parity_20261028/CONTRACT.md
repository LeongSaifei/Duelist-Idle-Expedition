# 当前战斗台补齐旧 PvE 功能（2026-10-28）
仓库 D:/notes/session5/practice/Duelist-Idle-Expedition。基线79964279；未提交职业调整必须保留：tank7、warrior24/hp160、mage12、archer15。
用户授权 <=10 个 dsh 新上下文；协调1+实现5+后续独立检查最多2，预留2。禁止再嵌套、Git操作、读取LOCAL_IDEAS.md、改正式游戏/旧scripts/pve/性能夹具和既有point_circle核心。完成写自己任务卡的交接（<=800字）即停。不要读取旧聊天。

## 参考与迁移方式
已从10月24日stash提取最新旧PvE完整实现（含后来的waves、日志10/300、预览、地形），只读参考位于.local/pve_parity_reference/。可工作的种子副本已放tools/battle_lab/pve/，旧路径已基本替换但尚不能运行。
这是把最新point_circle核心接上已确认PvE规则，不允许切回battle_sim.gd旧寻路。旧台/data保持不变。全部新实现位于tools/battle_lab/pve/，保留当前红蓝台并从那里进入PvE测试/编辑，root负责入口与启动脚本。
旧合同在参考docs/PVE_REQUIREMENTS.md、PVE_WAVES_CONTRACT.md、PVE_PREVIEW_CONTRACT.md、PVE_TERRAIN_CONTRACT.md，按任务章节读，不默认全读。用户后续覆盖：战斗固定1x，无倍速；情报预览的时间轴播放倍率可保留（不是战斗倍速）；预览首尾各0.2秒。严格禁止对角缝地图保存、加载、启动，复用tools/battle_lab/scripts/map_legality.gd。

## 统一接口
本轮采用旧PvE schema_version=1关卡/阵容结构，支持waves、terrain。JSON stats.radius明确只是圆形受击半径和绘制尺寸，不再作为寻路碰撞半径；range明确是攻击者中心到目标受击边缘距离，**不自动加减半径**。旧文件可编辑，但不声称旧碰撞模型战果不变。默认玩家数值取最新point_circle/config.gd。对新保存关卡明确说明上述语义。
compat_config.gd提供旧UI所需静态classes/class_ids/class_fields/validate_classes/map和部署辅助；classes返回最新核心默认数值转换的10个标量（body_size->radius），不得独立硬编码旧职业数值。to_point_classes(defs)把radius->body_size/hurt_radius并保留range原值；对敌人模板也采用同转换。若需要其他函数按参考调用点实现。pve_level.gd对外原有API保持（validate/normalize/map_for/roster等），map_for给point核心可用地图、红方部署权限，蓝方出生不受部署限制但不能在墙内或近战F上。
PveSim extends res://scripts/battle_core/point_circle/sim.gd，start_level(level,placements,definitions={},options={}) -> Array[String]，step/snapshot/drain_events/get_status/get_result同核心。snapshot兼容旧UI字段，普通单位补radius用于绘制。不得使用旧圆形避障、遗留导航预热。继承原核心每tick索敌/缓存/墙并集修复。
额外新BufferedPlayback接口（归B）：begin_level(level,placements,definitions={},options={},buffer_options={}) -> Array[String]；其余advance(delta),pause(),resume(),single_step(),reset()/close(),status(),snapshot(),drain_events(),diagnostics()尽量与现point_circle/buffered_playback.gd一致。B在自己卡写精确接口，C对照使用。预填60/capacity180；后台线程独占PveSim；主线程只消费不可变包，不提前展示未来结果；所有PvE规则也在后台。可复制通用缓冲脚本到新目录，仅改worker启动和script依赖，别动原核心。
UI公开接口保持旧Tester的set_level/get_level/load_level_path/load_roster_path/save_roster_path/current_phase/current_placements/current_snapshot/current_seed/place_unit等。节点名兼容旧测试。新增main.tscn(root创建)使用pve_tester.gd。编辑器独立editor.tscn和预览全屏overlay，退出恢复原草稿/阵容/种子。C、D、E各自只能写自己文件。

## 必须保留的玩法
固定时间表+清波衔接（同波相对时刻、波后不同等待）；无敌时玩家沿合法路径回部署点，不回血不刷新冷却；固定输出位不动。每人独立有限复活、原点满血新生命，箭旧生命清理。
最终所有计划敌人死亡即锁胜冻结成绩，末波同归于尽也胜；敌方余弹收尾不能逆转胜利。玩家无存活无复活时等待己方余伤，仍计时与超时；截止步伤害优先、否则超时冻结失败。0.5秒真实时间后显示结果，不受暂停影响。双方确定无行动机会的僵局败，不把零伤害能攻击误判死局。
日志默认10条，不限频（有新事件即可刷新）；环形最多300，展开自动暂停，收起仍暂停需手动继续。种子准备阶段可改/新种子，重试同阵容同种子。阵容单独JSON，关卡只读。调试射程/索敌/弹体、复活/出怪/分波成绩/失败原因与计时颜色。敌人完整图鉴+精确出怪横纵时间轴、点筛选、亮度按时间游标、首尾0.2空档，编辑器保存且未修改才开放情报预览，草稿战斗测试仍可用。

## 验证
Godot位于 .tools/Godot-4.7.2/Godot_v4.7.2-stable_win64.exe；只对自己文件做静态检查，不并发运行重型Godot，root集成后统一实测。GDScript动态Dictionary/Array的推导易失败，必要时写显式类型。日志放.local/artifacts/pve-parity-20261028/。环境root CA错误是已知限制，但不忽略其他ERROR。
