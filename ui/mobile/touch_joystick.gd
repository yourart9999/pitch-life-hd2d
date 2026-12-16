class_name TouchJoystick
extends Control
## Multi-touch ergonomic virtual joystick (Dynamic mode, forgiving thumb slide).
## Tracks its own InputEventScreenTouch index via _input so simultaneous multi-touch
## with MultiTouchActionButton never drops taps or leaves the stick stuck on release.

@export var max_radius: float = 64.0
@export var deadzone: float = 0.16

var _touch_index: int = -1
var _base_center: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _output: Vector2 = Vector2.ZERO
var _is_dragging: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_base_center = size * 0.5
	_knob_pos = _base_center


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not _is_dragging:
		_base_center = size * 0.5
		_knob_pos = _base_center
		queue_redraw()


func _exit_tree() -> void:
	_release_stick()


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pos: Vector2 = make_input_local(e).position
		if e.pressed and _touch_index == -1:
			if Rect2(Vector2.ZERO, size).has_point(local_pos):
				_touch_index = e.index
				_is_dragging = true
				_base_center = local_pos.clamp(Vector2(max_radius, max_radius), size - Vector2(max_radius, max_radius))
				_update_knob(local_pos)
				get_viewport().set_input_as_handled()
		elif not e.pressed and e.index == _touch_index:
			_release_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touch_index != -1:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == _touch_index:
			var local_pos: Vector2 = make_input_local(d).position
			_update_knob(local_pos)
			get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	# Desktop mouse fallback when testing touch UI with mouse
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _touch_index == -1:
				_touch_index = 999
				_is_dragging = true
				_base_center = mb.position.clamp(Vector2(max_radius, max_radius), size - Vector2(max_radius, max_radius))
				_update_knob(mb.position)
				accept_event()
			elif not mb.pressed and _touch_index == 999:
				_release_stick()
				accept_event()
	elif event is InputEventMouseMotion and _touch_index == 999 and _is_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_knob(mm.position)
		accept_event()


func get_output() -> Vector2:
	return _output


func _update_knob(pos: Vector2) -> void:
	var delta: Vector2 = pos - _base_center
	var dist: float = delta.length()
	if dist > max_radius:
		delta = delta.normalized() * max_radius
		dist = max_radius
	_knob_pos = _base_center + delta
	var norm: float = dist / max_radius
	if norm < deadzone:
		_output = Vector2.ZERO
	else:
		_output = delta.normalized() * ((norm - deadzone) / (1.0 - deadzone))
	_sync_input_actions()
	queue_redraw()


func release_stick() -> void:
	_release_stick()


func _release_stick() -> void:
	_touch_index = -1
	_is_dragging = false
	_output = Vector2.ZERO
	_base_center = size * 0.5
	_knob_pos = _base_center
	_sync_input_actions()
	queue_redraw()


func _sync_input_actions() -> void:
	if _output.x < -0.05:
		Input.action_press(&"move_left", clampf(-_output.x, 0.0, 1.0))
	else:
		if Input.is_action_pressed(&"move_left"):
			Input.action_release(&"move_left")

	if _output.x > 0.05:
		Input.action_press(&"move_right", clampf(_output.x, 0.0, 1.0))
	else:
		if Input.is_action_pressed(&"move_right"):
			Input.action_release(&"move_right")

	if _output.y < -0.05:
		Input.action_press(&"move_up", clampf(-_output.y, 0.0, 1.0))
	else:
		if Input.is_action_pressed(&"move_up"):
			Input.action_release(&"move_up")

	if _output.y > 0.05:
		Input.action_press(&"move_down", clampf(_output.y, 0.0, 1.0))
	else:
		if Input.is_action_pressed(&"move_down"):
			Input.action_release(&"move_down")


func _draw() -> void:
	var center: Vector2 = _base_center if _is_dragging else (size * 0.5)
	var knob: Vector2 = _knob_pos if _is_dragging else center
	var base_alpha: float = 0.42 if _is_dragging else 0.24
	draw_circle(center, max_radius, Color(0.10, 0.14, 0.24, base_alpha))
	draw_arc(center, max_radius, 0.0, TAU, 36, Color(0.95, 0.80, 0.30, 0.65 if _is_dragging else 0.35), 3.0)
	draw_circle(knob, 26.0, Color(0.96, 0.82, 0.32, 0.85 if _is_dragging else 0.55))
	draw_arc(knob, 26.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.8), 2.5)
