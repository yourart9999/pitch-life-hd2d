extends Node
## Lightweight procedural WAV audio manager for BGM loops and SFX across scenes.

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _current_bgm: String = ""

const SFX_POOL_SIZE: int = 8
const AUDIO_PATHS: Dictionary = {
	"bgm_title": "res://assets/audio/bgm_title.wav",
	"bgm_town": "res://assets/audio/bgm_town.wav",
	"bgm_match": "res://assets/audio/bgm_match.wav",
	"sfx_click": "res://assets/audio/sfx_click.wav",
	"sfx_kick": "res://assets/audio/sfx_kick.wav",
	"sfx_whistle": "res://assets/audio/sfx_whistle.wav",
	"sfx_goal": "res://assets/audio/sfx_goal.wav",
	"sfx_gift_love": "res://assets/audio/sfx_gift_love.wav",
	"sfx_gift_polite": "res://assets/audio/sfx_gift_polite.wav",
	"sfx_gift_reject": "res://assets/audio/sfx_gift_reject.wav",
	"sfx_bill": "res://assets/audio/sfx_bill.wav",
	"sfx_coins": "res://assets/audio/sfx_coins.wav",
	"sfx_sleep": "res://assets/audio/sfx_sleep.wav",
	"sfx_shower": "res://assets/audio/sfx_shower.wav",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player = AudioStreamPlayer.new()
	add_child(_bgm_player)
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_preload_available()


func _preload_available() -> void:
	for key: String in AUDIO_PATHS.keys():
		var path: String = AUDIO_PATHS[key]
		if ResourceLoader.exists(path):
			var stream: Resource = load(path)
			if stream is AudioStreamWAV:
				if key.begins_with("bgm_"):
					(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
					var wav: AudioStreamWAV = stream as AudioStreamWAV
					wav.loop_begin = 0
					wav.loop_end = int(wav.data.size() / 2.0)
				_streams[key] = stream


func play_bgm(track_key: String) -> void:
	if _current_bgm == track_key and _bgm_player.playing:
		return
	_current_bgm = track_key
	if not _streams.has(track_key):
		return
	var vol: float = 0.65
	if has_node("/root/SettingsManager"):
		var sm: Node = get_node("/root/SettingsManager")
		vol = sm.master_volume * sm.bgm_volume
	_bgm_player.stream = _streams[track_key]
	_bgm_player.volume_db = linear_to_db(maxf(vol, 0.001))
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = ""
	if _bgm_player:
		_bgm_player.stop()


func play_sfx(sfx_key: String, pitch_jitter: float = 0.05) -> void:
	if not _streams.has(sfx_key):
		return
	var vol: float = 0.85
	if has_node("/root/SettingsManager"):
		var sm: Node = get_node("/root/SettingsManager")
		vol = sm.master_volume * sm.sfx_volume
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			p.stream = _streams[sfx_key]
			p.volume_db = linear_to_db(maxf(vol, 0.001))
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.play()
			return
	# Fallback to first player if all busy
	_sfx_players[0].stream = _streams[sfx_key]
	_sfx_players[0].volume_db = linear_to_db(maxf(vol, 0.001))
	_sfx_players[0].play()


func refresh_volumes() -> void:
	if not has_node("/root/SettingsManager"):
		return
	var sm: Node = get_node("/root/SettingsManager")
	var bgm_vol: float = sm.master_volume * sm.bgm_volume
	_bgm_player.volume_db = linear_to_db(maxf(bgm_vol, 0.001))
