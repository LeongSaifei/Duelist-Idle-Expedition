extends SceneTree
## Actual Godot input against an isolated view/model. Never reads player saves.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
var checks:=0
var failures:=0
var native:=DisplayServer.get_name()!="headless"
func _initialize() -> void:run.call_deferred()
func check(value: bool,message: String) -> void:
 checks+=1
 if value:print("PASS: "+message)
 else:failures+=1;push_error("FAIL: "+message)
func frame() -> void:
 for i in 8:await process_frame
func key(viewport: Viewport,code: int) -> void:
 for pressed in [true,false]:
  var event:=InputEventKey.new();event.keycode=code;event.pressed=pressed
  if viewport is Window:event.window_id=viewport.get_window_id()
  viewport.push_input(event,true);await process_frame
 await frame()
func click(button: Control) -> void:
 check(button.is_visible_in_tree(),"input target is in the visible settings category")
 var ancestor:=button.get_parent()
 while ancestor!=null:
  if ancestor is ScrollContainer:ancestor.ensure_control_visible(button)
  ancestor=ancestor.get_parent()
 await frame()
 var at:=button.get_global_rect().get_center()
 if not native:
  button.grab_focus();await frame();await key(button.get_viewport(),KEY_SPACE);return
 if native:
  button.get_window().grab_focus();button.get_viewport().warp_mouse(at);await frame()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new();event.position=at;event.global_position=at
  event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  button.get_viewport().push_input(event,true);await process_frame
 await frame()
func check_camp_time(game: Control, prefs: Array) -> void:
 var slider: HSlider=game.refs.camp_time
 var viewport:=slider.get_viewport()
 var start:=slider.get_global_rect().get_center()
 var end:=Vector2(slider.get_global_rect().end.x-1,start.y)
 if native:
  slider.get_window().grab_focus()
  viewport.warp_mouse(start)
  await frame()
 var initial:=prefs.size()
 var press:=InputEventMouseButton.new()
 press.position=start;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
 viewport.push_input(press,true)
 if native:
  viewport.warp_mouse(end)
  await process_frame
 var drag:=InputEventMouseMotion.new()
 drag.position=end;drag.relative=end-start;drag.button_mask=MOUSE_BUTTON_MASK_LEFT
 viewport.push_input(drag,true)
 await frame()
 check(slider.value==1439 and game.refs.camp_time_label.text=="23:59" and game.camp_dock.daylight.x>.99 and prefs.size()==initial,"drag previews midnight lighting and time without writing preferences")
 var expected: float = preload("res://scripts/views/camp_calendar.gd").temperature_at(game.camp_dock.conditions.season, 1439)
 check(is_equal_approx(game.camp_dock.temperature, expected) and game.pages.settings.almanac.get_node("Summary/Report/DateTime").text.contains("%.1f °C" % expected), "time preview updates the seasonal temperature displayed in the almanac")
 var release:=InputEventMouseButton.new()
 release.position=end;release.button_index=MOUSE_BUTTON_LEFT
 viewport.push_input(release,true)
 await frame()
 check(prefs.size()==initial+1 and game.camp_dock.preview_minute==-1,"releasing the slider resumes the clock and saves one preference change")
 slider.grab_focus()
 await key(viewport,KEY_HOME)
 await key(viewport,KEY_RIGHT)
 check(slider.value>=1 and slider.value<=3 and game.camp_dock.daylight.x>.98,"arrow key advances the selected minute after midnight")
 var store:=preload("res://scripts/services/preferences_store.gd").new("user://camp-clock-test-%d.cfg"%OS.get_process_id())
 check(store.write(game.get_preferences())==OK,"camp clock offset writes to the isolated preferences file")
 var restored:=store.read()
 DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))
 game.apply_preferences(restored)
 check(restored.has("camp_clock_offset") and game.camp_dock.daylight.x>.98,"reloading preferences preserves the chosen night phase")
 # Advancing the epoch offset by half a cycle simulates ten minutes away.
 restored.camp_clock_offset+=600
 game.apply_preferences(restored)
 check(game.camp_dock.daylight.x<.02,"ten real minutes after the selected night phase the camp reaches daylight")

func run() -> void:
 var game:=Game.instantiate();root.add_child(game)
 var model:=Model.new();model.state.camp=8
 var before:=model.export_state()
 var prefs: Array=[];var commands: Array=[]
 game.preferences_changed.connect(func(value):prefs.append(value.duplicate(true)))
 game.save_requested.connect(func():commands.append("save"))
 game.new_game_requested.connect(func():commands.append("new"))
 game.restore_requested.connect(func():commands.append("restore"))
 game.quit_requested.connect(func():commands.append("quit"))
 game.economy_test_requested.connect(func(value):commands.append("economy:"+str(value)))
 game.economy_repair_requested.connect(func():commands.append("repair"))
 game.render(model.snapshot());game._navigate("settings")
 game.management_window.size=Vector2i(1920,1080);await frame()
 var page=game.pages.settings
 check(page.selected_section==0 and page.sections[0].visible and not page.sections[4].visible,"ordinary settings open first, developer controls stay out of the initial screen")
 check(not page.nav_buttons[4].visible and not page.advanced_open,"developer navigation stays folded until advanced options are requested")
 await click(page.nav_buttons[1])
 check(page.almanac.is_visible_in_tree() and not page.editor.visible and page.displayed_date==game.camp_dock.conditions.date,"daily date, season and weather are available without developer mode")
 check(game.refs.thunder.is_visible_in_tree() and game.refs.thunder.button_pressed, "thunder defaults to enabled in the ordinary almanac")
 await click(game.refs.thunder)
 check(not game.camp_dock.thunder_enabled and not prefs[-1].thunder_enabled, "the ordinary thunder switch applies and saves immediately")
 await click(page.get_node("Navigation/Body/AdvancedToggle"))
 check(page.nav_buttons[4].visible and page.advanced_open,"advanced options reveal the real developer navigation")
 check(game.refs.window_title.theme_type_variation=="CaptionLabel" and game.refs.window_title.get_parent().size.y<=32,"settings use the shared compact window header")
 page.date_input.text="2027-02-29"
 await click(page.editor.get_node("DateRow/Apply"))
 check(page.editor.get_node("Error").visible,"invalid calendar dates give inline feedback")
 page.date_input.text="2028-02-29"
 await click(page.editor.get_node("DateRow/Apply"))
 check(page.displayed_date=="2028-02-29" and game.camp_dock.conditions.season==3,"applying a leap day updates the automatic season")
 page.season_options.select(2);page.season_options.item_selected.emit(2)
 page.weather_options.select(5);page.weather_options.item_selected.emit(5)
 check(game.camp_dock.conditions.season==1 and game.camp_dock.conditions.weather==4,"developers can independently override the season and weather")
 var added_weather:=["雷阵雨","大雨","中雨","冰雹","飓风","闪电","大雪","阴天"]
 for index in added_weather.size():
  var option:=index+6
  page.weather_options.select(option);page.weather_options.item_selected.emit(option)
  check(page.weather_options.get_item_text(option)==added_weather[index] and game.camp_dock.conditions.weather==option-1 and page.almanac.get_node("Summary/Report/Conditions").text.contains(added_weather[index]),"manual forecast is shown in the almanac: "+added_weather[index])
 var overrides: Dictionary = game.camp_dock.calendar.overrides
 page.direction_options.select(1)
 page.direction_options.item_selected.emit(1)
 page.amount_rows.wind.get_node("Slider").value = 85
 page.amount_rows.rain.get_node("Slider").value = 40
 page.amount_rows.snow.get_node("Slider").value = 70
 check(is_equal_approx(game.camp_dock.wind, -0.85) and game.camp_dock.weather.target_rates.is_equal_approx(Vector2(1.06, 1.82)), "three independent sliders allow mixed precipitation with a leftward wind")
 page.direction_options.select(2)
 page.direction_options.item_selected.emit(2)
 check(is_equal_approx(game.camp_dock.wind, 0.85) and overrides.rain == 40 and overrides.snow == 70, "reversing wind preserves strength and both precipitation settings")
 game.apply_preferences(game.get_preferences())
 check(overrides.size() == 4 and page.amount_rows.snow.get_node("Slider").value == 70, "independent atmosphere overrides survive reopening preferences")
 await click(page.amount_rows.rain.get_node("Auto"))
 check(not overrides.has("rain") and overrides.snow == 70 and game.camp_dock.weather.target_rates.x == 0.0, "resetting rain alone follows the selected dry forecast")
 await click(page.amount_rows.rain.get_node("Auto"))
 check(overrides.get("rain", -1) == 0, "automatic rain at zero can be pinned without moving the slider")
 var temperature_row: HBoxContainer = page.amount_rows.temperature
 var temperature_slider: HSlider = temperature_row.get_node("Slider")
 temperature_slider.value = -1
 check(game.camp_dock.temperature == -1 and overrides.get("temperature") == -1, "minus one degree is a real temperature override")
 temperature_slider.value = 0
 check(game.camp_dock.weather.temperature_at(0) == 0, "zero degrees is distinct from automatic temperature")
 temperature_slider.value = -15
 game.apply_preferences(game.get_preferences())
 check(overrides.get("temperature") == -15 and temperature_slider.value == -15 and not game.refs.thunder.button_pressed, "a subzero override and the thunder preference survive reload")
 temperature_slider.drag_started.emit()
 temperature_slider.value = 30
 check(game.camp_dock.temperature == 30 and game.camp_dock.weather.temperature_at(0) == 30, "dragging previews heat in the surface simulation")
 temperature_slider.drag_ended.emit(true)
 await click(temperature_row.get_node("Auto"))
 check(not overrides.has("temperature") and game.camp_dock.temperature > 0 and is_nan(game.camp_dock.weather.held_temperature), "automatic temperature resumes the current summer day")
 page.reveal_control(game.refs.camp_time)
 await frame()
 await check_camp_time(game,prefs)
 check(page.advanced_open and page.weather_options.selected==13 and page.season_options.selected==2,"developer mode and climate choices survive reloading preferences")
 await click(page.get_node("Navigation/Body/AdvancedToggle"))
 check(not game.camp_dock.thunder_enabled, "exiting developer mode preserves the ordinary thunder preference")
 check(not page.editor.visible and overrides.is_empty() and game.camp_dock.calendar.weather_override==-1 and game.camp_dock.conditions.season==3,"leaving developer mode hides editing and resumes the calendar season and daily weather")
 await click(page.get_node("Navigation/Body/AdvancedToggle"))
 await click(page.nav_buttons[0])
 var initial:=prefs.size()
 await click(game.refs.pinned)
 check(game.window_mode.pinned and prefs.size()==initial+1 and prefs[-1].pinned,"pin toggle applies and emits one preference update")
 initial=prefs.size();await click(game.refs.motion)
 check(game.refs.motion.button_pressed and not game.refs.hero_portrait.motion_enabled and prefs.size()==initial+1,"reduced-motion toggle applies to the actual scene with one preference update")
 if native:
  await click(game.refs.ui_scale)
  var popup: PopupMenu=game.refs.ui_scale.get_popup()
  check(popup.visible,"native camp-size menu opens")
  popup.hide()
 # Use the existing OptionButton selection signal for both renderers. Native
 # popup opening is checked above; do not claim OS menu-item input coverage.
 game.refs.ui_scale.select(2);game.refs.ui_scale.item_selected.emit(2);await frame()
 check(is_equal_approx(game.window_mode.ui_scale,.7) and game.refs.ui_scale.selected==2 and is_equal_approx(game.get_preferences().dock_scale,.7),"camp-size selection applies the supported size and matches saved preferences")
 await click(game.refs.reset_windows)
 check(game.window_mode.dock_anchored and game.window_mode.management_layouts.is_empty(),"layout reset still reaches WindowMode")
 game.management_window.size=Vector2i(1920,1080);await frame()
 for window_size in [Vector2i(1920,1080),game.management_window.min_size]:
  game.management_window.size=window_size;await frame()
  if page.compact:
   var advanced: Button=page.get_node("Navigation/Body/AdvancedToggle")
   check(is_equal_approx(advanced.get_global_rect().get_center().y,page.nav_buttons[0].get_global_rect().get_center().y) and page.nav_panel.size.y<=48,"compact categories and advanced options occupy one usable navigation row")
  check(page.compact==(page.size.x<820) and page.vertical==page.compact,"settings adapt navigation to the actual viewport width")
  for i in range(page.sections.size()):
   await click(page.nav_buttons[i])
   check(page.selected_section==i and page.sections[i].visible and page.sections.filter(func(section):return section.visible).size()==1 and page.nav_buttons[i].button_pressed and page.nav_buttons.filter(func(button):return button.button_pressed).size()==1,"category navigation reveals exactly one settings page: %d"%i)
   var viewport: Rect2=game.management_window.get_visible_rect()
   var fit:=true
   for button in page.nav_buttons:fit=fit and viewport.encloses(button.get_global_rect()) and button.size.y>=32
   check(fit and viewport.encloses(page.sections[i].get_global_rect()) and page.sections[i].get_h_scroll_bar().max_value <= page.sections[i].get_h_scroll_bar().page,"navigation and active scroll area fit at %s / category %d"%[window_size,i])
 await click(page.nav_buttons[0]);await click(game.refs.motion)
 check(not game.refs.motion.button_pressed and game.refs.hero_portrait.motion_enabled,"minimum viewport keeps the motion switch operable")
 check(game.refs.motion.text=="已关闭","motion switch includes an explicit readable off state")
 await click(page.nav_buttons[2])
 var small_save: Button=page.sections[2].get_node("Content/SaveActions/EmitSaveButton")
 await click(small_save)
 check(commands.count("save")==1 and page.sections[2].get_global_rect().encloses(small_save.get_global_rect()),"minimum viewport keeps the real save operation visible and reachable")
 commands.clear()
 game.management_window.size=Vector2i(1920,1080);await frame()
 await click(page.nav_buttons[2])
 var progress=page.sections[2]
 var save: Button=progress.get_node("Content/SaveActions/EmitSaveButton")
 await click(save)
 check(commands.count("save")==1,"save command fires once from the new archive page")
 game.set_save_status("保存失败：隔离验证",true)
 check(game.refs.settings_save.text.contains("保存失败") and game.refs.settings_save.get_theme_color("font_color")==UI.ORANGE,"save failure remains visible in the new status area")
 game.set_save_status("已保存 12:34",false)
 check(game.refs.settings_save.text.contains("12:34"),"archive status shows actual save feedback")
 check(game.restore_button.disabled and not game.restore_hint.text.is_empty(),"missing backup has a clear disabled state and description")
 game.restore_available=true;game.render(model.snapshot());await frame()
 check(not game.restore_button.disabled and page.selected_section==2,"backup availability refresh preserves the selected category")
 await click(game.restore_button)
 check(game.modal.visible and commands.count("restore")==0,"restore opens the existing confirmation without mutating progress")
 await click(game.refs.modal_cancel)
 check(commands.count("restore")==0,"cancel restore keeps progress intact")
 await click(game.restore_button);await click(game.refs.modal_ok)
 check(commands.count("restore")==1,"confirmed restore emits one original restore command")
 await click(game.reset_button)
 check(game.modal.visible and commands.count("new")==0,"the single new-journey entry still requires the existing confirmation")
 await click(game.refs.modal_cancel)
 check(commands.count("new")==0,"cancel new journey never requests a reset")
 await click(game.reset_button);await click(game.refs.modal_ok)
 check(commands.count("new")==1 and game.refs.reset_progress==game.reset_button,"one confirmed new-journey operation emits exactly one command")
 await click(page.nav_buttons[4])
 await click(game.economy_button)
 check(commands.count("economy:true")==1,"developer economic test retains its original intent signal")
 var projection:=model.snapshot();projection.economy.test_mode=true
 game.render(projection)
 check(game.economy_button.text.contains("开启") and game.economy_repair_button.disabled and page.selected_section==4 and game.refs.settings_save.text.contains("暂停保存"),"incoming economic state updates the page without changing category")
 projection.economy.test_mode=false;projection.economy.pollution=true
 game.render(projection);await frame();await click(game.economy_repair_button)
 check(commands.count("repair")==1,"cleanup command remains available only for the supplied polluted state")
 page.reveal_control(save);await frame()
 check(page.selected_section==2 and save.is_visible_in_tree(),"settings deep links reveal the correct real category")
 await click(progress.get_node("Content/SaveActions/RequestQuitButton"))
 check(commands.count("quit")==1,"save-and-exit still requests the original controller flow")
 check(model.export_state()==before,"view redesign and validation never alter player progression or economy")
 game.free();await process_frame
 print("RESULT: %d checks, %d failures (%s)"%[checks,failures,"native" if native else "headless"])
 quit(1 if failures else 0)
