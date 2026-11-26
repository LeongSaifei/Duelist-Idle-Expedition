extends RichTextLabel
## Inline resource glyphs with a plain-text description for tooltips and tests.
## Only UI strings are formatted; model values, availability and rewards stay untouched.
const UI=preload("res://scripts/views/ui_theme.gd")
const NAMES={"gold":"金币","wood":"木材","iron":"铁锭","hide":"兽皮","dust":"晶尘","ash":"圣灰","amber":"琥珀脂","metals":"秘银"}
@export var role: StringName=&"caption"
@export var icon_extent:=18
@export var show_resource_names:=false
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
func set_value(value: String) -> void:
 source_text=value;tooltip_text=value
 text=format_resources(value,icon_extent,show_resource_names)
 if is_inside_tree():_measure.call_deferred()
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
func set_costs(costs: Dictionary,stock: Dictionary) -> void:
 # Required amounts are always visible. Only missing amounts add extra copy;
 # full holdings stay in the tooltip, adjacent to their corresponding cost.
 var parts: PackedStringArray=[]
 var hints: PackedStringArray=[]
 for key in costs:
  if not NAMES.has(str(key)):continue
  var need:=int(costs[key]);var have:=int(stock.get(key,0))
  if need<=0:continue
  var part: String="%s %s"%[NAMES[key],_exact_amount(need)]
  if need>have:part+="（缺%s）"%_exact_amount(need-have)
  parts.append(part)
  hints.append("%s：需要 %s，持有 %s"%[NAMES[key],_exact_amount(need),_exact_amount(have)])
 var caption: String="   ".join(parts) if not parts.is_empty() else "无需消耗"
 if source_text!=caption:set_value(caption)
 tooltip_text="\n".join(hints)
static func _exact_amount(value: int) -> String:
 var digits:=str(value);var result:=""
 for i in digits.length():
  if i>0 and (digits.length()-i)%3==0:result+=","
  result+=digits[i]
 return result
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
 var pattern:=RegEx.new();pattern.compile("琥珀脂|金币|木材|铁锭|兽皮|晶尘|圣灰|秘银")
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
 var magnitude := absi(value)
 var sign_text := "-" if value < 0 else ""
 for tier in [[1000000000000000000, "E"], [1000000000000000, "P"], [1000000000000, "T"], [1000000000, "B"], [1000000, "M"], [1000, "K"]]:
  var unit: int = tier[0]
  if magnitude < unit:
   continue
  var whole := magnitude / unit
  var tenth := (magnitude % unit) / (unit / 10)
  if whole < 100 and tenth > 0:
   return "%s%d.%d%s" % [sign_text, whole, tenth, tier[1]]
  return "%s%d%s" % [sign_text, whole, tier[1]]
 return str(value)
