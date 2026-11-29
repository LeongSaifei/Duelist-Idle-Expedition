extends RichTextLabel
## Inline resource glyphs with a plain-text source for the view.
## Only UI strings are formatted; model values, availability and rewards stay untouched.
const UI=preload("res://scripts/views/shared/ui_theme.gd")
const Glossary=preload("res://scripts/contracts/glossary.gd")
const CopyFormat=preload("res://scripts/contracts/copy_format.gd")
const ResourceTooltip=preload("res://scripts/views/shared/resource_tooltip.gd")
static var NAMES: Dictionary = Glossary.RESOURCES
@export var role: StringName=&"caption"
@export var icon_extent:=0
@export var show_resource_names:=false
@export var icon_surface: StringName=&"light"
var source_text: String=""
var _description_mode := false
var _cost_markup := ""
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
 if not source_text.is_empty():
  if not _cost_markup.is_empty(): _render_surface_resources(_cost_markup, true)
  elif _description_mode: set_description(source_text)
  else: set_value(source_text)
static func description_label(value: String, color: Color, font_size := 11) -> RichTextLabel:
 var label := new()
 label.icon_extent = 14
 label.mouse_filter = Control.MOUSE_FILTER_IGNORE
 label.add_theme_color_override("default_color", color)
 label.ready.connect(func():
  label.add_theme_font_size_override("normal_font_size", font_size)
  if UI.Typography.has_levels(label.get_parsed_text()): label.set_description(value)
 )
 label.set_description(value)
 return label

func set_value(value: String) -> void:
 if value.contains("[[icon:"):
  set_description(value)
  return
 _description_mode = false
 _cost_markup = ""
 source_text=value
 ResourceTooltip.set_shortages(self, {})
 var resolved := Glossary.resolve_copy(value)
 _render_surface_resources(resolved)
 if is_inside_tree():_measure.call_deferred()
func _render_surface_resources(value: String, formatted_cost := false) -> void:
 var extent := _icon_size()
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
  var markup: String='[img width='+str(extent)+' height='+str(extent)+' key='+img_key+']'+light_path+'[/img]'
  if show_resource_names:markup+=" "+caption
  escaped=escaped.substr(0,found.get_start())+markup+escaped.substr(found.get_end())
  updates.append([img_key,sym])
 _set_resource_markup(escaped)
 for pair in updates:
  var tex: Texture2D=UIIcons.texture_at(String(pair[1]),extent,icon_surface)
  if tex!=null:
   update_image(String(pair[0]),RichTextLabel.UPDATE_TEXTURE,tex)
func _set_resource_markup(value: String) -> void:
 if UI.Typography.has_levels(value):
  clear()
  UI.Typography.add_level_runs(self, value, true)
 else:
  text = value

func set_description(value: String) -> void:
 _description_mode = true
 _cost_markup = ""
 source_text = value
 var description := Glossary.resolve_copy(value, true)
 ResourceTooltip.set_shortages(self, {})
 if description.contains("[[icon:"):
  _render_inline_icons(description)
 elif UI.Typography.has_levels(description):
  clear()
  UI.Typography.add_level_runs(self, description)
 else:
  text = description.replace("[", "[lb]")
 if is_inside_tree(): _measure.call_deferred()

func _render_inline_icons(value: String) -> void:
 clear()
 var extent := _icon_size()
 var pattern := RegEx.create_from_string(Glossary.COPY_ICON_PATTERN)
 var index := 0
 for token in pattern.search_all(value):
  UI.Typography.add_level_runs(self, value.substr(index, token.get_start() - index))
  var id := token.get_string(1)
  if Glossary.is_known_resource(id):
   add_image(UIIcons.texture_at(id, extent, icon_surface), extent, extent, Color.WHITE,
     INLINE_ALIGNMENT_CENTER)
  else:
   add_text(token.get_string())
  index = token.get_end()
 UI.Typography.add_level_runs(self, value.substr(index))

func _make_custom_tooltip(for_text: String) -> Control:
 return ResourceTooltip.for_owner(self, for_text)

func set_amounts(amounts: Dictionary,prefix: String="",positive: bool=false) -> void:
 var parts: PackedStringArray=[]
 for key in amounts:
  if not NAMES.has(str(key)):push_error("Unknown resource: "+str(key));continue
  parts.append("%s %s%s"%[NAMES[key],"+" if positive else "",str(amounts[key])])
 set_value(prefix+"   ".join(parts))
func set_costs(costs: Dictionary,stock: Dictionary,shortage_color := Color.TRANSPARENT) -> void:
 _description_mode = false
 var hover_shortage := shortage_color.a > 0.0
 var parts: PackedStringArray=[]
 var formatted_parts: PackedStringArray=[]
 var shortages := {}
 for key in costs:
  if not NAMES.has(str(key)):continue
  var need:=int(costs[key]);var have:=int(stock.get(key,0))
  if need<=0:continue
  var name_text: String=NAMES[key]
  var amount := _exact_amount(need)
  var part := "%s %s"%[name_text,amount]
  if hover_shortage:
   if need>have:
    shortages[key] = need-have
    amount="[color=#%s]%s[/color]"%[shortage_color.to_html(false),amount]
   formatted_parts.append("%s %s"%[name_text,amount])
  else:
   if need>have:part+=GameText.interface("resource_text.set_costs")%_exact_amount(need-have)
  parts.append(part)
 var caption: String="   ".join(parts) if not parts.is_empty() else GameText.interface("resource_text.set_costs.string")
 if hover_shortage:
  source_text=caption
  var markup := "   ".join(formatted_parts) if not parts.is_empty() else caption
  if _cost_markup != markup:
   _cost_markup = markup
   _render_surface_resources(markup, true)
 elif source_text!=caption or not _cost_markup.is_empty():
  set_value(caption)
 ResourceTooltip.set_shortages(self, shortages)
static func _exact_amount(value: int) -> String:
 return CopyFormat.amount_exact(value)
func _icon_size() -> int:
 return icon_extent if icon_extent > 0 else UIIcons.inline_size(get_theme_font_size("normal_font_size"))
func _measure() -> void:
 if max_lines_visible<=0:return
 var font: Font=get_theme_font("normal_font")
 var height:=maxf(_icon_size(),font.get_height(get_theme_font_size("normal_font_size")))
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
  var markup: String='[img width='+str(extent)+' height='+str(extent)+']'+path+'[/img]'
  if show_names:markup+=" "+caption
  escaped=escaped.substr(0,found.get_start())+markup+escaped.substr(found.get_end())
 return escaped

## Compact stock overview.
static func compact_amount(value: int) -> String:
 return CopyFormat.amount_compact(value)


static var _cost_name_pattern := _make_cost_name_pattern()


static func _make_cost_name_pattern() -> RegEx:
 var names := PackedStringArray()
 for id in Glossary.RESOURCE_ORDER:
  names.append("\\Q" + Glossary.resource_name(id).replace("\\E", "\\E\\\\E\\Q") + "\\E")
 var options := "(?:" + "|".join(names) + ")"
 return RegEx.create_from_string("(?<=\\d\\s)" + options + "|" + options + "(?=\\s*[+−]?\\d)")


## For existing prices and shortages already formatted with resource names.
static func mark_amounts(plain: String) -> String:
 var body := plain
 var matches := _cost_name_pattern.search_all(plain)
 for index in range(matches.size() - 1, -1, -1):
  var term := matches[index]
  var id: String = Glossary.RESOURCES.find_key(term.get_string())
  body = body.substr(0, term.get_start()) + "[[icon:%s]]" % id + body.substr(term.get_end())
 return body
