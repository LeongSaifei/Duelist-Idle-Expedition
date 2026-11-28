extends RefCounted
## Shared presentation constants for this surface.


static var SLOT_ROLES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["expedition_page_specs.slot_roles"])
static var SLOT_NUMERALS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["expedition_page_specs.slot_numerals"])
static var CHAPTER_NUMERALS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["expedition_page_specs.chapter_numerals"])
const REGION_UI_THEMES := [
	{ # 0 风林 · 晴昼暖米和纸
		"dark": false, "bg": Color("f6efe0", 0.94), "popup_bg": Color("f7f0e2", 0.97),
		"pocket": Color("ebe1cb", 0.92), "pocket_hover": Color("f9f2e2", 0.98),
		"hover": Color("e2d5b8", 0.58), "chip_active": Color("e6d7b6", 0.96), "chip_alt": Color("dce3df", 0.94),
		"washi_tint": Color(0.96, 0.92, 0.80, 0.36), "top_hi": Color(1.0, 0.99, 0.94, 0.80), "bottom_shade": Color(0.28, 0.20, 0.12, 0.14),
		"ink": Color("2b1e14"), "muted": Color("746047"), "accent": Color("b63826"), "boss": Color("c68b2e"),
		"bead_empty": Color("c7b593", 0.78), "bead_core": Color("f6efe0", 0.86), "crest_bg": Color("ddd2ba", 0.82),
		"scroll_rod": Color("4f3926"), "scroll_hi": Color("7b5a3d", 0.72), "rod_cap": Color("c7a058"),
		"shadow": Color(0.12, 0.08, 0.05, 0.18), "divider": Color("bfa984", 0.55),
	},
	{ # 1 秋原 · 金午琥珀和纸
		"dark": false, "bg": Color("f8ecd6", 0.94), "popup_bg": Color("f9eedb", 0.97),
		"pocket": Color("ecdcbe", 0.92), "pocket_hover": Color("fbf2e0", 0.98),
		"hover": Color("e6cea6", 0.58), "chip_active": Color("ecd4ad", 0.96), "chip_alt": Color("e3dac7", 0.94),
		"washi_tint": Color(0.98, 0.90, 0.74, 0.36), "top_hi": Color(1.0, 0.98, 0.90, 0.82), "bottom_shade": Color(0.32, 0.20, 0.10, 0.15),
		"ink": Color("332012"), "muted": Color("7e5f40"), "accent": Color("c45424"), "boss": Color("d48d28"),
		"bead_empty": Color("cfb68d", 0.78), "bead_core": Color("f8ecd6", 0.88), "crest_bg": Color("e2cca8", 0.82),
		"scroll_rod": Color("5a3820"), "scroll_hi": Color("8b5a34", 0.72), "rod_cap": Color("d6a44e"),
		"shadow": Color(0.16, 0.09, 0.04, 0.19), "divider": Color("c7a474", 0.55),
	},
	{ # 2 古迹 · 月夜深靛润纸（浅金暖字）
		"dark": true, "bg": Color("1c2840", 0.92), "popup_bg": Color("1a253c", 0.96),
		"pocket": Color("283854", 0.92), "pocket_hover": Color("334668", 0.96),
		"hover": Color("2f4264", 0.72), "chip_active": Color("32486e", 0.96), "chip_alt": Color("2a3e5e", 0.94),
		"washi_tint": Color(0.54, 0.68, 0.92, 0.10), "top_hi": Color(0.76, 0.86, 1.0, 0.28), "bottom_shade": Color(0.05, 0.08, 0.16, 0.38),
		"ink": Color("f6edd8"), "muted": Color("adc0da"), "accent": Color("ebb95a"), "boss": Color("f5cc72"),
		"bead_empty": Color("4c6184", 0.85), "bead_core": Color("23324d", 0.90), "crest_bg": Color("2a3b58", 0.92),
		"scroll_rod": Color("121a2c"), "scroll_hi": Color("364a70", 0.75), "rod_cap": Color("e2be72"),
		"shadow": Color(0.03, 0.05, 0.12, 0.42), "divider": Color("4c6288", 0.60), "habitat_tint": Color("b8c6de"),
	},
	{ # 3 苇泽 · 烟雨竹青润纸
		"dark": false, "bg": Color("e7f0eb", 0.93), "popup_bg": Color("ebf3ee", 0.97),
		"pocket": Color("d5e3dc", 0.92), "pocket_hover": Color("eff7f2", 0.98),
		"hover": Color("c6dad1", 0.60), "chip_active": Color("cde0d7", 0.96), "chip_alt": Color("d6e2df", 0.94),
		"washi_tint": Color(0.84, 0.93, 0.90, 0.30), "top_hi": Color(0.96, 1.0, 0.98, 0.82), "bottom_shade": Color(0.14, 0.24, 0.22, 0.15),
		"ink": Color("1e2f2b"), "muted": Color("546e68"), "accent": Color("2b766c"), "boss": Color("be4836"),
		"bead_empty": Color("9cb6ae", 0.80), "bead_core": Color("e7f0eb", 0.88), "crest_bg": Color("c5d8cf", 0.84),
		"scroll_rod": Color("2d423e"), "scroll_hi": Color("4e6e67", 0.72), "rod_cap": Color("b8a268"),
		"shadow": Color(0.07, 0.13, 0.12, 0.20), "divider": Color("94b0a7", 0.58), "habitat_tint": Color("eff6f2"),
	},
	{ # 4 菌窟 · 幽暮青杉深底
		"dark": true, "bg": Color("1a2f34", 0.92), "popup_bg": Color("182c30", 0.96),
		"pocket": Color("254046", 0.92), "pocket_hover": Color("305259", 0.96),
		"hover": Color("2c4a51", 0.72), "chip_active": Color("2c5056", 0.96), "chip_alt": Color("26444a", 0.94),
		"washi_tint": Color(0.46, 0.86, 0.78, 0.09), "top_hi": Color(0.60, 0.94, 0.86, 0.28), "bottom_shade": Color(0.04, 0.10, 0.12, 0.40),
		"ink": Color("e8f4ee"), "muted": Color("97bfb8"), "accent": Color("4ad6b4"), "boss": Color("f0ca6c"),
		"bead_empty": Color("41656b", 0.85), "bead_core": Color("1e353a", 0.90), "crest_bg": Color("264248", 0.92),
		"scroll_rod": Color("112024"), "scroll_hi": Color("2e5258", 0.75), "rod_cap": Color("68c9b0"),
		"shadow": Color(0.03, 0.08, 0.10, 0.42), "divider": Color("43686e", 0.60), "habitat_tint": Color("b0d0c9"),
	},
	{ # 5 晶洞 · 星夜深蓝秘底
		"dark": true, "bg": Color("172642", 0.92), "popup_bg": Color("15233d", 0.96),
		"pocket": Color("22365c", 0.92), "pocket_hover": Color("2c4574", 0.96),
		"hover": Color("2a406b", 0.74), "chip_active": Color("2d4775", 0.96), "chip_alt": Color("263c64", 0.94),
		"washi_tint": Color(0.52, 0.78, 1.0, 0.10), "top_hi": Color(0.68, 0.88, 1.0, 0.30), "bottom_shade": Color(0.04, 0.07, 0.16, 0.42),
		"ink": Color("edf2fc"), "muted": Color("9eb8dc"), "accent": Color("68c4f6"), "boss": Color("f2cf78"),
		"bead_empty": Color("445d88", 0.85), "bead_core": Color("1b2d4d", 0.90), "crest_bg": Color("22385e", 0.92),
		"scroll_rod": Color("0f192d"), "scroll_hi": Color("324f82", 0.75), "rod_cap": Color("88cef6"),
		"shadow": Color(0.02, 0.05, 0.14, 0.44), "divider": Color("445f8c", 0.62), "habitat_tint": Color("b4c6e2"),
	},
	{ # 6 霜林 · 冬晨素白霜纸
		"dark": false, "bg": Color("eef4f8", 0.94), "popup_bg": Color("f2f7fa", 0.97),
		"pocket": Color("dce7ef", 0.92), "pocket_hover": Color("f6fafd", 0.98),
		"hover": Color("cfe0ec", 0.60), "chip_active": Color("d3e3ef", 0.96), "chip_alt": Color("dce6ee", 0.94),
		"washi_tint": Color(0.90, 0.95, 1.0, 0.28), "top_hi": Color(1.0, 1.0, 1.0, 0.90), "bottom_shade": Color(0.16, 0.24, 0.32, 0.14),
		"ink": Color("1e2c3a"), "muted": Color("5b7084"), "accent": Color("3870a4"), "boss": Color("c44a38"),
		"bead_empty": Color("a4bacb", 0.80), "bead_core": Color("eef4f8", 0.90), "crest_bg": Color("cfdce6", 0.85),
		"scroll_rod": Color("2f3f52"), "scroll_hi": Color("526d88", 0.72), "rod_cap": Color("b8cce0"),
		"shadow": Color(0.08, 0.13, 0.20, 0.19), "divider": Color("9cb4c8", 0.58), "habitat_tint": Color("f3f8fc"),
	},
	{ # 7 雪岭 · 暮雪霞韵和纸
		"dark": false, "bg": Color("f4ebe8", 0.93), "popup_bg": Color("f7efec", 0.97),
		"pocket": Color("e6d8d6", 0.92), "pocket_hover": Color("fbf4f2", 0.98),
		"hover": Color("decac8", 0.60), "chip_active": Color("e2cfd0", 0.96), "chip_alt": Color("dadbe6", 0.94),
		"washi_tint": Color(0.98, 0.89, 0.85, 0.30), "top_hi": Color(1.0, 0.97, 0.95, 0.84), "bottom_shade": Color(0.24, 0.18, 0.26, 0.16),
		"ink": Color("2a2234"), "muted": Color("6c6074"), "accent": Color("bc4240"), "boss": Color("3a5e94"),
		"bead_empty": Color("baa8b2", 0.80), "bead_core": Color("f4ebe8", 0.88), "crest_bg": Color("dfd0d2", 0.84),
		"scroll_rod": Color("3d3246"), "scroll_hi": Color("685575", 0.72), "rod_cap": Color("d4a468"),
		"shadow": Color(0.13, 0.09, 0.16, 0.20), "divider": Color("b49ea8", 0.58), "habitat_tint": Color("f8f0ee"),
	},
	{ # 8 岩谷 · 熔霞熏杉深底
		"dark": true, "bg": Color("2c1f1c", 0.93), "popup_bg": Color("281c19", 0.96),
		"pocket": Color("3e2c27", 0.92), "pocket_hover": Color("4e3730", 0.96),
		"hover": Color("4a332b", 0.76), "chip_active": Color("54382c", 0.96), "chip_alt": Color("44302a", 0.94),
		"washi_tint": Color(0.95, 0.58, 0.36, 0.10), "top_hi": Color(1.0, 0.76, 0.54, 0.30), "bottom_shade": Color(0.10, 0.05, 0.04, 0.42),
		"ink": Color("faebd4"), "muted": Color("c8aa96"), "accent": Color("f27c34"), "boss": Color("f7c45c"),
		"bead_empty": Color("6a4c42", 0.85), "bead_core": Color("33231f", 0.90), "crest_bg": Color("3f2c26", 0.92),
		"scroll_rod": Color("1c1210"), "scroll_hi": Color("5c3a2d", 0.75), "rod_cap": Color("e8964c"),
		"shadow": Color(0.08, 0.03, 0.02, 0.44), "divider": Color("6e4d42", 0.60), "habitat_tint": Color("d4beb2"),
	},
	{ # 9 古垒 · 烬夜黑漆金字
		"dark": true, "bg": Color("211920", 0.94), "popup_bg": Color("1e161d", 0.97),
		"pocket": Color("322630", 0.92), "pocket_hover": Color("42323f", 0.96),
		"hover": Color("3d2d39", 0.76), "chip_active": Color("4a2e33", 0.96), "chip_alt": Color("382a36", 0.94),
		"washi_tint": Color(0.92, 0.52, 0.46, 0.09), "top_hi": Color(0.98, 0.78, 0.62, 0.28), "bottom_shade": Color(0.06, 0.03, 0.06, 0.44),
		"ink": Color("faf0dc"), "muted": Color("c4aba8"), "accent": Color("e44e3a"), "boss": Color("f5c660"),
		"bead_empty": Color("5d4854", 0.85), "bead_core": Color("271e26", 0.90), "crest_bg": Color("342731", 0.92),
		"scroll_rod": Color("140e14"), "scroll_hi": Color("4c3442", 0.75), "rod_cap": Color("e2b058"),
		"shadow": Color(0.05, 0.02, 0.05, 0.46), "divider": Color("614854", 0.60), "habitat_tint": Color("ceb8bc"),
	},
]

const REGION_CTA_PALETTES := [
	# [start_palette, retry_palette, disabled_bg, disabled_trim]
	{ # 0 风林 · 朱泥 / 暖铜杉
		"start": ["a24231", "b74e3b", "833325", "e8cc8c", "f7e2aa"],
		"retry": ["8d5b36", "a26b41", "704628", "e6cb8e", "f5dfa8"],
		"dis_bg": "e4d9c2", "dis_trim": "9c8b70",
	},
	{ # 1 秋原 · 枫红 / 焙栗木
		"start": ["b34926", "c75832", "91381b", "f2d28b", "fce4a8"],
		"retry": ["8a542d", "9e6338", "6e4120", "e8c47e", "f7da9e"],
		"dis_bg": "e8d8bc", "dis_trim": "a68e6c",
	},
	{ # 2 古迹 · 月夜琉璃靛 / 暮青石
		"start": ["2f548c", "3d68a8", "223f6c", "f0cf7a", "fce29d"],
		"retry": ["293f66", "365180", "1d2e4c", "a4bfe0", "c4d8f2"],
		"dis_bg": "24324c", "dis_trim": "556b90",
	},
	{ # 3 苇泽 · 烟雨黛竹青 / 烟苇绿
		"start": ["286b62", "358278", "1d524b", "dfd69c", "f2ebbd"],
		"retry": ["46645c", "567a70", "354e47", "bdd4ca", "d8eae2"],
		"dis_bg": "cfe0d8", "dis_trim": "7f9c92",
	},
	{ # 4 菌窟 · 幽暮荧翠青 / 幽苔青
		"start": ["22796b", "2d9282", "185c52", "8ef0d8", "b4fae8"],
		"retry": ["264d4e", "336364", "1b393a", "7dbab0", "a2d6cd"],
		"dis_bg": "223a3f", "dis_trim": "4b7378",
	},
	{ # 5 晶洞 · 星夜寒晶蓝 / 星靛蓝
		"start": ["2765a6", "347bc2", "1c4c80", "9edcff", "c4ebff"],
		"retry": ["254370", "32568c", "1b3257", "8cb8e4", "b4d4f5"],
		"dis_bg": "1e3052", "dis_trim": "4f6c9a",
	},
	{ # 6 霜林 · 冬晨寒松蓝 / 霜灰松
		"start": ["34628f", "4376a8", "264a6e", "d8e8f5", "eef6fc"],
		"retry": ["526b7e", "648096", "3e5363", "c4d8e8", "dfecf6"],
		"dis_bg": "d8e4ed", "dis_trim": "8aa2b6",
	},
	{ # 7 雪岭 · 暮雪霞红 / 寒岚紫
		"start": ["a83e42", "bf4c50", "872e32", "f2d0a0", "fce2bc"],
		"retry": ["585678", "6b6890", "44425e", "d8c8de", "ece0f0"],
		"dis_bg": "e2d6d6", "dis_trim": "9c8a92",
	},
	{ # 8 岩谷 · 熔岩炽橙 / 灼玄岩
		"start": ["be4d24", "d45d31", "993a18", "f8cc74", "ffe09c"],
		"retry": ["633b2e", "7a4a3a", "4c2c22", "dfa26e", "f2be8e"],
		"dis_bg": "3d2b26", "dis_trim": "7a584c",
	},
	{ # 9 古垒 · 焚城炽焰朱 / 烬铁漆
		"start": ["b83228", "cf3f34", "91241c", "f6cc70", "ffe094"],
		"retry": ["522f34", "693d44", "3d2226", "d8ab6a", "edc68c"],
		"dis_bg": "30232d", "dis_trim": "6a505e",
	},
]

const MAP_OVERLAY_Z := 6
const DEPARTURE_ART_IDS := [
	"ground/cedar_00", "river/river_255_0", "banks/flat_pebble", "bridges/horizontal",
	"environment/washi_sky", "environment/ukiyoe_clouds", "perimeter/gate",
	"perimeter/shrine_precinct", "props/stone_lantern", "props/war_banner",
]
