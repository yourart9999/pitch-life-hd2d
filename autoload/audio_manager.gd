extends Node
## Procedural WAV audio manager with 7 real AudioServer buses:
## Master / MenuMusic / MatchMusic / Ambience / MatchSFX / LifeSFX / UISFX.
## Every sound is routed to its bus so players can turn each category up/down separately.

const BUS_NAMES: Array[String] = ["MenuMusic", "MatchMusic", "Ambience", "MatchSFX", "LifeSFX", "UISFX"]
const SFX_POOL_SIZE: int = 8

const AUDIO_PATHS: Dictionary = {
	"bgm_title": "res://assets/audio/bgm_title.wav",
	"bgm_town": "res://assets/audio/bgm_town.wav",
	"bgm_match": "res://assets/audio/bgm_match.wav",
	"amb_stadium": "res://assets/audio/amb_stadium.wav",
	"amb_town": "res://assets/audio/amb_town.wav",
	"sfx_click": "res://assets/audio/sfx_click.wav",
	"sfx_tab": "res://assets/audio/sfx_tab.wav",
	"sfx_notify": "res://assets/audio/sfx_notify.wav",
	"sfx_kick": "res://assets/audio/sfx_kick.wav",
	"sfx_whistle": "res://assets/audio/sfx_whistle.wav",
	"sfx_goal": "res://assets/audio/sfx_goal.wav",
	"sfx_cheer": "res://assets/audio/sfx_cheer.wav",
	"sfx_gift_love": "res://assets/audio/sfx_gift_love.wav",
	"sfx_gift_polite": "res://assets/audio/sfx_gift_polite.wav",
	"sfx_gift_reject": "res://assets/audio/sfx_gift_reject.wav",
	"sfx_bill": "res://assets/audio/sfx_bill.wav",
	"sfx_coins": "res://assets/audio/sfx_coins.wav",
	"sfx_sleep": "res://assets/audio/sfx_sleep.wav",
	"sfx_shower": "res://assets/audio/sfx_shower.wav",
}

## Which bus each SFX goes to.
const SFX_BUS_MAP: Dictionary = {
	"sfx_click": "UISFX",
	"sfx_tab": "UISFX",
	"sfx_notify": "UISFX",
	"sfx_kick": "MatchSFX",
	"sfx_whistle": "MatchSFX",
	"sfx_goal": "MatchSFX",
	"sfx_cheer": "MatchSFX",
	"sfx_gift_love": "LifeSFX",
	"sfx_gift_polite": "LifeSFX",
	"sfx_gift_reject": "LifeSFX",
	"sfx_bill": "LifeSFX",
	"sfx_coins": "LifeSFX",
	"sfx_sleep": "LifeSFX",
	"sfx_shower": "LifeSFX",
}

var _bgm_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _preview_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _current_bgm: String = ""
var _current_amb: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"MenuMusic"
	add_child(_bgm_player)
	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"Ambience"
	add_child(_amb_player)
	_preview_player = AudioStreamPlayer.new()
	add_child(_preview_player)
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_preload_available()
	apply_audio_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop_all()


func _exit_tree() -> void:
	stop_all()
	_streams.clear()


func _ensure_buses() -> void:
	for bus_name: String in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


func _preload_available() -> void:
	for key: String in AUDIO_PATHS.keys():
		var path: String = AUDIO_PATHS[key]
		if not ResourceLoader.exists(path):
			continue
		var stream: Resource = load(path)
		if stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream as AudioStreamWAV
			if key.begins_with("bgm_") or key.begins_with("amb_"):
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
			_streams[key] = wav


func apply_audio_settings() -> void:
	## Pushes all 7 channel volumes & mute states to the AudioServer buses.
	if not has_node("/root/SettingsManager"):
		return
	var sm: Node = get_node("/root/SettingsManager")
	for ch: Dictionary in sm.AUDIO_CHANNELS:
		var idx: int = AudioServer.get_bus_index(str(ch["bus"]))
		if idx == -1:
			continue
		var vol: float = sm.get_channel_volume(str(ch["key"]))
		var muted: bool = sm.is_channel_muted(str(ch["key"]))
		AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(vol, 0.0001, 1.0)))
		AudioServer.set_bus_mute(idx, muted or vol <= 0.001)


func refresh_volumes() -> void:
	apply_audio_settings()


func get_bus_volume_linear(bus_name: String) -> float:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return 0.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))


func get_sfx_bus(key: String) -> StringName:
	return StringName(str(SFX_BUS_MAP.get(key, "UISFX")))


func _can_mix_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy"


func play_bgm(track_key: String) -> void:
	if _current_bgm == track_key and (_bgm_player.playing or not _can_mix_audio()):
		return
	_current_bgm = track_key
	if not _streams.has(track_key):
		return
	_bgm_player.bus = &"MatchMusic" if track_key == "bgm_match" else &"MenuMusic"
	_bgm_player.stream = _streams[track_key]
	_bgm_player.volume_db = 0.0
	if _can_mix_audio():
		_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = ""
	if _bgm_player:
		_bgm_player.stop()


func get_current_bgm() -> String:
	return _current_bgm


func play_ambience(key: String) -> void:
	if _current_amb == key and (_amb_player.playing or not _can_mix_audio()):
		return
	_current_amb = key
	if not _streams.has(key):
		return
	_amb_player.stream = _streams[key]
	_amb_player.volume_db = -4.0
	if _can_mix_audio():
		_amb_player.play()


func stop_ambience() -> void:
	_current_amb = ""
	if _amb_player:
		_amb_player.stop()


func get_current_ambience() -> String:
	return _current_amb


func play_sfx(sfx_key: String, pitch_jitter: float = 0.05) -> void:
	if not _streams.has(sfx_key):
		return
	var target: AudioStreamPlayer = _sfx_players[0]
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			target = p
			break
	target.bus = get_sfx_bus(sfx_key)
	target.stream = _streams[sfx_key]
	target.volume_db = 0.0
	target.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	if _can_mix_audio():
		target.play()


func play_channel_preview(channel: String) -> void:
	## Plays a short sample on that exact channel's bus (for the "ทดสอบ" button).
	if not has_node("/root/SettingsManager"):
		return
	var meta: Dictionary = get_node("/root/SettingsManager").get_channel_meta(channel)
	if meta.is_empty():
		return
	var key: String = str(meta["preview_key"])
	if not _streams.has(key):
		return
	_preview_player.stop()
	_preview_player.bus = StringName(str(meta["bus"]))
	_preview_player.stream = _streams[key]
	_preview_player.volume_db = 0.0
	if _can_mix_audio():
		_preview_player.play()
		if key.begins_with("bgm_") or key.begins_with("amb_"):
			get_tree().create_timer(1.6, true, false, true).timeout.connect(func() -> void:
				if is_instance_valid(_preview_player):
					_preview_player.stop()
			)


func stop_all() -> void:
	for p: AudioStreamPlayer in [_bgm_player, _amb_player, _preview_player]:
		if p:
			p.stop()
			p.stream = null
	for p: AudioStreamPlayer in _sfx_players:
		p.stop()
		p.stream = null
	_current_bgm = ""
	_current_amb = ""
