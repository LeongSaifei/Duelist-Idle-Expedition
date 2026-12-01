<!-- doc-meta: kind=index status=active -->
# 角色制作资料索引

此目录保留稳定的生产路径；不为统一文件名移动角色内的 raw、effects 或 manifest。历史文件不是当前状态数据库。

灵宠类别已停用。索引中的28个灵宠身份仅供历史追溯，场景链接指向归档，不出现在主游戏或图鉴。人类影刃与同名灵猫仍以完整ID区分，不能按英文名删除素材。

| 文件模式 | 如何理解 |
| --- | --- |
| README.md | 角色交付说明，存在时优先阅读 |
| delivery.json | 已交付资源及导出结果，须结合正式图录 |
| animation.json / animation_single_pose_*.json | 制作与处理输入；以实际发布命令引用的文件为准，不能仅按文件日期推断 |
| pose_plan.json / calibration.json | 动作计划、姿势及手工锚点记录 |
| raw/、effects/ 与其他 PNG | 本地母图或制作输入，部分由 Git 忽略；不能假设克隆后存在 |
| pending_generation_*.json / quota_failure_*.json | 当时未完成或失败的请求；可能已续作完成，不能据此认定当前缺帧 |
| prompts*.md、generation_job_*.json 等日期文件 | 生成历史与提示词快照；旧风格或流程不作为当前规范 |

当前生成规范见 [sprite-forge](../../../../.agents/skills/sprite-forge/SKILL.md)，正式资源以 [gallery_catalog.json](../../../../assets/characters/gallery_catalog.json) 为准。

## 按角色查找

| 序号 | 角色 | 完整角色 ID | 制作资料 | 正式场景 |
| ---: | --- | --- | --- | --- |
| 1 | 狂战 / Berserker | Humans/Samurai/Berserker | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Berserker/animated_sprite.tscn) |
| 2 | 剑客 / Blademaster | Humans/Samurai/Blademaster | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Blademaster/animated_sprite.tscn) |
| 3 | 判官 / Executioner | Humans/Samurai/Executioner | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Executioner/animated_sprite.tscn) |
| 4 | 剑圣 / SwordSaint | Humans/Samurai/SwordSaint | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/SwordSaint/animated_sprite.tscn) |
| 5 | 战将 / Warlord | Humans/Samurai/Warlord | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Warlord/animated_sprite.tscn) |
| 6 | 铁卫 / Bulwark | Humans/Knight/Bulwark | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Bulwark/animated_sprite.tscn) |
| 7 | 重骑 / Cavalry | Humans/Knight/Cavalry | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Cavalry/animated_sprite.tscn) |
| 8 | 统帅 / Commander | Humans/Knight/Commander | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Commander/animated_sprite.tscn) |
| 9 | 圣骑 / Paladin | Humans/Knight/Paladin | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Paladin/animated_sprite.tscn) |
| 10 | 术士 / Warlock | Humans/Warlock/Warlock | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Warlock/animated_sprite.tscn) |
| 11 | 法师 / Sorcerer | Humans/Warlock/Sorcerer | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Sorcerer/animated_sprite.tscn) |
| 12 | 死灵法师 / Necromancer | Humans/Warlock/Necromancer | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Necromancer/animated_sprite.tscn) |
| 13 | 爆破法师 / Evoker | Humans/Warlock/Evoker | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Evoker/animated_sprite.tscn) |
| 14 | 神射手 / Marksman | Humans/Ranger/Marksman | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Marksman/animated_sprite.tscn) |
| 15 | 标枪使 / Skirmisher | Humans/Ranger/Skirmisher | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Skirmisher/animated_sprite.tscn) |
| 16 | 刺客 / Assassin | Humans/Assassin/Assassin | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Assassin/animated_sprite.tscn) |
| 17 | 游荡者 / Rogue | Humans/Assassin/Rogue | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Humans/Rogue/animated_sprite.tscn) |
| 18 | 沼爆手 / Bomber | Monsters/Swamp/Bomber | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Bomber/animated_sprite.tscn) |
| 19 | 裂泥 / Divider | Monsters/Swamp/Divider | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Divider/animated_sprite.tscn) |
| 20 | 泥底潜影 / Infiltrator | Monsters/Swamp/Infiltrator | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Infiltrator/animated_sprite.tscn) |
| 21 | 沼巫 / Shaman | Monsters/Swamp/Shaman | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Shaman/animated_sprite.tscn) |
| 22 | 御刃灵 / BladeCaller | Monsters/Undead/BladeCaller | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/BladeCaller/animated_sprite.tscn) |
| 23 | 骨哨 / Scout | Monsters/Undead/Scout | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Scout/animated_sprite.tscn) |
| 24 | 虚空巫 / VoidMage | Monsters/Void/VoidMage | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/VoidMage/animated_sprite.tscn) |
| 25 | 幻魔 / Trickster | Monsters/Void/Trickster | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Trickster/animated_sprite.tscn) |
| 26 | 吞山巨兽 / Colossus | Monsters/Void/Colossus | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/characters/Monsters/Colossus/animated_sprite.tscn) |
| 27 | 侍卫 / Bodyguard | Familiars/Warhound/Bodyguard | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Warhound/Bodyguard/animated_sprite.tscn) |
| 28 | 圣盾 / IcePaladin | Familiars/Warhound/IcePaladin | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Warhound/IcePaladin/animated_sprite.tscn) |
| 29 | 神圣牧师 / Priest | Familiars/Warhound/Priest | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Warhound/Priest/animated_sprite.tscn) |
| 30 | 冲锋将 / ShockTrooper | Familiars/Warhound/ShockTrooper | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Warhound/ShockTrooper/animated_sprite.tscn) |
| 31 | 狂斗士 / WarBrawler | Familiars/Warhound/WarBrawler | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Warhound/WarBrawler/animated_sprite.tscn) |
| 32 | 游骑兵 / WarRanger | Familiars/Warhound/WarRanger | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Warhound/WarRanger/animated_sprite.tscn) |
| 33 | 狂徒 / Disruptor | Familiars/Feline/Disruptor | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/Disruptor/animated_sprite.tscn) |
| 34 | 魅惑师 / Enchanter | Familiars/Feline/Enchanter | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/Enchanter/animated_sprite.tscn) |
| 35 | 祈福官 / FortunePriest | Familiars/Feline/FortunePriest | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/FortunePriest/animated_sprite.tscn) |
| 36 | 夜刃 / NightBlade | Familiars/Feline/NightBlade | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/NightBlade/animated_sprite.tscn) |
| 37 | 影刃 / ShadowBlade | Humans/Assassin/ShadowBlade | `简约像素新版` | [打开](../../../../assets/characters/Humans/ShadowBlade/animated_sprite.tscn) |
| 38 | 重装 / Titan | Familiars/Feline/Titan | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/Titan/animated_sprite.tscn) |
| 39 | 哭丧女妖 / Banshee | Monsters/Undead/Banshee | `Banshee/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Banshee/animated_sprite.tscn) |
| 40 | 肉山 / Abomination | Monsters/Undead/Abomination | `Abomination/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Abomination/animated_sprite.tscn) |
| 41 | 幽火死骑 / DreadKnight | Monsters/Undead/DreadKnight | `DreadKnight/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/DreadKnight/animated_sprite.tscn) |
| 42 | 螳魔 / RiftStalker | Monsters/Void/RiftStalker | `RiftStalker/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/RiftStalker/animated_sprite.tscn) |
| 43 | 裂隙触手 / AbyssTentacle | Monsters/Void/AbyssTentacle | `AbyssTentacle/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/AbyssTentacle/animated_sprite.tscn) |
| 44 | 吞星魔 / AstralDevourer | Monsters/Void/AstralDevourer | `AstralDevourer/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/AstralDevourer/animated_sprite.tscn) |
| 45 | 石眸巨蜥 / Basilisk | Monsters/Swamp/Basilisk | `Basilisk/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Basilisk/animated_sprite.tscn) |
| 46 | 毒汤婆 / BogHag | Monsters/Swamp/BogHag | `BogHag/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/BogHag/animated_sprite.tscn) |
| 47 | 重弩士 / Ballista | Humans/Ranger/Ballista | Ballista/ | [打开](../../../../assets/characters/Humans/Ballista/animated_sprite.tscn) |
| 48 | 荒原陷捕 / Trapper | Humans/Ranger/Trapper | Trapper/ | [打开](../../../../assets/characters/Humans/Trapper/animated_sprite.tscn) |
| 49 | 风行者 / Windrunner | Humans/Ranger/Windrunner | Windrunner/ | [打开](../../../../assets/characters/Humans/Windrunner/animated_sprite.tscn) |
| 50 | 剧毒使 / Poisoner | Humans/Assassin/Poisoner | Poisoner/ | [打开](../../../../assets/characters/Humans/Poisoner/animated_sprite.tscn) |
| 51 | 决斗家 / Duelist | Humans/Assassin/Duelist | Duelist/ | [打开](../../../../assets/characters/Humans/Duelist/animated_sprite.tscn) |
| 52 | 战熊 / WarBear | Familiars/Wilderness/WarBear | `WarBear/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/WarBear/animated_sprite.tscn) |
| 53 | 银狼 / SilverWolf | Familiars/Wilderness/SilverWolf | `SilverWolf/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/SilverWolf/animated_sprite.tscn) |
| 54 | 铁鬃野猪 / IronBoar | Familiars/Wilderness/IronBoar | `IronBoar/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/IronBoar/animated_sprite.tscn) |
| 55 | 灵鹿 / SpiritStag | Familiars/Wilderness/SpiritStag | `SpiritStag/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/SpiritStag/animated_sprite.tscn) |
| 56 | 雷鹰 / StormHawk | Familiars/Wilderness/StormHawk | `StormHawk/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/StormHawk/animated_sprite.tscn) |
| 57 | 树精守卫 / Treant | Familiars/Wilderness/Treant | `Treant/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/Treant/animated_sprite.tscn) |
| 58 | 霜巫妖 / Lich | Monsters/Undead/Lich | `Lich/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Lich/animated_sprite.tscn) |
| 59 | 四臂骨镰 / BoneReaper | Monsters/Undead/BoneReaper | `BoneReaper/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/BoneReaper/animated_sprite.tscn) |
| 60 | 掘墓鬼 / GraveDigger | Monsters/Undead/GraveDigger | `GraveDigger/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/GraveDigger/animated_sprite.tscn) |
| 61 | 星蛛 / CosmicWeaver | Monsters/Void/CosmicWeaver | `CosmicWeaver/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/CosmicWeaver/animated_sprite.tscn) |
| 62 | 爆酸幼虫 / VoidLarva | Monsters/Void/VoidLarva | `VoidLarva/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/VoidLarva/animated_sprite.tscn) |
| 63 | 紫晶像 / RiftColossus | Monsters/Void/RiftColossus | `RiftColossus/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/RiftColossus/animated_sprite.tscn) |
| 64 | 九头毒蜥 / Hydra | Monsters/Swamp/Hydra | `Hydra/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Hydra/animated_sprite.tscn) |
| 65 | 菌人 / FungalGiant | Monsters/Swamp/FungalGiant | `FungalGiant/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/FungalGiant/animated_sprite.tscn) |
| 66 | 符文魔剑 / Spellblade | Humans/Samurai/Spellblade | Spellblade/ | [打开](../../../../assets/characters/Humans/Spellblade/animated_sprite.tscn) |
| 67 | 异端审判 / Inquisitor | Humans/Knight/Inquisitor | Inquisitor/ | [打开](../../../../assets/characters/Humans/Inquisitor/animated_sprite.tscn) |
| 68 | 时灵法师 / Chronomancer | Humans/Warlock/Chronomancer | Chronomancer/ | [打开](../../../../assets/characters/Humans/Chronomancer/animated_sprite.tscn) |
| 69 | 火炮重手 / Cannoneer | Humans/Ranger/Cannoneer | Cannoneer/ | [打开](../../../../assets/characters/Humans/Cannoneer/animated_sprite.tscn) |
| 70 | 训鹰猎侠 / Falconer | Humans/Ranger/Falconer | Falconer/ | [打开](../../../../assets/characters/Humans/Falconer/animated_sprite.tscn) |
| 71 | 怪盗幻影 / PhantomThief | Humans/Assassin/PhantomThief | PhantomThief/ | [打开](../../../../assets/characters/Humans/PhantomThief/animated_sprite.tscn) |
| 72 | 炽熔火蜥 / LavaLizard | Familiars/Wilderness/LavaLizard | `LavaLizard/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/LavaLizard/animated_sprite.tscn) |
| 73 | 极光雪鸮 / SnowOwl | Familiars/Wilderness/SnowOwl | `SnowOwl/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/SnowOwl/animated_sprite.tscn) |
| 74 | 雷光灵狐 / ThunderFox | Familiars/Wilderness/ThunderFox | `ThunderFox/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/ThunderFox/animated_sprite.tscn) |
| 75 | 灵猴武僧 / StaffMonkey | Familiars/Wilderness/StaffMonkey | `StaffMonkey/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/StaffMonkey/animated_sprite.tscn) |
| 76 | 铁甲穿山 / ArmoredPangolin | Familiars/Wilderness/ArmoredPangolin | `ArmoredPangolin/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/ArmoredPangolin/animated_sprite.tscn) |
| 77 | 幽影灵蝠 / ShadowBat | Familiars/Wilderness/ShadowBat | `ShadowBat/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/ShadowBat/animated_sprite.tscn) |
| 78 | 锅炉巨人 / SteamGoliath | Monsters/Clockwork/SteamGoliath | `SteamGoliath/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/SteamGoliath/animated_sprite.tscn) |
| 79 | 铜狙 / ClockworkSniper | Monsters/Clockwork/ClockworkSniper | `ClockworkSniper/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/ClockworkSniper/animated_sprite.tscn) |
| 80 | 磁暴球 / TeslaCore | Monsters/Clockwork/TeslaCore | `TeslaCore/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/TeslaCore/animated_sprite.tscn) |
| 81 | 飞锯 / SawbladeScamp | Monsters/Clockwork/SawbladeScamp | `SawbladeScamp/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/SawbladeScamp/animated_sprite.tscn) |
| 82 | 巨蟹 / CrabBrute | Monsters/Abyssal/CrabBrute | `CrabBrute/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/CrabBrute/animated_sprite.tscn) |
| 83 | 拖锚船长 / DrownedCaptain | Monsters/Abyssal/DrownedCaptain | `DrownedCaptain/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/DrownedCaptain/animated_sprite.tscn) |
| 84 | 海妖 / Siren | Monsters/Abyssal/Siren | `Siren/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Siren/animated_sprite.tscn) |
| 85 | 提灯鱼 / AnglerCultist | Monsters/Abyssal/AnglerCultist | `AnglerCultist/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/AnglerCultist/animated_sprite.tscn) |
| 86 | 铁拳武僧 / IronFist | Humans/Monk/IronFist | IronFist/ | [打开](../../../../assets/characters/Humans/IronFist/animated_sprite.tscn) |
| 87 | 狂人药剂 / MadChemist | Humans/Alchemist/MadChemist | MadChemist/ | [打开](../../../../assets/characters/Humans/MadChemist/animated_sprite.tscn) |
| 88 | 灵风行者 / WindDancer | Humans/Monk/WindDancer | WindDancer/ | [打开](../../../../assets/characters/Humans/WindDancer/animated_sprite.tscn) |
| 89 | 纵火先锋 / Pyromaniac | Humans/Alchemist/Pyromaniac | Pyromaniac/ | [打开](../../../../assets/characters/Humans/Pyromaniac/animated_sprite.tscn) |
| 90 | 喷火狱犬 / Hellhound | Monsters/Inferno/Hellhound | `Hellhound/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Hellhound/animated_sprite.tscn) |
| 91 | 狱主 / PitLord | Monsters/Inferno/PitLord | `PitLord/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/PitLord/animated_sprite.tscn) |
| 92 | 赤焰幼龙 / FlameDrake | Familiars/Dragonkin/FlameDrake | `FlameDrake/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Dragonkin/FlameDrake/animated_sprite.tscn) |
| 93 | 冰霜雏龙 / FrostWyrmling | Familiars/Dragonkin/FrostWyrmling | `FrostWyrmling/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Dragonkin/FrostWyrmling/animated_sprite.tscn) |
| 94 | 青翠仙蝶 / JadeMoth | Familiars/Spirits/JadeMoth | `JadeMoth/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Spirits/JadeMoth/animated_sprite.tscn) |
| 95 | 古灯神怪 / LanternDjinn | Familiars/Spirits/LanternDjinn | `LanternDjinn/` | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Spirits/LanternDjinn/animated_sprite.tscn) |
| 96 | 影刃 / ShadowBlade | Familiars/Feline/ShadowBlade | 无独立制作目录；同名 ShadowBlade 目录属于人类刺客 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/ShadowBlade/animated_sprite.tscn) |
| 97 | 浪人 / Ronin | Humans/Samurai/Ronin | Ronin/ | [打开](../../../../assets/characters/Humans/Ronin/animated_sprite.tscn) |
| 98 | 破军 / Kensei | Humans/Samurai/Kensei | Kensei/ | [打开](../../../../assets/characters/Humans/Kensei/animated_sprite.tscn) |
| 99 | 禁卫 / Guardian | Humans/Knight/Guardian | Guardian/ | [打开](../../../../assets/characters/Humans/Guardian/animated_sprite.tscn) |
| 100 | 十字军 / Crusader | Humans/Knight/Crusader | Crusader/ | [打开](../../../../assets/characters/Humans/Crusader/animated_sprite.tscn) |
| 101 | 执旗官 / Banneret | Humans/Knight/Banneret | Banneret/ | [打开](../../../../assets/characters/Humans/Banneret/animated_sprite.tscn) |
| 102 | 火炎术士 / Pyromancer | Humans/Warlock/Pyromancer | Pyromancer/ | [打开](../../../../assets/characters/Humans/Pyromancer/animated_sprite.tscn) |
| 103 | 雷鸣术士 / Electromancer | Humans/Warlock/Electromancer | Electromancer/ | [打开](../../../../assets/characters/Humans/Electromancer/animated_sprite.tscn) |
| 104 | 执政官 / Archon | Humans/Warlock/Archon | Archon/ | [打开](../../../../assets/characters/Humans/Archon/animated_sprite.tscn) |
| 105 | 狙击手 / Sharpshooter | Humans/Ranger/Sharpshooter | Sharpshooter/ | [打开](../../../../assets/characters/Humans/Sharpshooter/animated_sprite.tscn) |
| 106 | 夜行猎手 / Nightstalker | Humans/Assassin/Nightstalker | Nightstalker/ | [打开](../../../../assets/characters/Humans/Nightstalker/animated_sprite.tscn) |
| 107 | 影忍 / Shinobi | Humans/Assassin/Shinobi | Shinobi/ | [打开](../../../../assets/characters/Humans/Shinobi/animated_sprite.tscn) |
| 108 | 醉拳宗师 / DrunkenFist | Humans/Monk/DrunkenFist | DrunkenFist/ | [打开](../../../../assets/characters/Humans/DrunkenFist/animated_sprite.tscn) |
| 109 | 禅心尊者 / ZenMaster | Humans/Monk/ZenMaster | ZenMaster/ | [打开](../../../../assets/characters/Humans/ZenMaster/animated_sprite.tscn) |
| 110 | 虎拳煞 / TigerClaw | Humans/Monk/TigerClaw | TigerClaw/ | [打开](../../../../assets/characters/Humans/TigerClaw/animated_sprite.tscn) |
| 111 | 萃毒师 / Toxicologist | Humans/Alchemist/Toxicologist | Toxicologist/ | [打开](../../../../assets/characters/Humans/Toxicologist/animated_sprite.tscn) |
| 112 | 投弹工匠 / Bapper | Humans/Alchemist/Bapper | Bapper/ | [打开](../../../../assets/characters/Humans/Bapper/animated_sprite.tscn) |
| 113 | 鸟嘴医者 / PlagueDoctor | Humans/Alchemist/PlagueDoctor | PlagueDoctor/ | [打开](../../../../assets/characters/Humans/PlagueDoctor/animated_sprite.tscn) |
| 114 | 烂泥怪 / MireFiend | Monsters/Swamp/MireFiend | `MireFiend/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/MireFiend/animated_sprite.tscn) |
| 115 | 魇 / Wraith | Monsters/Undead/Wraith | `Wraith/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Wraith/animated_sprite.tscn) |
| 116 | 魔眼 / VoidBehemoth | Monsters/Void/VoidBehemoth | `VoidBehemoth/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/VoidBehemoth/animated_sprite.tscn) |
| 117 | 齿轮猎豹 / GearProwler | Monsters/Clockwork/GearProwler | `GearProwler/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/GearProwler/animated_sprite.tscn) |
| 118 | 机皇 / ClockworkKing | Monsters/Clockwork/ClockworkKing | `ClockworkKing/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/ClockworkKing/animated_sprite.tscn) |
| 119 | 喷火铁炉 / FlameAutomaton | Monsters/Clockwork/FlameAutomaton | `FlameAutomaton/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/FlameAutomaton/animated_sprite.tscn) |
| 120 | 光盾蜂 / ShieldDrone | Monsters/Clockwork/ShieldDrone | `ShieldDrone/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/ShieldDrone/animated_sprite.tscn) |
| 121 | 唤潮祭司 / TideCaller | Monsters/Abyssal/TideCaller | `TideCaller/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/TideCaller/animated_sprite.tscn) |
| 122 | 喷墨章 / Krakenspawn | Monsters/Abyssal/Krakenspawn | `Krakenspawn/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/Krakenspawn/animated_sprite.tscn) |
| 123 | 渊猎 / DeepseaHunter | Monsters/Abyssal/DeepseaHunter | `DeepseaHunter/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/DeepseaHunter/animated_sprite.tscn) |
| 124 | 藤壶石巨 / BarnacleGolem | Monsters/Abyssal/BarnacleGolem | `BarnacleGolem/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/BarnacleGolem/animated_sprite.tscn) |
| 125 | 窜天鬼 / FireImp | Monsters/Inferno/FireImp | `FireImp/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/FireImp/animated_sprite.tscn) |
| 126 | 行走火山 / MagmaColossus | Monsters/Inferno/MagmaColossus | `MagmaColossus/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/MagmaColossus/animated_sprite.tscn) |
| 127 | 硫魔 / BrimstoneDemon | Monsters/Inferno/BrimstoneDemon | `BrimstoneDemon/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/BrimstoneDemon/animated_sprite.tscn) |
| 128 | 火鞭姬 / FlameDancer | Monsters/Inferno/FlameDancer | `FlameDancer/simple_pixel_20261110/` | [打开](../../../../assets/characters/Monsters/FlameDancer/animated_sprite.tscn) |
