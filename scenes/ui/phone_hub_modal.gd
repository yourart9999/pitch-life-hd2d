class_name PhoneHubModal
extends Control
## Smart Platform UI Router:
## Automatically launches Diegetic MobilePhoneUI on Mobile (Android APK) Edition
## OR full-screen FM26-style PCWorkstationUI on PC Extended Edition!

signal closed

var _child_ui: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if EditionConfig.is_pc_extended():
		var pc_ui := PCWorkstationUI.new()
		pc_ui.closed.connect(_on_inner_closed)
		_child_ui = pc_ui
	else:
		var mob_ui := MobilePhoneUI.new()
		mob_ui.closed.connect(_on_inner_closed)
		_child_ui = mob_ui
	add_child(_child_ui)


func open_section(page_id: String) -> void:
	if _child_ui is PCWorkstationUI:
		(_child_ui as PCWorkstationUI).open_page(page_id)
	elif _child_ui is MobilePhoneUI:
		(_child_ui as MobilePhoneUI).open_app(page_id)


func _on_inner_closed() -> void:
	closed.emit()
	queue_free()
