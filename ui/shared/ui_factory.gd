class_name UIFactory
extends RefCounted
## FC 26 x Pitch Life HD-2D Reusable Responsive UI Component Factory.
## Preserves 100% backward compatibility with all existing callers while fixing:
## - Single-line inline label collapse (wrap = false default + make_body_label)
## - Button overflow & touch accessibility (min_h >= 48, clip_text + OVERRUN_TRIM_ELLIPSIS)
## - Uniform expand-mode Android safe-area inset computation (pre- and post-add_child safe)

# Backward-compatible + FC 26 Palette Aliases (single source of truth via UITokens)
const COL_BG := UITokens.BG_OBSIDIAN
const COL_SURFACE := UITokens.BG_SURFACE
const COL_CARD := UITokens.BG_CARD
const COL_PANEL := UITokens.BG_CARD
const COL_ELEVATED := UITokens.BG_ELEVATED
const COL_BORDER := UITokens.BORDER_SUBTLE
const COL_GOLD := UITokens.COL_GOLD
const COL_GREEN := UITokens.COL_SUCCESS
const COL_BLUE := UITokens.COL_INFO
const COL_ACCENT := UITokens.COL_INFO
const COL_AMBER := UITokens.COL_WARNING
const COL_RED := UITokens.COL_DANGER
const COL_TEXT := UITokens.TEXT_PRIMARY
const COL_MUTED := UITokens.TEXT_MUTED

const DESIGN_BASE_VIEWPORT := Vector2(1280.0, 720.0)
static var text_scale: float = 1.0


static func scaled_font(base_px: int) -> int:
	return clampi(int(round(float(base_px) * text_scale)), 11, 36)


static func get_role_accent(role: String) -> Color:
	return UITokens.role_theme(role)["accent"] as Color


static func make_panel_style(
	bg: Color = COL_CARD,
	border: Color = COL_BORDER,
	radius: int = 12,
	pad: int = 12,
	shadow: bool = true,
	border_width: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(0, border_width))
	sb.set_corner_radius_all(maxi(0, radius))
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_card(
	bg: Color = COL_PANEL,
	border: Color = COL_BORDER,
	pad: int = 12,
	radius: int = 12
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", make_panel_style(bg, border, radius, pad, true, 1))
	return panel


static func make_accent_card(accent: Color, pad: int = 12) -> PanelContainer:
	## FC 26 dark card with a crisp 4px left role-accent strip rendered purely via StyleBoxFlat
	## (zero internal decorative child nodes so callers can safely add_child their own layout).
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITokens.BG_CARD.lerp(accent, 0.08)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.88)
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(UITokens.RADIUS_MD)
	sb.content_margin_left = pad + 4
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", sb)
	return panel


static func _make_button_style(
	bg: Color,
	border: Color,
	border_w: int = 1,
	shadow: bool = false
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func make_button(
	text: String,
	accent: Color = COL_ACCENT,
	min_h: int = 48,
	font_size: int = 15,
	icon_key: String = ""
) -> Button:
	var btn := Button.new()
	var enforced_h: int = maxi(min_h, UITokens.TOUCH_MIN_H)
	btn.text = text
	btn.custom_minimum_size = Vector2(0, enforced_h)
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", scaled_font(font_size))
	btn.add_theme_color_override("font_color", UITokens.TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.96, 0.98, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.60, 0.70, 0.85))

	var normal := _make_button_style(accent.darkened(0.30), accent.lightened(0.24), 1, false)
	var hover := _make_button_style(accent.darkened(0.14), accent.lightened(0.45), 2, true)
	var pressed := _make_button_style(accent.darkened(0.46), UITokens.COL_GOLD, 2, false)
	var disabled := _make_button_style(
		Color(0.14, 0.17, 0.24, 0.76),
		Color(0.26, 0.30, 0.38, 0.55),
		1,
		false
	)
	var focus := _make_button_style(accent.darkened(0.14), UITokens.COL_GOLD, 2, true)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)

	if icon_key != "":
		btn.icon = UITokens.get_icon(icon_key)
		btn.expand_icon = false
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.add_theme_constant_override("h_separation", 8)
		btn.add_theme_constant_override("icon_max_width", 24)

	return btn


static func make_label(
	text: String,
	font_size: int = 15,
	col: Color = COL_TEXT,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	wrap: bool = false
) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", scaled_font(font_size))
	lb.add_theme_color_override("font_color", col)
	lb.horizontal_alignment = align
	if wrap:
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	return lb


static func make_body_label(
	text: String,
	font_size: int = 14,
	col: Color = COL_MUTED,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	return make_label(text, font_size, col, align, true)


static func make_icon_rect(icon_key: String, size: int = 16) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = UITokens.get_icon(icon_key)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size, size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func make_portrait_rect(sprite_key: String, size: int = 48) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = UITokens.get_character_portrait(sprite_key)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size, size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func make_pill_badge(text: String, accent: Color, icon_key: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, 0.22)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(h)

	if icon_key != "":
		h.add_child(make_icon_rect(icon_key, 14))

	var lbl := make_label(text, UITokens.FONT_CAPTION, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER, false)
	h.add_child(lbl)
	return p


static func make_role_badge(role: String) -> PanelContainer:
	var theme: Dictionary = UITokens.role_theme(role)
	var accent: Color = theme["accent"] as Color
	var dark: Color = theme["accent_dark"] as Color

	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = dark
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(UITokens.RADIUS_SM)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(h)

	h.add_child(make_icon_rect(str(theme["icon_key"]), 16))
	var lbl := make_label(
		"%s • %s" % [str(theme["badge"]), str(theme["title"])],
		UITokens.FONT_CAPTION,
		Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER,
		false
	)
	h.add_child(lbl)
	return p


static func make_kpi_tile(
	label_text: String,
	value_text: String,
	accent: Color,
	sub_text: String = "",
	icon_key: String = ""
) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var sb := StyleBoxFlat.new()
	sb.bg_color = UITokens.BG_CARD.lerp(accent, 0.06)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	sb.border_width_top = 3
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 2.0)
	p.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	v.add_child(hdr)

	if icon_key != "":
		hdr.add_child(make_icon_rect(icon_key, 16))

	var title_lbl := make_label(label_text, UITokens.FONT_CAPTION, UITokens.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_lbl.name = "TitleLabel"
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_lbl)

	var val_lbl := make_label(value_text, 20, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false)
	val_lbl.name = "ValueLabel"
	val_lbl.clip_text = true
	val_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(val_lbl)

	if sub_text != "":
		var sub_lbl := make_label(sub_text, UITokens.FONT_CAPTION, accent.lightened(0.24), HORIZONTAL_ALIGNMENT_LEFT, false)
		sub_lbl.name = "SubLabel"
		sub_lbl.clip_text = true
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(sub_lbl)

	return p


static func make_club_crest(
	primary: Color,
	secondary: Color,
	size: int = 34,
	label_initials: String = ""
) -> Control:
	var crest := _ClubCrestControl.new()
	crest.primary_color = primary
	crest.secondary_color = secondary
	var s: int = maxi(16, size)
	crest.custom_minimum_size = Vector2(s, s)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var trimmed: String = label_initials.strip_edges().left(3).to_upper()
	if trimmed != "":
		var lbl := make_label(trimmed, maxi(9, int(round(float(s) * 0.34))), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
		lbl.name = "InitialsLabel"
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.11, 0.95))
		lbl.add_theme_constant_override("outline_size", 2)
		crest.add_child(lbl)

	return crest


static func make_section_header(
	title: String,
	subtitle: String = "",
	accent: Color = COL_ACCENT,
	icon_key: String = ""
) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITokens.BG_SURFACE.lerp(accent, 0.14)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)

	if icon_key != "":
		var ic := make_icon_rect(icon_key, 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	row.add_child(v)

	v.add_child(make_label(title, 17, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, true))
	if subtitle != "":
		v.add_child(make_body_label(subtitle, 13, UITokens.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	return p


static func make_progress_bar(
	value: float,
	max_val: float,
	fill_col: Color,
	height: int = 10
) -> ProgressBar:
	var pb := ProgressBar.new()
	var safe_max: float = maxf(0.001, max_val)
	var safe_h: int = maxi(4, height)
	pb.min_value = 0.0
	pb.max_value = safe_max
	pb.value = clampf(value, 0.0, safe_max)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(72, safe_h)

	var radius: int = maxi(3, mini(6, int(safe_h / 2.0)))
	var bg := StyleBoxFlat.new()
	bg.bg_color = UITokens.BG_OBSIDIAN
	bg.border_color = UITokens.BORDER_SUBTLE
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(radius)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(radius)

	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


static func make_bar(
	val: float,
	max_val: float,
	fill_col: Color,
	height: int = 14
) -> ProgressBar:
	## Backward-compatible alias for make_progress_bar().
	return make_progress_bar(val, max_val, fill_col, height)


static func animate_enter(ctrl: Control, duration: float = 0.18) -> void:
	## Smooth, layout-safe alpha enter fade (never mutates container-managed position).
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ctrl, "modulate:a", 1.0, maxf(0.01, duration))


static func compute_expand_viewport_size(
	win_size: Vector2i,
	base_size: Vector2 = DESIGN_BASE_VIEWPORT
) -> Vector2:
	if win_size.x <= 0 or win_size.y <= 0 or base_size.x <= 0.0 or base_size.y <= 0.0:
		return base_size
	var uniform_scale: float = minf(float(win_size.x) / base_size.x, float(win_size.y) / base_size.y)
	if uniform_scale <= 0.0:
		return base_size
	return Vector2(float(win_size.x) / uniform_scale, float(win_size.y) / uniform_scale)


static func compute_safe_area_insets(
	win_size: Vector2i,
	safe_area: Rect2i,
	viewport_size: Vector2 = Vector2.ZERO,
	extra_pad: int = 12
) -> Dictionary:
	var pad: int = maxi(0, extra_pad)
	var left: int = pad
	var right: int = pad
	var top: int = pad
	var bottom: int = pad

	if win_size.x > 0 and win_size.y > 0 and safe_area.size.x > 0 and safe_area.size.y > 0:
		var vp: Vector2 = viewport_size
		if vp.x <= 0.0 or vp.y <= 0.0:
			vp = compute_expand_viewport_size(win_size)
		var sx: float = vp.x / float(win_size.x)
		var sy: float = vp.y / float(win_size.y)
		var raw_left: int = maxi(0, safe_area.position.x)
		var raw_top: int = maxi(0, safe_area.position.y)
		var raw_right: int = maxi(0, win_size.x - (safe_area.position.x + safe_area.size.x))
		var raw_bottom: int = maxi(0, win_size.y - (safe_area.position.y + safe_area.size.y))
		left += int(ceili(maxf(0.0, float(raw_left) * sx - 0.0001)))
		top += int(ceili(maxf(0.0, float(raw_top) * sy - 0.0001)))
		right += int(ceili(maxf(0.0, float(raw_right) * sx - 0.0001)))
		bottom += int(ceili(maxf(0.0, float(raw_bottom) * sy - 0.0001)))

	return {
		"left": left,
		"right": right,
		"top": top,
		"bottom": bottom,
	}


static func get_runtime_safe_area_insets(
	extra_pad: int = 12,
	ctrl: Control = null
) -> Dictionary:
	var pad: int = maxi(0, extra_pad)
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return {"left": pad, "right": pad, "top": pad, "bottom": pad}

	var safe_area: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp_size := Vector2.ZERO
	if ctrl != null and is_instance_valid(ctrl) and ctrl.is_inside_tree():
		vp_size = ctrl.get_viewport_rect().size
	elif Engine.get_main_loop() is SceneTree:
		var tree := Engine.get_main_loop() as SceneTree
		if tree.root != null:
			vp_size = tree.root.get_visible_rect().size

	return compute_safe_area_insets(win_size, safe_area, vp_size, pad)


static func apply_safe_area_margin(margin: MarginContainer, extra_pad: int = 12) -> void:
	if not is_instance_valid(margin):
		return
	var insets: Dictionary = get_runtime_safe_area_insets(extra_pad, margin)
	margin.add_theme_constant_override("margin_left", int(insets["left"]))
	margin.add_theme_constant_override("margin_right", int(insets["right"]))
	margin.add_theme_constant_override("margin_top", int(insets["top"]))
	margin.add_theme_constant_override("margin_bottom", int(insets["bottom"]))


class _ClubCrestControl extends Control:
	var primary_color: Color = UITokens.COL_INFO
	var secondary_color: Color = UITokens.COL_GOLD

	func _draw() -> void:
		var w: float = maxf(size.x, custom_minimum_size.x)
		var h: float = maxf(size.y, custom_minimum_size.y)
		var pad: float = 2.0
		var x0: float = pad
		var x1: float = w - pad
		var cx: float = w * 0.5
		var y_top: float = pad
		var y_shoulder: float = h * 0.22
		var y_mid: float = h * 0.62
		var y_bot: float = h - pad

		var shield := PackedVector2Array([
			Vector2(x0 + (x1 - x0) * 0.14, y_top),
			Vector2(x1 - (x1 - x0) * 0.14, y_top),
			Vector2(x1, y_shoulder),
			Vector2(x1 - (x1 - x0) * 0.06, y_mid),
			Vector2(cx, y_bot),
			Vector2(x0 + (x1 - x0) * 0.06, y_mid),
			Vector2(x0, y_shoulder),
		])
		draw_colored_polygon(shield, primary_color)

		# Crisp inner vertical center stripe in club secondary color
		var stripe_half: float = (x1 - x0) * 0.16
		var stripe := PackedVector2Array([
			Vector2(cx - stripe_half, y_top + 1.0),
			Vector2(cx + stripe_half, y_top + 1.0),
			Vector2(cx + stripe_half, y_mid + (y_bot - y_mid) * 0.45),
			Vector2(cx, y_bot - 1.5),
			Vector2(cx - stripe_half, y_mid + (y_bot - y_mid) * 0.45),
		])
		draw_colored_polygon(stripe, secondary_color)

		# Subtle dark gloss bottom half for depth
		var shade := PackedVector2Array([
			Vector2(x0 + (x1 - x0) * 0.06, y_mid),
			Vector2(x1 - (x1 - x0) * 0.06, y_mid),
			Vector2(cx, y_bot),
		])
		draw_colored_polygon(shade, Color(0.0, 0.0, 0.0, 0.18))

		# Outer crisp outline
		var outline := PackedVector2Array()
		outline.append_array(shield)
		outline.append(shield[0])
		draw_polyline(outline, Color(0.95, 0.97, 1.0, 0.90), 2.0, true)
