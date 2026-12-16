class_name MultiTouchActionButton
extends Control
## True multi-touch circular action button for Android/iOS + mouse fallback for PC.
## Tracks its own InputEventScreenTouch index independently from TouchJoystick so
## holding the joystick with thumb #0 and pressing Pass/Shoot/Call/Interact with
## thumb #1 works 100% simultaneously (standard Godot Button only sees finger #0).

signal button_pressed
signal button_released

@export var action_name: StringName = &""
@export var accent_color: Color = Color(0.20, 0.56, 0.96)
@export var label_text: String = "ปุ่ม"

var _touch_index: int = -1
var _is_pressed: bool = false
var _highlighted: bool = true
var _cooldown_ratio: float = 0.0 # 0.0 = ready, 1.0 = full cooldown
var _lbl: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_lbl = Label.new()
	_lbl.text = label_text
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lbl.offset_left = 6
	_lbl.offset_right = -6
	_lbl.add_theme_font_size_override("font_size", UIFactory.scaled_font(14))
	_lbl.add_theme_color_override("font_color", Color.WHITE)
	_lbl.add_theme_constant_override("outline_size", 4)
	_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12, 0.9))
	add_child(_lbl)
	queue_redraw()


func _exit_tree() -> void:
	release_input()


func set_label(txt: String, highlighted: bool = true) -> void:
	label_text = txt
	_highlighted = highlighted
	if is_instance_valid(_lbl):
		_lbl.text = txt
	modulate = Color(1.0, 1.0, 1.0, 1.0) if highlighted else Color(0.74, 0.78, 0.86, 0.58)
	queue_redraw()


func set_accent(col: Color) -> void:
	if accent_color != col:
		accent_color = col
		queue_redraw()


func set_cooldown_ratio(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if not is_equal_approx(_cooldown_ratio, clamped):
		_cooldown_ratio = clamped
		queue_redraw()


func is_button_pressed() -> bool:
	return _is_pressed


func _press(idx: int) -> void:
	if _is_pressed:
		return
	_touch_index = idx
	_is_pressed = true
	if action_name != &"":
		Input.action_press(action_name)
	button_pressed.emit()
	queue_redraw()


func release_input() -> void:
	var was_pressed: bool = _is_pressed
	_touch_index = -1
	_is_pressed = false
	if was_pressed:
		if action_name != &"" and Input.is_action_pressed(action_name):
			Input.action_release(action_name)
		button_released.emit()
		queue_redraw()


func _point_inside_circle(local_pos: Vector2) -> bool:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.54 # Slight forgiving touch padding
	return local_pos.distance_squared_to(c) <= r * r


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	# Handle independent multi-touch fingers anywhere on screen (essential for finger index >= 1!)
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pos: Vector2 = make_input_local(e).position
		if e.pressed:
			if _touch_index == -1 and _point_inside_circle(local_pos):
				_press(e.index)
				get_viewport().set_input_as_handled()
		else:
			if e.index == _touch_index:
				release_input()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touch_index != -1:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == _touch_index:
			# Allow generous slide radius (1.8x) while holding charge/sprint before cancelling
			var local_pos: Vector2 = make_input_local(d).position
			var c: Vector2 = size * 0.5
			var max_r: float = minf(size.x, size.y) * 1.1
			if local_pos.distance_squared_to(c) > max_r * max_r:
				release_input()


func _gui_input(event: InputEvent) -> void:
	# Mouse fallback for PC testing (ignore emulated mouse events if touch is active)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _touch_index == -1:
				if _point_inside_circle(mb.position):
					_press(999)
					accept_event()
			elif not mb.pressed and _touch_index == 999:
				release_input()
				accept_event()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.48
	if r <= 2.0:
		return
	var fill_a: float = 0.92 if _is_pressed else 0.64
	var fill_col := Color(accent_color.r, accent_color.g, accent_color.b, fill_a)
	var border_col: Color = UITokens.COL_GOLD if _is_pressed else Color(1.0, 1.0, 1.0, 0.78)

	# Outer soft drop ring
	draw_circle(c + Vector2(0, 2), r + 1.5, Color(0.02, 0.04, 0.08, 0.42))
	draw_circle(c, r, fill_col)
	if _is_pressed:
		draw_circle(c, r * 0.82, Color(1.0, 1.0, 1.0, 0.16))

	# Cooldown dark radial sector overlay
	if _cooldown_ratio > 0.01:
		var start_a: float = -PI * 0.5
		var end_a: float = start_a + TAU * _cooldown_ratio
		var pts := PackedVector2Array([c])
		var segs: int = maxi(6, int(ceil(24.0 * _cooldown_ratio)))
		for i in range(segs + 1):
			var a: float = lerpf(start_a, end_a, float(i) / float(segs))
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 2.0))
		draw_colored_polygon(pts, Color(0.03, 0.05, 0.09, 0.62))

	draw_arc(c, r, 0.0, TAU, 36, border_col, 3.0 if _is_pressed else 2.2)
