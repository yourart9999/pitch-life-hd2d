class_name PerfOverlay
extends CanvasLayer
## Toggleable lightweight runtime performance monitor (FPS, Frame Time ms, Draw Calls, Static Mem).
## Updates at 4 Hz to avoid adding any overhead; never intercepts input.

var _panel: PanelContainer
var _lbl: Label
var _accum: float = 0.0


func _ready() -> void:
	layer = 60
	_build_ui()
	_sync_visibility()
	if has_node("/root/SettingsManager") and SettingsManager.has_signal("accessibility_changed"):
		SettingsManager.accessibility_changed.connect(_sync_visibility)


func _exit_tree() -> void:
	if has_node("/root/SettingsManager") and SettingsManager.has_signal("accessibility_changed"):
		if SettingsManager.accessibility_changed.is_connected(_sync_visibility):
			SettingsManager.accessibility_changed.disconnect(_sync_visibility)


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 10
	_panel.offset_top = -38
	_panel.offset_right = 330
	_panel.offset_bottom = -8
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.82)
	sb.border_color = Color(0.24, 0.78, 0.56, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	_lbl = Label.new()
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl.add_theme_font_size_override("font_size", 12)
	_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 0.84))
	_lbl.text = "FPS -- | -- ms | DC -- | RAM -- MB"
	_panel.add_child(_lbl)


func _sync_visibility() -> void:
	var show_it: bool = has_node("/root/SettingsManager") and SettingsManager.show_perf_overlay
	visible = show_it
	set_process(show_it)


func _process(delta: float) -> void:
	_accum += delta
	if _accum < 0.25:
		return
	_accum = 0.0
	var fps: int = int(Engine.get_frames_per_second())
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var mem_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	_lbl.text = "FPS %d | %.1fms | DC %d | %.0fMB" % [fps, frame_ms, draw_calls, mem_mb]
