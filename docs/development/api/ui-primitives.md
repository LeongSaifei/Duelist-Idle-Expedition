<!-- doc-meta: kind=generated status=generated -->
# 共享 UI 原语门面 API 参考

[API 参考索引](README.md) · [成员对接接口清单](integration.md) · [界面设计理念与排版规范](../../UI/design-principles.md)

本页由 `tools/api_doc_extractor.py` 从 5 个稳定 UI 共享原语门面（`UI` / `UIIcons` / `UIMotion` / `TweenSlots` / `Typography`）自动抽取生成，严禁手工编辑生成区块。运行 `python3 tools/sync_docs_generated.py` 同步最新签名。

<!-- GENERATED:BEGIN:api_ui_primitives -->
> 以下接口文档由 `python3 tools/sync_docs_generated.py` 直接解析源码强类型签名与 `##` 注释生成（共 **5** 份模块、**0** 个信号、**124** 个公开方法）；严禁手工修改生成区。

界面开发统一复用以下 5 个稳定共享门面，禁止散落 `StyleBoxFlat.new()`、裸 `create_tween()`、直接 `preload` 字体或直接给 `.text` 赋值。

### `scripts/views/shared/widgets/ui_theme.gd`

- **基类**: `RefCounted` · **职责**: Unified Design Tokens & Japanese material skin (single source of truth across every page).

| 公开方法签名 | 说明 |
| --- | --- |
| `static func set_copy(control: Control, value: String) -> void` | — |
| `static func copy_ink(control: Control, key := &"font_color") -> Color` | — |
| `static func pixel_box(background: String, border := "78685e", padding := 8) -> StyleBoxTexture` | — |
| `static func resource_symbol(key: String) -> String` | — |
| `static func icon(symbol: String, surface: StringName = &"light") -> Texture2D` | — |
| `static func resource_icon(resource_key: String, surface: StringName = &"light") -> Texture2D` | — |
| `static func icon_rect(id: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect` | — |
| `static func texture_rect(tex: Texture2D, extent := 16, ignore_mouse := true) -> TextureRect` | — |
| `static func set_icon_surface(control: Control, surface: StringName) -> void` | — |
| `static func button_icon(button: Button, symbol: String, width := 20, surface: StringName = &"") -> void` | — |
| `static func draw_washi_grain(target: CanvasItem, rect: Rect2, alpha := 0.24, tint := Color(0.95, 0.90, 0.78, 1.0)) -> void` | Draw canonical handmade washi fiber grain over any light-paper CanvasItem surface. |
| `static func apply_sky_ink(control: Control, font_color := SKY_INK, font_size := -1, outline_alpha := 0.38, shadow_alpha := 0.74) -> void` | Apply canonical floating sky-ink legibility (warm ivory + 1px dark outline + 1px drop shadow) to any Label or Button. |
| `static func sky_slip(bg := Color(0.07, 0.065, 0.06, 0.38), top_sheen := Color(1.0, 0.96, 0.88, 0.22), radius := 4, pad_x := 0.0, pad_y := 0.0) -> StyleBoxFlat` | Canonical translucent smoked-ink hover/active veil for frameless sky-bar controls. |
| `static func sky_hairline(height := 10, container_height := 24, color := Color(0.96, 0.92, 0.84, 0.26)) -> Control` | Canonical 1px whisper ivory hairline divider for floating sky-ink bars and ribbons. |
| `static func box(background: String, _border := "b6a17c", radius := 3, padding := 12) -> StyleBoxFlat` | — |
| `static func ornament(background: String, border := "b6a17c", padding := 12, kind := "panel", variant := "", sunken := false) -> StyleBox` | — |
| `static func padded_ornament(background: String, border := "b6a17c", pad_x := 10.0, pad_y := 4.0, kind := "button", sunken := false, variant := "") -> StyleBox` | — |
| `static func style_ledge_seal_button(button: Button, pad_x := 18.0, pad_y := 6.0) -> void` | Environment-integrated urushi-walnut seal plaque button embedded inside dark wood ledges. |
| `static func style_war_order_button(button: Button, tone := "vermilion", pad_x := 22.0, pad_y := 7.0) -> void` | Chamfered samurai war-order wooden tally button (战令木札) with semantic tones: "vermilion" (出征/下一关), "bronze" (再战/再战本关), "cedar" (整备旅团/管理阵容). |
| `static func style_war_order_button_custom(button: Button, p: Array, disabled_bg := "e4d9c2", disabled_trim := "9c8b70", disabled_font := Color("8a7c66"), pad_x := 22.0, pad_y := 7.0, disabled_bottom_inset := 2.0) -> void` | — |
| `static func style_cedar_slip_button(button: Button, pad_x := 16.0, pad_y := 5.0) -> void` | Asymmetric hinoki/bamboo wooden slip button (浅桧木牍签) for secondary settlement actions. |
| `static func style_chest_clasp_button(button: Button, pad_x := 14.0, pad_y := 9.0) -> void` | Light antique-hinoki chest clasp with forged brass pull-ring (浅桧黄铜拉环匣扣). Pressed/open state recedes gently into warm cedar-sand instead of turning red, so it never competes with 出征. |
| `static func style_tablet_button(button: Button, pad_x := 10.0, pad_y := 4.0) -> void` | — |
| `static func style_seal_button(button: Button, pad_x := 16.0, pad_y := 6.0, seal := false) -> void` | — |
| `static func style_danger_button(button: Button, pad_x := 12.0, pad_y := 5.0) -> void` | — |
| `static func style_estate_button(button: Button, pad_x := 10.0, pad_y := 4.0) -> void` | — |
| `static func style_estate_seal_button(button: Button, pad_x := 16.0, pad_y := 5.0, seal := false) -> void` | — |
| `static func configure_scrollbars(theme: Theme) -> void` | Ten logical pixels keep overflow discoverable and the thumb usable at any DPI. Borderless anti-aliased recessed sand track + warm cedar thumb. |
| `static func create() -> Theme` | — |
| `static func primary(button: Button) -> void` | — |
| `static func utility_button(symbol: String, caption := "", extent := 32) -> Button` | — |
| `static func hanko_seal(bg_hex := "a63626", pad_x := 8.0, pad_y := 2.0, rim_hex := "e07a6270") -> StyleBoxFlat` | Borderless solid carved Hanko seal badge (vermilion / moss / gold / walnut). |
| `static func make_box(bg: Color, border := Color.TRANSPARENT, radius := 3, border_w := 0, pad_x := 0.0, pad_y := 0.0) -> StyleBoxFlat` | Shared flat style. Duplicate the returned resource before applying local mutations. |
| `static func flat_box(properties: Dictionary) -> StyleBoxFlat` | Shared flat style with explicit asymmetric margins, shadows, or corner values. |
| `static func floating_slip(pad_l := 16.0, pad_r := 14.0, pad_y := 7.0) -> StyleBoxFlat` | Borderless elevated handmade-washi floating slip for Toasts, Tooltips & transient banners. |
| `static func is_keyboard_focus_visible() -> bool` | — |
| `static func set_keyboard_focus_visible(visible: bool) -> void` | — |
| `static func focus_ring(_radius := 3, color := SEAL) -> StyleBox` | Canonical accessible keyboard focus ring (visible only on keyboard navigation, never after mouse clicks). |
| `static func style_walnut_peg_close(btn: Button) -> void` | Unified Edo walnut & aged-brass corner wood-peg close button ("木榫小钮") for dark/full-bleed frames. |
| `static func set_spacing(container: Control, separation: int, v_separation := -1) -> void` | — |
| `static func set_margins(container: MarginContainer, left := 0, top := 0, right := 0, bottom := 0) -> void` | — |
| `static func set_panel_style(panel: Control, style: StyleBox) -> void` | — |
| `static func set_ink(control: Control, color: Color) -> void` | — |
| `static func clear_cache() -> void` | — |

### `UIIcons` (`scripts/views/shared/icons/ui_icons.gd`)

- **基类**: `RefCounted` · **职责**: Registry for logical-sized pixel art, surface colors and shared controls.

| 公开方法签名 | 说明 |
| --- | --- |
| `static func resource_symbol(key: String) -> String` | — |
| `static func has_symbol(symbol: String) -> bool` | — |
| `static func text_source_size(id: String, font_size: int, variant: StringName = &"default") -> int` | Register the exact display size for one text use. On a tie, start from the larger artwork. |
| `static func text_texture(id: String, font_size: int, surface: StringName = &"light", variant: StringName = &"default") -> Texture2D` | — |
| `static func fitting_size(id: String, available: float) -> int` | — |
| `static func supports_size(id: String, size: Variant, variant: StringName = &"default") -> bool` | — |
| `static func texture_at(id: String, size: Variant, surface: StringName = &"light", variant: StringName = &"default") -> Texture2D` | Resolve the artwork for a logical pixel size before assigning it to a control. |
| `static func frame_at(symbol: String, size: int, index: int, surface: StringName, text_sized := false) -> Texture2D` | — |
| `static func item_at(id: String, size: int, surface: StringName = &"light") -> Texture2D` | — |
| `static func team_banner(team: int, size: int, active := true, surface: StringName = &"light") -> Texture2D` | — |
| `static func moon_phase(phase: float, size: int, on_dark := false) -> Texture2D` | — |
| `static func teru_bozu(mode: String, size: int) -> Texture2D` | — |
| `static func landmark_normals(size: int) -> Texture2D` | — |
| `static func region_crest(region: int, size: int, active := true) -> Texture2D` | — |
| `static func frontier_flag(active := true) -> Texture2D` | — |
| `static func adapt_procedural(id: String, base: Texture2D, size: Variant) -> Texture2D` | Use the declared grid for artwork produced by a scene or icon provider. |
| `static func clear_cache() -> void` | — |
| `static func has_any(id: String) -> bool` | — |
| `static func get_texture(symbol: String, surface: StringName = &"light") -> Texture2D` | Fetch a canonical UI icon adapted for the requested surface (&"light", &"dark", &"dark_color", &"dark_ivory"). |
| `static func resource(resource_key: String, surface: StringName = &"light") -> Texture2D` | Fetch the canonical icon for a resource key ("gold", "wood", "iron", "hide", "dust", "ash", "amber", "metals"). |
| `static func item(icon_id: String, surface: StringName = &"light") -> Texture2D` | Fetch a 32×32 item or neighbor keepsake icon, optionally adapted for dark surfaces. |
| `static func achievement_category(stage_id: int, size: int, surface: StringName = &"light") -> Texture2D` | Fetch an achievement category emblem by stage enum (`AchievementContract.STAGE_*`). |
| `static func resolve(id: String, surface: StringName = &"light") -> Texture2D` | Universal resolver: accepts any UI symbol, resource key ("gold"/"metals"), item ID, or keepsake ID ("ks_*"). |
| `static func symbol_of(tex: Texture2D) -> String` | Canonical reverse lookup from any icon Texture2D (raw SVG or cached dark-surface ImageTexture) to its symbol ID. |
| `static func id_of(tex: Texture2D) -> String` | — |
| `static func variant_of(tex: Texture2D) -> StringName` | — |
| `static func set_surface(control: Control, surface: StringName) -> void` | Apply dual-surface adaptation cleanly to any Button, TextureRect, or LineEdit (including animated IconAnimationPlayer). |
| `static func apply_button(button: Button, symbol: String, width := 20, surface: StringName = &"", variant: StringName = &"default") -> void` | Bind a crisp nearest-neighbor pixel icon to a Button with automatic IconAnimationPlayer + surface sync. |
| `static func button_uses_text_size(button: Button) -> bool` | — |
| `static func button_font_size_pending(button: Button) -> bool` | — |
| `static func sync_button_font_size(button: Variant) -> void` | — |
| `static func make_texture_rect(tex: Texture2D, extent := 16, ignore_mouse := true) -> TextureRect` | One-line factory for a crisp nearest-neighbor pixel TextureRect from any pre-resolved Texture2D (stamps, banners, crests). |
| `static func make_rect(id: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect` | One-line factory for a crisp pixel-art icon TextureRect (supports UI symbols, resource keys, items, keepsakes). |
| `static func make_resource_rect(resource_key: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect` | Convenience factory for resource icons using canonical resource keys ("gold", "wood", "iron", "metals", etc.). |
| `static func texture(id: String, surface: StringName = &"light", variant: StringName = &"default") -> Texture2D` | Stable purpose/name ID. Inventory uses the 32px rendition of a resource. |
| `static func bind_button(button: Button, id: String, width := 20, surface: StringName = &"light") -> void` | — |

### `scripts/views/shared/rendering/ui_motion.gd`

- **基类**: `Node` · **职责**: Finite event-driven tweens. No animation polling, input delays or transforms.

| 公开方法签名 | 说明 |
| --- | --- |
| `static func kill_tween(owner: Node, slot: StringName = &"default") -> void` | — |
| `static func restart_tween(owner: Node, slot: StringName = &"default") -> Tween` | — |
| `func configure(root: Control, open_predicate: Callable) -> void` | — |
| `static func display_refresh_rate() -> float` | — |
| `func set_runtime_limit(limit: int) -> void` | The game can temporarily limit rendering without replacing player preferences. |
| `func set_fps_cap(cap: int) -> void` | — |
| `func set_background_silent(silent: bool) -> void` | — |
| `func set_concealed(concealed: bool) -> void` | — |
| `func is_low_power_active() -> bool` | — |
| `func wake(duration := 0.4) -> void` | — |
| `func reveal(control: CanvasItem, duration := 0.13) -> void` | — |
| `func pulse(control: CanvasItem) -> void` | — |
| `static func set_global_motion(value: bool) -> void` | — |
| `static func global_motion_enabled() -> float` | — |
| `func set_enabled(value: bool) -> void` | — |

### `scripts/views/shared/rendering/tween_slots.gd`

- **基类**: `RefCounted` · **职责**: Node-owned tween slots shared with their input and icon components.

| 公开方法签名 | 说明 |
| --- | --- |
| `static func kill_tween(owner: Node, slot: StringName = &"default") -> void` | — |
| `static func restart_tween(owner: Node, slot: StringName = &"default") -> Tween` | — |

### `scripts/views/shared/widgets/typography.gd`

- **基类**: `RefCounted` · **职责**: Shared readable CJK/Latin family; six semantic sizes, real weight variations.

| 公开方法签名 | 说明 |
| --- | --- |
| `static func level_font(prefix := false) -> FontVariation` | — |
| `static func level_tag_size(number_size: int) -> int` | — |
| `static func inline_gap(size: int) -> int` | — |
| `static func field_gap(size: int) -> int` | — |
| `static func level_gap(number_size: int) -> int` | — |
| `static func level_width(value: int, number_size: int) -> float` | — |
| `static func draw_level(canvas: CanvasItem, baseline: Vector2, value: int, number_size: int, ink: Color) -> void` | — |
| `static func has_levels(value: String) -> bool` | — |
| `static func text_width(font: Font, value: String, size: int) -> float` | — |
| `static func text_size(font: Font, value: String, size: int) -> Vector2` | — |
| `static func icon_text_width(font: Font, value: String, size: int, icon: Texture2D) -> float` | — |
| `static func draw_icon_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color, icon: Texture2D) -> void` | — |
| `static func draw_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, size: int, ink: Color) -> float` | — |
| `static func needs_copy_layout(value: String) -> bool` | — |
| `static func native_item_copy(value: String) -> String` | Native item lists accept plain text only. Use typographic spaces for both boundaries. |
| `static func shape_copy(paragraph: TextParagraph, value: String, font: Font, size: int) -> void` | — |
| `static func copy_runs(value: String, font: Font, size: int, surface: StringName = &"light", joins_next := false) -> Array[Array]` | — |
| `static func add_copy_runs(label: RichTextLabel, value: String, surface: StringName = &"light", joins_next := false) -> void` | — |
| `static func set_rich_copy(label: RichTextLabel, value: String) -> void` | — |
| `static func bind_icon_row(row: HBoxContainer) -> void` | Bind a paragraph-wide font and the nearest registered artwork to an icon next to a label. |
| `static func fit_label_icon(icon: TextureRect, label: Label) -> void` | — |
| `static func fit_input_icon(input: Variant) -> void` | — |
| `static func clear_cache() -> void` | — |
| `static func apply(control: Control, role: StringName, size_px := 0) -> void` | — |
| `static func role_for_size(requested: int) -> StringName` | Compatibility for the legacy drawing view: keep every requested size on-grid. |
| `static func draw_centered_caption(canvas: CanvasItem, baseline: Vector2, max_width: float, font: Font, value: String, font_size: int, ink: Color) -> void` | Draw a compact caption without letting a wide item name overlap its neighbors. |
| `static func draw_bounded_text(canvas: CanvasItem, font: Font, baseline: Vector2, value: String, alignment: HorizontalAlignment, max_width: float, font_size: int, ink: Color) -> void` | — |
<!-- GENERATED:END:api_ui_primitives -->
