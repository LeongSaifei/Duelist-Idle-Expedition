extends RefCounted
## Resolves the art of a released shot independently of its collision and damage kind.

const Catalog := preload("res://data/expedition/projectile_art.json")
const BasicAttacks := preload("res://data/expedition/basic_attacks.json")
const Foley := preload("res://scripts/views/shared/audio/character_foley.gd")
const Specs := preload("res://scripts/views/expedition/battle/expedition_battle_specs.gd")
# Shape, pigment and procedural contact material for art without a dedicated frame.
const STYLES := {
	"arrow": ["arrow", Color("#cfb895"), "wood"],
	"bolt": ["bolt", Color("#becbd0"), "iron"],
	"spear": ["spear", Color("#c9c5ae"), "steel"],
	"shell": ["bomb", Color("#a9967b"), "boom"],
	"bomb": ["bomb", Color("#d6a660"), "boom"],
	"talon": ["blade", Color("#a48259"), "bird"],
	"trap": ["trap", Color("#b2a08a"), "gear"],
	"blade": ["blade", Color("#b4cddd"), "edge"],
	"shuriken": ["star", Color("#b4cddd"), "edge"],
	"anchor": ["blade", Color("#7bb1ab"), "chain"],
	"fire_lash": ["lash", Color("#ea8050"), "flame"],
	"gold": ["ring", Color("#e2c477"), "bell"],
	"gear_orb": ["ring", Color("#e2b66e"), "gear"],
	"time": ["clock", Color("#a4cab4"), "clock"],
	"arcane": ["star", Color("#a09bdf"), "rune"],
	"seal": ["ring", Color("#d8ae6e"), "bell"],
	"needle": ["bolt", Color("#95cdaf"), "glass"],
	"poison": ["drop", Color("#9db46e"), "glass"],
	"spore": ["cloud", Color("#909d5d"), "acid"],
	"ink": ["cloud", Color("#766385"), "water"],
	"water": ["drop", Color("#73beb8"), "water"],
	"lure": ["star", Color("#c5e89e"), "bell"],
	"sonic": ["ring", Color("#b7b0d7"), "air"],
	"void": ["star", Color("#9a81c0"), "ghost"],
	"ghost": ["wisp", Color("#a9bacb"), "ghost"],
	"lightning": ["arc", Color("#8acfdc"), "arc"],
	"tracer": ["tracer", Color("#ebce92"), "gear"],
	"frost": ["shard", Color("#abdbf2"), "ice"],
	"flame": ["wisp", Color("#ee9857"), "flame"],
	"meteor": ["wisp", Color("#d97e4c"), "boom"],
	"blast": ["star", Color("#edba83"), "boom"],
}
var _library: RefCounted
var _roles := {}
var _attacks := {}

func _init(library: RefCounted) -> void:
	_library = library

func attack(visual: String, index: int, frames: SpriteFrames = null) -> StringName:
	var key: Variant = frames if visual.is_empty() else visual
	if not _attacks.has(key):
		var pool: Array = BasicAttacks.data.get(visual, {}).keys()
		# Preview fixtures and any unregistered art still get the ordinary animation fallback.
		if pool.is_empty():
			if not frames:
				frames = _library.frames(visual)
			for name in Specs.ATTACK_CANDIDATES:
				if frames and frames.has_animation(name):
					pool.append(name)
			if frames and pool.is_empty() and not frames.get_animation_names().is_empty():
				pool.append(&"idle" if frames.has_animation(&"idle") else frames.get_animation_names()[0])
		_attacks[key] = pool
	var attacks: Array = _attacks[key]
	return &"idle" if attacks.is_empty() else StringName(attacks[(maxi(1, index) - 1) % attacks.size()])


static func contact_frame(visual: String, action: StringName) -> int:
	return int(BasicAttacks.data.get(visual, {}).get(String(action), 0))

func resolve(host: Control, shot: Dictionary) -> Dictionary:
	var visual := String(shot.get("source_visual", ""))
	var source: AnimatedSprite2D = host._sprites.get(shot.get("source_id", ""))
	if visual.is_empty() and source:
		visual = source.get_meta("visual", "")
	if not Catalog.data.has(visual):
		return {}
	var action: StringName = attack(visual, shot.release_index) if shot.has("release_index") else (source.animation if source else &"attack")
	return art_for_action(visual, action)


func art_for_action(visual: String, action: StringName) -> Dictionary:
	if not Catalog.data.has(visual):
		return {}
	prepare_role(visual)
	var choices: Dictionary = _roles[visual]
	return choices.get(action, choices[&"default"])

func prepare_role(visual: String) -> void:
	if Catalog.data.has(visual) and not _roles.has(visual):
		var record: Dictionary = Catalog.data[visual]
		var variants := {&"default": prepare_art(visual, record)}
		for key in record.get("actions", {}):
			variants[StringName(key)] = prepare_art(visual, record.actions[key])
		_roles[visual] = variants

const LAUNCH_DURATION := 0.22

static func impact_sound(visual: String, style: String) -> String:
	if style == "arrow":
		return "arrow_hit"
	if style in ["shell", "bomb", "meteor", "blast"]:
		return "fireball_boom"
	return Foley.cue(visual, "impact_" + str(STYLES[style][2]))


func prepare_art(visual: String, config: Dictionary) -> Dictionary:
	var style: String = config.style
	var recipe: Array = STYLES[style]
	var sound := impact_sound(visual, style)
	var default_rotate := style in ["arrow", "bolt", "spear", "talon", "blade", "anchor", "fire_lash", "needle", "lightning", "tracer", "frost", "flame", "meteor"]
	var default_spin := 14.0 if style == "shuriken" else (7.5 if style in ["bomb", "poison", "gear_orb"] else 0.0)
	var default_launch_rotate := style in ["arrow", "bolt", "spear", "shell", "tracer", "needle", "fire_lash", "lightning", "flame", "meteor"]
	var art := {"style":style, "shape":recipe[0], "color":recipe[1], "sound":sound,
		"contact":config.get("contact", "metal"), "emission":config.get("emission", ""),
		"trail":config.get("trail", ""), "accent":float(config.get("accent", 1.0)),
		"pigment":Color(config.get("pigment", recipe[1])),
		"burns":style in ["shell", "bomb", "flame", "meteor", "fire_lash"],
		"muzzle":config.get("muzzle", []),
		"rotate":bool(config.get("rotate", default_rotate)),
		"spin":float(config.get("spin", default_spin)),
		"upright_flip":bool(config.get("upright_flip", true)),
		"launch_rotate":bool(config.get("launch_rotate", default_launch_rotate)),
		"scale_bias":float(config.get("scale_bias", 1.0))}
	for phase in ["launch", "flight", "impact"]:
		if not config.has(phase):
			continue
		var ref := String(config[phase])
		if ref.is_empty():
			continue
		var id := visual
		var action := &""
		if ref.begins_with(":"):
			action = StringName(ref.substr(1))
		else:
			id = visual + "/" + ref.get_slice(":", 0)
			action = StringName(ref.get_slice(":", 1)) if ":" in ref else StringName(_library.default_action(id))
		var frames: SpriteFrames = _library.frames(id)
		if not frames or not frames.has_animation(action):
			continue
		var density := maxf(0.5, float(_library.pixel_density(id)))
		art[phase] = {"frames":frames, "action":action, "bounds":_library.bounds(id, action), "density":density}
	return art


static func world_pixel_scale(cell_height: float) -> float:
	return (cell_height * Specs.FIGURE_CELLS) / Specs.AUTHORED_BODY_RULER


## Canvas coordinates are local to the board for airborne/body effects, absolute for ground effects.
static func draw_frame(canvas: CanvasItem, art: Dictionary, phase: String, center: Vector2, extent: float, angle: float, time: float, origin: Vector2, alpha := 1.0, pixel_scale := 0.0, flip_x := false, flip_y := false) -> bool:
	if not art.has(phase):
		return false
	var clip: Dictionary = art[phase]
	var bounds: Rect2 = clip.bounds
	if not bounds.has_area():
		return false
	var frames: SpriteFrames = clip.frames
	var count := frames.get_frame_count(clip.action)
	if count <= 0:
		return false
	var index := mini(int(clampf(time, 0.0, 0.9999) * count), count - 1) if phase in ["impact", "launch"] else int(maxf(0.0, time) * maxf(1.0, frames.get_animation_speed(clip.action))) % count
	var texture := frames.get_frame_texture(clip.action, index)
	if texture == null:
		return false
	var scale := 1.0
	if pixel_scale > 0.0:
		scale = clampf((pixel_scale / maxf(0.5, float(clip.get("density", 1.0)))) * float(art.get("scale_bias", 1.0)), 0.5, 4.5)
	else:
		scale = extent / maxf(bounds.size.x, bounds.size.y)
	var sx := -scale if flip_x else scale
	var sy := -scale if flip_y else scale
	canvas.draw_set_transform((origin + center).round(), angle, Vector2(sx, sy))
	canvas.draw_texture(texture, -bounds.get_center(), Color(1, 1, 1, alpha))
	canvas.draw_set_transform(origin)
	return true


static func draw_launch(canvas: CanvasItem, art: Dictionary, center: Vector2, dir: Vector2, cell: float, age: float, duration: float, origin: Vector2, motion := true, pixel_scale := 0.0) -> void:
	if art.is_empty():
		return
	var t := clampf(age / maxf(0.01, duration), 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.28, 1.0, t)
	if fade <= 0.01:
		return
	var unit_dir := dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	var pscale := pixel_scale if pixel_scale > 0.0 else world_pixel_scale(cell)
	var use_rot := bool(art.get("launch_rotate", true))
	var rot := unit_dir.angle() if use_rot else 0.0
	var flip_x := not use_rot and unit_dir.x < 0.0
	var flip_y := use_rot and unit_dir.x < 0.0
	if draw_frame(canvas, art, "launch", center, 0.0, rot, t, origin, fade, pscale, flip_x, flip_y):
		return
	var pigment: Color = art.get("pigment", art.get("color", Color("#f2d29b")))
	var bright := Color(pigment.lightened(0.45), fade * 0.9)
	var side := unit_dir.orthogonal()
	var span := pscale * lerpf(4.0, 10.0, smoothstep(0.0, 0.55, t))
	if motion:
		for sign_v: float in [-1.0, 1.0]:
			var ray: Vector2 = (unit_dir * 0.78 + side * sign_v * 0.62).normalized()
			canvas.draw_line((center + ray * span * 0.25).round(), (center + ray * span).round(), bright, maxf(1.0, pscale * 0.85))
	canvas.draw_rect(Rect2((center - Vector2.ONE * pscale).round(), Vector2.ONE * pscale * 2.0), Color("#fff4dc", fade * 0.85))


static func draw_flight(canvas: CanvasItem, art: Dictionary, center: Vector2, dir: Vector2, cell: float, time: float, origin: Vector2, motion := true, pixel_scale := 0.0) -> void:
	var r := clampf(cell * .09, 3.0, 8.0)
	var pscale := pixel_scale if pixel_scale > 0.0 else world_pixel_scale(cell)
	var unit_dir := dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	if motion:
		_draw_trail(canvas, art, center, unit_dir, r, time)
	var spin := float(art.get("spin", 0.0))
	var do_rotate := bool(art.get("rotate", true))
	var angle := 0.0
	var flip_x := false
	var flip_y := false
	if spin != 0.0:
		angle = time * spin * (-1.0 if unit_dir.x < 0.0 else 1.0)
	elif do_rotate:
		angle = unit_dir.angle()
		flip_y = unit_dir.x < 0.0 and bool(art.get("upright_flip", true))
	else:
		flip_x = unit_dir.x < 0.0
	if draw_frame(canvas, art, "flight", center, r * 3.6, angle, time, origin, 1.0, pscale, flip_x, flip_y):
		return
	var c: Color = art.color
	var side := unit_dir.orthogonal()
	var tip := center + unit_dir * r
	var tail := center - unit_dir * r
	match art.shape:
		"arrow", "spear", "bolt":
			canvas.draw_line(tail-unit_dir*r, tip, c.darkened(.4), maxf(1.4,r*.40))
			canvas.draw_colored_polygon(PackedVector2Array([tip+unit_dir*r*.5,center+side*r*.45,center-side*r*.45]),c)
			if art.shape == "arrow":
				for sign_x in [-1,1]:
					canvas.draw_line(tail,tail-unit_dir*r+side*r*.4*sign_x,c,1.5)
		"tracer":
			canvas.draw_line(tail-unit_dir*r*.7, center, c.darkened(.4), 1.5)
			canvas.draw_line(center,tip,c.lightened(.35),maxf(2.0,r*.55))
		"trap":
			# The jaws are folded for the toss. The authored jaws snap at ground contact.
			canvas.draw_line(tail, tip, c.darkened(.5), r * 1.1)
			canvas.draw_line(tail, tip, c, r * .42)
			canvas.draw_circle(tail, r * .32, c.lightened(.3))
		"star":
			canvas.draw_colored_polygon(PackedVector2Array([tip,center+side*r*.35,center+side*r,
				center-unit_dir*r*.35,tail,center-side*r*.35,center-side*r,center+unit_dir*r*.35]), c)
			canvas.draw_circle(center,r*.28,c.lightened(.65))
		"blade", "shard":
			canvas.draw_colored_polygon(PackedVector2Array([tip+unit_dir*r,center+side*r*.7,tail,center-side*r*.35]),c)
			canvas.draw_line(tail,tip,c.lightened(.45),1.4)
		"lash", "arc":
			canvas.draw_polyline(PackedVector2Array([tail-unit_dir*r,tail+side*r*.65,center-side*r*.4,tip]),c,maxf(1.5,r*.42))
		"clock", "ring":
			canvas.draw_arc(center,r,0,TAU,12,c,2.0)
			if art.shape == "clock":
				canvas.draw_line(center,center+Vector2.UP*r,c,1.5)
			else:
				canvas.draw_arc(tail,r*.7,0,TAU,12,c.lightened(.25),1.0)
		"bomb":
			canvas.draw_circle(center,r,c.darkened(.55))
			canvas.draw_line(center-side*r,center-side*r*1.6+unit_dir*r*.5,c,2.0)
		"cloud":
			for offset in [side*r*.45,-side*r*.4,-unit_dir*r*.7]:
				canvas.draw_circle(center+offset,r*.62,c)
		_:
			canvas.draw_colored_polygon(PackedVector2Array([tail-unit_dir*r,center+side*r*.65,tip,center-side*r*.65]),c.darkened(.2))
			canvas.draw_circle(center,r*.62,c.lightened(.25))

static func draw_terminal(canvas: CanvasItem, art: Dictionary, point: Vector2, dir: Vector2, cell: float, time: float, origin: Vector2, pixel_scale := 0.0) -> void:
	var pscale := pixel_scale if pixel_scale > 0.0 else world_pixel_scale(cell)
	var offset := clampf(cell * .09, 3.0, 8.0) * (1.0 if art.shape == "tracer" else 1.5)
	if art.has("flight"):
		var clip: Dictionary = art.flight
		var extent: Vector2 = clip.bounds.size
		if extent.x > 0.0:
			var scale := clampf((pscale / maxf(0.5, float(clip.get("density", 1.0)))) * float(art.get("scale_bias", 1.0)), 0.5, 4.5)
			offset = extent.x * 0.42 * scale
	draw_flight(canvas, art, point - dir * offset, dir, cell, time, origin, false, pscale)

static func _draw_trail(canvas: CanvasItem, art: Dictionary, head: Vector2, dir: Vector2, radius: float, time: float) -> void:
	var pigment: Color = art.get("pigment", art.color)
	var scale := radius * float(art.get("accent", 1.0))
	var side := dir.orthogonal()
	var root := head - dir * radius * 0.85
	var tail := root - dir * scale * 2.6
	match art.get("trail", ""):
		"fletch":
			canvas.draw_line(root.lerp(tail, .39), root.lerp(tail, .84), Color(pigment, .52), 1.0)
		"tracer", "splinter":
			canvas.draw_line(root.lerp(tail, .17), tail, Color(pigment, .72), 1.0)
			if art.trail == "splinter":
				canvas.draw_line(root + side, root.lerp(tail, .7) + side * 2, Color(pigment, .42), 2.0)
		"wake":
			var curl := side * scale * sin(time * 12.0) * .32
			canvas.draw_polyline(PackedVector2Array([root, root.lerp(tail, .35) - curl * .38,
				root.lerp(tail, .72) - curl, tail - curl * 1.65]), Color(pigment, .58), 1.3)
		"fork":
			var bend := side * scale * .33
			canvas.draw_polyline(PackedVector2Array([root, root.lerp(tail, .32) + bend,
				root.lerp(tail, .61) - bend, tail]), Color(pigment, .66), 1.4)
			canvas.draw_line(root.lerp(tail, .32) + bend, root.lerp(tail, .58) + bend * 2.7,
				Color(pigment.lightened(.4), .58), 1.0)
		"powder", "fuse", "cinder", "vapor", "wisp":
			var smoke: bool = art.trail in ["powder", "vapor", "wisp"]
			for i in 4:
				var age := (float(i) + fposmod(time * 10.0, 1.0)) / 4.0
				var drift := sin(float(i) * 2.3 + time * 10.0) * age * scale * .43
				var point := (root.lerp(tail, age) + side * drift - Vector2(0, age * scale * .44)).round()
				var size := maxf(1.0, scale * (.14 + .34 * age) if smoke else scale * (.25 - .14 * age))
				var color := pigment.darkened(.23) if smoke else pigment.lightened(.28)
				canvas.draw_rect(Rect2(point, Vector2(size * 1.4, size)), Color(color, (1.0 - age) * .68))
		"iron", "feather", "spray", "glass", "crystal", "glyph", "echo":
			for i in 3:
				var age := (float(i) + fposmod(time * 7.0, 1.0)) / 3.0
				var slip := -1.0 if i % 2 == 0 else 1.0
				var point := (root.lerp(tail, age) + side * slip * scale * (.12 + age * .53)).round()
				var color := Color(pigment, (1.0 - age) * .72)
				if art.trail in ["spray", "feather"]:
					canvas.draw_line(point, point - dir * scale * .42 + side * slip * scale * .30, color)
				else:
					canvas.draw_rect(Rect2(point, Vector2(2.0, 2.0)), color)
					if art.trail in ["glyph", "echo"]:
						canvas.draw_line(point - side * scale * .38, point + side * scale * .38, color)

static func draw_breakup(canvas: CanvasItem, art: Dictionary, center: Vector2, dir: Vector2, extent: float, fade: float, radial := false) -> void:
	var trail: String = art.get("trail", "")
	if trail.is_empty():
		return
	var pigment: Color = art.pigment
	var age := 1.0 - fade
	var spread := smoothstep(0.0, .85, age)
	var span := extent * float(art.accent)
	var side := dir.orthogonal()
	var count := 3
	if radial or trail in ["splinter", "powder", "spray", "crystal"]:
		count = 5
	for i in count:
		var slip := float(i) - float(count - 1) * .5
		var ray := Vector2.from_angle(.26 + float(i) * TAU / count) if radial else dir.rotated(slip * .54)
		var distance := span * (.25 + .15 * float(i % 3) + spread * .87)
		var point := (center + ray * distance).round()
		var light := Color(pigment.lightened(.38), fade * .86)
		match trail:
			"tracer", "iron", "fletch", "splinter", "glass", "crystal":
				if not radial:
					point = (center - dir * distance * .52 + side * slip * span * (.23 + spread * .42)).round()
				var width := 1.0 if trail in ["tracer", "fletch"] else 2.0
				var chip := ray * span * (.18 if width == 1.0 else .33)
				canvas.draw_line(point - chip, point, light, width)
			"powder", "vapor", "wisp":
				point.y -= span * spread * (.50 if trail == "powder" else .26)
				var size := span * (.25 + spread * .25)
				canvas.draw_rect(Rect2(point, Vector2(size * 1.3, size)), Color(pigment.darkened(.23), fade * .36))
			"cinder", "fuse", "spray", "feather":
				var loft := sin(age * PI) * span * (1.1 if trail == "spray" else .69)
				point.y -= loft
				canvas.draw_line(point - ray * span * .22 + Vector2(0, span * .14), point, light, 1.3)
			"fork":
				var elbow := center.lerp(point, .47) + ray.orthogonal() * span * .32
				canvas.draw_polyline(PackedVector2Array([center, elbow, point]), light, 1.3)
			"glyph", "echo":
				var half := span * (.19 if trail == "glyph" else .38)
				var cross := ray.orthogonal() * half
				canvas.draw_line(point - cross, point + cross, light)
				if trail == "glyph":
					canvas.draw_line(point, point + ray * half, Color(pigment, fade))
			"wake":
				var bed := point + ray.orthogonal() * span * .16
				canvas.draw_line(bed, bed - ray * span * .44, Color(pigment, fade * .73), 1.5)

static func draw_impact(canvas: CanvasItem, art: Dictionary, center: Vector2, reach: float, fade: float, motion: bool, origin: Vector2, direction := Vector2.RIGHT, pixel_scale := 0.0) -> void:
	var age := 1.0 - fade
	var c := Color(art.color, fade)
	var pscale := pixel_scale if pixel_scale > 0.0 else world_pixel_scale(maxf(32.0, reach * 3.0))
	if motion:
		draw_breakup(canvas, art, center, direction, reach, fade)
	var flip_x: bool = direction.x < 0.0 and String(art.get("style", "")) in ["arrow", "bolt", "spear", "needle", "tracer", "water", "fire_lash"]
	if draw_frame(canvas, art, "impact", center, minf(82.0, reach * 1.45), 0.0, age, origin, fade, pscale, flip_x, false):
		return
	var px := maxf(1.5, pscale)
	canvas.draw_rect(Rect2((center - Vector2(px, px)).round(), Vector2(px * 2.0, px * 2.0)), c.lightened(.35))
