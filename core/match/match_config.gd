class_name MatchConfig
extends RefCounted
## Single source of truth for full-size 11v11 FIFA/EA FC pitch geometry (105m x 68m),
## 5 authentic 11-player tactical formations with zone leash radii, 6 dynamic weather
## presets (physics + lighting), and 4 fair difficulty tiers.

# Official FIFA / EA FC full-size pitch dimensions (in meters = Godot units)
const PITCH_LENGTH: float = 105.0
const PITCH_WIDTH: float = 68.0
const PITCH_HALF_X: float = 52.5
const PITCH_HALF_Z: float = 34.0

const PEN_BOX_DEPTH: float = 16.5
const PEN_BOX_HALF_Z: float = 20.16
const SIX_YARD_DEPTH: float = 5.5
const SIX_YARD_HALF_Z: float = 9.16
const PEN_SPOT_DIST: float = 11.0
const CENTER_RADIUS: float = 9.15

const GOAL_HALF_Z: float = 3.66 # 7.32m wide goal
const GOAL_HEIGHT: float = 2.44
const GOAL_NET_DEPTH: float = 2.2
const POST_RADIUS: float = 0.09

const FIXED_DT: float = 1.0 / 60.0
const MAX_SUBSTEPS: int = 6

enum WeatherType {
	SUNNY = 0,
	SUNSET = 1,
	NIGHT = 2,
	RAIN = 3,
	FOG = 4,
	SNOW = 5,
}

enum Difficulty {
	ROOKIE = 0,
	PRO = 1,
	WORLD_CLASS = 2,
	LEGEND = 3,
}

const FORMATION_NAMES_11: Array[String] = [
	"4-3-3 (บุกสมดุล)",
	"4-4-2 (คลาสสิก)",
	"4-2-3-1 (จอมทัพ)",
	"3-5-2 (ครองกลาง)",
	"5-3-2 (รับสวนกลับ)",
]

const DIFFICULTY_META: Array[Dictionary] = [
	{"id": 0, "name": "มือใหม่", "think_delay": 0.36, "exec_bonus": -8.0, "gk_delay": 0.28},
	{"id": 1, "name": "อาชีพ", "think_delay": 0.24, "exec_bonus": 0.0, "gk_delay": 0.19},
	{"id": 2, "name": "ระดับโลก", "think_delay": 0.14, "exec_bonus": 6.0, "gk_delay": 0.12},
	{"id": 3, "name": "ตำนาน", "think_delay": 0.08, "exec_bonus": 11.0, "gk_delay": 0.07},
]

const WEATHER_META: Array[Dictionary] = [
	{
		"id": 0, "name": "แดดจ้า", "friction": 1.0, "bounce": 0.52, "wind": Vector3.ZERO,
		"stamina_mult": 1.0, "sky": Color(0.32, 0.58, 0.88), "ambient": Color(0.55, 0.64, 0.72),
		"sun": Color(1.0, 0.96, 0.86), "sun_energy": 1.35, "fog_density": 0.0, "night_lights": false,
	},
	{
		"id": 1, "name": "ยามเย็น", "friction": 1.0, "bounce": 0.52, "wind": Vector3(0.0, 0.0, 0.15),
		"stamina_mult": 0.98, "sky": Color(0.52, 0.26, 0.22), "ambient": Color(0.48, 0.34, 0.28),
		"sun": Color(1.0, 0.66, 0.36), "sun_energy": 1.15, "fog_density": 0.002, "night_lights": true,
	},
	{
		"id": 2, "name": "ค่ำไฟสนาม", "friction": 0.98, "bounce": 0.53, "wind": Vector3.ZERO,
		"stamina_mult": 0.96, "sky": Color(0.03, 0.05, 0.11), "ambient": Color(0.22, 0.28, 0.42),
		"sun": Color(0.75, 0.85, 1.0), "sun_energy": 0.82, "fog_density": 0.001, "night_lights": true,
	},
	{
		"id": 3, "name": "ฝนตก (สนามลื่น)", "friction": 0.78, "bounce": 0.58, "wind": Vector3(0.25, 0.0, 0.35),
		"stamina_mult": 1.08, "sky": Color(0.14, 0.18, 0.25), "ambient": Color(0.30, 0.36, 0.44),
		"sun": Color(0.72, 0.78, 0.88), "sun_energy": 0.75, "fog_density": 0.006, "night_lights": true,
	},
	{
		"id": 4, "name": "หมอกลง", "friction": 0.94, "bounce": 0.48, "wind": Vector3(0.0, 0.0, 0.1),
		"stamina_mult": 1.0, "sky": Color(0.45, 0.50, 0.56), "ambient": Color(0.46, 0.50, 0.54),
		"sun": Color(0.84, 0.86, 0.90), "sun_energy": 0.72, "fog_density": 0.015, "night_lights": true,
	},
	{
		"id": 5, "name": "หิมะตก (สนามหนืด)", "friction": 1.32, "bounce": 0.40, "wind": Vector3(-0.3, 0.0, 0.5),
		"stamina_mult": 1.12, "sky": Color(0.55, 0.62, 0.72), "ambient": Color(0.58, 0.64, 0.74),
		"sun": Color(0.88, 0.94, 1.0), "sun_energy": 0.95, "fog_density": 0.008, "night_lights": true,
	},
]


static func get_weather(weather_id: int) -> Dictionary:
	return WEATHER_META[clampi(weather_id, 0, WEATHER_META.size() - 1)]


static func get_difficulty(diff_id: int) -> Dictionary:
	return DIFFICULTY_META[clampi(diff_id, 0, DIFFICULTY_META.size() - 1)]


static func is_in_penalty_box(pos: Vector3, defending_team: int) -> bool:
	## defending_team == 0 defends -X goal; defending_team == 1 defends +X goal.
	if absf(pos.z) > PEN_BOX_HALF_Z:
		return false
	if defending_team == 0:
		return pos.x <= -PITCH_HALF_X + PEN_BOX_DEPTH and pos.x >= -PITCH_HALF_X
	return pos.x >= PITCH_HALF_X - PEN_BOX_DEPTH and pos.x <= PITCH_HALF_X


static func get_11v11_slots(formation_id: int, mirror_opponent: bool = false) -> Array[Dictionary]:
	## Returns 11 tactical slot dictionaries for a 105m x 68m pitch (Team 0 attacks +X).
	## Each entry: {pos: Vector3, role: String, line: String, archetype: String, leash: float}
	var fid: int = clampi(formation_id, 0, FORMATION_NAMES_11.size() - 1)
	var raw: Array[Dictionary] = []
	match fid:
		1: # 4-4-2 Classic
			raw = [
				{"x": -49.5, "z": 0.0, "role": "GK", "line": "GK", "arch": "shot_stopper", "leash": 8.0},
				{"x": -34.0, "z": -23.0, "role": "LB", "line": "DEF", "arch": "wing_back", "leash": 17.0},
				{"x": -37.0, "z": -8.5, "role": "LCB", "line": "DEF", "arch": "ball_playing_cb", "leash": 14.0},
				{"x": -37.0, "z": 8.5, "role": "RCB", "line": "DEF", "arch": "stopper_cb", "leash": 14.0},
				{"x": -34.0, "z": 23.0, "role": "RB", "line": "DEF", "arch": "wing_back", "leash": 17.0},
				{"x": -12.0, "z": -25.0, "role": "LM", "line": "MID", "arch": "touchline_winger", "leash": 22.0},
				{"x": -16.0, "z": -8.0, "role": "LCM", "line": "MID", "arch": "destroyer_dm", "leash": 19.0},
				{"x": -15.0, "z": 8.0, "role": "RCM", "line": "MID", "arch": "box_to_box", "leash": 21.0},
				{"x": -12.0, "z": 25.0, "role": "RM", "line": "MID", "arch": "inside_forward", "leash": 22.0},
				{"x": -3.0, "z": -8.0, "role": "LST", "line": "FWD", "arch": "target_man", "leash": 24.0},
				{"x": -2.5, "z": 8.0, "role": "RST", "line": "FWD", "arch": "poacher", "leash": 25.0},
			]
		2: # 4-2-3-1 Playmaker
			raw = [
				{"x": -49.5, "z": 0.0, "role": "GK", "line": "GK", "arch": "sweeper_keeper", "leash": 10.0},
				{"x": -34.0, "z": -23.0, "role": "LB", "line": "DEF", "arch": "wing_back", "leash": 18.0},
				{"x": -37.5, "z": -8.5, "role": "LCB", "line": "DEF", "arch": "ball_playing_cb", "leash": 14.0},
				{"x": -37.5, "z": 8.5, "role": "RCB", "line": "DEF", "arch": "stopper_cb", "leash": 14.0},
				{"x": -34.0, "z": 23.0, "role": "RB", "line": "DEF", "arch": "wing_back", "leash": 18.0},
				{"x": -22.0, "z": -9.0, "role": "LDM", "line": "MID", "arch": "destroyer_dm", "leash": 17.0},
				{"x": -22.0, "z": 9.0, "role": "RDM", "line": "MID", "arch": "deep_playmaker", "leash": 19.0},
				{"x": -9.0, "z": -22.0, "role": "LW", "line": "FWD", "arch": "inside_forward", "leash": 23.0},
				{"x": -10.0, "z": 0.0, "role": "CAM", "line": "MID", "arch": "deep_playmaker", "leash": 22.0},
				{"x": -9.0, "z": 22.0, "role": "RW", "line": "FWD", "arch": "touchline_winger", "leash": 23.0},
				{"x": -2.5, "z": 0.0, "role": "ST", "line": "FWD", "arch": "poacher", "leash": 25.0},
			]
		3: # 3-5-2 Midfield Control
			raw = [
				{"x": -49.5, "z": 0.0, "role": "GK", "line": "GK", "arch": "sweeper_keeper", "leash": 10.0},
				{"x": -37.0, "z": -16.0, "role": "LCB", "line": "DEF", "arch": "ball_playing_cb", "leash": 14.0},
				{"x": -39.0, "z": 0.0, "role": "CB", "line": "DEF", "arch": "stopper_cb", "leash": 13.0},
				{"x": -37.0, "z": 16.0, "role": "RCB", "line": "DEF", "arch": "ball_playing_cb", "leash": 14.0},
				{"x": -18.0, "z": -26.0, "role": "LWB", "line": "MID", "arch": "wing_back", "leash": 23.0},
				{"x": -21.0, "z": -9.0, "role": "LCM", "line": "MID", "arch": "box_to_box", "leash": 20.0},
				{"x": -24.0, "z": 0.0, "role": "CDM", "line": "MID", "arch": "deep_playmaker", "leash": 17.0},
				{"x": -21.0, "z": 9.0, "role": "RCM", "line": "MID", "arch": "destroyer_dm", "leash": 19.0},
				{"x": -18.0, "z": 26.0, "role": "RWB", "line": "MID", "arch": "wing_back", "leash": 23.0},
				{"x": -3.5, "z": -9.0, "role": "LST", "line": "FWD", "arch": "target_man", "leash": 24.0},
				{"x": -2.5, "z": 9.0, "role": "RST", "line": "FWD", "arch": "poacher", "leash": 25.0},
			]
		4: # 5-3-2 Deep Counter
			raw = [
				{"x": -49.5, "z": 0.0, "role": "GK", "line": "GK", "arch": "shot_stopper", "leash": 8.0},
				{"x": -33.0, "z": -25.0, "role": "LWB", "line": "DEF", "arch": "wing_back", "leash": 18.0},
				{"x": -39.0, "z": -14.0, "role": "LCB", "line": "DEF", "arch": "stopper_cb", "leash": 13.0},
				{"x": -41.0, "z": 0.0, "role": "CB", "line": "DEF", "arch": "stopper_cb", "leash": 12.0},
				{"x": -39.0, "z": 14.0, "role": "RCB", "line": "DEF", "arch": "ball_playing_cb", "leash": 13.0},
				{"x": -33.0, "z": 25.0, "role": "RWB", "line": "DEF", "arch": "wing_back", "leash": 18.0},
				{"x": -21.0, "z": -12.0, "role": "LCM", "line": "MID", "arch": "box_to_box", "leash": 19.0},
				{"x": -24.0, "z": 0.0, "role": "CDM", "line": "MID", "arch": "destroyer_dm", "leash": 16.0},
				{"x": -21.0, "z": 12.0, "role": "RCM", "line": "MID", "arch": "deep_playmaker", "leash": 19.0},
				{"x": -5.0, "z": -9.0, "role": "LST", "line": "FWD", "arch": "target_man", "leash": 24.0},
				{"x": -3.5, "z": 9.0, "role": "RST", "line": "FWD", "arch": "poacher", "leash": 26.0},
			]
		_: # 0: 4-3-3 Balanced Attack
			raw = [
				{"x": -49.5, "z": 0.0, "role": "GK", "line": "GK", "arch": "sweeper_keeper", "leash": 10.0},
				{"x": -34.0, "z": -23.5, "role": "LB", "line": "DEF", "arch": "wing_back", "leash": 18.0},
				{"x": -37.5, "z": -8.5, "role": "LCB", "line": "DEF", "arch": "ball_playing_cb", "leash": 14.0},
				{"x": -37.5, "z": 8.5, "role": "RCB", "line": "DEF", "arch": "stopper_cb", "leash": 14.0},
				{"x": -34.0, "z": 23.5, "role": "RB", "line": "DEF", "arch": "wing_back", "leash": 18.0},
				{"x": -21.0, "z": 0.0, "role": "CDM", "line": "MID", "arch": "destroyer_dm", "leash": 17.0},
				{"x": -14.0, "z": -13.0, "role": "LCM", "line": "MID", "arch": "deep_playmaker", "leash": 21.0},
				{"x": -14.0, "z": 13.0, "role": "RCM", "line": "MID", "arch": "box_to_box", "leash": 21.0},
				{"x": -6.0, "z": -23.0, "role": "LW", "line": "FWD", "arch": "inside_forward", "leash": 24.0},
				{"x": -6.0, "z": 23.0, "role": "RW", "line": "FWD", "arch": "touchline_winger", "leash": 24.0},
				{"x": -2.5, "z": 0.0, "role": "ST", "line": "FWD", "arch": "poacher", "leash": 26.0},
			]

	var out: Array[Dictionary] = []
	for slot: Dictionary in raw:
		var sx: float = -float(slot["x"]) if mirror_opponent else float(slot["x"])
		var sz: float = -float(slot["z"]) if mirror_opponent else float(slot["z"])
		out.append({
			"pos": Vector3(sx, 0.0, sz),
			"role": str(slot["role"]),
			"line": str(slot["line"]),
			"archetype": str(slot["arch"]),
			"leash": float(slot["leash"]),
		})
	return out
