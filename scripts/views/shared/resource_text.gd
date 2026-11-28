extends RichTextLabel
## Inline resource glyphs with a plain-text description for tooltips and tests.
## Only UI strings are formatted; model values, availability and rewards stay untouched.
const UI=preload("res://scripts/views/shared/ui_theme.gd")
const Glossary=preload("res://scripts/contracts/glossary.gd")
const CopyFormat=preload("res://scripts/contracts/copy_format.gd")
const NAMES=Glossary.RESOURCES
@export var role: StringName=&"caption"
@export var icon_extent:=18
@export var show_resource_names:=false
@export var icon_surface: StringName=&"light"
var source_text: String=""
var max_lines_visible:=0:
 set(value):
  max_lines_visible=value
  fit_content=value<=0
  if is_inside_tree():_measure.call_deferred()
func _init() -> void:
 bbcode_enabled=true;fit_content=true;scroll_active=false
 selection_enabled=false;context_menu_enabled=false
 hint_underlined=false;focus_mode=Control.FOCUS_NONE
 mouse_filter=Control.MOUSE_FILTER_PASS
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 size_flags_horizontal=Control.SIZE_EXPAND_FILL
 autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func _ready() -> void:
 apply_role(role)
 resized.connect(_measure)
 if source_text.is_empty() and not text.is_empty():set_value(text)
func apply_role(value: StringName) -> void:
 role=value
 var spec: Dictionary=UI.Typography.ROLES[role]
 add_theme_font_override("normal_font",spec.font)
 add_theme_font_size_override("normal_font_size",int(spec.size))
 add_theme_constant_override("line_separation",int(spec.line_spacing))
 if not has_theme_color_override("default_color"):
  add_theme_color_override("default_color",get_theme_color("font_color","Label"))
func set_icon_surface(surface: StringName) -> void:
 var normalized: StringName = surface if surface != &"" else &"light"
 if icon_surface == normalized: return
 icon_surface = normalized
 if not source_text.is_empty(): set_value(source_text)
func set_value(value: String) -> void:
 source_text=value;tooltip_text=value
 if icon_surface == &"light":
  text=format_resources(value,icon_extent,show_resource_names)
 else:
  _render_surface_resources(value)
 if is_inside_tree():_measure.call_deferred()
func _render_surface_resources(value: String, formatted_cost := false) -> void:
 var escaped:=value if formatted_cost else value.replace("[","[lb]")
 var pattern:=RegEx.new();pattern.compile(Glossary.resource_regex_pattern())
 var matches:=pattern.search_all(escaped)
 var updates: Array[Array]=[]
 for i in range(matches.size()-1,-1,-1):
  var found: RegExMatch=matches[i]
  var caption:=found.get_string()
  var key: String=NAMES.find_key(caption)
  var sym: String=UI.resource_symbol(key)
  var light_path: String=UI.icon(sym).resource_path
  var img_key: String="rt_%d"%i
  var markup: String='[img width='+str(icon_extent)+' height='+str(icon_extent)+' key='+img_key+']'+light_path+'[/img]'
  if not formatted_cost:markup='[hint='+caption+']'+markup+'[/hint]'
  if show_resource_names:markup+=" "+caption
  escaped=escaped.substr(0,found.get_start())+markup+escaped.substr(found.get_end())
  updates.append([img_key,sym])
 text=escaped
 for pair in updates:
  var tex: Texture2D=UI.icon(String(pair[1]),icon_surface)
  if tex!=null:
   update_image(String(pair[0]),RichTextLabel.UPDATE_TEXTURE,tex)
func set_description(value: String) -> void:
 source_text=value;tooltip_text=value
 text=value.replace("[","[lb]")
 if is_inside_tree():_measure.call_deferred()
func set_amounts(amounts: Dictionary,prefix: String="",positive: bool=false) -> void:
 var parts: PackedStringArray=[]
 for key in amounts:
  if not NAMES.has(str(key)):push_error("Unknown resource: "+str(key));continue
  parts.append("%s %s%s"%[NAMES[key],"+" if positive else "",str(amounts[key])])
 set_value(prefix+"   ".join(parts))
func set_costs(costs: Dictionary,stock: Dictionary,shortage_color := Color.TRANSPARENT) -> void:
 var hover_shortage := shortage_color.a > 0.0
 var parts: PackedStringArray=[]
 var formatted_parts: PackedStringArray=[]
 var hints: PackedStringArray=[]
 for key in costs:
  if not NAMES.has(str(key)):continue
  var need:=int(costs[key]);var have:=int(stock.get(key,0))
  if need<=0:continue
  var name_text: String=NAMES[key]
  var amount := _exact_amount(need)
  var part := "%s %s"%[name_text,amount]
  if hover_shortage:
   if need>have:
    var gap := _exact_amount(need-have)
    var hint := "还差 %s %s"%[gap,name_text]
    hints.append(hint)
    amount="[color=#%s]%s[/color]"%[shortage_color.to_html(false),amount]
   formatted_parts.append("%s %s"%[name_text,amount])
  else:
   if need>have:part+="（缺%s）"%_exact_amount(need-have)
   hints.append("%s：需要 %s，持有 %s"%[name_text,amount,_exact_amount(have)])
  parts.append(part)
 var caption: String="   ".join(parts) if not parts.is_empty() else "无需消耗"
 var tip := "\n".join(hints)
 if hover_shortage:
  if source_text!=caption or tooltip_text!=tip:
   source_text=caption
   _render_surface_resources("   ".join(formatted_parts) if not parts.is_empty() else caption,true)
 elif source_text!=caption:
  set_value(caption)
 tooltip_text=tip
static func _exact_amount(value: int) -> String:
 return CopyFormat.amount_exact(value)
func _measure() -> void:
 if max_lines_visible<=0:return
 var font: Font=get_theme_font("normal_font")
 var height:=maxf(icon_extent,font.get_height(get_theme_font_size("normal_font_size")))
 var limit:=height*max_lines_visible+get_theme_constant("line_separation")*maxi(0,max_lines_visible-1)
 var required:=minf(maxf(height,get_content_height()),limit)
 if not is_equal_approx(custom_minimum_size.y,ceilf(required)):
  custom_minimum_size.y=ceilf(required)
static func format_resources(value: String,extent: int=18,show_names:=false) -> String:
 # Escape author-provided BBCode before inserting trusted local texture paths.
 var escaped:=value.replace("[","[lb]")
 var pattern:=RegEx.new();pattern.compile(Glossary.resource_regex_pattern())
 var matches:=pattern.search_all(escaped)
 for i in range(matches.size()-1,-1,-1):
  var found: RegExMatch=matches[i]
  var caption:=found.get_string()
  var key: String=NAMES.find_key(caption)
  var path: String=UI.icon(UI.resource_symbol(key)).resource_path
  var markup: String='[hint='+caption+'][img width='+str(extent)+' height='+str(extent)+']'+path+'[/img][/hint]'
  if show_names:markup+=" "+caption
  escaped=escaped.substr(0,found.get_start())+markup+escaped.substr(found.get_end())
 return escaped

## Compact stock overview; exact quantities remain available in the tooltip.
static func compact_amount(value: int) -> String:
 return CopyFormat.amount_compact(value)
