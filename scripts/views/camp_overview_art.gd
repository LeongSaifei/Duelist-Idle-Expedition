@tool
extends Control
## Original per-level architecture. Motion never scales or wobbles the building.
const ROOT := "res://assets/backgrounds/frames/camp_levels/"
const LIGHT := preload("res://assets/ui/shaders/camp_overview.gdshader")
const ROOF_ATLAS = preload("res://assets/backgrounds/frames/camp_lighting/roofs.png")
const WINDOW_ATLAS = preload("res://assets/backgrounds/frames/camp_lighting/windows.png")
var level := 0
var elapsed := 0.0
var motion_enabled := true
var upgrade_flash := 0.0
var textures := {}
var stone_style: StyleBoxFlat

func _ready() -> void:
 clip_contents = true
 resized.connect(_arrange)
 $House.material = ShaderMaterial.new()
 $House.material.shader = LIGHT
 $House.material.set_shader_parameter("roof_atlas",ROOF_ATLAS)
 $House.material.set_shader_parameter("window_atlas",WINDOW_ATLAS)
 stone_style = StyleBoxFlat.new()
 stone_style.bg_color = Color(0.46,0.45,0.39,0.12)
 stone_style.set_corner_radius_all(2)
 visibility_changed.connect(_sync_process)
 get_window().visibility_changed.connect(_sync_process)
 set_level(1)
 _sync_process()
 _arrange()

func _arrange() -> void:
 if size.x<=0 or size.y<=0: return
 var factor := minf(size.x*0.86/456.0,size.y*0.82/384.0)
 $House.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
 $House.size = Vector2(512,448)*factor
 $House.position = Vector2(size.x*0.54,size.y*0.88)-Vector2(256,416)*factor
 queue_redraw()

func stage_name() -> String:
 return "天守本阵" if level>=30 else "山城本阵" if level>=21 else "旅团居馆" if level>=12 else "瓦舍本阵" if level>=6 else "草创营舍"

func set_level(value: int) -> void:
 value = maxi(1,value)
 if level == value: return
 var previous := level
 level = value
 var path := ROOT+"level_%02d.png" % mini(level,39)
 if not textures.has(path) and ResourceLoader.exists(path): textures[path] = load(path)
 $House.texture = textures.get(path)
 $House.material.set_shader_parameter("roof_tile",mini(level,39)-1)
 $House.material.set_shader_parameter("window_tile",mini(level,39)-1)
 $House.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 upgrade_flash = 1.0 if previous > 0 and level > previous and motion_enabled else 0.0
 tooltip_text = "%s · Lv.%d\n每级独立营建外观" % [stage_name(),level]
 queue_redraw()

func set_motion_enabled(enabled: bool) -> void:
 motion_enabled = enabled
 if not enabled:
  elapsed = 0.0
  upgrade_flash = 0.0
 _update_light()
 _sync_process()
 queue_redraw()

func _sync_process() -> void:
 set_process(motion_enabled and is_visible_in_tree() and get_window().visible and not Engine.is_editor_hint())

func _process(delta: float) -> void:
 elapsed += delta
 upgrade_flash = maxf(0.0,upgrade_flash-delta*1.5)
 _update_light()
 queue_redraw()

func _update_light() -> void:
 if $House.material is ShaderMaterial:
  $House.material.set_shader_parameter("motion_enabled",float(motion_enabled))
  $House.material.set_shader_parameter("elapsed",elapsed)
  $House.material.set_shader_parameter("upgrade_flash",upgrade_flash)

func _draw() -> void:
 if size.x < 4: return
 var floor_y := size.y*0.88
 draw_circle(Vector2(size.x*0.69,size.y*0.27),size.y*0.20,Color(0.80,0.67,0.37,0.11))
 for ring in range(4,0,-1):
  var shadow := PackedVector2Array()
  for i in 32:
   var angle := TAU*i/32.0
   shadow.append(Vector2(size.x*.54,floor_y)+Vector2(cos(angle)*size.x*.21,sin(angle)*3.0)*ring/4.0)
  draw_colored_polygon(shadow,Color(0.25,0.25,0.20,0.035))
 var hills := PackedVector2Array([Vector2(0,floor_y),Vector2(size.x*0.20,floor_y-24),Vector2(size.x*0.34,floor_y-10),Vector2(size.x*0.67,floor_y-44),Vector2(size.x,floor_y)])
 draw_colored_polygon(hills,Color(0.38,0.46,0.39,0.06))
 # A quiet courtyard anchors the original transparent building to the paper.
 var court := PackedVector2Array([Vector2(size.x*.10,floor_y+4),Vector2(size.x*.28,floor_y-13),Vector2(size.x*.79,floor_y-13),Vector2(size.x*.96,floor_y+9),Vector2(size.x*.67,floor_y+19),Vector2(size.x*.22,floor_y+16)])
 draw_colored_polygon(court,Color(0.62,0.56,0.43,0.12))
 draw_polyline(PackedVector2Array([court[0],court[5],court[4],court[3]]),Color(0.50,0.46,0.35,0.13),1)
 if stone_style != null:
  for i in 5:
   var x := size.x*(0.52+i*0.012)
   var y := floor_y+3+i*3.0
   draw_style_box(stone_style,Rect2(x-9-i,y,18+i*2,3))
 # Store timber and a small lantern sit beside the entrance, clear of the house.
 if size.x>=150:
  var timber := Vector2(size.x*.14,floor_y+2)
  for row in 2:
   for log in (3-row):
    var p := timber+Vector2(log*7+row*3,-row*5)
    draw_rect(Rect2(p-Vector2(0,3),Vector2(12,4)),Color("927653"))
    draw_circle(p+Vector2(11,-1),2,Color("b59a70"))
  var lamp := Vector2(size.x*.88,floor_y)
  draw_line(lamp,lamp-Vector2(0,24),Color("7a6d54"),2)
  draw_rect(Rect2(lamp-Vector2(4,26),Vector2(8,10)),Color("8b7657"))
  draw_rect(Rect2(lamp-Vector2(2,24),Vector2(4,6)),Color("d8bd7c"))
 for i in 5:
  var phase := fposmod(elapsed*0.095+i*0.20,1.0)
  var origin := Vector2(size.x*0.55+sin(phase*5+i)*8+phase*18,floor_y-size.y*0.49-phase*size.y*0.40)
  draw_circle(origin,3+phase*9,Color(0.86,0.83,0.73,sin(phase*PI)*0.13))
 for i in 2:
  var phase := fposmod(elapsed*0.055+i*0.5,1.0)
  var p := Vector2(size.x*(0.06+phase*0.89),size.y*(0.15+phase*0.60)+sin(phase*7+i)*5)
  draw_line(p-Vector2(2,1),p+Vector2(2,1),Color(0.52,0.31,0.23,0.24),2)
