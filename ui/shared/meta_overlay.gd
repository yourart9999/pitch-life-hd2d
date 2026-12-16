class_name MetaOverlay
extends CanvasLayer
## Meta UI Layer (per Game UI design guide): communicates bodily state, stress,
## power outage, fatigue, or goal excitement via non-intrusive screen-edge overlays.

var _edge_control: _MetaEdgeDrawer
var _flash_color: Color = Color(0, 0, 0, 0)
var _flash_alpha: float = 0.0
var _pulse_time: float = 0.0
var _status_tint: Color = Color(0, 0, 0, 0)
var _status_strength: float = 0.0


func _ready() -> void:
	layer = 12
	_edge_control = _MetaEdgeDrawer.new()
	_edge_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge_control)


func set_vital_state(hunger: int, energy: int, power_outage: bool) -> void:
	if power_outage:
		_status_tint = Color(0.08, 0.14, 0.30)
		_status_strength = 0.32
	elif energy < 22 or hunger < 20:
		_status_tint = Color(0.85, 0.18, 0.16)
		_status_strength = 0.28
	elif energy < 35 or hunger < 32:
		_status_tint = Color(0.88, 0.54, 0.12)
		_status_strength = 0.14
	else:
		_status_strength = 0.0


func set_match_fatigue(stamina_pct: float) -> void:
	if stamina_pct < 20.0:
		_status_tint = Color(0.76, 0.18, 0.18)
		_status_strength = 0.26
	elif stamina_pct < 35.0:
		_status_tint = Color(0.72, 0.42, 0.14)
		_status_strength = 0.12
	else:
		_status_strength = 0.0


func trigger_flash(col: Color, intensity: float = 0.45) -> void:
	_flash_color = col
	_flash_alpha = intensity


func _process(delta: float) -> void:
	_pulse_time += delta * 2.8
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.4)
	if _edge_control:
		var pulse: float = 0.78 + 0.22 * sin(_pulse_time)
		_edge_control.edge_color = Color(_status_tint.r, _status_tint.g, _status_tint.b, _status_strength * pulse)
		_edge_control.flash_color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
		_edge_control.queue_redraw()


class _MetaEdgeDrawer extends Control:
	var edge_color: Color = Color(0, 0, 0, 0)
	var flash_color: Color = Color(0, 0, 0, 0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if edge_color.a > 0.01:
			var t: float = 28.0
			draw_rect(Rect2(0, 0, w, t), edge_color)
			draw_rect(Rect2(0, h - t, w, t), edge_color)
			draw_rect(Rect2(0, t, t, h - t * 2.0), edge_color)
			draw_rect(Rect2(w - t, t, t, h - t * 2.0), edge_color)
		if flash_color.a > 0.01:
			var ft: float = 16.0
			draw_rect(Rect2(0, 0, w, ft), flash_color)
			draw_rect(Rect2(0, h - ft, w, ft), flash_color)
			draw_rect(Rect2(0, ft, ft, h - ft * 2.0), flash_color)
			draw_rect(Rect2(w - ft, ft, ft, h - ft * 2.0), flash_color)
