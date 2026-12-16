class_name MobilePhoneUI
extends Control
## Thin backward-compatible facade delegating to unified responsive CareerHubUI.

signal closed

var _hub: CareerHubUI


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hub = CareerHubUI.new()
	_hub.closed.connect(_on_hub_closed)
	add_child(_hub)


func open_app(app_id: String = "") -> void:
	if is_instance_valid(_hub):
		_hub.open_tab(app_id)


func _on_hub_closed() -> void:
	closed.emit()
	queue_free()
