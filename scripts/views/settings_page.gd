extends BoxContainer
## Scene-authored preference pages. GameView owns commands and persistence.
const UI=preload("res://scripts/views/ui_theme.gd")
const SECTIONS=[
 {"id":"display","title":"显示与体验","note":"调整桌面上的营地，让旅途更舒适。","icon":"display"},
 {"id":"progress","title":"旅团档案","note":"保存当前旅程，管理备份与重新启程。","icon":"save"},
 {"id":"controls","title":"操作指南","note":"常用快捷键与战斗镜头操作。","icon":"help"},
 {"id":"developer","title":"开发工具","note":"经济调试与测试账单，不影响显示偏好。","icon":"tools"}]
var selected_section:=0
var compact:=false
var advanced_open:=false
var nav_buttons: Array[Button]=[]
@onready var nav_panel: PanelContainer=$Navigation
@onready var nav_list: BoxContainer=$Navigation/Body/Categories
@onready var section_title: Label=$Main/Body/Header/Copy/Title
@onready var section_note: Label=$Main/Body/Header/Copy/Note
@onready var section_icon: TextureRect=$Main/Body/Header/Icon
@onready var sections: Array[Node]=$Main/Body/Pages.get_children()
func _ready() -> void:
 add_theme_constant_override("separation",14)
 nav_panel.add_theme_stylebox_override("panel",UI.ornament("e9e2d3","d0c6b0",12))
 $Main.add_theme_stylebox_override("panel",UI.ornament("f3edde","d8ceb9",18))
 for rule in find_children("*","HSeparator",true,false):
  rule.add_theme_constant_override("separation",1)
  rule.modulate.a=.55
 for section in sections:section.get_node("Content").add_theme_constant_override("separation",10)
 for i in SECTIONS.size():
  var button: Button=nav_list.get_child(i)
  nav_buttons.append(button)
  button.toggle_mode=true
  button.tooltip_text=SECTIONS[i].note
  for color in ["font_pressed_color","font_hover_pressed_color"]:button.add_theme_color_override(color,UI.INK)
  UI.button_icon(button,SECTIONS[i].icon,18)
  button.pressed.connect(select_section.bind(i))
 for button in [$Main/Body/Pages/Display/Content/Pinned/Value,$Main/Body/Pages/Display/Content/Motion/Value]:
  for state in ["normal","hover","pressed","hover_pressed","disabled"]:
   button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
 $Navigation/Body/Version.text="Duelist Idle Expedition\nv"+str(ProjectSettings.get_setting("application/config/version","0.1"))
 resized.connect(_arrange);visibility_changed.connect(_arrange)
 $Navigation/Body/AdvancedToggle.toggled.connect(func(open):
  advanced_open=open
  if not open and selected_section==3:select_section(0)
  _arrange())
 for button in [$Main/Body/Pages/Display/Content/Pinned/Value,$Main/Body/Pages/Display/Content/Motion/Value]:button.toggled.connect(func(_value):_sync_switches())
 select_section(0);_arrange.call_deferred()
func _nav_style(active: bool,hover: bool=false) -> StyleBoxFlat:
 var style:=StyleBoxFlat.new()
 style.bg_color=Color("f6f0e1") if active else Color("eee7d7") if hover else Color.TRANSPARENT
 style.corner_radius_top_left=3;style.corner_radius_top_right=3
 style.corner_radius_bottom_left=3;style.corner_radius_bottom_right=3
 style.border_color=Color("975441")
 if compact:style.border_width_bottom=2 if active else 0
 else:style.border_width_left=2 if active else 0
 style.content_margin_left=12;style.content_margin_right=12
 style.content_margin_top=8;style.content_margin_bottom=8
 return style
func _arrange() -> void:
 if not is_node_ready():return
 compact=size.x<820
 var short:=size.y<300
 vertical=compact
 add_theme_constant_override("separation",8 if short else 14)
 nav_panel.add_theme_stylebox_override("panel",UI.ornament("e9e2d3","d0c6b0",6 if compact else 12))
 $Main.add_theme_stylebox_override("panel",UI.ornament("f3edde","d8ceb9",12 if short else 18))
 $Main/Body/Header.visible=not short
 $Main/Body/HeaderRule.visible=not short
 $Main/Body.add_theme_constant_override("separation",8 if short else 14)
 for section in sections:section.get_node("Content").add_theme_constant_override("separation",8 if short else 10)
 $Main/Body/Pages/Display/Content.add_theme_constant_override("separation",4 if short else 10)
 nav_panel.custom_minimum_size.x=0 if compact else 154
 nav_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
 nav_panel.size_flags_vertical=Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
 var nav_body: BoxContainer=$Navigation/Body
 nav_body.vertical=not compact
 nav_body.add_theme_constant_override("separation",4 if compact else 12)
 nav_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 $Navigation/Body/AdvancedToggle.custom_minimum_size.y=32
 nav_list.vertical=not compact
 nav_buttons[3].visible=advanced_open
 _sync_switches()
 for name in ["Brand","Spacer","Version"]:$Navigation/Body.get_node(name).visible=not compact
 for i in nav_buttons.size():
  var button: Button=nav_buttons[i]
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  button.alignment=HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
  button.theme_type_variation="CaptionButton" if compact else "Button"
  button.custom_minimum_size.y=32 if compact else 40
  button.add_theme_stylebox_override("normal",_nav_style(i==selected_section))
  button.add_theme_stylebox_override("hover",_nav_style(i==selected_section,true))
  button.add_theme_stylebox_override("pressed",_nav_style(true))
  button.add_theme_stylebox_override("hover_pressed",_nav_style(true,true))
 section_note.visible=size.y>=300
 for row in $Main/Body/Pages/Display/Content.get_children():
  if row is HBoxContainer and row.has_node("Copy/Note"):
   row.custom_minimum_size.y=32 if short else 60
   row.get_node("Copy/Note").visible=not short
func select_section(index: int) -> void:
 if index<0 or index>=sections.size():return
 if index==3:
  advanced_open=true
  $Navigation/Body/AdvancedToggle.set_pressed_no_signal(true)
 selected_section=index
 for i in sections.size():
  sections[i].visible=i==index
  nav_buttons[i].set_pressed_no_signal(i==index)
 var entry: Dictionary=SECTIONS[index]
 section_title.text=entry.title;section_note.text=entry.note
 section_icon.texture=UI.icon(entry.icon)
 _arrange()
func reveal_control(control: Control) -> void:
 # Allows deep links and keyboard helpers to reveal the real category first.
 for i in sections.size():
  if sections[i].is_ancestor_of(control):
   select_section(i)
   sections[i].call_deferred("ensure_control_visible",control)
   return

func _sync_switches() -> void:
 for button in [$Main/Body/Pages/Display/Content/Pinned/Value,$Main/Body/Pages/Display/Content/Motion/Value]:
  button.text="已开启" if button.button_pressed else "已关闭"
  UI.Typography.apply(button,&"caption")
  button.add_theme_color_override("font_color",UI.GREEN if button.button_pressed else UI.MUTED)
