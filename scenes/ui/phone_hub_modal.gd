class_name PhoneHubModal
extends Control
## Unified FC 26 Career Hub Modal Launcher.
## Instantiates CareerHubUI full-viewport responsive overlay for both Mobile and PC.

signal closed

var _hub: CareerHubUI


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hub = CareerHubUI.new()
	_hub.closed.connect(_on_inner_closed)
	add_child(_hub)


func open_section(page_id: String = "") -> void:
	if is_instance_valid(_hub):
		_hub.open_tab(page_id)


func _on_inner_closed() -> void:
	closed.emit()
	queue_free()
