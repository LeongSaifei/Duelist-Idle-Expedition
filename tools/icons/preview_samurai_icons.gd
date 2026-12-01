extends SceneTree
## Native paper gallery; compare small-size readability and the archived originals.
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const OUT = "res://.local/artifacts/icon-redesign"

func _initialize() -> void:
	call_deferred("_render")

func label(host: Node, words: String, pos: Vector2, size := 14, color := UI.INK) -> void:
	var item := Label.new()
	item.text = words
	item.position = pos
	item.add_theme_font_override("font", UI.Typography.ROLES[UI.Typography.role_for_size(size)].font)
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	host.add_child(item)

func picture(host: Node, texture: Texture2D, pos: Vector2, pixels: int) -> void:
	var item := TextureRect.new()
	item.texture = texture
	item.position = pos
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.size = Vector2(pixels, pixels)
	item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	host.add_child(item)

func surface(dimensions: Vector2i) -> Control:
	root.content_scale_size = dimensions
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = dimensions
	var host := Control.new()
	host.theme = UI.create()
	root.add_child(host)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.size = dimensions
	host.add_child(bg)
	return host

func capture(path: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _render() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var canvas := surface(Vector2i(1320,1070))
	label(canvas,"旅团行装 · SVG 图标",Vector2(28,18),24)
	label(canvas,"%d 枚独立图形    暖墨 / 旧铜 / 木料 / 皮革    每格展示 48 / 24 / 18 px" % UI.ICONS.size(),Vector2(28,56),14,UI.MUTED)
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/icons/_generated/source/manifest.json"))
	var i := 0
	for key in UI.ICONS:
		var p := Vector2(28+(i%9)*142,96+(i/9)*120)
		var card := Panel.new()
		card.position = p
		card.size = Vector2(130,108)
		card.add_theme_stylebox_override("panel",UI.ornament("f2ebda","cfc1a5",8))
		canvas.add_child(card)
		picture(canvas,UI.icon(key),p+Vector2(8,8),48)
		picture(canvas,UI.icon(key),p+Vector2(70,15),24)
		picture(canvas,UI.icon(key),p+Vector2(100,20),18)
		label(canvas,str(names[key]),p+Vector2(9,60),14)
		label(canvas,key,p+Vector2(9,82),12,UI.MUTED)
		i+=1
	label(canvas,"实际按钮 · 20 px",Vector2(28,947),14,UI.MUTED)
	i=0
	for pair in [["start","出征"],["recruit","招募"],["refresh","刷新天赋"],["forge","锻造"],["book","图鉴"],["save","保存旅程"],["settings","设置"]]:
		var button := Button.new()
		button.text = pair[1]
		button.position = Vector2(28+i*181,980)
		button.size = Vector2(166,42)
		UI.button_icon(button,pair[0],20)
		canvas.add_child(button)
		i+=1
	await capture(OUT+"/icon-sheet.png")
	canvas.free()
	canvas=surface(Vector2i(1130,530))
	label(canvas,"通用图标 · 替换前后",Vector2(28,18),24)
	label(canvas,"每项：原图  /  新图放大  /  游戏内 24 px",Vector2(28,58),14,UI.MUTED)
	i=0
	for key in ["coin","wood","iron","metal","hide","ash","amber","weapon","recruit","book","forge","reward"]:
		var p:=Vector2(28+(i%6)*183,108+(i/6)*160)
		var old:=Image.new()
		old.load_svg_from_string(FileAccess.get_file_as_string("res://archive/ui_icons/pre_redesign_20261111/assets/ui/icons/source/%s.svg"%key),2.0)
		picture(canvas,ImageTexture.create_from_image(old),p,40)
		picture(canvas,UI.icon(key),p+Vector2(55,-6),56)
		picture(canvas,UI.icon(key),p+Vector2(126,12),24)
		label(canvas,str(names[key]),p+Vector2(6,68),16)
		i+=1
	label(canvas,"刷新、修习上限、职业、重试、回放等功能已拆分图形，不再借用无关图标。",Vector2(28,461),14,UI.MUTED)
	await capture(OUT+"/before-after.png")
	print("ICON_SHEET_COMPLETE count=",UI.ICONS.size())
	quit()
