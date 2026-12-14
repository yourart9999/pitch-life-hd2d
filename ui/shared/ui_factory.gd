class_name UIFactory
extends RefCounted
## Cohesive dark-navy & gold HD-2D UI styling helpers designed for crisp readability
## on both Android smartphone screens (large touch targets >= 52px) and PC monitors.

const COL_BG := Color(0.06, 0.08, 0.13, 0.94)
const COL_CARD := Color(0.10, 0.14, 0.22, 0.94)
const COL_BORDER := Color(0.28, 0.36, 0.52, 0.9)
const COL_GOLD := Color(0.96, 0.78, 0.24, 1.0)
const COL_GREEN := Color(0.20, 0.74, 0.44, 1.0)
const COL_BLUE := Color(0.22, 0.54, 0.92, 1.0)
const COL_RED := Color(0.86, 0.26, 0.28, 1.0)
const COL_TEXT := Color(0.95, 0.97, 1.0, 1.0)
const COL_MUTED := Color(0.70, 0.76, 0.86, 1.0)


static func make_panel_style(bg: Color = COL_CARD, border: Color = COL_BORDER, radius: int = 12, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func make_button(text: String, accent: Color = COL_BLUE, min_h: int = 48, font_size: int = 17) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.96, 1.0))

	var normal := make_panel_style(accent.darkened(0.22), accent.lightened(0.15), 10, 10)
	var hover := make_panel_style(accent, Color.WHITE, 10, 10)
	var pressed := make_panel_style(accent.darkened(0.4), COL_GOLD, 10, 10)
	var disabled := make_panel_style(Color(0.18, 0.20, 0.25, 0.75), Color(0.28, 0.30, 0.36, 0.6), 10, 10)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)
	return btn


static func make_label(text: String, font_size: int = 16, col: Color = COL_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", col)
	lb.horizontal_alignment = align
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lb


static func make_bar(val: float, max_val: float, fill_col: Color, height: int = 16) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = max_val
	pb.value = val
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(90, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.10, 0.16, 0.95)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


static func apply_safe_area_margin(margin: MarginContainer, extra_pad: int = 10) -> void:
	## Pads HUD away from Android smartphone punch-hole cameras / rounded corners.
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
