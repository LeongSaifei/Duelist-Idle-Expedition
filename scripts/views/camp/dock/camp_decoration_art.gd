@tool
extends RefCounted
## Transparent pixel art generated in the same coordinate space as the camp props.
const Paint = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
static var LABELS := {
	"grass": GameText.camp_ui("camp_decoration_art.label.grass"),
	"flowers": GameText.camp_ui("camp_decoration_art.label.flowers"),
	"moss_rock": GameText.camp_ui("camp_decoration_art.label.moss_rock"),
	"leaves": GameText.camp_ui("camp_decoration_art.label.leaves"),
}
const FRAME_COUNT := 8
const FPS := 4.0

static func animation(kind: String) -> AnimatedTexture:
	assert(LABELS.has(kind), "Unknown camp decoration: " + kind)
	var texture := AnimatedTexture.new()
	texture.frames = FRAME_COUNT
	for frame in FRAME_COUNT:
		var phase := TAU * frame / FRAME_COUNT
		var img := Image.create_empty(36, 22, false, Image.FORMAT_RGBA8)
		match kind:
			"grass", "flowers":
				_tuft(img, phase, kind == "flowers")
			"moss_rock":
				_rock(img, phase)
			"leaves":
				_leaf_pile(img, phase)
		texture.set_frame_texture(frame, ImageTexture.create_from_image(img))
		texture.set_frame_duration(frame, 1.0 / FPS)
	return texture

static func _tuft(img: Image, phase: float, flowering: bool) -> void:
	for i in 13:
		var x := 7 + i * 2
		var height := 8 + posmod(i * 7, 12)
		var lean := (i - 6) * 0.75
		for j in height:
			var t := float(j) / height
			var bend := roundi(t * t * (lean + 2.2 * sin(phase + i * 0.31)))
			var px := x + bend
			Paint.rect(img, px, 20 - j, 2, 1, Color("476348"))
			Paint.pixel(img, px, 20 - j, Color("88a65b"))
			if flowering and j == height - 1 and i % 2 == 1:
				Paint.ellipse(img, px, 20 - j, 3, 2, Color("e5aca3"))
				Paint.rect(img, px, 19 - j, 2, 2, Color("f8dc98"))

static func _rock(img: Image, phase: float) -> void:
	Paint.ellipse(img, 18, 15, 17, 6, Color("484f48"))
	Paint.ellipse(img, 17, 12, 15, 7, Color("737d74"))
	Paint.ellipse(img, 14, 9, 11, 4, Color("798a5c"))
	for i in 11:
		var x := 6 + (i * 7) % 18
		var y := 7 + (i * 5) % 4
		var glint := 0.10 + 0.12 * sin(phase + i)
		Paint.rect(img, x, y, 3, 1, Color("97a66e").lightened(glint))

static func _leaf_pile(img: Image, phase: float) -> void:
	const COLORS := [Color("876b42"), Color("b38249"), Color("9d7645"), Color("ce9952")]
	for i in 18:
		var x := 3 + (i * 11) % 29
		var y := 14 + (i * 7) % 6 - roundi(4.0 * (1.0 - absf(x - 17.0) / 17.0))
		var lift := roundi(maxf(0.0, sin(phase + i)) * 2.0) if i % 4 == 0 else 0
		Paint.ellipse(img, x, y - lift, 3, 2, COLORS[i % 4])
		Paint.rect(img, x - 1, y - lift, 3, 1, Color("694d39"))
