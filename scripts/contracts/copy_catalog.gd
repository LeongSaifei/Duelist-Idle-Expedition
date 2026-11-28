extends RefCounted
## 全游戏解释性文案统一管理表（纯静态契约，零视图依赖、零磁盘 I/O）。
##
## 与 Glossary 的分工：
## - `Glossary`：管「专业术语」（简短雅致的固定名词：资材、职业、页面、物品、信物、NPC、地域）。
## - `CopyFormat`：管「数字与标点格式」（Lv.N、×N、−N%、连接符）。
## - `CopyCatalog`（本文件）：管「说明、引导、提示与反馈文案」——
##   1. 通俗易懂：说清楚「是什么、怎么用、为什么不能点、接下来去哪」，不堆砌生僻文言；
##   2. 简短不啰嗦：一句讲清重点，能用短句不写长段；
##   3. 集中管理：同一物品/功能的说明在行囊、万屋、图鉴、模型间只维护这一处。
##
## 【维护铁律】新增跨处复用的说明、引导、提示或物品/锻件描述时，必须收口至本文件（单条 ≤ 75 字、零淘汰词），
## 并同步更新 docs/GLOSSARY.md 与通过 `python3 tools/check_glossary.py --docs`。

const Glossary = preload("res://scripts/contracts/glossary.gd")

## ── 1. 全局帮助、弹窗与设置引导 ────────────────────────────────────────────
const HELP := {
	"guide_title": "旅团操作指南",
	"guide_body":
		"【远征与双队】\n"
		+ "选好甲队或乙队、挑关卡、排好阵就能出征。两队可同时打不同关卡，点顶部标签随时切看战况，结算 5 秒后自动开下一场。\n\n"
		+ "【居所与养成】\n"
		+ "在居所查看成员属性，进行修习升级、兵装强化、突破和觉醒。营火等级越高，可招募人数越多（最多 12 人）。\n\n"
		+ "【本阵与营地】\n"
		+ "可进库房查库存、主殿扩建营火、招贤馆招新人、茶亭聊邻里或逛万屋。招贤馆「换批」可刷新待招募来访者的天赋，招募后固定。\n\n"
		+ "【资材与上限】\n"
		+ "金币、木材、铁锭用于招募、强化和扩建；秘银每 %s自动凝 1 枚（最多存 %d 枚），用于突破和觉醒。\n"
		+ "等级上限 = 营火等级 + 10；通关区域决斗可提高营火上限；Lv.5 突破，Lv.10 觉醒。\n\n"
		+ "【快捷键】\n"
		+ "1–9 / 0 / B 切换页面；Esc 逐层返回。",
	"settings_hint": "窗口、音效和存档管理请到设置页操作。",
	"unimplemented_preview": "目前只有美术外观，养成数值尚未实装。",
	"default_prefs_restored": "已恢复默认显示、帧率和音效设置，游戏进度不受影响。",
	"talent_rule": "天赋在招募时定好，之后不会变，只影响成长倍率。",
	"lobby_refresh_tip_fmt": "重洗待招募来访者的天赋（不影响已入团成员）。每日免费 1 次，之后每次 %s 金币。",
	"lobby_full_roster_note": "\n旅团人数已满，刷新天赋不增加招募名额。",
	"member_joined_tip_fmt": "%s 入团后，营地会自动开始产出对应的职业材料。",
	"party_empty_status_fmt": "出战 0 / %d · 还没安排上阵成员，去远征页编队",
	"floating_cost_tip_fmt": "%s费用 %d/%d · %s费用 %d/%d\n点标题展开完整窗口。",
	"reset_confirm": "重置会清空当前进度并重新开局（窗口和音效设置保留）。\n\n重置前会自动留一份备份，随时可以恢复。",
	"no_backup_short": "暂无备份，重置或导入存档时会自动留存",
	"no_backup_modal": "目前还没有旧档备份。\n重置或导入存档时会自动备份当前进度。",
	"export_blocked_test": "经济测试开启时不能导出存档，请先关闭经济测试。",
	"import_confirm_fmt": "将读取「%s」并覆盖当前进度。\n\n覆盖前会自动备份当前存档，随时可以恢复。",
	"restore_confirm": "将恢复最近一次重置前的备份并覆盖当前进度。\n\n覆盖前也会自动备份当前存档。",
	"offline_no_duplicate": "收益已自动入账，反复查看不会重复领取。",
}

## ── 2. 随身行囊说明与空态引导 ──────────────────────────────────────────────
const BAG := {
	"codex_link_tip": "去图鉴「器物卷」查看已收集和未收集的物品",
	"empty_generic": "这里还是空的。去远征打关可掉珍玩，去万屋可买补给和礼盒。",
	"empty_keepsakes_fmt": "还没有挚友信物。把邻里情谊升到 Lv.5（%s），就能免费领取对方的信物。",
	"overview_intro": "所有资材、补给、礼盒、珍玩、信物、刀铭和药油都收在这里。",
	"empty_bag_title": "行囊为空",
	"keepsake_giver_label": "赠送人",
	"keepsake_giver_fmt": "%s（%s）· 满级赠礼",
	"gift_source_label": "万屋常备 · 邻里礼盒",
	"collection_progress_label": "收藏进度",
	"winter_pack_short": "冬令补给 · 拆开得材料并送寻珍效果",
	"reroll_pick_hint": "选一位要重洗天赋的成员",
	"gift_instant_hint": "送出立刻加情谊，不用等明天",
	"mithril_no_shop": "秘银不能在万屋买卖",
	"quick_sell_confirm_fmt": "再点一次按万屋时价卖出 1 件（+%d 金币）",
	"gift_picker_hint": "选一位邻里送出（不占每日赠礼次数）",
	"gift_seasonal_hint": "当季好礼，送出额外加情谊，不用等明天",
	"curio_guide": "首次获得自动入藏；多余的可以去万屋高价卖出，或点右下角快捷卖掉。",
	"curio_batch_sell_tip": "一键卖掉多余珍玩，每种自动留 1 件收藏",
	"keepsake_bonus_header": "当前生效的信物总加成（常驻 + 随身佩带）：\n",
	"keepsake_equip_rule_fmt": "收进箱子即享常驻加成；随身佩带最多 %d 件（已佩 %d / %d）。",
	"mithril_note": "稀有材料，只用于成员突破、重选专精和觉醒，不能买卖。",
	"material_usage_note": "可在兵装锻坊的熔炉互换其他材料，也能去万屋换成金币。",
	"inscription_usage_note": "可去兵装锻坊升阶（最高 Ⅲ 阶）或拆解返料",
	"oil_apply_hint": "直接给队伍涂药油（只算胜场，败退不扣次数）",
	"oil_refill_tip": "去兵装锻坊制作更多战备药油",
	"oil_protect_inactive": "未启用（点主印保护药油不扣次）",
	"oil_protect_hint": "接下来 3 场远征胜利不扣药油次数（败退不耗）",
	"curio_display_guide_fmt": "摆上床之间展台享常驻加成（最多 %d 件，当季翻倍并锁最后 1 件）；多余可去万屋卖。",
}

## ── 3. 万屋商铺说明与空态引导 ──────────────────────────────────────────────
const SHOP := {
	"banner_intro": "点货摊买卖物品；点阿铃聊天升情谊，买得更便宜、卖得更贵",
	"banner_day_fmt": "营历第 %d 日 · 点货摊买卖物品，点阿铃聊情谊享折扣",
	"restock_tip": "摇铃立刻换一批特惠新货",
	"sell_empty": "行囊里暂时没有可卖的东西。去远征打关能掉珍玩；秘银和信物不可出售。",
	"sell_tray_hint": "点选物品估价卖出（秘银和信物不可售）",
	"sell_duplicates_fmt": "一键卖掉 %d 件多余珍玩（每种留 1 件收藏）",
	"caravan_limit_note": "今日行商限量特惠，每项限购 1 次。",
}

## ── 4. 兵装锻坊说明（工位解锁 + 6 刀铭 + 4 工坊技艺 + 4 药油）───────────────
const FORGE := {
	"craft_inscription_ledger_fmt": "打造刀铭 %s",
	"locked_inscriptions": "升级营火后解锁：用两种材料打造刀铭，全员可自由装卸，最高升到 Ⅲ 阶。",
	"locked_doctrines": "升级营火后解锁：升级 4 项工坊技艺，永久增强强化、熔炉、刀铭和药油效果。",
}

const INSCRIPTION_DESCS := {
	"ironwall": "用铁锭和琥珀打造，大幅提高生命和护甲。",
	"gale": "用兽皮和木材打造，加快出手速度并提高移速。",
	"farshot": "用木材和星尘打造，增加攻击射程和攻击力。",
	"ember": "用星尘和铁锭打造，提高攻击并扩大法术溅射范围（无溅射职业改为额外加攻）。",
	"poise": "用灵灰和兽皮打造，缩短攻击后摇并提高攻击。",
	"vow": "用琥珀和灵灰打造，同时提升生命和攻击，所有职业都好用。",
}

const DOCTRINE_DESCS := {
	"tempering": "每级让全团兵装强化（+1~+10）的属性多加 10%，强化金币省 4%。",
	"smelting": "Lv.2 和 Lv.4 各优化一次熔炉汇率；每级让 5 种职业材料多产 8%。",
	"engraving": "每级让全团已装刀铭效果多加 10%，拆解刀铭返料多 5%。",
	"provisions": "每级让战备药油效果多加 8%；Lv.2 和 Lv.5 把每瓶有效胜场提至 4 场和 5 场。",
}

const OIL_DESCS := {
	"whetstone": "涂在武器上，提高整支队伍的攻击力。",
	"ironwax": "涂在甲胄上，提高整支队伍的生命和护甲。",
	"windbalm": "涂在护腕与护腿上，加快全队攻速和移速。",
	"vermilion": "同时提高全队攻防和射程，适合攻坚区域决斗。",
}

## ── 5. 本阵、远征与历书界面说明 ────────────────────────────────────────────
const CAMP := {
	"welcome_title_fmt": "欢迎 %d 位新邻里",
	"welcome_ack": "知道了",
	"storehouse_tip": "进入库房查看全部库存与产出",
	"neighbors_tip": "和营地邻里、猫狗聊天送礼，提升情谊拿加成",
	"neighbors_entry_tip": "进入茶亭，拜访营地邻里和灵伴",
	"shop_entry_tip": "进入万屋商铺：买特惠补给、礼盒，或卖出多余珍玩",
	"blueprint_tab_tip": "预览下一级营火蓝图（点主殿或按 Tab 也可切换）",
	"blueprint_on_tip": "切回当前（Tab）",
	"blueprint_off_tip": "预览下阶蓝图（Tab）",
	"duel_unlock_cap_hint": "通关区域决斗可提高本阵等级上限。",
	"auto_income_fmt": "每 %d 秒自动入库：金币 +%d · 木材 +%d。关掉窗口也会继续产。",
	"party_cap_tip_fmt": "\n甲队、乙队各自按此上限排阵 · 编队费用 %d / %d · 在居所或远征调整",
	"level_cap_tip_fmt": "当前等级上限 %d 级 · 扩建本阵可提高上限",
	"gold_plaque_tip_fmt": "金币 · 现有 %s\n每 %d 秒自动入库 +%d\n离线最多累积 %s",
	"material_locked_short": "招募对应职业成员后开始自动产出",
	"material_locked_tip": "招募对应职业成员后开始自动产出，已有库存可照常使用。",
	"material_recruit_cta": "\n前往招贤馆招募 →",
	"caravan_sold_out_tip": "今日行商特惠已买完 · 常备补给和寄售照常开放",
	"recruit_invite_tip": "用行囊里的雅客茶帖：免费刷新招贤馆（不占每日免费次数），必出 1 名「出众」天赋访客。",
}

const EXPEDITION := {
	"team_current": "当前",
	"team_idle": "未出征",
	"team_active": "出征中",
	"formation_locked_tip": "这支队伍正在打关，结束或撤退后才能改阵容",
	"oil_active_tip_fmt": "%s已涂「%s」（%s，剩 %d 胜场）\n点这里更换或去兵装锻坊",
	"oil_empty_tip": "涂抹战备药油（仅胜场扣次）",
	"cancel_deploy_tip": "取消布阵（Esc）",
	"background_battle_tip": "切回舆图（后台继续战斗）",
	"stage_locked_hint": "这一关还没解锁，先去居所升级强化成员吧。",
	"enter_battle_tip": "进入所选关卡（Enter）",
	"load_failed_hint": "关卡资源加载失败，退回地图再试一次。",
	"slot_drag_tip_fmt": "当前在第 %d 位 · 拖动换位 · 拖出撤下",
}

const ALMANAC := {
	"calendar_preview_title": "天气预览 · %s",
	"teru_sunny_tip": "晴天娃娃 · 明日祈晴（点击切祈雨）",
	"teru_rainy_tip": "晴天娃娃 · 明日祈雨（点击收起）",
	"teru_idle_tip": "晴天娃娃 · 点击祈晴（免费）",
}

## ── 6. 玩家操作反馈与拦截说明（GameModel）──────────────────────────────────
## Keys are stable across locales. Chinese templates are the shipped fallback.
const ACTION_ERRORS := {
	&"action.unsupported": "暂不支持此操作",
	&"action.state_changed": "状态已变化，请重试",
	&"archive.achievement_unavailable": "没有可领取的成就奖励",
	&"archive.mithril_full": "秘银库存已满，腾出空间后可领取",
	&"archive.milestone_missing": "找不到这项图鉴里程碑",
	&"archive.milestone_claimed": "这项图鉴赏金已经领取过了",
	&"archive.milestone_incomplete": "尚未达到该图鉴收集目标",
	&"archive.entry_missing": "缺少图鉴条目信息",
	&"camp.lobby_empty": "大厅里已经没有待招募的人",
	&"resource.gold_shortfall": "还差 %d 金币",
	&"camp.expansion_complete": "当前营地已完成全部扩建（Lv.%d）",
	&"camp.expansion_frontier": "营火已到「%s」的扩建上限 Lv.%d，通关该区域决斗后再扩建",
	&"bag_shop.inscription_equipped": "请先从成员身上卸下刀铭再寄售",
	&"bag_shop.inscription_missing": "找不到这枚刀铭",
	&"bag_shop.item_missing": "找不到这件行囊物品",
	&"bag_shop.member_required": "请先选择一位已招募成员",
	&"bag_shop.neighbor_level": "营地扩建至 Lv.%d 后结识此邻里",
	&"bag_shop.neighbor_required": "请选择一位营地邻里",
	&"bag_shop.no_spare_curios": "暂无冗余珍玩可批量售出",
	&"bag_shop.offer_missing": "找不到这项今日特惠",
	&"bag_shop.offer_sold_out": "今日已售罄",
	&"bag_shop.recruit_slots_full": "大厅已无空余待招募席位",
	&"bag_shop.restock_limit": "今日招货次数已满",
	&"bag_shop.stack_full": "行囊堆叠已满",
	&"bag_shop.staple_level": "营火 Lv.%d 进货",
	&"bag_shop.staple_missing": "找不到这项常备商品",
	&"bag_shop.stock_shortfall": "库存不足",
	&"forge.craft_level": "营火 Lv.%d 开放刀铭打造",
	&"forge.doctrine_level": "营火 Lv.%d 解锁下一级",
	&"forge.doctrine_limit": "已满级",
	&"forge.doctrine_missing": "找不到这项技艺",
	&"forge.inscription_capacity": "刀铭数量已满（%d/%d）",
	&"forge.inscription_missing": "找不到这枚刀铭",
	&"forge.invalid_smelting_pair": "请选择两种不同的六系材料（秘银不可熔炼）",
	&"forge.member_unowned": "请先招募这位成员",
	&"forge.oil_capacity": "库存已满（%d/%d）",
	&"forge.oil_empty": "暂无库存",
	&"forge.oil_level": "营火 Lv.%d 解锁",
	&"forge.oil_missing": "找不到这款药油",
	&"forge.owner_locked": "当前装备者正在远征",
	&"forge.recipe_missing": "找不到这款刀铭",
	&"forge.salvage_equipped": "请先卸下再拆解",
	&"forge.target_locked": "目标成员正在远征",
	&"forge.team_locked": "%s正在远征，返营后可涂抹",
	&"forge.tier_level": "营火 Lv.%d 解锁 %s 阶",
	&"forge.tier_limit": "已满阶",
	&"forge.upgrade_locked": "装备者正在远征，结束后可升阶",
	&"npc.charm_bond": "需达到「知交」后方可请领送行御守",
	&"npc.charm_used": "今日已请领送行御守",
	&"npc.dilemma_invalid": "未知的茶亭评理抉择",
	&"npc.dilemma_limit": "今日茶话评理已达上限",
	&"npc.dilemma_unavailable": "邻里尚未入营",
	&"npc.dilemma_used": "今日这段争执已评过理",
	&"npc.favor_finished": "今日小托付已完成",
	&"npc.favor_missing": "今日暂未发布小托付",
	&"npc.game_used": "今日雅玩已尽兴，明日再约",
	&"npc.gift_used": "今日已赠心意，明日再来吧",
	&"npc.interaction_unsupported": "暂不支持此互动方式",
	&"npc.keepsake_bond": "需达到「%s」满级方可领受信物",
	&"npc.keepsake_owned": "已珍藏此位挚友的专属信物",
	&"npc.keepsake_unavailable": "暂无可领受的挚友信物",
	&"npc.lesson_bond": "需「熟络」后方可请教",
	&"npc.lesson_used": "今日技艺已请教过",
	&"npc.moment_missing": "当前天时暂无共赏彩蛋",
	&"npc.moment_used": "今日已共赏过这份天时",
	&"npc.neighbor_level": "营地扩建至 Lv.%d 后结识",
	&"npc.neighbor_missing": "找不到这位营地邻里",
	&"npc.rumor_limit": "今日风声已探尽",
	&"npc.rumor_used": "今日已向其打听过风声",
	&"npc.tea_exhausted": "今日茶兴已尽",
	&"npc.tea_insufficient": "今日茶兴不足",
	&"npc.tea_party_used": "今日已围炉共饮，明日再来煮新茶",
	&"npc.toast_bond": "需「初识」后方可对酌",
	&"npc.toast_used": "今日已小酌尽兴",
	&"npc.venue_missing": "未知的营地场所",
	&"npc.welcome_tier_invalid": "未知的迎新营地阶段",
	&"npc.wood_shortfall": "还差木材 %d",
	&"roster.member_missing": "找不到这位成员",
	&"roster.talent_locked": "%s 已入队，天赋从此固定",
	&"growth.awaken_level": "需要 Lv.%d 才能觉醒",
	&"growth.awakened": "已经完成觉醒",
	&"growth.breakthrough_done": "已经完成突破",
	&"growth.breakthrough_level": "需要 Lv.%d 才能突破",
	&"growth.breakthrough_required": "需要先完成突破",
	&"growth.camp_complete": "当前营地已完成全部扩建，修习上限为 Lv.%d",
	&"growth.camp_level": "营火 Lv.%d 只能练到 Lv.%d，扩建营火后继续",
	&"growth.gear_cap": "装备已达到最高强化等级",
	&"growth.level_cap": "已达到最高等级 Lv.%d",
	&"growth.spec_committed": "已经选定专精",
	&"growth.spec_missing": "找不到这条专精",
	&"growth.spec_required": "请选择一条专精",
	&"recruit.already_hired": "这位成员已经加入旅团",
	&"recruit.jobs_expand": "营火 Lv.%d 时最多只能拥有 %d 种职业，升到 Lv.%d 后可招第 %d 种",
	&"recruit.jobs_full": "营火 Lv.%d 时最多只能拥有 %d 种职业",
	&"recruit.locked": "%s（%s）",
	&"recruit.roster_expand": "旅团已满 %d 人，营火 Lv.%d 后可再招",
	&"recruit.roster_full": "旅团已满 %d 人",
	&"resource.mithril_shortfall": "还差 %d 秘银",
}


static func action_reason(code: StringName, args: Array = []) -> String:
	if code == &"":
		return ""
	var translated := TranslationServer.translate(code)
	var template := String(translated) if translated != code else String(ACTION_ERRORS.get(code, ""))
	return template % args if not template.is_empty() and not args.is_empty() else template


const FEEDBACK := {
	"retreat_safe": "小队已撤退，资源没损失。去居所升级或强化后再来试试。",
	"reroll_busy": "这名成员正在出征，回来后再洗练天赋",
	"item_not_usable": "不能直接使用，可留着收藏或去万屋卖掉",
	"team_locked_fmt": "%s正在打关，结束或撤退后才能改阵容",
	"oil_applied_fmt": "已给%s涂上「%s」，接下来 %d 场远征胜利生效（败退不扣次）。",
	"oil_brewed_and_applied_fmt": "现熬并涂好：已给%s涂上「%s」（剩 %d 场远征胜利）。",
	"fortune_omamori_fmt": "已佩带招财御守，接下来 %d 场远征胜利金木 +35%%。",
	"swift_edict_fmt": "已挂上寻珍军令，接下来 %d 场远征胜利多送材料且珍玩掉率翻倍。",
	"shop_restocked_fmt": "阿铃摇铃换了一批特惠新货（花 %d 金币）。",
	"shop_batch_sold_fmt": "一键卖出 %d 件多余珍玩（每种留 1 件收藏），获得 +%d 金币。",
	"member_joined_fmt": "%s 已加入旅团！营地开始自动产出%s，去远征页就能编队上阵。",
	"lobby_refreshed_fmt": "来了一批新访客（第 %d 批），来访者天赋已刷新。",
	"party_restarted": "阵容已调整，当前战斗重新开始（排位顺序决定前后排）。",
	"party_updated_fmt": "%s阵容已保存，去远征地图选关出征吧。",
	"material_bag_desc_fmt": "%s。可用于居所强化、扩建营火或锻坊熔炉换料，富余时也能在万屋卖掉。",
	"timber_bundle_desc_fmt": "拆开立刻获得 %d 木材（随营火等级增加），急用扩建或换料很方便。",
	"oil_bag_desc_fmt": "%s可直接在这里给%s或%s涂上，失败和撤退不扣次数。",
	"item_missing": "行囊里没有这件物品",
	"fortune_cap_fmt": "招财御守剩余场次已满（上限 %d 场）",
	"gift_can_claim_keepsake": " · 可免费领挚友信物",
	"gift_sent_fmt": "把「%s」送给 %s，情谊 +%d%s",
	"sell_item_fmt": "卖出「%s」×%d，获得 +%d 金币。",
	"sell_inscription_fmt": "卖出未装配刀铭「%s」，获得 +%d 金币。",
	"sell_batch_short_fmt": "批量卖出多余珍玩 ×%d",
	"keepsake_missing": "还没有获得这件挚友信物",
	"sell_missing": "行囊里没有可卖出的这件物品",
	"sell_locked": "这件物品已锁定收藏，解锁后才能卖出",
	"material_unsellable": "这种材料不能在万屋卖出",
	"keepsake_received_fmt": "收下了 %s 送的挚友信物「%s」！",
	"recruit_invite_used_fmt": "使用了雅客茶帖，招贤馆换来新访客，「%s」携出众天赋到访！",
	"war_drum_used_fmt": "已使用军阵鼓令，接下来 %d 场远征胜利不扣药油次数。",
	"no_caravan_today": "今天没有行商到访",
	"curio_only_display": "只有风雅珍玩才能摆上展台",
	"curio_use_hint": "风雅珍玩可摆上床之间展台，或去万屋卖出",
}

## ── 7. 资材与 28 款物品统一通俗说明（BagShop 与 CodexItemCatalog 唯一共享）──
const MATERIAL_DESCS := {
	"wood": "扩建本阵、强化兵装与熔炉转料；多余可在万屋出售。",
	"iron": "重卫专属，用于强化、扩建本阵与打造刀铭。",
	"hide": "暗忍专属材料，用于暗忍强化和调配疾行膏。",
	"dust": "术师专属材料，用于术师强化以及穿云铭、炎纹铭打造。",
	"ash": "祈师专属材料，用于祈师强化、打造迅斩铭/护心铭和熬制破阵油。",
	"amber": "统帅专属材料，用于统帅强化、打造不动铭/护心铭和熬制护甲蜡。",
	"metal": "稀有材料，由星台每 %s自动凝结或首通区域决斗获得，用于突破、重选专精和觉醒，不能买卖。",
}

const ITEM_DESCS := {
	# 消耗补给（12）
	"timber_bundle": "拆开立刻获得木材（45 + 营火×8），急着扩建或熔炉换料时很实用。",
	"sandglass": "使用后立刻收取 30 分钟的营地金币、木材和已投产材料，不占离线额度。",
	"fortune_omamori": "接下来 3 场远征胜利的金币和木材 +35%，失败或撤退不扣次数。",
	"artisan_crate": "打开立刻获得铁锭、兽皮、星尘、灵灰、琥珀各 4 份。",
	"reroll_talisman": "选一名已招募成员立刻重洗三项天赋，不花金币，也不占每日免费次数。",
	"swift_edict": "接下来 3 场远征胜利额外送 2 份专属材料，且珍玩掉率翻倍（败退不扣次）。",
	"temper_sand": "撒入锻坊炉火后，下次打造或升阶刀铭专属材料消耗减半（最多叠 3 次）。",
	"weather_incense": "点燃后按营地当前晴雨霜雪赐予对应材料与小额金币，不改动真实天时。",
	"recruit_invite": "在招贤馆递出即可免费换批且不占每日冷却，保底至少 1 名「出众」旅人。",
	"war_drum_order": "接下来 3 场远征胜利优先护住队伍药油不扣耐久（败退不扣次，上限 9）。",
	"osmanthus_sake": "秋令限定：使用立刻收 20 分钟营地产出，再附赠 2 场招财效果（远征金木 +35%）。",
	"yuzu_brazier_pack": "冬令限定：拆开得半捆木材和两种专属材料各 +3，再附赠 2 场寻珍效果。",
	# 邻里礼盒（6）
	"uji_tea_box": "送给任意已结识邻里，立刻 +30 情谊，不占每日赠礼次数。",
	"wagashi_box": "送给任意已结识邻里，立刻 +38 情谊，不占每日赠礼次数。",
	"whetstone_gift": "送给邻里 +30 情谊；送给源藏、辰吉、雷藏、铁造等匠师可加 +48 情谊。",
	"carved_inu": "高档木雕礼物，送给任意已结识邻里立刻 +60 情谊，不占每日次数。",
	"sakura_mochi": "春令茶点：送给邻里 +36 情谊，春季送出额外涨到 +52 情谊。",
	"furin_chime": "夏令风铃：送给邻里 +36 情谊，夏季送出额外涨到 +52 情谊。",
	# 风雅珍玩（10）
	"celadon_censer": "远征掉落的古瓷香炉，首次获得自动入藏，多余的去万屋高价卖掉。",
	"makie_inro": "远征掉落的漆金药匣，适合收藏或去万屋高价变现。",
	"brocade_tea_jar": "第二域起掉落的古陶茶罐，价值不错，多余的可去万屋卖出。",
	"amber_netsuke": "第三域起掉落的松脂坠饰，很值钱，多余的可去万屋高价卖出。",
	"ancient_mirror": "第四域起掉落的古铜镜片，十分稀有，可在万屋换取丰厚金币。",
	"gold_leaf_fan": "第五域起掉落的真金箔折扇，高价珍玩，收藏或寄售都很划算。",
	"sakura_branch_fan": "春季限定珍玩：春季远征、万屋特惠或花见樱祭可得，可收藏或高价卖出。",
	"firefly_lantern": "夏季限定珍玩：夏季远征、万屋特惠或夏祭礼仪可得，可收藏或高价卖出。",
	"maple_comb": "秋季限定珍玩：秋季远征、万屋特惠或百鬼夜礼仪可得，可收藏或高价卖出。",
	"snow_crystal_jade": "冬季限定珍玩：冬季远征、万屋特惠或除夜守岁可得，可收藏或高价卖出。",
}


static func item_desc(item_id: String) -> String:
	return String(ITEM_DESCS.get(item_id, ""))


static func material_desc(mat_id: String, metal_period_text := "") -> String:
	var description := String(MATERIAL_DESCS.get(mat_id, ""))
	return description % metal_period_text if mat_id == "metal" else description


static func inscription_desc(kind_id: String) -> String:
	return String(INSCRIPTION_DESCS.get(kind_id, ""))


static func doctrine_desc(doc_id: String) -> String:
	return String(DOCTRINE_DESCS.get(doc_id, ""))


static func oil_desc(oil_id: String) -> String:
	return String(OIL_DESCS.get(oil_id, ""))


## 契约自检：确认文案表齐全、无空值、单条简洁不啰嗦且零淘汰词。
static func validate_self() -> Array[String]:
	var errors: Array[String] = []
	for iid in Glossary.ITEMS:
		if not ITEM_DESCS.has(iid) or String(ITEM_DESCS[iid]).is_empty():
			errors.append("missing CopyCatalog.ITEM_DESCS: " + iid)
	for kid in Glossary.INSCRIPTIONS:
		if not INSCRIPTION_DESCS.has(kid) or String(INSCRIPTION_DESCS[kid]).is_empty():
			errors.append("missing CopyCatalog.INSCRIPTION_DESCS: " + kid)
	for did in Glossary.DOCTRINES:
		if not DOCTRINE_DESCS.has(did) or String(DOCTRINE_DESCS[did]).is_empty():
			errors.append("missing CopyCatalog.DOCTRINE_DESCS: " + did)
	for oid in Glossary.OILS:
		if not OIL_DESCS.has(oid) or String(OIL_DESCS[oid]).is_empty():
			errors.append("missing CopyCatalog.OIL_DESCS: " + oid)
	for mid in ["wood", "iron", "hide", "dust", "ash", "amber", "metal"]:
		if not MATERIAL_DESCS.has(mid) or String(MATERIAL_DESCS[mid]).is_empty():
			errors.append("missing CopyCatalog.MATERIAL_DESCS: " + mid)
	var tables := [HELP, BAG, SHOP, FORGE, CAMP, EXPEDITION, ALMANAC, FEEDBACK, MATERIAL_DESCS, ITEM_DESCS, INSCRIPTION_DESCS, DOCTRINE_DESCS, OIL_DESCS]
	for tbl in tables:
		for k in (tbl as Dictionary):
			var txt := String(tbl[k])
			if txt.is_empty():
				errors.append("empty copy entry: " + String(k))
			if String(k) != "guide_body" and txt.length() > 75:
				errors.append("copy entry too verbose (>75 chars): %s (%d)" % [String(k), txt.length()])
			for bad in Glossary.RETIRED_TERMS:
				if txt.contains(String(bad)):
					errors.append("copy entry '%s' contains retired term '%s'" % [String(k), String(bad)])
	return errors
