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

当前生成规范见 [sprite-forge](../../../../.agents/skills/sprite-forge/SKILL.md)，正式资源以 [gallery_catalog.json](../../../../assets/animations/characters/gallery_catalog.json) 为准。

## 按角色查找

| 序号 | 角色 | 完整角色 ID | 制作资料 | 正式场景 |
| ---: | --- | --- | --- | --- |
| 1 | 狂战 / Berserker | Humans/Samurai/Berserker | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Samurai/Berserker/animated_sprite.tscn) |
| 2 | 剑客 / Blademaster | Humans/Samurai/Blademaster | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Samurai/Blademaster/animated_sprite.tscn) |
| 3 | 判官 / Executioner | Humans/Samurai/Executioner | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Samurai/Executioner/animated_sprite.tscn) |
| 4 | 剑圣 / SwordSaint | Humans/Samurai/SwordSaint | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Samurai/SwordSaint/animated_sprite.tscn) |
| 5 | 战将 / Warlord | Humans/Samurai/Warlord | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Samurai/Warlord/animated_sprite.tscn) |
| 6 | 铁卫 / Bulwark | Humans/Knight/Bulwark | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Knight/Bulwark/animated_sprite.tscn) |
| 7 | 重骑 / Cavalry | Humans/Knight/Cavalry | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Knight/Cavalry/animated_sprite.tscn) |
| 8 | 统帅 / Commander | Humans/Knight/Commander | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Knight/Commander/animated_sprite.tscn) |
| 9 | 圣骑 / Paladin | Humans/Knight/Paladin | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Knight/Paladin/animated_sprite.tscn) |
| 10 | 术士 / Warlock | Humans/Warlock/Warlock | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Warlock/Warlock/animated_sprite.tscn) |
| 11 | 法师 / Sorcerer | Humans/Warlock/Sorcerer | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Warlock/Sorcerer/animated_sprite.tscn) |
| 12 | 死灵法师 / Necromancer | Humans/Warlock/Necromancer | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Warlock/Necromancer/animated_sprite.tscn) |
| 13 | 爆破法师 / Evoker | Humans/Warlock/Evoker | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Warlock/Evoker/animated_sprite.tscn) |
| 14 | 神射手 / Marksman | Humans/Ranger/Marksman | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Ranger/Marksman/animated_sprite.tscn) |
| 15 | 标枪使 / Skirmisher | Humans/Ranger/Skirmisher | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Ranger/Skirmisher/animated_sprite.tscn) |
| 16 | 刺客 / Assassin | Humans/Assassin/Assassin | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Assassin/Assassin/animated_sprite.tscn) |
| 17 | 游荡者 / Rogue | Humans/Assassin/Rogue | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Humans/Assassin/Rogue/animated_sprite.tscn) |
| 18 | 投弹手 / Bomber | Monsters/Swamp/Bomber | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Swamp/Bomber/animated_sprite.tscn) |
| 19 | 分裂怪 / Divider | Monsters/Swamp/Divider | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Swamp/Divider/animated_sprite.tscn) |
| 20 | 潜伏者 / Infiltrator | Monsters/Swamp/Infiltrator | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Swamp/Infiltrator/animated_sprite.tscn) |
| 21 | 咒术师 / Shaman | Monsters/Swamp/Shaman | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Swamp/Shaman/animated_sprite.tscn) |
| 22 | 念刃使 / BladeCaller | Monsters/Undead/BladeCaller | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Undead/BladeCaller/animated_sprite.tscn) |
| 23 | 斥候 / Scout | Monsters/Undead/Scout | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Undead/Scout/animated_sprite.tscn) |
| 24 | 虚空术士 / VoidMage | Monsters/Void/VoidMage | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Void/VoidMage/animated_sprite.tscn) |
| 25 | 奇袭者 / Trickster | Monsters/Void/Trickster | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Void/Trickster/animated_sprite.tscn) |
| 26 | 巨兽 / Colossus | Monsters/Void/Colossus | 无独立制作目录；查正式资源与归档 | [打开](../../../../assets/animations/characters/Monsters/Void/Colossus/animated_sprite.tscn) |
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
| 37 | 影刃 / ShadowBlade | Humans/Assassin/ShadowBlade | [简约像素新版](ShadowBlade/simple_pixel_20261111/README.md) | [打开](../../../../assets/animations/characters/Humans/Assassin/ShadowBlade/animated_sprite.tscn) |
| 38 | 重装 / Titan | Familiars/Feline/Titan | 无独立制作目录；查正式资源与归档 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/Titan/animated_sprite.tscn) |
| 39 | 哀恸女妖 / Banshee | Monsters/Undead/Banshee | [Banshee/simple_pixel_20261110/](Banshee/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/Banshee/animated_sprite.tscn) |
| 40 | 憎恶巨怪 / Abomination | Monsters/Undead/Abomination | [Abomination/simple_pixel_20261110/](Abomination/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/Abomination/animated_sprite.tscn) |
| 41 | 天灾死骑 / DreadKnight | Monsters/Undead/DreadKnight | [DreadKnight/simple_pixel_20261110/](DreadKnight/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/DreadKnight/animated_sprite.tscn) |
| 42 | 裂隙刃魔 / RiftStalker | Monsters/Void/RiftStalker | [RiftStalker/simple_pixel_20261110/](RiftStalker/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/RiftStalker/animated_sprite.tscn) |
| 43 | 深渊触手 / AbyssTentacle | Monsters/Void/AbyssTentacle | [AbyssTentacle/simple_pixel_20261110/](AbyssTentacle/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/AbyssTentacle/animated_sprite.tscn) |
| 44 | 星界噬者 / AstralDevourer | Monsters/Void/AstralDevourer | [AstralDevourer/simple_pixel_20261110/](AstralDevourer/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/AstralDevourer/animated_sprite.tscn) |
| 45 | 石化巨蜥 / Basilisk | Monsters/Swamp/Basilisk | [Basilisk/simple_pixel_20261110/](Basilisk/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Swamp/Basilisk/animated_sprite.tscn) |
| 46 | 沼泽巫妪 / BogHag | Monsters/Swamp/BogHag | [BogHag/simple_pixel_20261110/](BogHag/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Swamp/BogHag/animated_sprite.tscn) |
| 47 | 重弩士 / Ballista | Humans/Ranger/Ballista | [Ballista/](Ballista/) | [打开](../../../../assets/animations/characters/Humans/Ranger/Ballista/animated_sprite.tscn) |
| 48 | 荒原陷捕 / Trapper | Humans/Ranger/Trapper | [Trapper/](Trapper/) | [打开](../../../../assets/animations/characters/Humans/Ranger/Trapper/animated_sprite.tscn) |
| 49 | 风行者 / Windrunner | Humans/Ranger/Windrunner | [Windrunner/](Windrunner/) | [打开](../../../../assets/animations/characters/Humans/Ranger/Windrunner/animated_sprite.tscn) |
| 50 | 剧毒使 / Poisoner | Humans/Assassin/Poisoner | [Poisoner/](Poisoner/) | [打开](../../../../assets/animations/characters/Humans/Assassin/Poisoner/animated_sprite.tscn) |
| 51 | 决斗家 / Duelist | Humans/Assassin/Duelist | [Duelist/](Duelist/) | [打开](../../../../assets/animations/characters/Humans/Assassin/Duelist/animated_sprite.tscn) |
| 52 | 战熊 / WarBear | Familiars/Wilderness/WarBear | [WarBear/](WarBear/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/WarBear/animated_sprite.tscn) |
| 53 | 银狼 / SilverWolf | Familiars/Wilderness/SilverWolf | [SilverWolf/](SilverWolf/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/SilverWolf/animated_sprite.tscn) |
| 54 | 铁鬃野猪 / IronBoar | Familiars/Wilderness/IronBoar | [IronBoar/](IronBoar/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/IronBoar/animated_sprite.tscn) |
| 55 | 灵鹿 / SpiritStag | Familiars/Wilderness/SpiritStag | [SpiritStag/](SpiritStag/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/SpiritStag/animated_sprite.tscn) |
| 56 | 雷鹰 / StormHawk | Familiars/Wilderness/StormHawk | [StormHawk/](StormHawk/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/StormHawk/animated_sprite.tscn) |
| 57 | 树精守卫 / Treant | Familiars/Wilderness/Treant | [Treant/](Treant/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/Treant/animated_sprite.tscn) |
| 58 | 天灾巫妖 / Lich | Monsters/Undead/Lich | [Lich/simple_pixel_20261110/](Lich/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/Lich/animated_sprite.tscn) |
| 59 | 白骨收割 / BoneReaper | Monsters/Undead/BoneReaper | [BoneReaper/simple_pixel_20261110/](BoneReaper/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/BoneReaper/animated_sprite.tscn) |
| 60 | 掘墓人 / GraveDigger | Monsters/Undead/GraveDigger | [GraveDigger/simple_pixel_20261110/](GraveDigger/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/GraveDigger/animated_sprite.tscn) |
| 61 | 星界织机 / CosmicWeaver | Monsters/Void/CosmicWeaver | [CosmicWeaver/simple_pixel_20261110/](CosmicWeaver/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/CosmicWeaver/animated_sprite.tscn) |
| 62 | 虚空幼虫 / VoidLarva | Monsters/Void/VoidLarva | [VoidLarva/simple_pixel_20261110/](VoidLarva/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/VoidLarva/animated_sprite.tscn) |
| 63 | 裂隙巨神 / RiftColossus | Monsters/Void/RiftColossus | [RiftColossus/simple_pixel_20261110/](RiftColossus/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/RiftColossus/animated_sprite.tscn) |
| 64 | 毒沼九头 / Hydra | Monsters/Swamp/Hydra | [Hydra/simple_pixel_20261110/](Hydra/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Swamp/Hydra/animated_sprite.tscn) |
| 65 | 菌丝巨人 / FungalGiant | Monsters/Swamp/FungalGiant | [FungalGiant/simple_pixel_20261110/](FungalGiant/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Swamp/FungalGiant/animated_sprite.tscn) |
| 66 | 符文魔剑 / Spellblade | Humans/Samurai/Spellblade | [Spellblade/](Spellblade/) | [打开](../../../../assets/animations/characters/Humans/Samurai/Spellblade/animated_sprite.tscn) |
| 67 | 异端审判 / Inquisitor | Humans/Knight/Inquisitor | [Inquisitor/](Inquisitor/) | [打开](../../../../assets/animations/characters/Humans/Knight/Inquisitor/animated_sprite.tscn) |
| 68 | 时灵法师 / Chronomancer | Humans/Warlock/Chronomancer | [Chronomancer/](Chronomancer/) | [打开](../../../../assets/animations/characters/Humans/Warlock/Chronomancer/animated_sprite.tscn) |
| 69 | 火炮重手 / Cannoneer | Humans/Ranger/Cannoneer | [Cannoneer/](Cannoneer/) | [打开](../../../../assets/animations/characters/Humans/Ranger/Cannoneer/animated_sprite.tscn) |
| 70 | 训鹰猎侠 / Falconer | Humans/Ranger/Falconer | [Falconer/](Falconer/) | [打开](../../../../assets/animations/characters/Humans/Ranger/Falconer/animated_sprite.tscn) |
| 71 | 怪盗幻影 / PhantomThief | Humans/Assassin/PhantomThief | [PhantomThief/](PhantomThief/) | [打开](../../../../assets/animations/characters/Humans/Assassin/PhantomThief/animated_sprite.tscn) |
| 72 | 炽熔火蜥 / LavaLizard | Familiars/Wilderness/LavaLizard | [LavaLizard/](LavaLizard/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/LavaLizard/animated_sprite.tscn) |
| 73 | 极光雪鸮 / SnowOwl | Familiars/Wilderness/SnowOwl | [SnowOwl/](SnowOwl/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/SnowOwl/animated_sprite.tscn) |
| 74 | 雷光灵狐 / ThunderFox | Familiars/Wilderness/ThunderFox | [ThunderFox/](ThunderFox/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/ThunderFox/animated_sprite.tscn) |
| 75 | 灵猴武僧 / StaffMonkey | Familiars/Wilderness/StaffMonkey | [StaffMonkey/](StaffMonkey/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/StaffMonkey/animated_sprite.tscn) |
| 76 | 铁甲穿山 / ArmoredPangolin | Familiars/Wilderness/ArmoredPangolin | [ArmoredPangolin/](ArmoredPangolin/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/ArmoredPangolin/animated_sprite.tscn) |
| 77 | 幽影灵蝠 / ShadowBat | Familiars/Wilderness/ShadowBat | [ShadowBat/](ShadowBat/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Wilderness/ShadowBat/animated_sprite.tscn) |
| 78 | 蒸汽巨像 / SteamGoliath | Monsters/Clockwork/SteamGoliath | [SteamGoliath/simple_pixel_20261110/](SteamGoliath/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/SteamGoliath/animated_sprite.tscn) |
| 79 | 发条狙手 / ClockworkSniper | Monsters/Clockwork/ClockworkSniper | [ClockworkSniper/simple_pixel_20261110/](ClockworkSniper/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/ClockworkSniper/animated_sprite.tscn) |
| 80 | 磁暴球核 / TeslaCore | Monsters/Clockwork/TeslaCore | [TeslaCore/simple_pixel_20261110/](TeslaCore/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/TeslaCore/animated_sprite.tscn) |
| 81 | 锯刃发条 / SawbladeScamp | Monsters/Clockwork/SawbladeScamp | [SawbladeScamp/simple_pixel_20261110/](SawbladeScamp/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/SawbladeScamp/animated_sprite.tscn) |
| 82 | 巨螯潮蟹 / CrabBrute | Monsters/Abyssal/CrabBrute | [CrabBrute/simple_pixel_20261110/](CrabBrute/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/CrabBrute/animated_sprite.tscn) |
| 83 | 溺亡船长 / DrownedCaptain | Monsters/Abyssal/DrownedCaptain | [DrownedCaptain/simple_pixel_20261110/](DrownedCaptain/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/DrownedCaptain/animated_sprite.tscn) |
| 84 | 深海塞壬 / Siren | Monsters/Abyssal/Siren | [Siren/simple_pixel_20261110/](Siren/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/Siren/animated_sprite.tscn) |
| 85 | 鮟鱇密使 / AnglerCultist | Monsters/Abyssal/AnglerCultist | [AnglerCultist/simple_pixel_20261110/](AnglerCultist/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/AnglerCultist/animated_sprite.tscn) |
| 86 | 铁拳武僧 / IronFist | Humans/Monk/IronFist | [IronFist/](IronFist/) | [打开](../../../../assets/animations/characters/Humans/Monk/IronFist/animated_sprite.tscn) |
| 87 | 狂人药剂 / MadChemist | Humans/Alchemist/MadChemist | [MadChemist/](MadChemist/) | [打开](../../../../assets/animations/characters/Humans/Alchemist/MadChemist/animated_sprite.tscn) |
| 88 | 灵风行者 / WindDancer | Humans/Monk/WindDancer | [WindDancer/](WindDancer/) | [打开](../../../../assets/animations/characters/Humans/Monk/WindDancer/animated_sprite.tscn) |
| 89 | 纵火先锋 / Pyromaniac | Humans/Alchemist/Pyromaniac | [Pyromaniac/](Pyromaniac/) | [打开](../../../../assets/animations/characters/Humans/Alchemist/Pyromaniac/animated_sprite.tscn) |
| 90 | 地狱恶犬 / Hellhound | Monsters/Inferno/Hellhound | [Hellhound/simple_pixel_20261110/](Hellhound/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Inferno/Hellhound/animated_sprite.tscn) |
| 91 | 深渊狱主 / PitLord | Monsters/Inferno/PitLord | [PitLord/simple_pixel_20261110/](PitLord/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Inferno/PitLord/animated_sprite.tscn) |
| 92 | 赤焰幼龙 / FlameDrake | Familiars/Dragonkin/FlameDrake | [FlameDrake/](FlameDrake/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Dragonkin/FlameDrake/animated_sprite.tscn) |
| 93 | 冰霜雏龙 / FrostWyrmling | Familiars/Dragonkin/FrostWyrmling | [FrostWyrmling/](FrostWyrmling/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Dragonkin/FrostWyrmling/animated_sprite.tscn) |
| 94 | 青翠仙蝶 / JadeMoth | Familiars/Spirits/JadeMoth | [JadeMoth/](JadeMoth/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Spirits/JadeMoth/animated_sprite.tscn) |
| 95 | 古灯神怪 / LanternDjinn | Familiars/Spirits/LanternDjinn | [LanternDjinn/](LanternDjinn/) | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Spirits/LanternDjinn/animated_sprite.tscn) |
| 96 | 影刃 / ShadowBlade | Familiars/Feline/ShadowBlade | 无独立制作目录；同名 ShadowBlade 目录属于人类刺客 | [打开](../../../../archive/retired_familiars_20261111/assets/animations/characters/Familiars/Feline/ShadowBlade/animated_sprite.tscn) |
| 97 | 浪人 / Ronin | Humans/Samurai/Ronin | [Ronin/](Ronin/) | [打开](../../../../assets/animations/characters/Humans/Samurai/Ronin/animated_sprite.tscn) |
| 98 | 破军 / Kensei | Humans/Samurai/Kensei | [Kensei/](Kensei/) | [打开](../../../../assets/animations/characters/Humans/Samurai/Kensei/animated_sprite.tscn) |
| 99 | 禁卫 / Guardian | Humans/Knight/Guardian | [Guardian/](Guardian/) | [打开](../../../../assets/animations/characters/Humans/Knight/Guardian/animated_sprite.tscn) |
| 100 | 十字军 / Crusader | Humans/Knight/Crusader | [Crusader/](Crusader/) | [打开](../../../../assets/animations/characters/Humans/Knight/Crusader/animated_sprite.tscn) |
| 101 | 执旗官 / Banneret | Humans/Knight/Banneret | [Banneret/](Banneret/) | [打开](../../../../assets/animations/characters/Humans/Knight/Banneret/animated_sprite.tscn) |
| 102 | 火炎术士 / Pyromancer | Humans/Warlock/Pyromancer | [Pyromancer/](Pyromancer/) | [打开](../../../../assets/animations/characters/Humans/Warlock/Pyromancer/animated_sprite.tscn) |
| 103 | 雷鸣术士 / Electromancer | Humans/Warlock/Electromancer | [Electromancer/](Electromancer/) | [打开](../../../../assets/animations/characters/Humans/Warlock/Electromancer/animated_sprite.tscn) |
| 104 | 执政官 / Archon | Humans/Warlock/Archon | [Archon/](Archon/) | [打开](../../../../assets/animations/characters/Humans/Warlock/Archon/animated_sprite.tscn) |
| 105 | 狙击手 / Sharpshooter | Humans/Ranger/Sharpshooter | [Sharpshooter/](Sharpshooter/) | [打开](../../../../assets/animations/characters/Humans/Ranger/Sharpshooter/animated_sprite.tscn) |
| 106 | 夜行猎手 / Nightstalker | Humans/Assassin/Nightstalker | [Nightstalker/](Nightstalker/) | [打开](../../../../assets/animations/characters/Humans/Assassin/Nightstalker/animated_sprite.tscn) |
| 107 | 影忍 / Shinobi | Humans/Assassin/Shinobi | [Shinobi/](Shinobi/) | [打开](../../../../assets/animations/characters/Humans/Assassin/Shinobi/animated_sprite.tscn) |
| 108 | 醉拳宗师 / DrunkenFist | Humans/Monk/DrunkenFist | [DrunkenFist/](DrunkenFist/) | [打开](../../../../assets/animations/characters/Humans/Monk/DrunkenFist/animated_sprite.tscn) |
| 109 | 禅心尊者 / ZenMaster | Humans/Monk/ZenMaster | [ZenMaster/](ZenMaster/) | [打开](../../../../assets/animations/characters/Humans/Monk/ZenMaster/animated_sprite.tscn) |
| 110 | 虎拳煞 / TigerClaw | Humans/Monk/TigerClaw | [TigerClaw/](TigerClaw/) | [打开](../../../../assets/animations/characters/Humans/Monk/TigerClaw/animated_sprite.tscn) |
| 111 | 萃毒师 / Toxicologist | Humans/Alchemist/Toxicologist | [Toxicologist/](Toxicologist/) | [打开](../../../../assets/animations/characters/Humans/Alchemist/Toxicologist/animated_sprite.tscn) |
| 112 | 投弹工匠 / Bapper | Humans/Alchemist/Bapper | [Bapper/](Bapper/) | [打开](../../../../assets/animations/characters/Humans/Alchemist/Bapper/animated_sprite.tscn) |
| 113 | 鸟嘴医者 / PlagueDoctor | Humans/Alchemist/PlagueDoctor | [PlagueDoctor/](PlagueDoctor/) | [打开](../../../../assets/animations/characters/Humans/Alchemist/PlagueDoctor/animated_sprite.tscn) |
| 114 | 泥沼魔怪 / MireFiend | Monsters/Swamp/MireFiend | [MireFiend/simple_pixel_20261110/](MireFiend/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Swamp/MireFiend/animated_sprite.tscn) |
| 115 | 幽魂恶鬼 / Wraith | Monsters/Undead/Wraith | [Wraith/simple_pixel_20261110/](Wraith/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Undead/Wraith/animated_sprite.tscn) |
| 116 | 虚空巨怪 / VoidBehemoth | Monsters/Void/VoidBehemoth | [VoidBehemoth/simple_pixel_20261110/](VoidBehemoth/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Void/VoidBehemoth/animated_sprite.tscn) |
| 117 | 齿轮潜伏 / GearProwler | Monsters/Clockwork/GearProwler | [GearProwler/simple_pixel_20261110/](GearProwler/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/GearProwler/animated_sprite.tscn) |
| 118 | 机巧工皇 / ClockworkKing | Monsters/Clockwork/ClockworkKing | [ClockworkKing/simple_pixel_20261110/](ClockworkKing/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/ClockworkKing/animated_sprite.tscn) |
| 119 | 炽炉傀儡 / FlameAutomaton | Monsters/Clockwork/FlameAutomaton | [FlameAutomaton/simple_pixel_20261110/](FlameAutomaton/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/FlameAutomaton/animated_sprite.tscn) |
| 120 | 护盾工蜂 / ShieldDrone | Monsters/Clockwork/ShieldDrone | [ShieldDrone/simple_pixel_20261110/](ShieldDrone/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Clockwork/ShieldDrone/animated_sprite.tscn) |
| 121 | 潮汐先知 / TideCaller | Monsters/Abyssal/TideCaller | [TideCaller/simple_pixel_20261110/](TideCaller/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/TideCaller/animated_sprite.tscn) |
| 122 | 海妖幼体 / Krakenspawn | Monsters/Abyssal/Krakenspawn | [Krakenspawn/simple_pixel_20261110/](Krakenspawn/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/Krakenspawn/animated_sprite.tscn) |
| 123 | 深渊猎手 / DeepseaHunter | Monsters/Abyssal/DeepseaHunter | [DeepseaHunter/simple_pixel_20261110/](DeepseaHunter/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/DeepseaHunter/animated_sprite.tscn) |
| 124 | 藤壶魔像 / BarnacleGolem | Monsters/Abyssal/BarnacleGolem | [BarnacleGolem/simple_pixel_20261110/](BarnacleGolem/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Abyssal/BarnacleGolem/animated_sprite.tscn) |
| 125 | 烈焰炎鬼 / FireImp | Monsters/Inferno/FireImp | [FireImp/simple_pixel_20261110/](FireImp/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Inferno/FireImp/animated_sprite.tscn) |
| 126 | 熔岩巨神 / MagmaColossus | Monsters/Inferno/MagmaColossus | [MagmaColossus/simple_pixel_20261110/](MagmaColossus/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Inferno/MagmaColossus/animated_sprite.tscn) |
| 127 | 硫磺魔将 / BrimstoneDemon | Monsters/Inferno/BrimstoneDemon | [BrimstoneDemon/simple_pixel_20261110/](BrimstoneDemon/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Inferno/BrimstoneDemon/animated_sprite.tscn) |
| 128 | 烈焰魅魔 / FlameDancer | Monsters/Inferno/FlameDancer | [FlameDancer/simple_pixel_20261110/](FlameDancer/simple_pixel_20261110/README.md) | [打开](../../../../assets/animations/characters/Monsters/Inferno/FlameDancer/animated_sprite.tscn) |
