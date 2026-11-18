extends Control
## Read-only preview of unfinished monster art; never loads it into the game catalogue.
const CONCEPTS := "res://docs/animation/sprite/concepts/"
var _grid: GridContainer
var _cards := 0

func _ready() -> void:
	var font := SystemFont.new()
	font.font_names=PackedStringArray(["PingFang SC","Noto Sans CJK SC","Arial"])
	var normal_theme := Theme.new()
	normal_theme.default_font=font
	normal_theme.default_font_size=18
	theme=normal_theme
	var paper := ColorRect.new()
	paper.color=Color("e0dbc8")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,18)
	add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var title := Label.new()
	title.text="魔物造型基准 · 整套动画待补"
	title.add_theme_color_override("font_color",Color("434b45"))
	column.add_child(title)
	var hint := Label.new()
	hint.text="41只待机造型；哀恸女妖可播放已完成的8帧攻击一。此预览不会覆盖正式战斗素材。"
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color",Color("68705f"))
	column.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_grid=GridContainer.new()
	_grid.add_theme_constant_override("h_separation",8)
	_grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(_grid)
	var entries: Array[Dictionary]=[]
	for name in DirAccess.get_directories_at(CONCEPTS):
		var folder := CONCEPTS+name+"/simple_pixel_20261110/"
		if not FileAccess.file_exists(folder+"work_plan.json"):continue
		var plan:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"work_plan.json"))
		if not str(plan.unit).begins_with("Monsters/"):continue
		plan["folder"]=folder
		entries.append(plan)
	entries.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return int(a.number)<int(b.number))
	for plan in entries:
		_add_card(plan)
	resized.connect(_resize_grid)
	_resize_grid.call_deferred()
	print("MONSTER BASELINE PREVIEW: ",_cards," cards; read-only; formal catalogue unchanged")

func _resize_grid() -> void:
	if is_instance_valid(_grid):
		_grid.columns=maxi(1,int((size.x-42.0)/288.0))

func _read_texture(file: String) -> ImageTexture:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(file)))

func _add_card(plan:Dictionary) -> void:
	var card := Control.new()
	card.custom_minimum_size=Vector2(280,354)
	_grid.add_child(card)
	var actor := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"idle")
	frames.add_frame(&"idle",_read_texture(str(plan.folder)+"previews/idle.png"))
	if str(plan.main.name)=="Banshee":
		frames.add_animation(&"attack1")
		frames.set_animation_speed(&"attack1",float(plan.main.actions.attack1.fps))
		frames.set_animation_loop(&"attack1",false)
		for frame in 8:
			frames.add_frame(&"attack1",_read_texture(str(plan.folder)+"previews/Attack1/%03d.png"%frame))
	actor.sprite_frames=frames
	actor.centered=false
	actor.offset=-Vector2(plan.main.pivot[0],plan.main.pivot[1])*2
	actor.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	actor.scale=Vector2(1.5,1.5)
	actor.position=Vector2(140,260)
	actor.animation=&"idle"
	card.add_child(actor)
	var label := Label.new()
	label.text=str(plan.name_cn)+"\n"+str(plan.main.name)
	label.position=Vector2(0,265)
	label.size=Vector2(280,48)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",Color("434b45"))
	card.add_child(label)
	if frames.has_animation(&"attack1"):
		var play := Button.new()
		play.text="播放攻击一"
		play.position=Vector2(68,316)
		play.size=Vector2(144,32)
		play.pressed.connect(_play_attack.bind(actor))
		actor.animation_finished.connect(_rest.bind(actor))
		card.add_child(play)
	_cards+=1

func _play_attack(actor:AnimatedSprite2D) -> void:
	actor.play(&"attack1")

func _rest(actor:AnimatedSprite2D) -> void:
	actor.play(&"idle")
