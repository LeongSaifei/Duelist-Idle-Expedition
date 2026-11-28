extends Button
## Two states, retaining the controller's stable 0=all / 1=owned contract.
const UI = preload("res://scripts/views/shared/ui_theme.gd")
signal item_selected(index: int)
var selected := 1
const item_count := 2
func _init() -> void:
 toggle_mode = true
 theme_type_variation = "CaptionQuietButton"
 custom_minimum_size = Vector2(64, 32)
 for state in ["normal","hover","pressed","hover_pressed"]:
  var active: bool=state in ["pressed","hover_pressed"]
  add_theme_stylebox_override(state,UI.ornament("dce3d1" if active else "eee6d2","9aa487" if active else "c7b99d",6,"button"))
  add_theme_color_override("font_"+state+"_color" if state!="normal" else "font_color",Color("493e31"))
 pressed.connect(func():
  select(1-selected)
  item_selected.emit(selected))
 select(1)
func select(index: int) -> void:
 selected = clampi(index,0,1)
 text = GameText.residence_ui("roster_filter_button.select.text") if selected == 1 else GameText.residence_ui("roster_filter_button.select")
 tooltip_text = GameText.tooltips("roster_filter_button.select.tooltip_text") if selected == 1 else GameText.tooltips("roster_filter_button.select")
 set_pressed_no_signal(selected == 1)
