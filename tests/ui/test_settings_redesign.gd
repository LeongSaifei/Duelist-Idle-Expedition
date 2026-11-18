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
 check(page.selected_section==0 and page.sections[0].visible and not page.sections[3].visible,"ordinary settings open first, developer controls stay out of the initial screen")
 check(not page.nav_buttons[3].visible and not page.advanced_open,"developer navigation stays folded until advanced options are requested")
 await click(page.get_node("Navigation/Body/AdvancedToggle"))
 check(page.nav_buttons[3].visible and page.advanced_open,"advanced options reveal the real developer navigation")
 check(game.refs.window_title.theme_type_variation=="CaptionLabel" and game.refs.window_title.get_parent().size.y<=32,"settings use the shared compact window header")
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
  for i in range(4):
   await click(page.nav_buttons[i])
   check(page.selected_section==i and page.sections[i].visible and page.sections.filter(func(section):return section.visible).size()==1 and page.nav_buttons[i].button_pressed and page.nav_buttons.filter(func(button):return button.button_pressed).size()==1,"category navigation reveals exactly one settings page: %d"%i)
   var viewport: Rect2=game.management_window.get_visible_rect()
   var fit:=true
   for button in page.nav_buttons:fit=fit and viewport.encloses(button.get_global_rect()) and button.size.y>=32
   check(fit and viewport.encloses(page.sections[i].get_global_rect()) and not page.sections[i].get_h_scroll_bar().visible,"navigation and active scroll area fit at %s / category %d"%[window_size,i])
 await click(page.nav_buttons[0]);await click(game.refs.motion)
 check(not game.refs.motion.button_pressed and game.refs.hero_portrait.motion_enabled,"minimum viewport keeps the motion switch operable")
 check(game.refs.motion.text=="已关闭","motion switch includes an explicit readable off state")
 await click(page.nav_buttons[1])
 var small_save: Button=page.sections[1].get_node("Content/SaveActions/EmitSaveButton")
 await click(small_save)
 check(commands.count("save")==1 and page.sections[1].get_global_rect().encloses(small_save.get_global_rect()),"minimum viewport keeps the real save operation visible and reachable")
 commands.clear()
 game.management_window.size=Vector2i(1920,1080);await frame()
 await click(page.nav_buttons[1])
 var progress=page.sections[1]
 var save: Button=progress.get_node("Content/SaveActions/EmitSaveButton")
 await click(save)
 check(commands.count("save")==1,"save command fires once from the new archive page")
 game.set_save_status("保存失败：隔离验证",true)
 check(game.refs.settings_save.text.contains("保存失败") and game.refs.settings_save.get_theme_color("font_color")==UI.ORANGE,"save failure remains visible in the new status area")
 game.set_save_status("已保存 12:34",false)
 check(game.refs.settings_save.text.contains("12:34"),"archive status shows actual save feedback")
 check(game.restore_button.disabled and not game.restore_hint.text.is_empty(),"missing backup has a clear disabled state and description")
 game.restore_available=true;game.render(model.snapshot());await frame()
 check(not game.restore_button.disabled and page.selected_section==1,"backup availability refresh preserves the selected category")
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
 await click(page.nav_buttons[3])
 await click(game.economy_button)
 check(commands.count("economy:true")==1,"developer economic test retains its original intent signal")
 var projection:=model.snapshot();projection.economy.test_mode=true
 game.render(projection)
 check(game.economy_button.text.contains("开启") and game.economy_repair_button.disabled and page.selected_section==3 and game.refs.settings_save.text.contains("暂停保存"),"incoming economic state updates the page without changing category")
 projection.economy.test_mode=false;projection.economy.pollution=true
 game.render(projection);await frame();await click(game.economy_repair_button)
 check(commands.count("repair")==1,"cleanup command remains available only for the supplied polluted state")
 page.reveal_control(save);await frame()
 check(page.selected_section==1 and save.is_visible_in_tree(),"settings deep links reveal the correct real category")
 await click(progress.get_node("Content/SaveActions/RequestQuitButton"))
 check(commands.count("quit")==1,"save-and-exit still requests the original controller flow")
 check(model.export_state()==before,"view redesign and validation never alter player progression or economy")
 game.free();await process_frame
 print("RESULT: %d checks, %d failures (%s)"%[checks,failures,"native" if native else "headless"])
 quit(1 if failures else 0)
