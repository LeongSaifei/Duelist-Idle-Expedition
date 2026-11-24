extends BoxContainer
## Scene-authored preference pages. GameView owns commands and persistence.
const UI=preload("res://scripts/views/ui_theme.gd")
const Calendar=preload("res://scripts/views/camp_calendar.gd")
signal developer_changed(enabled: bool)
signal atmosphere_chosen(channel: String, amount: Variant)
signal temperature_previewed(degrees: int)
signal date_chosen(date: Dictionary)
signal climate_chosen(season: int, weather: int)
const SECTIONS=[
 {"id":"display","title":"显示与体验","note":"调整桌面上的营地，让旅途更舒适。","icon":"display"},
 {"id":"almanac","title":"营地历书","note":"现实每过 20 分钟，营地度过一天。","icon":"history"},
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
@onready var almanac = $Main/Body/Pages/Almanac/Content
@onready var editor = almanac.get_node("Editor")
@onready var season_options: OptionButton = editor.get_node("Choices/Season/Options")
@onready var weather_options: OptionButton = editor.get_node("Choices/Weather/Options")
@onready var date_input: LineEdit = editor.get_node("DateRow/Input")
@onready var direction_options: OptionButton = editor.get_node("Choices/Direction/Options")
var amount_rows := {}
var dragging_amounts := {}
var displayed_date := ""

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
 $Navigation/Body/AdvancedToggle.toggled.connect(func(enabled):
  set_developer_mode(enabled)
  developer_changed.emit(enabled))
 almanac.get_node("Summary/Calendar").add_theme_stylebox_override("panel",UI.ornament("e9dfc9","d0bfa0",6))
 season_options.add_item("按日历")
 weather_options.add_item("每日天气")
 for title in Calendar.SEASONS:season_options.add_item(title)
 for forecast in Calendar.WEATHERS:weather_options.add_item(forecast.name)
 for options in [season_options,weather_options]:
  options.item_selected.connect(func(_index):
   if advanced_open:climate_chosen.emit(season_options.selected-1,weather_options.selected-1))
 direction_options.item_selected.connect(func(index):
  if advanced_open:atmosphere_chosen.emit("direction", null if index == 0 else index - 1))
 for channel in ["wind", "rain", "snow", "temperature"]:
  var row: HBoxContainer = editor.get_node(String(channel).capitalize())
  var slider: HSlider = row.get_node("Slider")
  amount_rows[channel] = row
  slider.drag_started.connect(func(): dragging_amounts[channel] = false)
  slider.value_changed.connect(func(amount):
   row.get_node("Amount").text = _amount_text(channel, roundi(amount))
   if not advanced_open: return
   if not dragging_amounts.has(channel):
    atmosphere_chosen.emit(channel, roundi(amount))
   elif channel == "temperature":
    dragging_amounts[channel] = true
    row.get_node("Auto").set_pressed_no_signal(false)
    temperature_previewed.emit(roundi(amount)))
  slider.drag_ended.connect(func(changed):
   var previewed: bool = dragging_amounts.get(channel, false)
   dragging_amounts.erase(channel)
   if (changed or previewed) and advanced_open: atmosphere_chosen.emit(channel, roundi(slider.value)))
  row.get_node("Auto").toggled.connect(func(automatic):
   if advanced_open: atmosphere_chosen.emit(channel, null if automatic else roundi(slider.value)))
 date_input.text_submitted.connect(func(_text):_apply_date())
 editor.get_node("DateRow/Apply").pressed.connect(_apply_date)
 for button in [$Main/Body/Pages/Display/Content/Pinned/Value,$Main/Body/Pages/Display/Content/Motion/Value]:button.toggled.connect(func(_value):_sync_switches())
 select_section(0);_arrange.call_deferred()
func _apply_date() -> void:
 if not advanced_open:return
 var date:=Calendar.parse_date(date_input.text)
 editor.get_node("Error").visible=date.is_empty()
 if not date.is_empty():date_chosen.emit(date)

func set_developer_mode(enabled: bool) -> void:
 advanced_open=enabled
 $Navigation/Body/AdvancedToggle.set_pressed_no_signal(enabled)
 editor.visible=enabled
 editor.get_node("Error").hide()
 if not enabled and selected_section==4:select_section(0)
 _arrange()

func show_conditions(state: Dictionary, season: int, weather: int) -> void:
 displayed_date=state.date
 var date:=Time.get_date_dict_from_unix_time(int(state.day)*Calendar.SECONDS_PER_DATE)
 almanac.get_node("Summary/Calendar/Date/Month").text="%d 年 %d 月" % [date.year,date.month]
 almanac.get_node("Summary/Calendar/Date/Day").text="%02d" % date.day
 almanac.get_node("Summary/Report/Conditions").text="%s  ·  %s" % [Calendar.SEASONS[state.season], Calendar.WEATHERS[state.weather].name]
 if not date_input.has_focus():date_input.text=displayed_date
 season_options.select(season+1)
 weather_options.select(weather+1)

func _amount_text(channel: String, amount: int) -> String:
 return "%d °C" % amount if channel == "temperature" else "%d%%" % amount

func show_atmosphere(overrides: Dictionary, wind: float, rates: Vector2, temperature: float) -> void:
 var auto_values := {"temperature": roundi(temperature), "wind": roundi(absf(wind) * 100), "rain": roundi(rates.x / Calendar.MAX_RAIN * 100), "snow": roundi(rates.y / Calendar.MAX_SNOW * 100)}
 var wind_text := "无风" if auto_values.wind == 0 else "%s  ·  风力 %d%%" % ["向左吹" if wind < 0.0 else "向右吹", auto_values.wind]
 almanac.get_node("Summary/Report/Wind").text = wind_text
 direction_options.select(overrides.get("direction", -1) + 1)
 for channel in amount_rows:
  if dragging_amounts.has(channel): continue
  var row: HBoxContainer = amount_rows[channel]
  var amount: int = overrides.get(channel, auto_values[channel])
  row.get_node("Slider").set_value_no_signal(amount)
  row.get_node("Amount").text = _amount_text(channel, amount)
  var automatic: Button = row.get_node("Auto")
  automatic.set_pressed_no_signal(not overrides.has(channel))
  automatic.tooltip_text = "恢复自动调节" if overrides.has(channel) else "关闭自动，固定当前数值"

func show_time(clock: String, temperature: float) -> void:
 almanac.get_node("Summary/Report/DateTime").text="营地时间  %s    气温  %.1f °C" % [clock, snappedf(temperature, 0.1)]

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
 nav_buttons[4].visible=advanced_open
 _sync_switches()
 for name in ["Brand","Spacer","Version"]:$Navigation/Body.get_node(name).visible=not compact
 for i in nav_buttons.size():
  var button: Button=nav_buttons[i]
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  button.text=["显示","历书","档案","指南","工具"][i] if compact else SECTIONS[i].title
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
 if index==4 and not advanced_open:return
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
   if i==4 and not advanced_open:$Navigation/Body/AdvancedToggle.button_pressed=true
   select_section(i)
   sections[i].call_deferred("ensure_control_visible",control)
   return

func _sync_switches() -> void:
 for button in [$Main/Body/Pages/Display/Content/Pinned/Value,$Main/Body/Pages/Display/Content/Motion/Value]:
  button.text="已开启" if button.button_pressed else "已关闭"
  UI.Typography.apply(button,&"caption")
  button.add_theme_color_override("font_color",UI.GREEN if button.button_pressed else UI.MUTED)
