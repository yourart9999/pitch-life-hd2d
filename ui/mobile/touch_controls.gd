class_name TouchControlsOverlay
extends CanvasLayer
## Mobile on-screen controls overlay (Left TouchJoystick + Right 5-Button EA FC Multi-Touch Cluster).
## Uses canonical Layer 25 (HUD 20 < Touch 25 < Modals 40) and true independent multi-touch
## finger tracking so Joystick (finger 0) + any combination of action buttons (finger 1+) work together!

@export var control_mode: String = "town" # "town" | "match"

const TOUCH_ACTIONS: Array[StringName] = [
	&"action_interact",
	&"action_sprint",
	&"action_pass",
	&"action_shoot",
	&"action_call_ball",
	&"action_tactical_2",
	&"action_team_press",
]

var _margin: MarginContainer
var _root: Control
var _joystick: TouchJoystick
var _btn_primary: MultiTouchActionButton
var _btn_secondary: MultiTouchActionButton
var _btn_tertiary: MultiTouchActionButton
var _btn_call: MultiTouchActionButton
var _btn_tactical2: MultiTouchActionButton
var _interact_hint: String = "โต้ตอบ"


func _ready() -> void:
	layer = 25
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
	for b: MultiTouchActionButton in [_btn_primary, _btn_secondary, _btn_tertiary, _btn_call, _btn_tactical2]:
		if is_instance_valid(b):
			b.release_input()
	for act: StringName in TOUCH_ACTIONS:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _build_ui() -> void:
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIFactory.apply_safe_area_margin(_margin, 8)
	add_child(_margin)

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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

	# Right Ergonomic Multi-Touch Action Cluster (5 EA FC buttons in match mode; zero overlap!)
	var right_box := Control.new()
	right_box.anchor_left = 1.0
	right_box.anchor_top = 1.0
	right_box.anchor_right = 1.0
	right_box.anchor_bottom = 1.0
	right_box.offset_left = -336
	right_box.offset_top = -246
	right_box.offset_right = -10
	right_box.offset_bottom = -8
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right_box)

	if control_mode == "match":
		# Bottom-center-right core: Shoot / Call Shoot / Slide Tackle (94px)
		_btn_secondary = _make_action_btn("ยิง (ชาร์จ)", UIFactory.COL_RED, Vector2(218, 134), 94, &"action_shoot")
		right_box.add_child(_btn_secondary)

		# Left of core: Pass+Through / Call Ground / Standing Tackle (86px)
		_btn_primary = _make_action_btn("ส่ง / แทง", UIFactory.COL_BLUE, Vector2(114, 146), 86, &"action_pass")
		right_box.add_child(_btn_primary)

		# Upper-left arc: Lob-Cross / Call Through / Call Friend Press 4s (78px)
		_btn_call = _make_action_btn("ขอบอล!", UIFactory.COL_GOLD, Vector2(106, 52), 78, &"action_call_ball")
		right_box.add_child(_btn_call)

		# Far-left lower-mid arc: Skill Move / Call Lob / Call GK Rush (74px)
		_btn_tactical2 = _make_action_btn("สกิล / โกล์", Color(0.20, 0.78, 0.85), Vector2(18, 120), 74, &"action_tactical_2")
		right_box.add_child(_btn_tactical2)

		# Top-right arc: Sprint / Knock-on (78px)
		_btn_tertiary = _make_action_btn("วิ่งไว", UIFactory.COL_GREEN, Vector2(226, 36), 78, &"action_sprint")
		right_box.add_child(_btn_tertiary)
	else:
		_btn_primary = _make_action_btn("โต้ตอบ", UIFactory.COL_GOLD, Vector2(204, 112), 98, &"action_interact")
		right_box.add_child(_btn_primary)

		_btn_tertiary = _make_action_btn("วิ่งไว", UIFactory.COL_BLUE, Vector2(96, 138), 84, &"action_sprint")
		right_box.add_child(_btn_tertiary)


func set_interact_label(text: String, highlighted: bool) -> void:
	_interact_hint = text
	if is_instance_valid(_btn_primary) and control_mode == "town":
		_btn_primary.set_label(text, highlighted)


func set_match_context_labels(
	primary_txt: String,
	secondary_txt: String,
	call_txt: String,
	tactical2_txt: String = ""
) -> void:
	if control_mode != "match":
		return
	if is_instance_valid(_btn_primary):
		_btn_primary.set_label(primary_txt, true)
	if is_instance_valid(_btn_secondary):
		_btn_secondary.set_label(secondary_txt, true)
	if is_instance_valid(_btn_call):
		_btn_call.set_label(call_txt, true)
	if is_instance_valid(_btn_tactical2) and tactical2_txt != "":
		_btn_tactical2.set_label(tactical2_txt, true)


func set_primary_cooldown(ratio: float) -> void:
	if is_instance_valid(_btn_primary):
		_btn_primary.set_cooldown_ratio(ratio)


func set_tactical2_cooldown(ratio: float) -> void:
	if is_instance_valid(_btn_tactical2):
		_btn_tactical2.set_cooldown_ratio(ratio)


func get_joystick() -> TouchJoystick:
	return _joystick


func get_primary_button() -> MultiTouchActionButton:
	return _btn_primary


func get_secondary_button() -> MultiTouchActionButton:
	return _btn_secondary


func get_call_button() -> MultiTouchActionButton:
	return _btn_call


func get_tactical2_button() -> MultiTouchActionButton:
	return _btn_tactical2


func _make_action_btn(label_text: String, col: Color, pos: Vector2, diameter: int, action_name: StringName) -> MultiTouchActionButton:
	var b := MultiTouchActionButton.new()
	b.label_text = label_text
	b.accent_color = col
	b.action_name = action_name
	b.position = pos
	b.size = Vector2(diameter, diameter)
	b.custom_minimum_size = Vector2(diameter, diameter)
	return b


func _refresh_visibility() -> void:
	var show_touch: bool = EditionConfig.should_show_touch_controls()
	if not show_touch:
		reset_inputs()
	if _margin:
		_margin.visible = show_touch
	elif _root:
		_root.visible = show_touch
