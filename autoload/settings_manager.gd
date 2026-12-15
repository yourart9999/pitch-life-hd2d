extends Node
## Settings persisted to user://settings.cfg:
## - Graphics presets (High/Med/Low with Blob Shadow fallback for Android)
## - Granular 7-channel audio mixer (volume + mute per channel, presets)
## - Gameplay options

signal audio_settings_changed

enum GraphicsQuality {
	LOW = 0,     # Blob shadows, no glow, lightweight for budget Android phones
	MEDIUM = 1,  # Real directional shadow (1024px) + soft glow (default APK)
	HIGH = 2,    # Crisp 2048px shadows + full glow + crowd & particles (PC / flagship)
}

const SETTINGS_PATH: String = "user://settings.cfg"

## 7 audio channels. Each maps to a real Godot AudioServer bus.
## "desc" explains in Thai exactly WHICH sounds the slider controls.
const AUDIO_CHANNELS: Array[Dictionary] = [
	{
		"key": "master", "bus": "Master", "title": "เสียงรวมทั้งหมด", "icon_key": "audio",
		"desc": "คุมเสียงทุกอย่างในเกมพร้อมกัน (ลดตัวนี้ = ทุกเสียงเบาลงเท่ากัน)",
		"default_vol": 0.85, "preview_key": "sfx_whistle",
	},
	{
		"key": "menu_music", "bus": "MenuMusic", "title": "เพลงเมนู & ในเมือง", "icon_key": "home",
		"desc": "เพลงหน้าแรก หน้าเลือกอาชีพ และเพลงประกอบตอนเดินในเมือง",
		"default_vol": 0.60, "preview_key": "bgm_town",
	},
	{
		"key": "match_music", "bus": "MatchMusic", "title": "เพลงระหว่างแข่ง", "icon_key": "stadium",
		"desc": "เพลงประกอบที่เล่นในสนามตอนแข่งขันฟุตบอล",
		"default_vol": 0.55, "preview_key": "bgm_match",
	},
	{
		"key": "ambience", "bus": "Ambience", "title": "บรรยากาศ & กองเชียร์", "icon_key": "team",
		"desc": "เสียงแฟนบอลในสนาม เสียงเมือง ลม นก และเสียงพื้นหลังรอบตัว",
		"default_vol": 0.70, "preview_key": "amb_stadium",
	},
	{
		"key": "match_sfx", "bus": "MatchSFX", "title": "เสียงในสนามแข่ง", "icon_key": "ball",
		"desc": "เสียงเตะบอล นกหวีดกรรมการ เสียงประตู และเสียงเชียร์ตอนยิงเข้า",
		"default_vol": 0.90, "preview_key": "sfx_kick",
	},
	{
		"key": "life_sfx", "bus": "LifeSFX", "title": "เสียงชีวิตประจำวัน", "icon_key": "sleep",
		"desc": "เสียงนอน อาบน้ำ จ่ายบิล รับเงิน ให้ของขวัญ และเหตุการณ์ในเมือง",
		"default_vol": 0.85, "preview_key": "sfx_coins",
	},
	{
		"key": "ui_sfx", "bus": "UISFX", "title": "เสียงปุ่ม & แจ้งเตือน", "icon_key": "settings",
		"desc": "เสียงกดปุ่ม เปลี่ยนแท็บ และเสียงแจ้งเตือนบนหน้าจอ",
		"default_vol": 0.75, "preview_key": "sfx_notify",
	},
]

const AUDIO_PRESETS: Array[Dictionary] = [
	{"id": "default", "title": "สมดุล (ค่าเริ่มต้น)", "values": {}},
	{"id": "stadium", "title": "เน้นบรรยากาศสนาม", "values": {"menu_music": 0.35, "match_music": 0.30, "ambience": 1.0, "match_sfx": 1.0}},
	{"id": "night", "title": "เล่นกลางคืน (เบา)", "values": {"master": 0.40, "ambience": 0.40, "ui_sfx": 0.45}},
	{"id": "no_music", "title": "ปิดเพลงทั้งหมด", "values": {"menu_music": 0.0, "match_music": 0.0}},
]

var graphics_quality: int = GraphicsQuality.MEDIUM
var channel_volumes: Dictionary = {}
var channel_mutes: Dictionary = {}
var match_duration_seconds: float = 90.0 # Snappy 90-second full match (45s/half) for demo

# Legacy fields kept in sync for older code paths/tests.
var master_volume: float = 0.85
var bgm_volume: float = 0.6
var sfx_volume: float = 0.9


func _ready() -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		graphics_quality = GraphicsQuality.MEDIUM
	else:
		graphics_quality = GraphicsQuality.HIGH
	_reset_channel_dicts()
	load_settings()


func _reset_channel_dicts() -> void:
	for ch: Dictionary in AUDIO_CHANNELS:
		channel_volumes[str(ch["key"])] = float(ch["default_vol"])
		channel_mutes[str(ch["key"])] = false
	_sync_legacy()


func _sync_legacy() -> void:
	master_volume = float(channel_volumes.get("master", 0.85))
	bgm_volume = float(channel_volumes.get("menu_music", 0.6))
	sfx_volume = float(channel_volumes.get("match_sfx", 0.9))


static func get_channel_meta(channel: String) -> Dictionary:
	for ch: Dictionary in AUDIO_CHANNELS:
		if str(ch["key"]) == channel:
			return ch
	return {}


func get_channel_volume(channel: String) -> float:
	return float(channel_volumes.get(channel, 0.8))


func set_channel_volume(channel: String, value: float, persist: bool = true) -> void:
	if not channel_volumes.has(channel):
		return
	channel_volumes[channel] = clampf(value, 0.0, 1.0)
	_after_audio_change(persist)


func is_channel_muted(channel: String) -> bool:
	return bool(channel_mutes.get(channel, false))


func set_channel_muted(channel: String, muted: bool, persist: bool = true) -> void:
	if not channel_mutes.has(channel):
		return
	channel_mutes[channel] = muted
	_after_audio_change(persist)


func apply_audio_preset(preset_id: String) -> void:
	_reset_channel_dicts()
	for p: Dictionary in AUDIO_PRESETS:
		if str(p["id"]) == preset_id:
			var vals: Dictionary = p["values"]
			for k: String in vals.keys():
				channel_volumes[k] = float(vals[k])
	_after_audio_change(true)


func reset_audio_defaults() -> void:
	apply_audio_preset("default")


func _after_audio_change(persist: bool) -> void:
	_sync_legacy()
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").apply_audio_settings()
	audio_settings_changed.emit()
	if persist:
		save_settings()


func set_graphics_quality(level: int) -> void:
	graphics_quality = clampi(level, GraphicsQuality.LOW, GraphicsQuality.HIGH)
	save_settings()
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").graphics_changed.emit(graphics_quality)


func get_graphics_name() -> String:
	match graphics_quality:
		GraphicsQuality.LOW:
			return "ต่ำ (ลื่นสุด)"
		GraphicsQuality.MEDIUM:
			return "กลาง (แนะนำมือถือ)"
		_:
			return "สูง (สวยสุด)"


func use_blob_shadows() -> bool:
	return graphics_quality == GraphicsQuality.LOW


func use_glow() -> bool:
	return graphics_quality >= GraphicsQuality.MEDIUM


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", graphics_quality)
	for k: String in channel_volumes.keys():
		cfg.set_value("audio_volume", k, channel_volumes[k])
		cfg.set_value("audio_mute", k, channel_mutes.get(k, false))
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
	if cfg.has_section("audio_volume"):
		for k: String in channel_volumes.keys():
			channel_volumes[k] = clampf(float(cfg.get_value("audio_volume", k, channel_volumes[k])), 0.0, 1.0)
			channel_mutes[k] = bool(cfg.get_value("audio_mute", k, false))
	else:
		# v1 settings migration (master / bgm / sfx only)
		channel_volumes["master"] = float(cfg.get_value("audio", "master", channel_volumes["master"]))
		var legacy_bgm: float = float(cfg.get_value("audio", "bgm", channel_volumes["menu_music"]))
		channel_volumes["menu_music"] = legacy_bgm
		channel_volumes["match_music"] = legacy_bgm
		var legacy_sfx: float = float(cfg.get_value("audio", "sfx", channel_volumes["match_sfx"]))
		channel_volumes["match_sfx"] = legacy_sfx
		channel_volumes["life_sfx"] = legacy_sfx
	_sync_legacy()
	match_duration_seconds = float(cfg.get_value("gameplay", "match_duration", match_duration_seconds))
	if has_node("/root/EditionConfig"):
		var ec: Node = get_node("/root/EditionConfig")
		ec.force_touch_controls = bool(cfg.get_value("edition", "force_touch", false))
		var saved_mode: int = int(cfg.get_value("edition", "mode", ec.current_edition))
		ec.current_edition = saved_mode as EditionConfig.Edition
