class_name TouchControlsOverlay
extends CanvasLayer
## Mobile on-screen controls overlay (Left TouchJoystick + Right ergonomic thumb buttons).
## Adapts cleanly between "town" mode (Interact/Sprint) and "match" mode (Pass/Shoot/Sprint/Call Ball).

@export var control_mode: String = "town" # "town" | "match"

const TOUCH_ACTIONS: Array[StringName] = [
	&"action_interact",
	&"action_sprint",
	&"action_pass",
	&"action_shoot",
	&"action_call_ball",
]

var _margin: MarginContainer
var _root: Control
var _joystick: TouchJoystick
var _btn_primary: Button
var _btn_secondary: Button
var _btn_tertiary: Button
var _btn_call: Button
var _interact_hint: String = "โต้ตอบ"


func _ready() -> void:
	layer = 30
	_build_ui()
	_refresh_visibility()
	EventBus.edition_changed.connect(_on_edition_changed)


func _exit_tree() -> void:
	reset_inputs()
	if has_node("/root/EventBus") and EventBus.edition_changed.is_connected(_on_edition_changed):
		EventBus.edition_changed.disconnect(_on_edition_changed)


func _on_edition_changed(_edition_name: String) -> void:
	_refresh_visibility()


func reset_inputs() -> void:
	if is_instance_valid(_joystick):
		_joystick.release_stick()
	for act: StringName in TOUCH_ACTIONS:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _build_ui() -> void:
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIFactory.apply_safe_area_margin(_margin, 8)
	add_child(_margin)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(_root)

	# Left Touch Joystick Zone (generous thumb hit area)
	_joystick = TouchJoystick.new()
	_joystick.anchor_left = 0.0
	_joystick.anchor_top = 1.0
	_joystick.anchor_right = 0.0
	_joystick.anchor_bottom = 1.0
	_joystick.offset_left = 18
	_joystick.offset_top = -228
	_joystick.offset_right = 238
	_joystick.offset_bottom = -8
	_root.add_child(_joystick)

	# Right Ergonomic Action Buttons Cluster
	var right_box := Control.new()
	right_box.anchor_left = 1.0
	right_box.anchor_top = 1.0
	right_box.anchor_right = 1.0
	right_box.anchor_bottom = 1.0
	right_box.offset_left = -272
	right_box.offset_top = -228
	right_box.offset_right = -12
	right_box.offset_bottom = -8
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right_box)

	if control_mode == "match":
		_btn_primary = _make_circle_btn("ส่ง / แย่ง", UIFactory.COL_BLUE, Vector2(18, 118), 88)
		_wire_action(_btn_primary, &"action_pass")
		right_box.add_child(_btn_primary)

		_btn_secondary = _make_circle_btn("ยิง (ชาร์จ)", UIFactory.COL_RED, Vector2(128, 92), 96)
		_wire_action(_btn_secondary, &"action_shoot")
		right_box.add_child(_btn_secondary)

		_btn_tertiary = _make_circle_btn("วิ่งไว", UIFactory.COL_GREEN, Vector2(150, 8), 76)
		_wire_action(_btn_tertiary, &"action_sprint")
		right_box.add_child(_btn_tertiary)

		_btn_call = _make_circle_btn("ขอบอล!", UIFactory.COL_GOLD, Vector2(46, 22), 78)
		_wire_action(_btn_call, &"action_call_ball")
		right_box.add_child(_btn_call)
	else:
		_btn_primary = _make_circle_btn("โต้ตอบ", UIFactory.COL_GOLD, Vector2(126, 98), 96)
		_wire_action(_btn_primary, &"action_interact")
		right_box.add_child(_btn_primary)

		_btn_tertiary = _make_circle_btn("วิ่งไว", UIFactory.COL_BLUE, Vector2(24, 124), 80)
		_wire_action(_btn_tertiary, &"action_sprint")
		right_box.add_child(_btn_tertiary)


func set_interact_label(text: String, highlighted: bool) -> void:
	_interact_hint = text
	if _btn_primary and control_mode == "town":
		_btn_primary.text = text
		_btn_primary.modulate = Color(1.0, 1.0, 1.0, 1.0) if highlighted else Color(0.72, 0.76, 0.84, 0.55)


func _make_circle_btn(label_text: String, col: Color, pos: Vector2, diameter: int) -> Button:
	var b := Button.new()
	b.text = label_text
	b.position = pos
	b.size = Vector2(diameter, diameter)
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color.WHITE)
	var n := UIFactory.make_panel_style(Color(col.r, col.g, col.b, 0.62), Color(1, 1, 1, 0.72), int(diameter / 2.0), 4)
	var p := UIFactory.make_panel_style(Color(col.r, col.g, col.b, 0.95), UIFactory.COL_GOLD, int(diameter / 2.0), 4)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", n)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", n)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _wire_action(btn: Button, action_name: StringName) -> void:
	btn.button_down.connect(func() -> void: Input.action_press(action_name))
	btn.button_up.connect(func() -> void: Input.action_release(action_name))


func _refresh_visibility() -> void:
	var show_touch: bool = EditionConfig.should_show_touch_controls()
	if not show_touch:
		reset_inputs()
	if _margin:
		_margin.visible = show_touch
	elif _root:
		_root.visible = show_touch
