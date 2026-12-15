extends Node
## Adaptive platform edition configuration (Mobile APK vs PC Extended).
## Single codebase: Android APK runs streamlined Mobile Edition by default;
## PC runs Extended Edition with deeper tactics, analytics, contracts, and HUD.

enum Edition {
	MOBILE,
	PC_EXTENDED,
}

var current_edition: Edition = Edition.MOBILE
var force_touch_controls: bool = false


func _ready() -> void:
	_detect_default_edition()


func _detect_default_edition() -> void:
	if OS.has_feature("mobile_edition") or OS.has_feature("android") or OS.has_feature("ios"):
		current_edition = Edition.MOBILE
	elif OS.has_feature("pc_edition") or OS.has_feature("pc"):
		# Keep Mobile-first default available, auto-enable PC Extended on PC builds
		current_edition = Edition.PC_EXTENDED
	else:
		current_edition = Edition.MOBILE


func is_mobile_edition() -> bool:
	return current_edition == Edition.MOBILE


func is_pc_extended() -> bool:
	return current_edition == Edition.PC_EXTENDED


func set_edition(edition: Edition) -> void:
	if current_edition == edition:
		return
	current_edition = edition
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").edition_changed.emit(get_edition_name())


func get_edition_name() -> String:
	return "PC Extended" if is_pc_extended() else "Mobile (APK)"


func should_show_touch_controls() -> bool:
	if force_touch_controls:
		return true
	if OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		return true
	return is_mobile_edition()


## Feature flags differentiating Mobile vs PC tactical/club depth while keeping core identical
func has_individual_instructions() -> bool:
	return is_pc_extended()


func has_match_analytics_heatmap() -> bool:
	return is_pc_extended()


func has_advanced_contract_clauses() -> bool:
	return is_pc_extended()


func has_cashflow_forecast() -> bool:
	return is_pc_extended()


func has_multi_scout_compare() -> bool:
	return is_pc_extended()


func has_multi_panel_hud() -> bool:
	return is_pc_extended()


func get_default_match_side_size() -> int:
	# 5v5 on Mobile APK (snappy 60 FPS & clear on phone screen), 7v7 on PC Extended
	return 7 if is_pc_extended() else 5


func get_active_sim_divisions_count() -> int:
	# Mobile uses strict 2-Tier Sim (1 active + 5 statistical), PC hydrates 3 divisions live
	return 3 if is_pc_extended() else 1
