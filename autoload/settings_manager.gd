extends Node
## Manages graphics presets (High/Med/Low with Blob Shadow fallback for Android),
## audio volume, and gameplay options persisted to user://settings.cfg.

enum GraphicsQuality {
	LOW = 0,     # Blob shadows, no glow, lightweight for budget Android phones
	MEDIUM = 1,  # Real directional shadow (1024px) + soft glow (default APK)
	HIGH = 2,    # Crisp 2048px shadows + full glow + crowd & particles (PC / flagship)
}

const SETTINGS_PATH: String = "user://settings.cfg"

var graphics_quality: int = GraphicsQuality.MEDIUM
var master_volume: float = 0.85
var bgm_volume: float = 0.65
var sfx_volume: float = 0.9
var match_duration_seconds: float = 90.0 # Snappy 90-second full match (45s/half) for demo


func _ready() -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		graphics_quality = GraphicsQuality.MEDIUM
	else:
		graphics_quality = GraphicsQuality.HIGH
	load_settings()


func set_graphics_quality(level: int) -> void:
	graphics_quality = clampi(level, GraphicsQuality.LOW, GraphicsQuality.HIGH)
	save_settings()
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").graphics_changed.emit(graphics_quality)


func get_graphics_name() -> String:
	match graphics_quality:
		GraphicsQuality.LOW:
			return "ต่ำ (Blob Shadow — ลื่นสุด)"
		GraphicsQuality.MEDIUM:
			return "กลาง (HD-2D มือถือ)"
		_:
			return "สูง (HD-2D เต็มระบบ)"


func use_blob_shadows() -> bool:
	return graphics_quality == GraphicsQuality.LOW


func use_glow() -> bool:
	return graphics_quality >= GraphicsQuality.MEDIUM


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", graphics_quality)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "bgm", bgm_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("gameplay", "match_duration", match_duration_seconds)
	if has_node("/root/EditionConfig"):
		var ec: Node = get_node("/root/EditionConfig")
		cfg.set_value("edition", "mode", ec.current_edition)
		cfg.set_value("edition", "force_touch", ec.force_touch_controls)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	graphics_quality = int(cfg.get_value("graphics", "quality", graphics_quality))
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	bgm_volume = float(cfg.get_value("audio", "bgm", bgm_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
	match_duration_seconds = float(cfg.get_value("gameplay", "match_duration", match_duration_seconds))
	if has_node("/root/EditionConfig"):
		var ec: Node = get_node("/root/EditionConfig")
		ec.force_touch_controls = bool(cfg.get_value("edition", "force_touch", false))
		var saved_mode: int = int(cfg.get_value("edition", "mode", ec.current_edition))
		ec.current_edition = saved_mode as EditionConfig.Edition
