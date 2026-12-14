class_name UIFactory
extends RefCounted
## Reusable Game UI Component Library applying:
## - Semantic Role Color Language (Player=Emerald, Coach=Tactical Blue, Board=Royal Amber)
## - Concentric Corner Radii & Subtle Layered Shadows
## - Smooth Non-blocking Enter/Press Micro-Animations
## - Safe-Area Padding & Large Touch Hit Areas (>= 48-56px on Mobile)

const COL_BG := Color(0.055, 0.075, 0.125, 0.96)
const COL_SURFACE := Color(0.09, 0.125, 0.20, 0.95)
const COL_CARD := Color(0.11, 0.155, 0.245, 0.95)
const COL_BORDER := Color(0.26, 0.34, 0.48, 0.85)
const COL_GOLD := Color(0.96, 0.78, 0.24, 1.0)
const COL_GREEN := Color(0.18, 0.78, 0.46, 1.0)
const COL_BLUE := Color(0.20, 0.58, 0.95, 1.0)
const COL_AMBER := Color(0.92, 0.56, 0.16, 1.0)
const COL_RED := Color(0.88, 0.28, 0.30, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_MUTED := Color(0.68, 0.75, 0.86, 1.0)


static func get_role_accent(role: String) -> Color:
	return RoleSystem.get_role_profile(role)["accent"]


static func make_panel_style(
	bg: Color = COL_CARD,
	border: Color = COL_BORDER,
	radius: int = 12,
	pad: int = 12,
	shadow: bool = true
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_button(text: String, accent: Color = COL_BLUE, min_h: int = 48, font_size: int = 16) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.98, 1.0))

	var normal := make_panel_style(accent.darkened(0.28), accent.lightened(0.18), 10, 10, false)
	var hover := make_panel_style(accent.darkened(0.06), Color(1, 1, 1, 0.9), 10, 10, true)
	var pressed := make_panel_style(accent.darkened(0.45), COL_GOLD, 10, 10, false)
	var disabled := make_panel_style(Color(0.16, 0.18, 0.24, 0.72), Color(0.26, 0.28, 0.34, 0.5), 10, 10, false)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)
	return btn


static func make_label(text: String, font_size: int = 15, col: Color = COL_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", col)
	lb.horizontal_alignment = align
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lb


static func make_role_badge(role: String) -> PanelContainer:
	var prof: Dictionary = RoleSystem.get_role_profile(role)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_panel_style(prof["accent"].darkened(0.35), prof["accent"], 8, 6, false))
	var lbl := make_label("[%s] %s" % [prof["badge"], prof["title"]], 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(lbl)
	return p


static func make_section_header(title: String, subtitle: String, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_panel_style(accent.darkened(0.68), accent, 10, 10, false))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(make_label(title, 17, Color.WHITE))
	if subtitle != "":
		v.add_child(make_label(subtitle, 13, Color(0.86, 0.91, 0.98)))
	return p


static func make_bar(val: float, max_val: float, fill_col: Color, height: int = 14) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = max_val
	pb.value = val
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(76, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.08, 0.14, 0.95)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


static func animate_enter(ctrl: Control) -> void:
	## Subtle, fast enter motion (fade + 12px upward glide, 160ms ease-out).
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.16)


static func apply_safe_area_margin(margin: MarginContainer, extra_pad: int = 10) -> void:
	var left: int = extra_pad
	var right: int = extra_pad
	var top: int = extra_pad
	var bottom: int = extra_pad
	if OS.has_feature("android") or OS.has_feature("ios"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win: Vector2i = DisplayServer.window_get_size()
		if win.x > 0 and win.y > 0 and safe.size.x > 0:
			var sx: float = 1280.0 / float(win.x)
			var sy: float = 720.0 / float(win.y)
			left += int(float(safe.position.x) * sx)
			top += int(float(safe.position.y) * sy)
			right += int(float(maxi(0, win.x - (safe.position.x + safe.size.x))) * sx)
			bottom += int(float(maxi(0, win.y - (safe.position.y + safe.size.y))) * sy)
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_bottom", bottom)
