# Monster Roster Expansion Catalog (魔物扩充蓝图)

This document provides complete production blueprints for expanding the **Monsters (魔物)** faction across its three subclasses: **亡灵 (Undead)**, **虚空 (Void)**, and **沼泽 (Swamp)**.
Apply the current SKILL.md Japanese samurai-inspired art direction and genuine alpha-transparent PNG requirement to every entry; older visual archetypes guide role and anatomy, not background color or Western costume.
Each entry includes archetypes, proportion tiers, visual and weapon traits, signature skills, animation action plans, and copy-pasteable CLI commands.

Legacy roster examples below describe historical sheets and commands. Use only their role, appearance and motion ideas. Current SKILL.md requires one pose per generation, planned keyframes, explicit source anchors and deterministic fixed-canvas Godot export; do not execute the old strip workflow.

---

## 1. 亡灵族 (Undead)

Current Roster: `BladeCaller` (唤刃), `Scout` (斥候).
*Target Synergy*: 【吸血与闪避】造成伤害转化为吸血，空中高回避。

---

### 1.1 憎恶巨怪 (Abomination)
- **Role/Archetype**: 前排控制肉盾 (Frontline Meatshield / Disruption Tank)
- **Proportion Tier**: `3.5head` (Brawny) | Target Height: **52px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 缝合坏死血肉、巨大铁钉与生锈订书针、肿胀流脓的腹部、裸露肋骨、幽绿毒焰眼眸。
- **Weapon Traits**: 巨大生锈屠夫剁骨刀与带倒钩的带链血腥肉钩。
- **Posture Constraints**: 剁骨刀紧贴胸前，肉钩垂挂大腿侧，武器紧贴身躯，严禁横向大字张臂。
- **Signature Skill**: `腐肉缝合·血腥肉钩` (向最远敌方目标掷出肉钩，将其强行拖拽至面前并造成撕裂流血，自身恢复相当于伤害 40% 的生命值)。
- **Animation Action Plan**:
  - `Abomination_Idle.png` (8 帧, 8 FPS, 循环): 沉重粗喘，胸腹剧烈起伏，剁骨刀微摆。
  - `Attack1.png` (8 帧, 12 FPS, 单次): 蓄力双手高举剁骨刀，向下重劈砍碎地面。
  - `Attack2.png` (8 帧, 12 FPS, 单次): 侧身掷出肉钩，锁链绷紧收回。
  - `Run.png` (8 帧, 10 FPS, 循环): 拖着沉重躯体前倾冲撞奔行。
  - `Hit.png` (4 帧, 12 FPS, 单次): 上半身受力震颤后仰，肥肉晃动。
  - `Death.png` (8 帧, 9 FPS, 定格): 巨刃脱手，跪倒向前伏地，躯体化作绿脓脓液。
- **CLI Pipeline Commands**:
  ```bash
  python3 .agents/skills/sprite-forge/scripts/generate_prompt.py --faction Monsters --subclass Undead --name-en Abomination --name-cn 憎恶巨怪 --height-tier 3.5head --traits "stitched decaying undead flesh, iron staples, bloated diseased belly" --weapon-traits "rusted butcher cleaver and barbed meat hook" --action Attack1
  python3 .agents/skills/sprite-forge/scripts/register_sprite.py --faction Monsters --subclass Undead --name-en Abomination --name-cn 憎恶巨怪 --skill "腐肉缝合·血腥肉钩" --action-plan "Abomination_Idle, Attack1/2, Run, Hit, Death" --mechanic "开局钩拽最远后排，受击吸血自愈"
  ```

---

### 1.2 哀恸女妖 (Banshee)
- **Role/Archetype**: 后排群控/诅咒法师 (Backline Crowd Control / Curse Mage)
- **Proportion Tier**: `5head` (Slender) | Target Height: **62px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 飘渺半透明幽灵身躯、破损古旧的新娘头纱与褴褛寿衣、脱臼张大的尖叫下颚、青蓝幽火流光。
- **Weapon Traits**: 枯骨幽灵利爪与灵魂哀嚎能量波。
- **Posture Constraints**: 寿衣自然垂直下垂，双爪微曲护在胸前，严禁横向张开双臂。
- **Signature Skill**: `哀恸尖啸·灵魂战栗` (引吭尖啸释放大范围环形冲击波，击退周围敌人并造成 2.5 秒恐惧与 40% 攻速降低)。
- **Animation Action Plan**:
  - `Banshee_Idle.png` (8 帧, 8 FPS, 循环): 悬空轻微浮沉，灵体寿衣如波浪般荡漾。
  - `Attack1.png` (8 帧, 12 FPS, 单次): 下颚脱臼大张，喷出可视音波光环。
  - `Attack2.png` (8 帧, 12 FPS, 单次): 幽魂利爪虚空交叉划斩，残留青色弧光。
  - `Run.png` (8 帧, 10 FPS, 循环): 贴地低空疾速滑行，拖曳幽灵残影。
  - `Hit.png` (4 帧, 12 FPS, 单次): 灵体瞬间闪烁半透明，向后飘退。
  - `Death.png` (8 帧, 9 FPS, 定格): 头纱化作飞灰，尖叫着消散为一缕青烟。

---

### 1.3 天灾死骑 (DreadKnight)
- **Role/Archetype**: 近战死灵狂战 (Melee Bruiser / Lifesteal Executioner)
- **Proportion Tier**: `3.5head` (Brawny) | Target Height: **50px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 尖刺倒钩的黑曜石板甲、破烂暗红披风、冰蓝头盔面甲缝隙幽光。
- **Weapon Traits**: 刻满死灵符文的双手暗黑巨剑 (Runed Zweihander)。
- **Posture Constraints**: 巨剑竖直立于胸前，披风收拢于身后，紧凑站姿。
- **Signature Skill**: `天灾凋零·死灵斩` (蓄力跳斩敌方最密集区域，造成范围暗影伤害，并掠夺目标 25% 护甲为己所用)。

---

### 1.4 骸骨巫妖 (BoneLich)
- **Role/Archetype**: 召唤辅助/死灵核心 (Summoner / Necro Commander)
- **Proportion Tier**: `5head` (Slender) | Target Height: **60px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 骷髅骨架披着镶金黑红法袍、悬浮骨冠、眼眶燃烧紫焰。
- **Weapon Traits**: 羊头颅骨法杖与死灵符文法典。
- **Signature Skill**: `白骨复苏·亡者大军` (从战场阵亡单位处唤醒骷髅勇士协助作战)。

---

## 2. 虚空族 (Void)

Current Roster: `Colossus` (巨像), `Trickster` (诡术), `VoidMage` (虚空法师).
*Target Synergy*: 【真实伤害与沉默】攻击附带真伤，虚空死光封印大招。

---

### 2.1 裂隙刃魔 (RiftStalker)
- **Role/Archetype**: 后排刺客/相位突袭 (Backline Teleport Assassin)
- **Proportion Tier**: `3head` (Agile) | Target Height: **42px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 黑曜石般的外骨骼甲壳、荧光紫晶脉络、螳螂般锋锐的双腕晶刃、异界虚空碎裂能量。
- **Weapon Traits**: 与手臂一体化的虚空紫晶螳螂利刃。
- **Posture Constraints**: 晶刃紧扣胸廓两侧，微曲潜伏低身躯，严禁横向伸展四肢。
- **Signature Skill**: `虚空折跃·相位背刺` (瞬间瞬移至敌方攻击力最高的后排身后，交叉双刃进行真伤绞杀)。
- **Animation Action Plan**:
  - `RiftStalker_Idle.png` (8 帧, 8 FPS, 循环): 敏捷蹲伏，晶刃微颤，紫晶微光呼吸律动。
  - `Attack1.png` (8 帧, 14 FPS, 单次): 双刃急速剪刀式交叉斩击，伴随紫色空间裂隙。
  - `Run.png` (8 帧, 12 FPS, 循环): 贴地疾步突进，留下紫色碎屑。
  - `Hit.png` (4 帧, 12 FPS, 单次): 身体相位虚化后仰，回避要害。
  - `Death.png` (8 帧, 9 FPS, 定格): 甲壳碎裂，坍缩为一个微缩虚空黑洞后消失。

---

### 2.2 深渊触手 (AbyssTentacle)
- **Role/Archetype**: 战场召唤物/群体定身 (Battlefield Summon / Field Disruptor)
- **Proportion Tier**: `5head` (Slender) | Target Height: **64px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 从地面漆黑虚空法阵中涌出的粗壮异界触手，布满吸盘与发光复眼。
- **Weapon Traits**: 肌肉鞭打与深渊倒刺。
- **Signature Skill**: `深渊狂涌·群体缠绕` (猛力下拍地面引发冲击波，缠绕定身周围敌人 3 秒)。

---

### 2.3 虚空漫步者 (VoidWalker)
- **Role/Archetype**: 前排相位坦克 (Phase Shift Bruiser)
- **Proportion Tier**: `3.5head` (Brawny) | Target Height: **52px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 漂浮的虚空重铠、胸腔内部为纯粹的旋转银河黑洞、手持重型虚空钉锤。
- **Weapon Traits**: 虚空引力钉锤。
- **Signature Skill**: `引力坍塌·时空锁闭` (将周围敌人强行牵引至身边并施加 2 秒沉默)。

---

## 3. 沼泽族 (Swamp)

Current Roster: `Bomber` (毒爆), `Divider` (分裂者), `Infiltrator` (潜伏者), `Shaman` (萨满).
*Target Synergy*: 【剧毒腐蚀】攻击附带百分比最大生命毒伤与分裂。

---

### 3.1 石化巨蜥 (Basilisk)
- **Role/Archetype**: 重装控制/毒性前排 (Quadruped Tank / Petrifying Debuffer)
- **Proportion Tier**: `2head` (Squat / Quadruped) | Target Height: **28px** | Canvas: **100 x 100 px** ($y \approx 64$)
- **Visual Traits**: 覆满墨绿硬鳞与苔藓的远古巨蜥、背部长有石质棘刺、血红信子、眼冒金黄石化光芒。
- **Weapon Traits**: 剧毒利齿与石化重尾。
- **Posture Constraints**: 四肢扎实收拢在躯干下方，尾部自然贴近后腿，紧凑爬行姿势。
- **Signature Skill**: `石化凝视·剧毒啮咬` (双眼释放金光石化正前方目标 2 秒，随后猛扑撕咬注入剧毒)。
- **Animation Action Plan**:
  - `Basilisk_Idle.png` (8 帧, 8 FPS, 循环): 喉囊规律收缩膨胀，信子吞吐，低重心待机。
  - `Attack1.png` (8 帧, 12 FPS, 单次): 爆发式向前昂头扑咬，飞溅绿色毒液。
  - `Walk.png` (8 帧, 10 FPS, 循环): 四足交替爬行，身躯呈波浪状起伏。
  - `Hit.png` (4 帧, 12 FPS, 单次): 头颈缩回硬铠，尾部甩击防卫。
  - `Death.png` (8 帧, 9 FPS, 定格): 躯体翻滚朝天，迅速钙化风化为一堆灰色石砾。

---

### 3.2 沼泽巫妪 (BogHag)
- **Role/Archetype**: 诅咒辅助/虚弱光环 (Support / Hex Debuffer)
- **Proportion Tier**: `5head` (Slender / Hunched) | Target Height: **56px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 严重佝偻的沼泽老妪、挂满泥浆海藻的破布斗篷、悬挂腐液玻璃瓶与鹿角法杖。
- **Weapon Traits**: 鹿骨药剂法杖与毒泡药瓶。
- **Signature Skill**: `巫毒秘药·衰竭诅咒` (掷出装满沼泽毒药的陶罐，形成 5 秒酸液池，大幅降低池中敌人的攻击与移速)。

---

### 3.3 苔藓泥怪 (MossGolem)
- **Role/Archetype**: 物理前排肉盾 (Regenerating Frontline Golem)
- **Proportion Tier**: `3.5head` (Brawny) | Target Height: **52px** | Canvas: **162 x 162 px** ($y = 101$)
- **Visual Traits**: 湿润淤泥与缠绕老树藤构成的巨像、头顶长满发光毒蕈与厚重苔藓。
- **Weapon Traits**: 巨型泥浆石拳。
- **Signature Skill**: `淤泥重击·自然汲取` (双拳重击地面，击飞前排敌人并在接下来 4 秒内每秒恢复 8% 最大生命)。
