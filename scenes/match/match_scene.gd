extends Node3D
## World-Class 11v11 HD-2D 2.5D Football Match Scene (Official 105m x 68m FIFA/EA FC Pitch):
## - Supports all 3 roles (Player EA FC Player-Lock / Coach Live Touchline / Board VIP Box)
## - Full 22 players with individualized PlayerMindProfile (12 archetypes, 7 traits, Stat-Coupled AI)
## - 3-Context EA FC Player-Lock Controls:
##   * On-Ball: Ground Pass / Hold Through-Ball, Charge Shot + Magnus Curve, Lob/Cross, Skill Burst, Sprint
##   * Off-Ball Attack: Call Ground / Through / Lob / Shoot -> AICallEvaluator (AI refuses if not worth it!)
##   * Off-Ball Defend: Stand Tackle, Slide Tackle, Call Nearest Friend Press (min 4s + Zone Leash/Overload!),
##     Call GK Rush (GKRushEvaluator refuses if risky!), Team Press boost!
## - Official Football Rules FSM: Throw-in, Corner Kick, Goal Kick, Offside (+ Radar Line),
##   Fouls, Yellow/2nd-Yellow/Red Cards, Penalty Kick, Halftime 45' Side Switch
## - Translucent 2D Tactical Pitch Radar + 3-Camera Toggle (Broadcast / Pro / Wide) + 6 Weather Presets

const FIXED_DT: float = MatchConfig.FIXED_DT
const MAX_SUBSTEPS: int = MatchConfig.MAX_SUBSTEPS

const CAMERA_NAMES: Array[String] = ["ถ่ายทอดสด", "โปร (ตามตัว)", "มุมกว้าง"]

var _ctx: Dictionary = {}
var _ball: HD2DBall
var _players: Array[HD2DFootballer] = []
var _user_player: HD2DFootballer = null
var _camera: Camera3D
var _dir_light: DirectionalLight3D
var _world_env: WorldEnvironment
var _flood_lights: Array[SpotLight3D] = []
var _touch_ui: TouchControlsOverlay
var _radar: MatchRadar2D

# Core 11v11 Match Engines
var _rules: MatchRulesEngine = MatchRulesEngine.new()
var _second_press: AICallEvaluator.SecondManPressController = AICallEvaluator.SecondManPressController.new()
var _adaptation: PlayerMindProfile.MatchAdaptation = PlayerMindProfile.MatchAdaptation.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _match_seed: int = 1
var _weather_id: int = MatchConfig.WeatherType.NIGHT
var _weather_meta: Dictionary = {}
var _diff_meta: Dictionary = {}
var _camera_mode: int = 0 # 0 = Broadcast, 1 = Pro Player-Lock, 2 = Wide Tactical
var _tick_count: int = 0
var _avg_opp_discipline: float = 0.65

# Match state
var _match_seconds_total: float = 90.0
var _elapsed: float = 0.0
var _sim_speed: float = 1.0
var _score_home: int = 0
var _score_away: int = 0
var _player_goals: int = 0
var _player_assists: int = 0
var _player_rating: float = 6.2
var _match_over: bool = false
var _halftime_done: bool = false
var _goal_pause_timer: float = 0.0
var _shake_amount: float = 0.0
var _shot_charge: float = 0.0
var _is_charging_shot: bool = false
var _pass_hold_time: float = 0.0
var _is_holding_pass: bool = false
var _team_press_timer: float = 0.0
var _team_press_cooldown: float = 0.0
var _on_bench: bool = false
var _benched_notified: bool = false
var _is_home: bool = true

# Analytics
var _shots_us: int = 0
var _shots_them: int = 0
var _passes_us: int = 0
var _refused_passes: int = 0
var _poss_us_time: float = 0.0
var _poss_them_time: float = 0.0
var _live_formation: int = 0
var _live_mentality: int = 1
var _live_pressing: int = 1
var _shout_cooldown: float = 0.0
var _sim_accum: float = 0.0

# Dirty-check caches
var _last_clock_minute: int = -1
var _last_shout_secs: int = -1
var _last_target_key: String = ""
var _last_analytics_key: String = ""
var _analytics_timer: float = 0.0
var _last_ball_owner: HD2DFootballer = null
var _last_touch_context: String = ""

# HUD & 4-Layer UI references
var _meta_overlay: MetaOverlay
var _perf_overlay: PerfOverlay
var _aim_arrow: MeshInstance3D
var _arc_dots: Array[MeshInstance3D] = []
var _hud_layer: CanvasLayer
var _modal_layer: CanvasLayer
var _score_lbl: Label
var _clock_lbl: Label
var _stamina_bar: ProgressBar
var _charge_bar: ProgressBar
var _player_target_lbl: Label
var _context_hint_lbl: Label
var _coach_info_lbl: Label
var _vip_lbl: Label
var _vip_est_ticket: int = 0
var _banner_lbl: Label
var _bench_panel: PanelContainer
var _analytics_lbl: Label
var _coach_bar: HBoxContainer
var _shout_boost_btn: Button
var _formation_btn: Button
var _cam_btn: Button
var _team_press_btn: Button
var _audio_btn: Button
var _audio_modal: AudioSettingsPanel = null
var _result_overlay: Control


func _ready() -> void:
	if not GameState.is_active:
		GameState.start_new_career("player", "")
	_ctx = GameState.pending_match if not GameState.pending_match.is_empty() else GameState.build_match_context()
	_is_home = bool(_ctx.get("is_home", true))
	_match_seconds_total = SettingsManager.match_duration_seconds
	_live_formation = clampi(int(_ctx.get("tactics", {}).get("formation", GameState.tactics.get("formation", 0))), 0, MatchConfig.FORMATION_NAMES_11.size() - 1)
	_live_mentality = int(_ctx.get("tactics", {}).get("mentality", 1))
	_live_pressing = int(_ctx.get("tactics", {}).get("pressing", 1))

	# Seed unique per-match RNG so AI varies organically from match to match!
	_match_seed = int(Time.get_ticks_usec() % 1000000) + GameState.week * 997 + GameState.season * 131
	_rng.seed = _match_seed

	# Select weather & difficulty dynamically from match context
	var night_match: bool = bool(_ctx.get("night_match", true))
	var w_roll: int = abs(_match_seed) % 100
	if _ctx.has("weather_id"):
		_weather_id = int(_ctx["weather_id"])
	elif night_match:
		_weather_id = MatchConfig.WeatherType.RAIN if w_roll < 22 else MatchConfig.WeatherType.NIGHT
	else:
		if w_roll < 18:
			_weather_id = MatchConfig.WeatherType.RAIN
		elif w_roll < 36:
			_weather_id = MatchConfig.WeatherType.SUNSET
		elif w_roll < 44:
			_weather_id = MatchConfig.WeatherType.FOG
		else:
			_weather_id = MatchConfig.WeatherType.SUNNY
	_weather_meta = MatchConfig.get_weather(_weather_id)

	var opp_club: Dictionary = _ctx["away"] if _is_home else _ctx["home"]
	var opp_div: int = int(opp_club.get("division", 6))
	var diff_id: int = MatchConfig.Difficulty.ROOKIE if opp_div >= 5 else (MatchConfig.Difficulty.PRO if opp_div >= 3 else MatchConfig.Difficulty.WORLD_CLASS)
	_diff_meta = MatchConfig.get_difficulty(diff_id)

	if str(_ctx.get("role", "player")) == "player":
		_camera_mode = 1 # Start Player Mode in Pro Player-Lock camera!
		if str(_ctx.get("selection", "STARTER")) != "STARTER":
			_on_bench = true

	_build_hd2d_stadium_105x68()
	_spawn_teams_11v11()
	_build_hud()
	_apply_graphics_quality(SettingsManager.graphics_quality)
	EventBus.graphics_changed.connect(_apply_graphics_quality)

	AudioManager.play_bgm("bgm_match")
	AudioManager.play_ambience("amb_stadium")
	AudioManager.play_sfx("sfx_whistle")
	_show_banner("11v11 เริ่มการแข่งขัน! %s vs %s (%s)" % [
		str(_ctx["home"]["name"]), str(_ctx["away"]["name"]), str(_weather_meta["name"])
	], 2.4)


func _exit_tree() -> void:
	if has_node("/root/EventBus") and EventBus.graphics_changed.is_connected(_apply_graphics_quality):
		EventBus.graphics_changed.disconnect(_apply_graphics_quality)


func _unhandled_input(event: InputEvent) -> void:
	if _match_over or is_instance_valid(_audio_modal):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_open_audio_modal()
		elif kc == KEY_C:
			get_viewport().set_input_as_handled()
			_cycle_camera_mode()


func _cycle_camera_mode() -> void:
	_camera_mode = (_camera_mode + 1) % CAMERA_NAMES.size()
	AudioManager.play_sfx("sfx_click")
	if is_instance_valid(_cam_btn):
		_cam_btn.text = "กล้อง: %s" % CAMERA_NAMES[_camera_mode]
	_show_banner("เปลี่ยนมุมกล้อง: %s" % CAMERA_NAMES[_camera_mode], 1.2)


func _open_audio_modal() -> void:
	if is_instance_valid(_audio_modal):
		return
	AudioManager.play_sfx("sfx_tab")
	if _touch_ui:
		_touch_ui.reset_inputs()
		_touch_ui.visible = false
	var target_layer: Node = _modal_layer if is_instance_valid(_modal_layer) else _hud_layer
	_audio_modal = AudioSettingsPanel.open_modal(target_layer, true)
	_audio_modal.closed.connect(func() -> void:
		_audio_modal = null
		if _touch_ui and not _match_over and not _on_bench:
			_touch_ui.visible = EditionConfig.should_show_touch_controls()
	)


func _build_hd2d_stadium_105x68() -> void:
	var night_lights: bool = bool(_weather_meta.get("night_lights", true))

	# Camera positioned cleanly for full 105m x 68m FIFA stadium
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.far = 260.0
	_camera.position = Vector3(0.0, 22.0, 30.0)
	_camera.rotation_degrees = Vector3(-36.0, 0.0, 0.0)
	add_child(_camera)

	# WorldEnvironment with Weather Sky, ACES Tonemapping, Optional Fog & HD-2D HDR Glow
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _weather_meta.get("sky", Color(0.04, 0.06, 0.12))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _weather_meta.get("ambient", Color(0.24, 0.30, 0.44))
	env.ambient_light_energy = 0.72 if night_lights else 0.86
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = SettingsManager.use_glow()
	env.glow_intensity = 0.62
	env.glow_bloom = 0.26
	env.glow_hdr_threshold = 0.96
	var fog_d: float = float(_weather_meta.get("fog_density", 0.0))
	if fog_d > 0.0005:
		env.fog_enabled = true
		env.fog_light_color = _weather_meta.get("sky", Color(0.4, 0.46, 0.54))
		env.fog_density = fog_d
	_world_env.environment = env
	add_child(_world_env)

	# Single DirectionalLight3D covering active play zone cleanly
	_dir_light = DirectionalLight3D.new()
	_dir_light.rotation_degrees = Vector3(-50.0, 26.0, 0.0)
	_dir_light.light_color = _weather_meta.get("sun", Color(0.75, 0.85, 1.0))
	_dir_light.light_energy = float(_weather_meta.get("sun_energy", 0.95))
	_dir_light.shadow_enabled = not SettingsManager.use_blob_shadows()
	_dir_light.shadow_bias = 0.08
	_dir_light.directional_shadow_max_distance = 140.0
	add_child(_dir_light)

	# Outer stadium apron (138m x 94m)
	var apron := MeshInstance3D.new()
	var apron_m := BoxMesh.new()
	apron_m.size = Vector3(138.0, 0.35, 94.0)
	apron.mesh = apron_m
	apron.position = Vector3(0.0, -0.20, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.74, 0.80, 0.86) if _weather_id == MatchConfig.WeatherType.SNOW else Color(0.10, 0.22, 0.13)
	amat.roughness = 0.95
	apron.material_override = amat
	add_child(apron)

	# Main Official FIFA 105m x 68m Striped Grass Pitch!
	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MatchConfig.PITCH_LENGTH, MatchConfig.PITCH_WIDTH)
	pitch.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = load("res://assets/textures/pitch_grass.png")
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pmat.uv1_scale = Vector3(3.2, 2.2, 1.0)
	if _weather_id == MatchConfig.WeatherType.SNOW:
		pmat.albedo_color = Color(0.82, 0.90, 0.96)
	elif _weather_id == MatchConfig.WeatherType.RAIN:
		pmat.albedo_color = Color(0.84, 0.92, 0.88)
		pmat.roughness = 0.55
	else:
		pmat.roughness = 0.90
	pitch.material_override = pmat
	add_child(pitch)

	# Official Crisp White Painted FIFA Pitch Markings (105m x 68m)
	_build_fifa_pitch_lines()

	# Left & Right Official 7.32m x 2.44m 3D Goals with posts + crossbar + deep net
	_build_goal(-MatchConfig.PITCH_HALF_X, -1.0)
	_build_goal(MatchConfig.PITCH_HALF_X, 1.0)

	# North & South Stadium Bleacher Stands (scaled cleanly for 105m x 68m!)
	var stand_rows: int = 2 if EditionConfig.is_pc_extended() else 1
	var st_mat := StandardMaterial3D.new()
	st_mat.albedo_texture = load("res://assets/textures/stadium_crowd.png")
	st_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	st_mat.uv1_scale = Vector3(11.0, 1.0, 1.0)
	st_mat.roughness = 0.88
	for r in range(stand_rows):
		var stand_n := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(112.0, 3.8, 3.2)
		stand_n.mesh = sm
		stand_n.position = Vector3(0.0, 1.9 + r * 3.1, -(MatchConfig.PITCH_HALF_Z + 6.5 + r * 3.8))
		stand_n.material_override = st_mat
		add_child(stand_n)

	# North Glowing LED Advertising Boards
	var ad := MeshInstance3D.new()
	var adm := BoxMesh.new()
	adm.size = Vector3(106.0, 0.95, 0.28)
	ad.mesh = adm
	ad.position = Vector3(0.0, 0.48, -(MatchConfig.PITCH_HALF_Z + 2.6))
	var ad_mat := StandardMaterial3D.new()
	ad_mat.albedo_color = Color(0.12, 0.22, 0.40)
	ad_mat.emission_enabled = true
	ad_mat.emission = Color(0.24, 0.46, 0.86)
	ad_mat.emission_energy_multiplier = 0.65
	ad.material_override = ad_mat
	add_child(ad)

	# 4 Tall Corner Stadium Floodlight Towers (4 SpotLights total -> mobile GPU friendly!)
	var corners: Array[Vector3] = [
		Vector3(-(MatchConfig.PITCH_HALF_X + 4.5), 0.0, -(MatchConfig.PITCH_HALF_Z + 4.2)),
		Vector3(MatchConfig.PITCH_HALF_X + 4.5, 0.0, -(MatchConfig.PITCH_HALF_Z + 4.2)),
		Vector3(-(MatchConfig.PITCH_HALF_X + 4.5), 0.0, MatchConfig.PITCH_HALF_Z + 4.2),
		Vector3(MatchConfig.PITCH_HALF_X + 4.5, 0.0, MatchConfig.PITCH_HALF_Z + 4.2),
	]
	for pos: Vector3 in corners:
		_build_floodlight_tower(pos, night_lights)

	# Pro 3D Ball with Magnus Spin + Weather Physics
	_ball = HD2DBall.new()
	add_child(_ball)
	_ball.apply_weather(_weather_meta)
	_ball.reset_center()


func _build_fifa_pitch_lines() -> void:
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.95, 0.98, 0.96, 0.92)
	var hx: float = MatchConfig.PITCH_HALF_X
	var hz: float = MatchConfig.PITCH_HALF_Z
	var lw: float = 0.18
	var ly: float = 0.02

	# Outer Touchlines & Goal Lines + Halfway Line
	_add_pitch_strip(Vector3(0, ly, -hz), Vector3(MatchConfig.PITCH_LENGTH + lw, 0.02, lw), line_mat)
	_add_pitch_strip(Vector3(0, ly, hz), Vector3(MatchConfig.PITCH_LENGTH + lw, 0.02, lw), line_mat)
	_add_pitch_strip(Vector3(-hx, ly, 0), Vector3(lw, 0.02, MatchConfig.PITCH_WIDTH + lw), line_mat)
	_add_pitch_strip(Vector3(hx, ly, 0), Vector3(lw, 0.02, MatchConfig.PITCH_WIDTH + lw), line_mat)
	_add_pitch_strip(Vector3(0, ly, 0), Vector3(lw, 0.02, MatchConfig.PITCH_WIDTH), line_mat)

	# Center Circle (r = 9.15m) & Center Spot
	var circ := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = MatchConfig.CENTER_RADIUS - 0.10
	torus.outer_radius = MatchConfig.CENTER_RADIUS + 0.10
	torus.rings = 32
	torus.ring_segments = 8
	circ.mesh = torus
	circ.scale = Vector3(1.0, 0.12, 1.0)
	circ.position = Vector3(0.0, ly, 0.0)
	circ.material_override = line_mat
	add_child(circ)
	_add_pitch_strip(Vector3(0, ly, 0), Vector3(0.55, 0.02, 0.55), line_mat)

	# Both Penalty Boxes (16.5m x 40.32m), 6-Yard Boxes (5.5m x 18.32m) & Penalty Spots (11m)
	for s_sign: float in [-1.0, 1.0]:
		var gx: float = s_sign * hx
		var inw: float = -s_sign
		var p_edge_x: float = gx + inw * MatchConfig.PEN_BOX_DEPTH
		var p_mid_x: float = gx + inw * (MatchConfig.PEN_BOX_DEPTH * 0.5)
		_add_pitch_strip(Vector3(p_edge_x, ly, 0), Vector3(lw, 0.02, MatchConfig.PEN_BOX_HALF_Z * 2.0), line_mat)
		_add_pitch_strip(Vector3(p_mid_x, ly, -MatchConfig.PEN_BOX_HALF_Z), Vector3(MatchConfig.PEN_BOX_DEPTH, 0.02, lw), line_mat)
		_add_pitch_strip(Vector3(p_mid_x, ly, MatchConfig.PEN_BOX_HALF_Z), Vector3(MatchConfig.PEN_BOX_DEPTH, 0.02, lw), line_mat)

		var s_edge_x: float = gx + inw * MatchConfig.SIX_YARD_DEPTH
		var s_mid_x: float = gx + inw * (MatchConfig.SIX_YARD_DEPTH * 0.5)
		_add_pitch_strip(Vector3(s_edge_x, ly, 0), Vector3(lw, 0.02, MatchConfig.SIX_YARD_HALF_Z * 2.0), line_mat)
		_add_pitch_strip(Vector3(s_mid_x, ly, -MatchConfig.SIX_YARD_HALF_Z), Vector3(MatchConfig.SIX_YARD_DEPTH, 0.02, lw), line_mat)
		_add_pitch_strip(Vector3(s_mid_x, ly, MatchConfig.SIX_YARD_HALF_Z), Vector3(MatchConfig.SIX_YARD_DEPTH, 0.02, lw), line_mat)

		_add_pitch_strip(Vector3(gx + inw * MatchConfig.PEN_SPOT_DIST, ly, 0), Vector3(0.45, 0.02, 0.45), line_mat)


func _add_pitch_strip(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	m.mesh = bm
	m.position = pos
	m.material_override = mat
	add_child(m)


func _build_goal(x_pos: float, side_sign: float) -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.96, 0.98, 1.0)
	post_mat.roughness = 0.30

	var half_z: float = MatchConfig.GOAL_HALF_Z
	var h: float = MatchConfig.GOAL_HEIGHT
	var net_d: float = MatchConfig.GOAL_NET_DEPTH
	for z_s: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = MatchConfig.POST_RADIUS
		cm.bottom_radius = MatchConfig.POST_RADIUS
		cm.height = h
		post.mesh = cm
		post.material_override = post_mat
		post.position = Vector3(x_pos, h * 0.5, z_s * half_z)
		add_child(post)

	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.18, half_z * 2.0 + 0.18)
	bar.mesh = bm
	bar.material_override = post_mat
	bar.position = Vector3(x_pos, h, 0.0)
	add_child(bar)

	var net := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(net_d, h, half_z * 2.0)
	net.mesh = nm
	var nmat := StandardMaterial3D.new()
	nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nmat.albedo_color = Color(0.92, 0.96, 1.0, 0.24)
	nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.material_override = nmat
	net.position = Vector3(x_pos + side_sign * (net_d * 0.5), h * 0.5, 0.0)
	add_child(net)


func _build_floodlight_tower(base_pos: Vector3, night_match: bool) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.24
	pm.bottom_radius = 0.38
	pm.height = 18.0
	pole.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.24, 0.28, 0.36)
	pole.material_override = pmat
	pole.position = base_pos + Vector3(0, 9.0, 0)
	add_child(pole)

	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(3.2, 1.1, 0.65)
	head.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.96, 0.80)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.92, 0.68)
	hmat.emission_energy_multiplier = 3.4 if night_match else 0.7
	head.material_override = hmat
	head.position = base_pos + Vector3(0, 18.2, 0)
	head.look_at_from_position(head.position, Vector3(0, 0, 0), Vector3.UP)
	add_child(head)

	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.94, 0.78)
	spot.light_energy = 14.0 if night_match else 3.0
	spot.spot_range = 82.0
	spot.spot_angle = 58.0
	spot.shadow_enabled = false
	spot.visible = SettingsManager.use_secondary_lights()
	spot.position = base_pos + Vector3(0, 17.8, 0)
	spot.look_at_from_position(spot.position, Vector3(base_pos.x * 0.35, 0.0, base_pos.z * 0.35), Vector3.UP)
	add_child(spot)
	_flood_lights.append(spot)


func _spawn_teams_11v11() -> void:
	var my_club: Dictionary = _ctx["home"] if _is_home else _ctx["away"]
	var opp_club: Dictionary = _ctx["away"] if _is_home else _ctx["home"]
	var my_col: Color = Color.html(str(my_club.get("primary_color", "2563eb")))
	var opp_col: Color = Color.html(str(opp_club.get("primary_color", "dc2626")))
	var my_ovr: int = int(my_club.get("strength", 56))
	var opp_ovr: int = int(opp_club.get("strength", 56))
	var role_str: String = str(_ctx.get("role", "player"))
	var raw_teammates: Array = _ctx.get("teammates", [])

	# Order existing squad cast (GK first, starters next, then bench)
	var ordered_mates: Array[Dictionary] = []
	var gk_picked: Dictionary = {}
	var starters_out: Array[Dictionary] = []
	var others_out: Array[Dictionary] = []
	for tm_v in raw_teammates:
		if not (tm_v is Dictionary):
			continue
		var tm: Dictionary = tm_v
		if gk_picked.is_empty() and str(tm.get("position", "")).to_upper() == "GK":
			gk_picked = tm
		elif bool(tm.get("is_starter", false)):
			starters_out.append(tm)
		else:
			others_out.append(tm)
	if not gk_picked.is_empty():
		ordered_mates.append(gk_picked)
	ordered_mates.append_array(starters_out)
	ordered_mates.append_array(others_out)

	var our_slots: Array[Dictionary] = MatchConfig.get_11v11_slots(_live_formation, false)
	var opp_form: int = abs(_match_seed + int(opp_club.get("strength", 55))) % MatchConfig.FORMATION_NAMES_11.size()
	var opp_slots: Array[Dictionary] = MatchConfig.get_11v11_slots(opp_form, true)

	# Spawn Our 11 Players (Team 0)
	for i in range(11):
		var slot: Dictionary = our_slots[i]
		var fb := HD2DFootballer.new()
		var is_gk: bool = (i == 0)
		var is_user: bool = (role_str == "player" and i == 10 and not _on_bench)
		var tm_data: Dictionary = ordered_mates[i] if i < ordered_mates.size() else {}
		var sp_key: String = str(tm_data.get("sprite_key", "teammate_a" if (i % 2 == 0) else "teammate_b"))
		var sp_path: String = "res://assets/sprites/gk.png" if is_gk else ("res://assets/sprites/player.png" if is_user else "res://assets/sprites/%s.png" % sp_key)
		var p_name: String = GameState.player_name if is_user else (str(tm_data["name"]) if tm_data.has("name") else "%s #%d" % [str(slot["role"]), i + 1])

		var stats: Dictionary = _build_slot_stats(my_ovr, slot, _rng)
		if is_user:
			var ps: Dictionary = _ctx.get("player_stats", {})
			for k in ps.keys():
				stats[k] = ps[k]
		elif not tm_data.is_empty():
			for k in ["pace", "shooting", "passing", "stamina"]:
				if tm_data.has(k):
					stats[k] = tm_data[k]

		var pass_w: float = float(tm_data.get("pass_willingness", 0.74))
		var instr: String = str(tm_data.get("instruction", "balanced"))
		var mind: PlayerMindProfile = PlayerMindProfile.build_for_player(str(slot["archetype"]), stats, _match_seed, i)

		fb.setup(0, p_name, sp_path, slot["pos"], is_user, is_gk, my_col, stats, pass_w, str(tm_data.get("id", "")), instr)
		fb.configure_tactics(str(slot["role"]), str(slot["line"]), float(slot["leash"]), mind, i % 4)
		if is_user:
			var p_hunger: int = int(stats.get("hunger", 80))
			var p_morale: int = int(stats.get("morale", 70))
			if p_hunger < 25:
				fb.current_stamina = 62.0
			if p_morale < 35:
				fb.stat_shoot = maxf(35.0, fb.stat_shoot - 12.0)
			_user_player = fb
		add_child(fb)
		_players.append(fb)

	# Spawn Opponent 11 Players (Team 1)
	var disc_sum: float = 0.0
	for i in range(11):
		var slot: Dictionary = opp_slots[i]
		var fb := HD2DFootballer.new()
		var is_gk: bool = (i == 0)
		var sp_path: String = "res://assets/sprites/opponent_gk.png" if is_gk else "res://assets/sprites/opponent.png"
		var opp_stats: Dictionary = _build_slot_stats(opp_ovr + int(float(_diff_meta.get("exec_bonus", 0.0)) * 0.4), slot, _rng)
		var mind: PlayerMindProfile = PlayerMindProfile.build_for_player(str(slot["archetype"]), opp_stats, _match_seed + 503, i + 11)
		disc_sum += mind.tactical_discipline

		fb.setup(1, "%s #%d" % [str(slot["role"]), i + 1], sp_path, slot["pos"], false, is_gk, opp_col, opp_stats, 0.78)
		fb.configure_tactics(str(slot["role"]), str(slot["line"]), float(slot["leash"]), mind, (i + 2) % 4)
		add_child(fb)
		_players.append(fb)
	_avg_opp_discipline = disc_sum / 11.0


func _build_slot_stats(base_ovr: int, slot: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var line: String = str(slot.get("line", "MID"))
	var b: float = clampf(float(base_ovr) + rng.randf_range(-5.0, 5.0), 36.0, 94.0)
	var s: Dictionary = {
		"pace": b, "shooting": b - 4.0, "passing": b, "dribbling": b - 2.0,
		"defending": b - 4.0, "control": b, "gk_reflex": 40.0, "stamina": clampf(b + 4.0, 45.0, 96.0),
	}
	match line:
		"GK":
			s["gk_reflex"] = clampf(b + 5.0, 42.0, 96.0)
			s["defending"] = clampf(b + 2.0, 40.0, 92.0)
			s["pace"] = clampf(b - 10.0, 38.0, 82.0)
		"DEF":
			s["defending"] = clampf(b + 6.0, 42.0, 96.0)
			s["shooting"] = clampf(b - 14.0, 32.0, 78.0)
		"MID":
			s["passing"] = clampf(b + 5.0, 42.0, 96.0)
			s["control"] = clampf(b + 4.0, 42.0, 96.0)
		"FWD":
			s["shooting"] = clampf(b + 7.0, 44.0, 97.0)
			s["pace"] = clampf(b + 4.0, 42.0, 96.0)
			s["dribbling"] = clampf(b + 4.0, 42.0, 96.0)
			s["defending"] = clampf(b - 16.0, 30.0, 72.0)
	return s


func _apply_live_formation(new_formation: int) -> void:
	_live_formation = clampi(new_formation, 0, MatchConfig.FORMATION_NAMES_11.size() - 1)
	GameState.tactics["formation"] = _live_formation
	var slots: Array[Dictionary] = MatchConfig.get_11v11_slots(_live_formation, _rules.second_half)
	var idx: int = 0
	for p: HD2DFootballer in _players:
		if p.team_id == 0 and idx < slots.size():
			p.set_home_anchor(slots[idx]["pos"])
			p.zone_leash_radius = float(slots[idx]["leash"])
			idx += 1
	var fname: String = MatchConfig.FORMATION_NAMES_11[_live_formation]
	if _coach_info_lbl:
		_coach_info_lbl.text = "คุมข้างสนาม 11v11: %s\nสั่งแท็กติก/เปลี่ยนแผนสดด้านล่าง" % fname
	if _formation_btn:
		_formation_btn.text = "แผน: %s" % fname.split(" ")[0]


func _build_hud() -> void:
	_meta_overlay = MetaOverlay.new()
	add_child(_meta_overlay)

	# 3D Spatial Aim Arrow & 6-Dot Magnus Shot Trajectory Arc
	_aim_arrow = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.45, 0.60, 0.14)
	_aim_arrow.mesh = prism
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(0.98, 0.86, 0.28, 0.92)
	amat.emission_enabled = true
	amat.emission = Color(0.98, 0.86, 0.28)
	amat.emission_energy_multiplier = 1.8
	_aim_arrow.material_override = amat
	_aim_arrow.visible = false
	add_child(_aim_arrow)

	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.albedo_color = Color(1.0, 0.42, 0.30, 0.92)
	dot_mat.emission_enabled = true
	dot_mat.emission = Color(1.0, 0.48, 0.28)
	dot_mat.emission_energy_multiplier = 2.0
	for _di in range(6):
		var dm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		dm.mesh = sm
		dm.material_override = dot_mat
		dm.visible = false
		add_child(dm)
		_arc_dots.append(dm)

	# Layer 20 HUD & Layer 40 Modals (strictly using set_anchors_and_offsets_preset!)
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 20
	add_child(_hud_layer)

	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 40
	add_child(_modal_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIFactory.apply_safe_area_margin(margin, 10)
	_hud_layer.add_child(margin)

	var root_box := Control.new()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_box)

	var role_str: String = str(_ctx.get("role", "player"))
	var role_accent: Color = UIFactory.get_role_accent(role_str)

	# Top Broadcast Scoreboard Pill
	var sb_panel := PanelContainer.new()
	sb_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, role_accent, 14, 8))
	sb_panel.anchor_left = 0.5
	sb_panel.anchor_right = 0.5
	sb_panel.offset_left = -265
	sb_panel.offset_right = 265
	sb_panel.offset_top = 0
	sb_panel.custom_minimum_size = Vector2(440, 52)
	root_box.add_child(sb_panel)

	var sb_h := HBoxContainer.new()
	sb_h.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_h.add_theme_constant_override("separation", 12)
	sb_panel.add_child(sb_h)

	_score_lbl = UIFactory.make_label("", 18, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER)
	_score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_lbl.clip_text = true
	_score_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sb_h.add_child(_score_lbl)

	var clock_pill := PanelContainer.new()
	clock_pill.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_OBSIDIAN, UITokens.COL_GOLD, 8, 5, false))
	sb_h.add_child(clock_pill)
	_clock_lbl = UIFactory.make_label("00'", 17, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_clock_lbl.custom_minimum_size = Vector2(46, 0)
	clock_pill.add_child(_clock_lbl)

	# Top-Right Controls: Camera + Speed + Skip + Audio (>= 48px touch targets)
	var top_r := HBoxContainer.new()
	top_r.anchor_left = 1.0
	top_r.anchor_right = 1.0
	top_r.offset_left = -410
	top_r.offset_right = 0
	top_r.offset_top = 2
	top_r.offset_bottom = 52
	top_r.alignment = BoxContainer.ALIGNMENT_END
	top_r.add_theme_constant_override("separation", 6)
	root_box.add_child(top_r)

	_cam_btn = UIFactory.make_button("กล้อง: %s" % CAMERA_NAMES[_camera_mode], UITokens.BG_ELEVATED, 48, 12)
	_cam_btn.custom_minimum_size = Vector2(114, 48)
	_cam_btn.pressed.connect(_cycle_camera_mode)
	top_r.add_child(_cam_btn)

	var speed_btn := UIFactory.make_button("1x", UITokens.COL_INFO, 48, 14, "speed")
	speed_btn.custom_minimum_size = Vector2(68, 48)
	speed_btn.pressed.connect(func() -> void:
		_sim_speed = 2.0 if _sim_speed < 1.5 else 1.0
		speed_btn.text = "%dx" % int(_sim_speed)
	)
	top_r.add_child(speed_btn)

	var sim_btn := UIFactory.make_button("ข้ามจบ", UITokens.COL_WARNING, 48, 13)
	sim_btn.custom_minimum_size = Vector2(96, 48)
	sim_btn.pressed.connect(_fast_finish_match)
	top_r.add_child(sim_btn)

	_audio_btn = UIFactory.make_button("เสียง", UITokens.BG_ELEVATED, 48, 13, "audio")
	_audio_btn.name = "MatchAudioButton"
	_audio_btn.custom_minimum_size = Vector2(88, 48)
	_audio_btn.pressed.connect(_open_audio_modal)
	top_r.add_child(_audio_btn)

	# Top-Left Role-Specific Card
	var tl_panel := UIFactory.make_accent_card(role_accent, 9)
	tl_panel.offset_left = 0
	tl_panel.offset_top = 0
	tl_panel.custom_minimum_size = Vector2(272, 0)
	root_box.add_child(tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_v)
	tl_v.add_child(UIFactory.make_role_badge(role_str))

	if role_str == "player":
		_stamina_bar = UIFactory.make_progress_bar(100.0, 100.0, UITokens.COL_SUCCESS, 11)
		tl_v.add_child(_stamina_bar)
		_charge_bar = UIFactory.make_progress_bar(0.0, 100.0, UITokens.COL_DANGER, 9)
		tl_v.add_child(_charge_bar)
		_player_target_lbl = UIFactory.make_label("เรตติ้ง 6.2 | ยิง 0 • แอสซิสต์ 0", 12, UITokens.COL_GOLD)
		tl_v.add_child(_player_target_lbl)
		_context_hint_lbl = UIFactory.make_label("โหมดคุมตัวเดียว 11v11 (EA FC)", 11, UITokens.TEXT_MUTED)
		tl_v.add_child(_context_hint_lbl)
		_team_press_btn = UIFactory.make_button("สั่งทีมเพรสสูง [T]", UITokens.COL_WARNING, 48, 12)
		_team_press_btn.pressed.connect(_trigger_team_press)
		tl_v.add_child(_team_press_btn)
	elif role_str == "coach":
		_coach_info_lbl = UIFactory.make_body_label(
			"คุมข้างสนาม 11v11: %s\nสั่งแท็กติก/เปลี่ยนแผนสดด้านล่าง" % MatchConfig.FORMATION_NAMES_11[_live_formation],
			13, UITokens.TEXT_PRIMARY
		)
		tl_v.add_child(_coach_info_lbl)
	else:
		var club: Dictionary = GameState.get_current_club()
		var est_fin: Dictionary = EconomyEngine.compute_weekly_club_finances(club, _is_home, GameState.win_streak)
		_vip_est_ticket = int(est_fin["ticket_income"])
		_vip_lbl = UIFactory.make_body_label("", 13, UITokens.COL_GOLD)
		tl_v.add_child(_vip_lbl)
		_update_vip_telemetry()

	# Translucent 2D Tactical Pitch Radar (Bottom-Center, cleanly between Left Joystick & Right Cluster!)
	_radar = MatchRadar2D.new()
	_radar.name = "MatchRadar2D"
	_radar.anchor_left = 0.5
	_radar.anchor_right = 0.5
	_radar.anchor_top = 1.0
	_radar.anchor_bottom = 1.0
	var radar_bottom: float = -72.0 if role_str == "coach" else (-44.0 if (EditionConfig.is_pc_extended() and not EditionConfig.should_show_touch_controls()) else -10.0)
	_radar.offset_left = -108.0
	_radar.offset_right = 108.0
	_radar.offset_top = radar_bottom - 136.0
	_radar.offset_bottom = radar_bottom
	_radar.bind_match(_players, _ball, _user_player, _rules, _second_press)
	root_box.add_child(_radar)

	# PC Extended Live Analytics Box
	if EditionConfig.has_match_analytics_heatmap():
		var ana_p := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.COL_INFO, 8, 9)
		ana_p.offset_left = 0
		ana_p.offset_top = 196 if role_str == "player" else 132
		ana_p.custom_minimum_size = Vector2(272, 0)
		root_box.add_child(ana_p)
		_analytics_lbl = UIFactory.make_body_label("สถิติ 11v11 สด", 12, UITokens.TEXT_PRIMARY)
		ana_p.add_child(_analytics_lbl)

	# COACH-ONLY Touchline Tactical Shout + Live 11v11 Formation Bar
	if role_str == "coach":
		_coach_bar = HBoxContainer.new()
		_coach_bar.anchor_left = 0.5
		_coach_bar.anchor_right = 0.5
		_coach_bar.anchor_top = 1.0
		_coach_bar.anchor_bottom = 1.0
		_coach_bar.offset_left = -390
		_coach_bar.offset_right = 390
		_coach_bar.offset_top = -62
		_coach_bar.offset_bottom = -8
		_coach_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_coach_bar.add_theme_constant_override("separation", 8)
		root_box.add_child(_coach_bar)

		var shouts: Array[Dictionary] = [
			{"label": "รับแน่น", "m": 0, "p": 0, "col": UITokens.COL_INFO, "icon": "tactics"},
			{"label": "สมดุล", "m": 1, "p": 1, "col": UITokens.COL_SUCCESS, "icon": "whistle"},
			{"label": "บุกเต็มตัว", "m": 2, "p": 2, "col": UITokens.COL_DANGER, "icon": "ball"},
		]
		for sh: Dictionary in shouts:
			var b := UIFactory.make_button(str(sh["label"]), sh["col"], 50, 14, str(sh["icon"]))
			b.custom_minimum_size = Vector2(124, 50)
			b.pressed.connect(func() -> void:
				AudioManager.play_sfx("sfx_whistle")
				_live_mentality = int(sh["m"])
				_live_pressing = int(sh["p"])
				_show_banner("สั่งการข้างสนาม: %s" % str(sh["label"]), 1.6)
			)
			_coach_bar.add_child(b)

		_shout_boost_btn = UIFactory.make_button("ปลุกใจทีม!", UITokens.COL_WARNING, 50, 14, "energy")
		_shout_boost_btn.custom_minimum_size = Vector2(140, 50)
		_shout_boost_btn.pressed.connect(func() -> void:
			if _shout_cooldown > 0.0:
				return
			_shout_cooldown = 12.0
			AudioManager.play_sfx("sfx_whistle")
			for p: HD2DFootballer in _players:
				if p.team_id == 0 and not p.red_card:
					p.current_stamina = minf(100.0, p.current_stamina + 25.0)
					p.show_bubble("ลุยเลย!", Color(0.5, 1.0, 0.6), 1.3)
			_show_banner("โค้ชตะโกนปลุกใจ! ลูกทีมทั้ง 11 คนฮึกเหิมขึ้น!", 1.6)
		)
		_coach_bar.add_child(_shout_boost_btn)

		_formation_btn = UIFactory.make_button("แผน: %s" % MatchConfig.FORMATION_NAMES_11[_live_formation].split(" ")[0], UITokens.BG_ELEVATED, 50, 14, "tactics")
		_formation_btn.custom_minimum_size = Vector2(148, 50)
		_formation_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_tab")
			_apply_live_formation((_live_formation + 1) % MatchConfig.FORMATION_NAMES_11.size())
			_show_banner("เปลี่ยนแผน 11v11: %s" % MatchConfig.FORMATION_NAMES_11[_live_formation], 1.6)
		)
		_coach_bar.add_child(_formation_btn)

	# Bench notification banner if Coach benched the Player
	if _on_bench:
		_bench_panel = PanelContainer.new()
		_bench_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.28, 0.08, 0.10, 0.94), UITokens.COL_DANGER, 12, 12))
		_bench_panel.anchor_left = 0.5
		_bench_panel.anchor_right = 0.5
		_bench_panel.anchor_top = 1.0
		_bench_panel.anchor_bottom = 1.0
		_bench_panel.offset_left = -310
		_bench_panel.offset_right = 310
		_bench_panel.offset_top = -260
		_bench_panel.offset_bottom = -156
		root_box.add_child(_bench_panel)
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 8)
		_bench_panel.add_child(bv)
		bv.add_child(UIFactory.make_body_label("โค้ชจับคุณนั่งสำรอง! (ความสัมพันธ์โค้ชหรือความฟิตต่ำ) — จะได้ลงนาที 60'", 15, Color(1.0, 0.85, 0.55), HORIZONTAL_ALIGNMENT_CENTER))
		var sub_fast := UIFactory.make_button("เร่งเวลาถึงนาทีเปลี่ยนตัวลงสนาม (60')", UITokens.COL_WARNING, 48, 15, "speed")
		sub_fast.pressed.connect(func() -> void:
			_elapsed = maxf(_elapsed, _match_seconds_total * 0.65)
		)
		bv.add_child(sub_fast)

	# Center Event / Goal / Rules Banner
	_banner_lbl = UIFactory.make_body_label("", 28, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_lbl.anchor_left = 0.5
	_banner_lbl.anchor_right = 0.5
	_banner_lbl.anchor_top = 0.19
	_banner_lbl.offset_left = -460
	_banner_lbl.offset_right = 460
	_banner_lbl.add_theme_constant_override("outline_size", 8)
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.10))
	_banner_lbl.visible = false
	root_box.add_child(_banner_lbl)

	# Player Mode Controls: Touch Controls (Layer 25) + PC Extended Key Legend
	if role_str == "player":
		_touch_ui = TouchControlsOverlay.new()
		_touch_ui.control_mode = "match"
		add_child(_touch_ui)
		if _on_bench:
			_touch_ui.visible = false
		if EditionConfig.is_pc_extended() and not EditionConfig.should_show_touch_controls():
			var pc_keys := PanelContainer.new()
			pc_keys.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.04, 0.06, 0.11, 0.84), Color(0.24, 0.30, 0.42, 0.6), 8, 5, false))
			pc_keys.anchor_left = 0.5
			pc_keys.anchor_right = 0.5
			pc_keys.anchor_top = 1.0
			pc_keys.anchor_bottom = 1.0
			pc_keys.offset_left = -440
			pc_keys.offset_right = 440
			pc_keys.offset_top = -36
			pc_keys.offset_bottom = 0
			pc_keys.add_child(UIFactory.make_label("[WASD] วิ่ง • [J/Space] ส่ง/แทง/ขอบอล/แย่ง • [K] ยิง/สไลด์/สั่งยิง • [Q] โยน/ขอทะลุ/เพื่อนเพรส 4วิ • [R/G] สกิล/ขอโยน/เรียกโกล์ • [T] เพรสทีม • [C] กล้อง", 11, UITokens.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
			root_box.add_child(pc_keys)

	_perf_overlay = PerfOverlay.new()
	add_child(_perf_overlay)

	_update_scoreboard_text()


func _trigger_team_press() -> void:
	if _team_press_cooldown > 0.0 or _match_over:
		return
	_team_press_timer = 8.0
	_team_press_cooldown = 18.0
	AudioManager.play_sfx("sfx_whistle")
	if is_instance_valid(_user_player):
		_user_player.show_bubble("ดันขึ้นเพรสทั้งทีม!", Color(1.0, 0.78, 0.32), 1.4)
	_show_banner("สั่งทีมเพรสสูงทั้งแผง 8 วินาที! (ระวังเสียแรงและหลุดโซน)", 1.7)


func _apply_graphics_quality(q: int) -> void:
	SettingsManager.apply_runtime_performance(get_viewport())
	var use_blob: bool = (q == SettingsManager.GraphicsQuality.LOW)
	var use_lights: bool = SettingsManager.use_secondary_lights()
	if _dir_light:
		_dir_light.shadow_enabled = not use_blob
	if _world_env and _world_env.environment:
		_world_env.environment.glow_enabled = SettingsManager.use_glow()
	for fl: SpotLight3D in _flood_lights:
		if is_instance_valid(fl):
			fl.visible = use_lights
	for p: HD2DFootballer in _players:
		p.apply_shadow_quality(use_blob)
	_refresh_nameplate_visibility()


func _refresh_nameplate_visibility() -> void:
	var show_all: bool = SettingsManager.show_ai_nameplates()
	var owner_p: Node = _ball.owner_player if _ball else null
	for p: HD2DFootballer in _players:
		p.set_nameplate_visible(show_all or p == _user_player or p == owner_p or p.is_pressing_assigned)


func _show_banner(text: String, duration: float = 2.0) -> void:
	if not _banner_lbl:
		return
	_banner_lbl.text = text
	_banner_lbl.visible = true
	var t: SceneTreeTimer = get_tree().create_timer(duration)
	t.timeout.connect(func() -> void:
		if is_instance_valid(_banner_lbl) and _banner_lbl.text == text:
			_banner_lbl.visible = false
	)


func _physics_process(delta: float) -> void:
	if _match_over:
		return

	if _goal_pause_timer > 0.0:
		_goal_pause_timer -= delta
		_update_camera(delta)
		return

	if _shout_cooldown > 0.0:
		_shout_cooldown = maxf(0.0, _shout_cooldown - delta)
		if is_instance_valid(_shout_boost_btn):
			var secs: int = int(ceili(_shout_cooldown)) if _shout_cooldown > 0.05 else 0
			if secs != _last_shout_secs:
				_last_shout_secs = secs
				_shout_boost_btn.disabled = secs > 0
				_shout_boost_btn.text = ("รอปลุกใจ (%dวิ)" % secs) if secs > 0 else "ปลุกใจทีม!"

	if _team_press_timer > 0.0:
		_team_press_timer = maxf(0.0, _team_press_timer - delta)
	if _team_press_cooldown > 0.0:
		_team_press_cooldown = maxf(0.0, _team_press_cooldown - delta)
	if is_instance_valid(_team_press_btn):
		if _team_press_timer > 0.0:
			_team_press_btn.disabled = true
			_team_press_btn.text = "กำลังเพรสทีม (%dวิ)" % int(ceili(_team_press_timer))
		elif _team_press_cooldown > 0.0:
			_team_press_btn.disabled = true
			_team_press_btn.text = "รอเพรสทีม (%dวิ)" % int(ceili(_team_press_cooldown))
		else:
			_team_press_btn.disabled = false
			_team_press_btn.text = "สั่งทีมเพรสสูง [T]"

	# Capture one-shot edge actions once per frame (never double-fires on 2x substeps!)
	var call_pressed: bool = Input.is_action_just_pressed(&"action_call_ball")
	var pass_pressed: bool = Input.is_action_just_pressed(&"action_pass")
	var shoot_just_pressed: bool = Input.is_action_just_pressed(&"action_shoot")
	var tac2_pressed: bool = Input.is_action_just_pressed(&"action_tactical_2")
	var team_press_pressed: bool = Input.is_action_just_pressed(&"action_team_press")
	if team_press_pressed:
		_trigger_team_press()

	_sim_accum += minf(delta, 0.05) * _sim_speed
	var steps: int = 0
	while _sim_accum >= FIXED_DT and steps < MAX_SUBSTEPS:
		_sim_accum -= FIXED_DT
		steps += 1
		var first: bool = (steps == 1)
		_step_match_fixed(
			FIXED_DT,
			call_pressed and first,
			pass_pressed and first,
			shoot_just_pressed and first,
			tac2_pressed and first
		)
		if _match_over or _goal_pause_timer > 0.0:
			_sim_accum = 0.0
			break

	_update_camera(delta)
	_update_live_hud(delta)


func _step_match_fixed(
	dt: float,
	call_pressed: bool = false,
	pass_pressed: bool = false,
	shoot_just_pressed: bool = false,
	tac2_pressed: bool = false
) -> void:
	_tick_count += 1

	# 1. Handle Set-Piece / Halftime / Offside / Foul Restart Pauses cleanly
	if _rules.phase != MatchRulesEngine.Phase.LIVE_PLAY:
		if _rules.step_timers(dt):
			_execute_rules_restart()
		return

	_elapsed += dt
	var minute: int = clampi(int((_elapsed / _match_seconds_total) * 90.0), 0, 90)
	if minute != _last_clock_minute:
		_last_clock_minute = minute
		_clock_lbl.text = "%02d'" % minute

	# Halftime at 45'! Switch attacking sides + recover stamina +18%
	if not _halftime_done and minute >= 45:
		_halftime_done = true
		var ht: Dictionary = _rules.trigger_halftime()
		_second_press.clear()
		for p: HD2DFootballer in _players:
			p.mirror_for_second_half()
			p.current_stamina = minf(100.0, p.current_stamina + 18.0)
			p.global_position = p.home_anchor
			p.velocity = Vector3.ZERO
		_ball.reset_center()
		AudioManager.play_sfx("sfx_whistle")
		_show_banner(str(ht["banner"]), 2.0)
		return

	# Sub in benched player at minute 60'
	if _on_bench and minute >= 60 and not _benched_notified:
		_benched_notified = true
		_on_bench = false
		if is_instance_valid(_bench_panel):
			_bench_panel.visible = false
		if _touch_ui and not is_instance_valid(_audio_modal):
			_touch_ui.visible = EditionConfig.should_show_touch_controls()
		for p: HD2DFootballer in _players:
			if p.team_id == 0 and not p.is_goalkeeper and not p.red_card and p.line_group == "FWD":
				p.set_user_controlled(true, GameState.player_name, "res://assets/sprites/player.png")
				var p_stats: Dictionary = _ctx.get("player_stats", {})
				if not p_stats.is_empty():
					p.stat_pace = float(p_stats.get("pace", p.stat_pace))
					p.stat_shoot = float(p_stats.get("shooting", p.stat_shoot))
					p.stat_pass = float(p_stats.get("passing", p.stat_pass))
					p.stat_stamina = float(p_stats.get("stamina", p.stat_stamina))
				_user_player = p
				if _radar:
					_radar.set_user_player(p)
				p.show_bubble("ลงสนามแล้ว!", Color(0.4, 1.0, 0.5), 2.0)
				break
		AudioManager.play_sfx("sfx_whistle")
		_show_banner("เปลี่ยนตัวนาที 60'! คุณถูกส่งลงสนามแล้ว!", 2.2)

	if _elapsed >= _match_seconds_total:
		_finish_match()
		return

	# Update Second-Man Press Controller (4s minimum + zone leash + overload recovery)
	var sp_status: Dictionary = _second_press.update(dt, _ball.owner_player, _ball.global_position, _players, 0)

	# Compute anti-clumping defensive assignments (1 Primary Presser + 1 Cover per team!)
	var assign0: Dictionary = FootballerBrain.compute_defensive_assignments(_players, _ball, 0, _user_player, _second_press.presser)
	var assign1: Dictionary = FootballerBrain.compute_defensive_assignments(_players, _ball, 1, null, null)

	# Process User Player (EA FC 3-Context Player-Lock)
	if is_instance_valid(_user_player) and not _on_bench and not _user_player.red_card:
		_process_user_player(dt, call_pressed, pass_pressed, shoot_just_pressed, tac2_pressed)

	# Process all 21-22 AI players with staggered 15 Hz Utility Brain & 60 Hz Steering
	var stam_mult: float = float(_weather_meta.get("stamina_mult", 1.0))
	var eff_pressing0: int = 2 if _team_press_timer > 0.0 else _live_pressing
	for p: HD2DFootballer in _players:
		if p.red_card:
			continue
		if p != _user_player:
			_process_ai_player(p, dt, assign0 if p.team_id == 0 else assign1, sp_status, eff_pressing0, stam_mult)
		_check_ball_pickup(p)

	# Track possession
	if is_instance_valid(_ball.owner_player):
		var op: HD2DFootballer = _ball.owner_player as HD2DFootballer
		if op.team_id == 0:
			_poss_us_time += dt
		else:
			_poss_them_time += dt

	# Step Magnus & Swept Ball Physics + Check Goals & Official Out-of-Bounds Rules!
	var goal_result: int = _ball.step_physics(dt)
	if goal_result != 0:
		_on_goal_scored(goal_result)
		return

	if not _ball.last_event.is_empty():
		var ev_type: String = str(_ball.last_event.get("type", ""))
		if ev_type == "hit_post":
			_shake_amount = maxf(_shake_amount, 0.30)
			_show_banner("ชนเสา/คาน!! เฉียดไปนิดเดียว!", 1.3)
		else:
			var rule_res: Dictionary = _rules.process_ball_event(_ball.last_event)
			if bool(rule_res.get("triggered", false)):
				_second_press.clear()
				AudioManager.play_sfx("sfx_whistle")
				_show_banner(str(rule_res["banner"]), 1.4)


func _execute_rules_restart() -> void:
	var prev_phase: int = _rules.phase
	var r_team: int = _rules.restart_team
	var r_pos: Vector3 = _rules.restart_pos
	_rules.phase = MatchRulesEngine.Phase.LIVE_PLAY
	_second_press.clear()

	if prev_phase == MatchRulesEngine.Phase.HALFTIME or prev_phase == MatchRulesEngine.Phase.KICKOFF:
		_ball.reset_center()
		AudioManager.play_sfx("sfx_whistle")
		return

	# Place ball at restart spot
	_ball.reset_center(r_pos)

	# Special Dramatic Case: PENALTY KICK!
	if prev_phase == MatchRulesEngine.Phase.PENALTY_KICK:
		var taker: HD2DFootballer = _pick_set_piece_taker(r_team, r_pos, false)
		var opp_gk: HD2DFootballer = _find_team_gk(1 - r_team)
		if is_instance_valid(opp_gk):
			opp_gk.global_position = Vector3(_rules.get_defending_goal_x(1 - r_team) + _rules.get_attack_dir(1 - r_team) * 0.8, 0.0, 0.0)
		if is_instance_valid(taker):
			taker.global_position = r_pos - Vector3(_rules.get_attack_dir(r_team) * 1.4, 0.0, 0.0)
			var gx: float = _rules.get_attacking_goal_x(r_team)
			var corner_z: float = _rng.randf_range(-MatchConfig.GOAL_HALF_Z * 0.78, MatchConfig.GOAL_HALF_Z * 0.78)
			var pdir: Vector3 = (Vector3(gx, 0.0, corner_z) - r_pos).normalized()
			var sc: Dictionary = FootballerBrain.apply_execution_scatter(pdir, 24.5 + taker.stat_shoot * 0.07, taker.mind, taker.stat_shoot, taker.current_stamina, 0.3, _rng)
			_ball.kick(sc["dir"], float(sc["power"]), 2.8, taker, r_team, Vector3(0.0, _rng.randf_range(-1.5, 1.5), 0.0), false)
			taker.trigger_kick_anim()
			taker.show_bubble("ยิงจุดโทษ!", Color(1.0, 0.90, 0.30), 1.4)
			if r_team == 0:
				_shots_us += 1
			else:
				_shots_them += 1
		return

	# Throw-in / Corner Kick / Goal Kick / Free Kick / Offside Free Kick
	var prefer_gk: bool = (prev_phase == MatchRulesEngine.Phase.GOAL_KICK)
	var taker: HD2DFootballer = _pick_set_piece_taker(r_team, r_pos, prefer_gk)
	if is_instance_valid(taker):
		taker.global_position = Vector3(
			clampf(r_pos.x, -MatchConfig.PITCH_HALF_X + 0.8, MatchConfig.PITCH_HALF_X - 0.8),
			0.0,
			clampf(r_pos.z, -MatchConfig.PITCH_HALF_Z + 0.8, MatchConfig.PITCH_HALF_Z - 0.8)
		)
		# Push nearby opponents back >= 8m for fair restart!
		for op: HD2DFootballer in _players:
			if op.team_id != r_team and not op.red_card and op.global_position.distance_to(r_pos) < 8.5:
				var push_d: Vector3 = (op.global_position - r_pos)
				if push_d.length_squared() < 0.01:
					push_d = Vector3(-_rules.get_attack_dir(r_team), 0.0, 0.2)
				op.global_position = r_pos + push_d.normalized() * 9.0
				op.global_position.x = clampf(op.global_position.x, -MatchConfig.PITCH_HALF_X + 1.0, MatchConfig.PITCH_HALF_X - 1.0)
				op.global_position.z = clampf(op.global_position.z, -MatchConfig.PITCH_HALF_Z + 1.0, MatchConfig.PITCH_HALF_Z - 1.0)

		if prev_phase == MatchRulesEngine.Phase.CORNER_KICK:
			# Whip corner cross into box with Magnus curl!
			var gx: float = _rules.get_attacking_goal_x(r_team)
			var box_spot := Vector3(gx - _rules.get_attack_dir(r_team) * 10.5, 0.0, _rng.randf_range(-5.5, 5.5))
			var cdir: Vector3 = (box_spot - r_pos).normalized()
			var curl_y: float = -3.8 if r_pos.z > 0.0 else 3.8
			_ball.kick(cdir, 21.5, 6.8, taker, r_team, Vector3(0.0, curl_y, 0.0), false)
			taker.trigger_kick_anim()
		elif prev_phase == MatchRulesEngine.Phase.GOAL_KICK:
			var gdir: Vector3 = Vector3(_rules.get_attack_dir(r_team), 0.0, _rng.randf_range(-0.4, 0.4)).normalized()
			_ball.kick(gdir, 25.0, 7.6, taker, r_team, Vector3.ZERO, false)
			taker.trigger_kick_anim()
		else:
			# Throw-in / Free Kick / Offside: give taker clean possession or immediate pass!
			_ball.owner_player = taker
			_ball.record_touch(taker, r_team)
			taker.ai_think_timer = 0.25


func _pick_set_piece_taker(team_id: int, spot: Vector3, prefer_gk: bool) -> HD2DFootballer:
	if prefer_gk:
		var gk: HD2DFootballer = _find_team_gk(team_id)
		if is_instance_valid(gk):
			return gk
	var best: HD2DFootballer = null
	var best_d: float = 99999.0
	for p: HD2DFootballer in _players:
		if p.team_id != team_id or p.red_card or p.is_goalkeeper:
			continue
		var d: float = p.global_position.distance_to(spot)
		if d < best_d:
			best_d = d
			best = p
	return best


func _find_team_gk(team_id: int) -> HD2DFootballer:
	for p: HD2DFootballer in _players:
		if p.team_id == team_id and p.is_goalkeeper and not p.red_card:
			return p
	return null


func _process_user_player(
	dt: float,
	call_pressed: bool = false,
	pass_pressed: bool = false,
	shoot_just_pressed: bool = false,
	tac2_pressed: bool = false
) -> void:
	var move_v: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var sprinting: bool = Input.is_action_pressed(&"action_sprint")
	var stam_mult: float = float(_weather_meta.get("stamina_mult", 1.0))
	var spd: float = _user_player.get_move_speed(sprinting)
	_user_player.move_planar(Vector3(move_v.x, 0.0, move_v.y), spd, dt, sprinting, stam_mult)

	var has_ball: bool = (_ball.owner_player == _user_player)
	var ball_owner_fb: HD2DFootballer = _ball.owner_player as HD2DFootballer if is_instance_valid(_ball.owner_player) else null
	var teammate_has_ball: bool = is_instance_valid(ball_owner_fb) and ball_owner_fb != _user_player and ball_owner_fb.team_id == 0
	var atk_dir: float = _rules.get_attack_dir(0)

	# =========================================================================
	# CONTEXT A: ON-BALL (User owns the ball!)
	# =========================================================================
	if has_ball:
		# Track flank & cut-inside patterns for Live Opponent Adaptation!
		if absf(_user_player.global_position.z) > 16.0 and (_user_player.global_position.x * atk_dir) > 15.0:
			if _tick_count % 45 == 0:
				_adaptation.record_flank_attack(_user_player.global_position.z)

		# Pass button: Tap = Ground Pass, Hold (>= 0.24s) = Through Ball!
		if Input.is_action_pressed(&"action_pass"):
			_is_holding_pass = true
			_pass_hold_time += dt
		elif _is_holding_pass:
			var was_through: bool = _pass_hold_time >= 0.24
			_is_holding_pass = false
			_pass_hold_time = 0.0
			_execute_user_pass(_user_player, was_through)

		# Call button on-ball = Lob / Cross into box!
		if call_pressed:
			_execute_user_lob_cross(_user_player)

		# Tactical2 button on-ball = Skill Move / Cut-Inside Dodge!
		if tac2_pressed and _user_player.skill_cooldown <= 0.0:
			_execute_user_skill_move(_user_player, move_v, atk_dir)

		# Charge Shot + Magnus Curve!
		if Input.is_action_pressed(&"action_shoot"):
			_is_charging_shot = true
			_shot_charge = minf(100.0, _shot_charge + dt * 118.0)
		elif _is_charging_shot:
			_is_charging_shot = false
			var power: float = 16.5 + (_shot_charge / 100.0) * 14.5 + (_user_player.stat_shoot * 0.05)
			var loft: float = 2.6 + (_shot_charge / 100.0) * 4.8
			var aim: Vector3 = _user_player.facing_dir.normalized()
			var goal_pos := Vector3(_rules.get_attacking_goal_x(0), 0.0, 0.0)
			var to_goal: Vector3 = (goal_pos - _user_player.global_position).normalized()
			if aim.dot(to_goal) > 0.30:
				aim = aim.lerp(to_goal, 0.42).normalized()
			# Magnus Curve spin based on perpendicular stick input!
			var cross_y: float = aim.cross(Vector3(move_v.x, 0.0, move_v.y)).y
			var spin_v := Vector3(0.0, clampf(cross_y * 6.5, -5.0, 5.0), 0.0)
			var press_u: float = FootballerBrain.compute_pressure_on_player(_user_player, _players)
			var sc: Dictionary = FootballerBrain.apply_execution_scatter(aim, power, _user_player.mind, _user_player.stat_shoot, _user_player.current_stamina, press_u * 0.45, _rng)
			_ball.kick(sc["dir"], float(sc["power"]), loft, _user_player, 0, spin_v, false)
			_user_player.trigger_kick_anim()
			_shots_us += 1
			_shake_amount = 0.24
			_shot_charge = 0.0
		return

	# Reset on-ball charge state when off-ball
	_is_holding_pass = false
	_pass_hold_time = 0.0
	_is_charging_shot = false
	_shot_charge = 0.0

	# =========================================================================
	# CONTEXT B: OFF-BALL ATTACKING (Teammate owns the ball!)
	# =========================================================================
	if teammate_has_ball:
		if pass_pressed:
			_issue_offball_call(ball_owner_fb, AICallEvaluator.CallType.GROUND_PASS, atk_dir)
		elif call_pressed:
			_adaptation.record_through_call()
			_issue_offball_call(ball_owner_fb, AICallEvaluator.CallType.THROUGH_BALL, atk_dir)
		elif tac2_pressed:
			_issue_offball_call(ball_owner_fb, AICallEvaluator.CallType.LOB_CROSS, atk_dir)
		elif shoot_just_pressed:
			_issue_offball_call(ball_owner_fb, AICallEvaluator.CallType.CALL_SHOOT, atk_dir)
		return

	# =========================================================================
	# CONTEXT C: OFF-BALL DEFENDING (Opponent has ball or loose ball!)
	# =========================================================================
	if pass_pressed:
		_attempt_tackle(_user_player, false)
	elif shoot_just_pressed:
		_attempt_tackle(_user_player, true)
	elif call_pressed:
		var sp_res: Dictionary = _second_press.request_press(_ball.owner_player, _ball.global_position, _players, 0, _user_player)
		AudioManager.play_sfx("sfx_click")
		if bool(sp_res["ok"]):
			var pr: HD2DFootballer = sp_res["presser"] as HD2DFootballer
			_user_player.show_bubble("เพื่อนเข้าบีบ 4 วิ!", Color(0.35, 0.95, 1.0), 1.0)
			if is_instance_valid(pr):
				pr.show_bubble(str(sp_res["reason_th"]), Color(0.30, 0.96, 1.0), 1.4)
		else:
			_user_player.show_bubble(str(sp_res["reason_th"]), Color(1.0, 0.72, 0.45), 1.0)
	elif tac2_pressed:
		_issue_gk_rush_command()


func _issue_offball_call(carrier: HD2DFootballer, call_type: int, atk_dir: float) -> void:
	AudioManager.play_sfx("sfx_click")
	var call_labels: Array[String] = ["ขอบอลเรียด!", "แทงทะลุช่อง!", "โยนตัดหลัง!", "ซัดเลยเพื่อน!"]
	_user_player.show_bubble(call_labels[clampi(call_type, 0, 3)], Color(0.55, 0.92, 1.0), 0.9)

	var eval: Dictionary = AICallEvaluator.evaluate_offball_call(_user_player, carrier, call_type, _players, atk_dir, _rng)
	if not bool(eval["accepted"]):
		_refused_passes += 1
		carrier.show_bubble(str(eval["reason_th"]), Color(1.0, 0.44, 0.40), 1.65)
		return

	carrier.show_bubble(str(eval["reason_th"]), Color(0.45, 1.0, 0.65), 1.2)
	var target_p: Vector3 = eval["lead_pos"]
	var loft: float = float(eval["loft"])
	var dist: float = carrier.global_position.distance_to(target_p)
	var press_c: float = FootballerBrain.compute_pressure_on_player(carrier, _players)

	if call_type == AICallEvaluator.CallType.CALL_SHOOT:
		var aim_z: float = _rng.randf_range(-MatchConfig.GOAL_HALF_Z * 0.75, MatchConfig.GOAL_HALF_Z * 0.75)
		var g_dir: Vector3 = (Vector3(target_p.x, 0.0, aim_z) - carrier.global_position).normalized()
		var sc_s: Dictionary = FootballerBrain.apply_execution_scatter(g_dir, 22.0 + carrier.stat_shoot * 0.09, carrier.mind, carrier.stat_shoot, carrier.current_stamina, press_c, _rng)
		_ball.kick(sc_s["dir"], float(sc_s["power"]), loft, carrier, 0, Vector3(0.0, _rng.randf_range(-2.2, 2.2), 0.0), false)
		carrier.trigger_kick_anim()
		_shots_us += 1
	else:
		var pdir: Vector3 = (target_p - carrier.global_position).normalized()
		var pwr: float = clampf(dist * 0.85 + 7.5, 11.5, 27.5)
		var sc_p: Dictionary = FootballerBrain.apply_execution_scatter(pdir, pwr, carrier.mind, carrier.stat_pass, carrier.current_stamina, press_c, _rng)
		_rules.record_pass_offside_snapshot(carrier, _players)
		_ball.kick(sc_p["dir"], float(sc_p["power"]), loft, carrier, 0, Vector3.ZERO, true)
		carrier.trigger_kick_anim()
		_passes_us += 1


func _issue_gk_rush_command() -> void:
	var gk: HD2DFootballer = _find_team_gk(0)
	if not is_instance_valid(gk):
		return
	AudioManager.play_sfx("sfx_click")
	_user_player.show_bubble("เรียกโกล์ออกมาตัด!", Color(0.45, 0.92, 1.0), 1.0)
	var att: Node3D = _ball.owner_player if (is_instance_valid(_ball.owner_player) and (_ball.owner_player as HD2DFootballer).team_id == 1) else null
	var res: Dictionary = AICallEvaluator.evaluate_gk_rush(gk, _ball.global_position, att, _players, _rules.get_defending_goal_x(0), _rng)
	if bool(res["accepted"]):
		gk.gk_rush_timer = 2.6
		gk.gk_rush_target = res["intercept_pos"]
		gk.show_bubble(str(res["reason_th"]), Color(0.35, 1.0, 0.65), 1.5)
	else:
		gk.show_bubble(str(res["reason_th"]), Color(1.0, 0.55, 0.42), 1.65)


func _execute_user_pass(passer: HD2DFootballer, is_through: bool) -> void:
	var best: HD2DFootballer = null
	var best_score: float = -999.0
	var max_d: float = 40.0 if is_through else 30.0
	for p: HD2DFootballer in _players:
		if p == passer or p.team_id != passer.team_id or p.is_goalkeeper or p.red_card:
			continue
		var diff: Vector3 = p.global_position - passer.global_position
		var dist: float = diff.length()
		if dist < 2.2 or dist > max_d:
			continue
		var align: float = diff.normalized().dot(passer.facing_dir)
		var score: float = align * 12.0 - dist * 0.16
		if score > best_score:
			best_score = score
			best = p
	var dir: Vector3 = passer.facing_dir
	var pwr: float = 17.0
	if is_instance_valid(best):
		var lead_t: float = 0.65 if is_through else 0.24
		var tgt: Vector3 = best.global_position + best.velocity * lead_t
		if is_through:
			tgt.x += _rules.get_attack_dir(passer.team_id) * 4.5
		dir = (tgt - passer.global_position).normalized()
		pwr = clampf(passer.global_position.distance_to(tgt) * 0.85 + 7.5, 11.5, 27.0)
	var press_u: float = FootballerBrain.compute_pressure_on_player(passer, _players)
	var sc: Dictionary = FootballerBrain.apply_execution_scatter(dir, pwr, passer.mind, passer.stat_pass, passer.current_stamina, press_u * 0.4, _rng)
	_rules.record_pass_offside_snapshot(passer, _players)
	_ball.kick(sc["dir"], float(sc["power"]), 1.3 if is_through else 1.0, passer, passer.team_id, Vector3.ZERO, true)
	passer.trigger_kick_anim()
	if passer.team_id == 0:
		_passes_us += 1
		if passer == _user_player:
			_player_rating = minf(10.0, _player_rating + 0.05)
	if is_through:
		passer.show_bubble("แทงทะลุช่อง!", Color(0.55, 0.96, 1.0), 0.8)


func _execute_user_lob_cross(passer: HD2DFootballer) -> void:
	var atk_dir: float = _rules.get_attack_dir(passer.team_id)
	var target := Vector3(clampf(passer.global_position.x + atk_dir * 18.0, -MatchConfig.PITCH_HALF_X + 6.0, MatchConfig.PITCH_HALF_X - 6.0), 0.0, 0.0)
	var best: HD2DFootballer = null
	var best_s: float = -999.0
	for p: HD2DFootballer in _players:
		if p == passer or p.team_id != passer.team_id or p.is_goalkeeper or p.red_card:
			continue
		var d: float = passer.global_position.distance_to(p.global_position)
		if d < 8.0 or d > 44.0:
			continue
		var s: float = (p.global_position - passer.global_position).normalized().dot(passer.facing_dir) * 8.0 - absf(d - 22.0) * 0.12
		if s > best_s:
			best_s = s
			best = p
	if is_instance_valid(best):
		target = best.global_position + best.velocity * 0.45
	var dir: Vector3 = (target - passer.global_position).normalized()
	var d_t: float = passer.global_position.distance_to(target)
	_rules.record_pass_offside_snapshot(passer, _players)
	_ball.kick(dir, clampf(d_t * 0.72 + 9.0, 14.0, 28.0), clampf(5.5 + d_t * 0.12, 5.8, 9.2), passer, passer.team_id, Vector3(0.0, -2.5 if passer.global_position.z > 0.0 else 2.5, 0.0), true)
	passer.trigger_kick_anim()
	passer.show_bubble("เปิดบอลยาว!", Color(0.65, 0.95, 1.0), 0.9)
	_passes_us += 1


func _execute_user_skill_move(p: HD2DFootballer, move_v: Vector2, atk_dir: float) -> void:
	p.skill_cooldown = 2.4
	p.current_stamina = maxf(0.0, p.current_stamina - 8.5)
	var burst_dir: Vector3 = Vector3(move_v.x, 0.0, move_v.y).normalized() if move_v.length() > 0.1 else p.facing_dir.normalized()
	# Cut-inside dodge toward goal center if near sideline!
	if absf(p.global_position.z) > 10.0:
		burst_dir = (burst_dir + Vector3(atk_dir * 0.4, 0.0, -signf(p.global_position.z) * 0.85)).normalized()
		_adaptation.record_user_cut_inside()
	var burst_dist: float = 1.6 + (p.get_effective_stat(p.stat_dribble) / 100.0) * 1.4
	p.global_position += burst_dir * burst_dist
	p.global_position.x = clampf(p.global_position.x, -MatchConfig.PITCH_HALF_X + 0.5, MatchConfig.PITCH_HALF_X - 0.5)
	p.global_position.z = clampf(p.global_position.z, -MatchConfig.PITCH_HALF_Z + 0.5, MatchConfig.PITCH_HALF_Z - 0.5)
	p.facing_dir = burst_dir
	p.show_bubble("สับขาหลอก!", Color(1.0, 0.90, 0.32), 0.9)
	AudioManager.play_sfx("sfx_click")


func _attempt_tackle(tackler: HD2DFootballer, is_slide: bool) -> void:
	if tackler.tackle_cooldown > 0.0 or tackler.red_card:
		return
	var reach: float = 2.85 if is_slide else 2.15
	if is_slide:
		tackler.trigger_slide(tackler.facing_dir)
	else:
		tackler.tackle_cooldown = 0.72
		tackler.trigger_kick_anim()
		var lunge_dir: Vector3 = tackler.facing_dir.normalized()
		tackler.global_position += lunge_dir * 0.65
		tackler.global_position.x = clampf(tackler.global_position.x, -MatchConfig.PITCH_HALF_X + 0.5, MatchConfig.PITCH_HALF_X - 0.5)
		tackler.global_position.z = clampf(tackler.global_position.z, -MatchConfig.PITCH_HALF_Z + 0.5, MatchConfig.PITCH_HALF_Z - 0.5)

	if is_instance_valid(_ball.owner_player) and _ball.owner_player != tackler:
		var victim: HD2DFootballer = _ball.owner_player as HD2DFootballer
		if victim.team_id != tackler.team_id and tackler.global_position.distance_to(victim.global_position) < reach:
			var from_behind: bool = tackler.facing_dir.normalized().dot(victim.facing_dir.normalized()) > 0.45
			var def_eff: float = tackler.get_effective_stat(tackler.stat_defend)
			var drib_eff: float = victim.get_effective_stat(victim.stat_dribble)
			var clean_chance: float = clampf(0.56 + (def_eff - drib_eff) * 0.008 + (0.08 if is_slide else 0.0) - (0.24 if from_behind else 0.0), 0.16, 0.92)
			var won_clean: bool = _rng.randf() < clean_chance

			if won_clean:
				_ball.owner_player = tackler
				_ball.record_touch(tackler, tackler.team_id)
				_ball.pickup_cooldown = 0.25
				victim.stun_timer = 0.55 if is_slide else 0.28
				AudioManager.play_sfx("sfx_kick")
				tackler.show_bubble("สไลด์ตัดสวย!" if is_slide else "ตัดบอลสวย!", Color(0.45, 1.0, 0.68), 1.0)
				if tackler == _user_player:
					_player_rating = minf(10.0, _player_rating + 0.18)
				return

			# Mistimed tackle -> check official Foul / Card / Penalty rules!
			var foul_res: Dictionary = _rules.evaluate_tackle_foul(tackler, victim, false, is_slide, from_behind, _rng)
			if bool(foul_res.get("foul", false)):
				AudioManager.play_sfx("sfx_whistle")
				_ball.owner_player = null
				_ball.velocity = Vector3.ZERO
				victim.stun_timer = 0.75
				if tackler == _user_player:
					_player_rating = maxf(4.0, _player_rating - (0.85 if str(foul_res["card"]) != "none" else 0.35))
				_show_banner(str(foul_res["banner"]), 2.0)
				return

	AudioManager.play_sfx("sfx_click")
	if tackler == _user_player:
		tackler.show_bubble("สไลด์!" if is_slide else "เข้าสกัด!", Color(0.85, 0.90, 0.98), 0.55)


func _process_ai_player(
	p: HD2DFootballer,
	dt: float,
	team_assign: Dictionary,
	sp_status: Dictionary,
	eff_pressing0: int,
	stam_mult: float
) -> void:
	# 1. Pro Goalkeeper AI
	if p.is_goalkeeper:
		FootballerBrain.step_goalkeeper_ai(p, _ball, _rules, _players, _diff_meta, dt, _rng)
		return

	var has_ball: bool = (_ball.owner_player == p)
	var atk_dir: float = _rules.get_attack_dir(p.team_id)
	var mentality: int = _live_mentality if p.team_id == 0 else _compute_opp_mentality()
	var pressing: int = eff_pressing0 if p.team_id == 0 else 1

	# 2. Outfield AI WITH ball (8-Action Stat-Coupled Utility Brain!)
	if has_ball:
		p.ai_think_timer -= dt
		if p.ai_think_timer <= 0.0:
			var think_base: float = float(_diff_meta.get("think_delay", 0.22)) if p.team_id == 1 else 0.22
			p.ai_think_timer = clampf(think_base + _rng.randf_range(0.14, 0.42), 0.16, 0.85)
			var dec: Dictionary = FootballerBrain.evaluate_on_ball_utility(p, _players, _rules, _user_player, mentality, _rng)
			var act: String = str(dec["act"])
			var press_p: float = float(dec.get("pressure", 0.0))
			p.cached_ai_action = act

			if act == "SHOOT":
				var goal_x: float = _rules.get_attacking_goal_x(p.team_id)
				var aim_z: float = _rng.randf_range(-MatchConfig.GOAL_HALF_Z * 0.80, MatchConfig.GOAL_HALF_Z * 0.80)
				var sdir: Vector3 = (Vector3(goal_x, 0.0, aim_z) - p.global_position).normalized()
				var sc: Dictionary = FootballerBrain.apply_execution_scatter(sdir, 20.0 + p.stat_shoot * 0.11, p.mind, p.stat_shoot, p.current_stamina, press_p, _rng)
				var curl: float = _rng.randf_range(-3.2, 3.2) if (p.mind != null and p.mind.archetype == "inside_forward") else _rng.randf_range(-1.5, 1.5)
				_ball.kick(sc["dir"], float(sc["power"]), 3.4, p, p.team_id, Vector3(0.0, curl, 0.0), false)
				p.trigger_kick_anim()
				if p.team_id == 0:
					_shots_us += 1
				else:
					_shots_them += 1
				return
			elif act == "THROUGH_PASS" or act == "SHORT_PASS" or act == "SWITCH_PLAY" or act == "CROSS":
				var tgt_pos: Vector3 = dec["pos"]
				var dist: float = p.global_position.distance_to(tgt_pos)
				var pdir: Vector3 = (tgt_pos - p.global_position).normalized()
				var pwr: float = clampf(dist * 0.84 + 7.2, 11.0, 27.5)
				var loft: float = 6.5 if (act == "SWITCH_PLAY" or act == "CROSS") else (1.35 if act == "THROUGH_PASS" else 1.0)
				var sc: Dictionary = FootballerBrain.apply_execution_scatter(pdir, pwr, p.mind, p.stat_pass, p.current_stamina, press_p, _rng)
				_rules.record_pass_offside_snapshot(p, _players)
				_ball.kick(sc["dir"], float(sc["power"]), loft, p, p.team_id, Vector3.ZERO, true)
				p.trigger_kick_anim()
				if p.team_id == 0:
					_passes_us += 1
				return
			elif act == "CLEAR":
				var cdir: Vector3 = Vector3(atk_dir, 0.0, _rng.randf_range(-0.45, 0.45)).normalized()
				_ball.kick(cdir, 27.0, 8.2, p, p.team_id, Vector3.ZERO, false)
				p.trigger_kick_anim()
				p.show_bubble("เคลียร์ทิ้ง!", Color(0.95, 0.85, 0.55), 0.9)
				return

		# Continuous 60 Hz Dribble or Shield locomotion between decisions
		if p.cached_ai_action == "SHIELD_HOLD":
			p.move_planar(Vector3(-atk_dir * 0.35, 0.0, 0.0), p.get_move_speed(false) * 0.42, dt, false, stam_mult)
		else:
			var goal_t := Vector3(_rules.get_attacking_goal_x(p.team_id), 0.0, p.global_position.z * 0.55)
			if p.mind != null and p.mind.archetype == "inside_forward":
				goal_t.z = lerpf(p.global_position.z, 0.0, 0.72)
			elif p.mind != null and p.mind.archetype == "touchline_winger":
				goal_t.z = signf(p.home_anchor.z) * 26.0
			var drib: Vector3 = (goal_t - p.global_position).normalized()
			p.move_planar(drib, p.get_move_speed(false) * 0.92, dt, false, stam_mult)
		return

	# 3. Second-Man Press Override (User commanded nearest teammate to press min 4s + Zone Leash!)
	if p.team_id == 0 and is_instance_valid(_second_press.presser) and p == _second_press.presser:
		var sp_state: String = str(sp_status.get("state", "IDLE"))
		if sp_state == "RECOVER_ZONE":
			var to_z: Vector3 = p.zone_anchor - p.global_position
			p.move_planar(to_z, p.get_move_speed(true), dt, true, stam_mult)
			return
		elif sp_state == "PRESSING" or sp_state == "TAPERING":
			var inten: float = float(sp_status.get("intensity", 1.0))
			var tgt_b: Vector3 = sp_status.get("target_pos", _ball.global_position)
			# When tapering due to zone drift / overload, blend between ball carrier and own zone anchor!
			var move_pt: Vector3 = p.zone_anchor.lerp(tgt_b, inten)
			var to_m: Vector3 = move_pt - p.global_position
			var use_sp: bool = inten > 0.72
			p.move_planar(to_m, p.get_move_speed(use_sp) * lerpf(0.75, 1.0, inten), dt, use_sp, stam_mult)
			if inten >= 0.55 and is_instance_valid(_ball.owner_player) and p.global_position.distance_to(_ball.owner_player.global_position) < 1.85:
				_attempt_tackle(p, false)
			return

	# 4. Outfield AI WITHOUT Ball (Anti-Clumping: Primary Presser vs Cover vs Staggered 15 Hz Zone Shape!)
	var team_has_ball: bool = is_instance_valid(_ball.owner_player) and (_ball.owner_player as HD2DFootballer).team_id == p.team_id
	var is_primary_presser: bool = (not team_has_ball and p == team_assign["presser"])
	var is_cover: bool = (not team_has_ball and p == team_assign["cover"])

	if is_primary_presser:
		var to_b: Vector3 = _ball.global_position - p.global_position
		var press_sprint: bool = (pressing >= 2) or (to_b.length() < 12.0)
		p.move_planar(to_b, p.get_move_speed(press_sprint), dt, press_sprint, stam_mult)
		if is_instance_valid(_ball.owner_player) and to_b.length() < 1.75:
			var wants_slide: bool = (p.mind != null and p.mind.aggression > 0.76 and not p.mind.has_yellow_card and _rng.randf() < 0.18)
			_attempt_tackle(p, wants_slide)
		return

	# Staggered 4-group 15 Hz tactical repositioning (recomputes target every 4 ticks -> fast on mobile!)
	if (_tick_count % 4) == p.ai_group or p.cached_move_target == Vector3.ZERO:
		var off_t: Dictionary = FootballerBrain.compute_offball_target(
			p, _ball, _rules, team_has_ball, mentality, pressing, is_cover, _adaptation, _avg_opp_discipline
		)
		p.cached_move_target = off_t["pos"]
		p.cached_sprint = bool(off_t["sprint"])

	var to_pos: Vector3 = p.cached_move_target - p.global_position
	p.move_planar(to_pos if to_pos.length() > 0.85 else Vector3.ZERO, p.get_move_speed(p.cached_sprint) * 0.88, dt, p.cached_sprint, stam_mult)


func _compute_opp_mentality() -> int:
	# Dynamic opponent score/time mentality shift!
	var our_g: int = _score_home if _is_home else _score_away
	var opp_g: int = _score_away if _is_home else _score_home
	var minute: int = clampi(int((_elapsed / _match_seconds_total) * 90.0), 0, 90)
	if opp_g < our_g and minute >= 65:
		return 2 # All-out attack when chasing late!
	if opp_g > our_g and minute >= 75:
		return 0 # Park the bus when protecting late lead!
	return 1


func _check_ball_pickup(p: HD2DFootballer) -> void:
	if _ball.pickup_cooldown > 0.0 or is_instance_valid(_ball.owner_player) or p.red_card or p.stun_timer > 0.0:
		return
	var reach: float = 1.45 if p.is_goalkeeper else 1.08
	if _ball.global_position.y < (2.0 if p.is_goalkeeper else 1.35):
		var flat_d: float = Vector2(p.global_position.x - _ball.global_position.x, p.global_position.z - _ball.global_position.z).length()
		if flat_d < reach:
			# Check Offside BEFORE granting clean possession!
			var off_res: Dictionary = _rules.check_offside_on_receive(p)
			if bool(off_res.get("offside", false)):
				AudioManager.play_sfx("sfx_whistle")
				_ball.velocity = Vector3.ZERO
				_second_press.clear()
				if p == _user_player:
					_player_rating = maxf(4.0, _player_rating - 0.15)
				_show_banner(str(off_res["banner"]), 1.8)
				return

			# Stat-Coupled First-Touch Trap Error (heavy touch on fast pass if stat_control is low!)
			var incoming_spd: float = Vector2(_ball.velocity.x, _ball.velocity.z).length()
			if not p.is_goalkeeper and incoming_spd > 15.0 and p.mind != null:
				var scatter: float = p.mind.get_first_touch_scatter(p.stat_control, p.current_stamina, incoming_spd)
				if scatter > 0.92 and _rng.randf() < 0.35:
					var bounce_dir: Vector3 = _ball.velocity.normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
					_ball.record_touch(p, p.team_id)
					_ball.velocity = bounce_dir * clampf(scatter * 3.8, 2.5, 6.2)
					_ball.pickup_cooldown = 0.24
					p.show_bubble("จับบอลลั่น!", Color(1.0, 0.72, 0.42), 0.9)
					return

			_ball.owner_player = p
			_ball.record_touch(p, p.team_id)
			p.ai_think_timer = 0.55 if p.is_goalkeeper else 0.28


func _on_goal_scored(side: int) -> void:
	# side == 1 means ball crossed +X goal line; side == -1 means ball crossed -X goal line.
	# Determine which team actually scored using MatchRulesEngine (works identically in Half 1 & Half 2!)
	var team0_scored: bool = (signf(_rules.get_attacking_goal_x(0)) == float(side))
	AudioManager.play_sfx("sfx_goal")
	if team0_scored:
		AudioManager.play_sfx("sfx_cheer", 0.04)
	_shake_amount = 0.55
	_goal_pause_timer = 2.0
	_rules.clear_offside_snapshot()
	_second_press.clear()

	var scorer: HD2DFootballer = _ball.last_touch_player as HD2DFootballer
	var scorer_name: String = scorer.display_name if is_instance_valid(scorer) else "นักเตะ"
	if team0_scored:
		if _meta_overlay:
			_meta_overlay.trigger_flash(UITokens.COL_GOLD, 0.50)
		if _is_home:
			_score_home += 1
		else:
			_score_away += 1
		if is_instance_valid(_user_player) and scorer == _user_player:
			_player_goals += 1
			_player_rating = minf(10.0, _player_rating + 1.15)
			_show_banner("GOOOAL!! คุณยิงประตูสุดสวย! (%s)" % scorer_name, 2.0)
		else:
			if is_instance_valid(_user_player) and is_instance_valid(scorer) and scorer.team_id == 0 and scorer != _user_player and _ball.prev_touch_player == _user_player and _ball.prev_touch_team == 0:
				_player_assists += 1
				_player_rating = minf(10.0, _player_rating + 0.75)
				_show_banner("GOAL!! %s ยิงเข้าจากแอสซิสต์ของคุณ!" % scorer_name, 2.0)
			else:
				_show_banner("GOAL!! %s ยิงให้ทีมขึ้นนำ!" % scorer_name, 2.0)
	else:
		if _meta_overlay:
			_meta_overlay.trigger_flash(UITokens.COL_DANGER, 0.42)
		if _is_home:
			_score_away += 1
		else:
			_score_home += 1
		_show_banner("เสียประตู! คู่แข่งยิงเข้าไปได้", 2.0)

	_update_scoreboard_text()
	_update_vip_telemetry()
	_reset_kickoff()


func _reset_kickoff() -> void:
	_ball.reset_center()
	for p: HD2DFootballer in _players:
		if not p.red_card:
			p.global_position = p.home_anchor
			p.velocity = Vector3.ZERO


func _update_camera(delta: float) -> void:
	if not _camera or not _ball:
		return
	var role_str: String = str(_ctx.get("role", "player"))
	var focus_pos: Vector3 = _ball.global_position

	# Pro Player-Lock Camera blends 62% toward user player + 38% toward ball
	if _camera_mode == 1 and is_instance_valid(_user_player) and not _on_bench:
		focus_pos = _user_player.global_position.lerp(_ball.global_position, 0.38)

	var cam_y: float = 22.0
	var cam_z_off: float = 28.5
	var cam_x_lim: float = 42.0
	if _camera_mode == 1:
		cam_y = 17.5
		cam_z_off = 22.5
		cam_x_lim = 46.0
	elif _camera_mode == 2 or role_str == "board":
		cam_y = 30.0
		cam_z_off = 38.0
		cam_x_lim = 36.0
	elif role_str == "coach":
		cam_y = 20.0
		cam_z_off = 25.0

	var target_x: float = clampf(focus_pos.x * 0.85, -cam_x_lim, cam_x_lim)
	var target_z: float = clampf(focus_pos.z * 0.58 + cam_z_off, 14.0, 56.0)
	var desired := Vector3(target_x, cam_y, target_z)

	if _shake_amount > 0.01:
		if SettingsManager.screen_shake_enabled:
			desired += Vector3(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount) * 0.5, 0.0)
		_shake_amount = maxf(0.0, _shake_amount - delta * 1.8)
	_camera.position = _camera.position.lerp(desired, clampf(delta * 5.2, 0.0, 1.0))


func _update_scoreboard_text() -> void:
	if _score_lbl:
		_score_lbl.text = "%s  %d - %d  %s" % [str(_ctx["home"]["name"]), _score_home, _score_away, str(_ctx["away"]["name"])]


func _update_vip_telemetry() -> void:
	if not _vip_lbl:
		return
	var club: Dictionary = GameState.get_current_club()
	var our_g: int = _score_home if _is_home else _score_away
	var opp_g: int = _score_away if _is_home else _score_home
	var pressure: String = "มั่นคง (นำอยู่)" if our_g > opp_g else ("ทรงตัว (เสมอ)" if our_g == opp_g else "สูง! (ตามหลัง)")
	var fan_now: int = clampi(int(club.get("fan_loyalty", 50)) + (our_g - opp_g) * 2, 0, 100)
	_vip_lbl.text = "ห้องรับรอง VIP 11v11\nคาดการณ์ตั๋ว: +%d บ. | แฟนบอล %d%%\nแรงกดดันโค้ช: %s" % [
		_vip_est_ticket, fan_now, pressure
	]


func _update_live_hud(delta: float = 0.016) -> void:
	var role_str: String = str(_ctx.get("role", "player"))
	if _stamina_bar and is_instance_valid(_user_player):
		_stamina_bar.value = _user_player.current_stamina
		if _meta_overlay:
			_meta_overlay.set_match_fatigue(_user_player.current_stamina)
	if _charge_bar:
		_charge_bar.value = _shot_charge
	if _player_target_lbl:
		var tkey: String = "%.1f:%d:%d" % [_player_rating, _player_goals, _player_assists]
		if tkey != _last_target_key:
			_last_target_key = tkey
			_player_target_lbl.text = "เรตติ้ง %.1f | ยิง %d • แอสซิสต์ %d" % [_player_rating, _player_goals, _player_assists]

	# Dynamic nameplate visibility
	var cur_owner: HD2DFootballer = _ball.owner_player as HD2DFootballer if is_instance_valid(_ball.owner_player) else null
	if cur_owner != _last_ball_owner:
		if not SettingsManager.show_ai_nameplates():
			if is_instance_valid(_last_ball_owner) and _last_ball_owner != _user_player:
				_last_ball_owner.set_nameplate_visible(false)
			if is_instance_valid(cur_owner):
				cur_owner.set_nameplate_visible(true)
		_last_ball_owner = cur_owner

	# 3-Context EA FC Dynamic Button Labels!
	var user_has_ball: bool = is_instance_valid(_user_player) and _ball.owner_player == _user_player
	var mate_has_ball: bool = is_instance_valid(cur_owner) and cur_owner != _user_player and cur_owner.team_id == 0
	if is_instance_valid(_user_player):
		var ctx_key: String = "on_ball" if user_has_ball else ("off_atk" if mate_has_ball else "off_def")
		if ctx_key != _last_touch_context:
			_last_touch_context = ctx_key
			if _touch_ui:
				if ctx_key == "on_ball":
					_touch_ui.set_match_context_labels("ส่ง/แทง", "ยิง (ชาร์จ)", "โยนข้าม", "สกิลหลอก")
				elif ctx_key == "off_atk":
					_touch_ui.set_match_context_labels("ขอเรียด", "สั่งยิง!", "ขอทะลุ", "ขอโยน")
				else:
					_touch_ui.set_match_context_labels("แย่งบอล", "สไลด์!", "เพื่อน4วิ", "เรียกโกล์")
			if _context_hint_lbl:
				if ctx_key == "on_ball":
					_context_hint_lbl.text = "ถือบอล: ส่ง/แทง(ค้าง) • ยิงปั่น • โยน • สกิล"
				elif ctx_key == "off_atk":
					_context_hint_lbl.text = "บุกไม่มีบอล: ขอบอล / ขอทะลุ / ขอโยน / สั่งยิง"
				else:
					_context_hint_lbl.text = "เกมรับ: แย่ง • สไลด์ • เพื่อนเพรส 4วิ • เรียกโกล์"
		if _touch_ui:
			_touch_ui.set_primary_cooldown(_user_player.tackle_cooldown / 1.15 if ctx_key == "off_def" else 0.0)
			_touch_ui.set_tactical2_cooldown(_user_player.skill_cooldown / 2.4 if ctx_key == "on_ball" else 0.0)

	# 3D Spatial Aim Arrow & 6-Dot Shot Arc
	if _aim_arrow:
		_aim_arrow.visible = user_has_ball
		if user_has_ball:
			var fdir: Vector3 = _user_player.facing_dir.normalized()
			_aim_arrow.global_position = _user_player.global_position + fdir * 1.45 + Vector3(0, 0.14, 0)
			_aim_arrow.rotation = Vector3(PI * 0.5, atan2(fdir.x, fdir.z), 0.0)
	for i in range(_arc_dots.size()):
		var dot: MeshInstance3D = _arc_dots[i]
		if user_has_ball and _is_charging_shot:
			dot.visible = true
			var t: float = float(i + 1) * 0.11
			var power: float = 16.5 + (_shot_charge / 100.0) * 14.5
			var loft: float = 2.6 + (_shot_charge / 100.0) * 4.8
			var aim: Vector3 = _user_player.facing_dir.normalized()
			var p0: Vector3 = _ball.global_position
			dot.global_position = Vector3(
				p0.x + aim.x * power * t,
				maxf(0.18, p0.y + loft * t - 0.5 * HD2DBall.GRAVITY * t * t),
				p0.z + aim.z * power * t
			)
		else:
			dot.visible = false

	if _analytics_lbl:
		_analytics_timer += delta
		if _analytics_timer >= 0.30 or _last_analytics_key == "":
			_analytics_timer = 0.0
			var tot_p: float = maxf(0.1, _poss_us_time + _poss_them_time)
			var our_pct: int = int(round((_poss_us_time / tot_p) * 100.0))
			var akey: String = "%d|%d|%d|%d|%d|%d|%d" % [our_pct, _shots_us, _shots_them, _passes_us, _refused_passes, _rules.fouls_team0 + _rules.fouls_team1, _rules.offsides_team0 + _rules.offsides_team1]
			if akey != _last_analytics_key:
				_last_analytics_key = akey
				_analytics_lbl.text = "สถิติ 11v11 สด (%s)\nครองบอล: %d%% vs %d%%\nโอกาสยิง: %d vs %d | เตะมุม: %d-%d\nฟาวล์: %d-%d | ล้ำหน้า: %d-%d\nส่งบอล: %d | AI ปฏิเสธคำสั่ง: %d" % [
					str(_weather_meta.get("name", "")),
					our_pct, 100 - our_pct,
					_shots_us, _shots_them, _rules.corners_team0, _rules.corners_team1,
					_rules.fouls_team0, _rules.fouls_team1, _rules.offsides_team0, _rules.offsides_team1,
					_passes_us, _refused_passes
				]


func _fast_finish_match() -> void:
	if _match_over:
		return
	var rem_frac: float = clampf(1.0 - (_elapsed / _match_seconds_total), 0.0, 1.0)
	if rem_frac > 0.1:
		var home: Dictionary = _ctx["home"]
		var away: Dictionary = _ctx["away"]
		var tac_b: int = int(round(float(_ctx.get("tactical_bonus", {}).get("atk_mod", 0.0))))
		var extra: Dictionary = LeagueSimulator.simulate_single_match(home, away, _rng, tac_b if _is_home else -tac_b)
		_score_home += int(round(float(extra["home_goals"]) * rem_frac))
		_score_away += int(round(float(extra["away_goals"]) * rem_frac))
	_update_scoreboard_text()
	_finish_match()


func _finish_match() -> void:
	if _match_over:
		return
	_match_over = true
	_rules.phase = MatchRulesEngine.Phase.FULLTIME
	_second_press.clear()
	AudioManager.play_sfx("sfx_whistle")
	if _touch_ui:
		_touch_ui.reset_inputs()
		_touch_ui.visible = false

	var tot_p: float = maxf(0.1, _poss_us_time + _poss_them_time)
	var our_pct: int = int(round((_poss_us_time / tot_p) * 100.0))
	var rating: float = clampf(_player_rating, 4.5, 10.0)
	var analytics: Dictionary = {
		"possession_us": our_pct,
		"shots_us": _shots_us,
		"shots_them": _shots_them,
		"passes_us": _passes_us,
		"refused_passes": _refused_passes,
		"fouls_us": _rules.fouls_team0,
		"fouls_them": _rules.fouls_team1,
		"offsides_us": _rules.offsides_team0,
		"corners_us": _rules.corners_team0,
	}
	var res: Dictionary = GameState.complete_match(_score_home, _score_away, _player_goals, _player_assists, rating, analytics)
	_show_fulltime_overlay(res, analytics)


func _show_fulltime_overlay(res: Dictionary, analytics: Dictionary) -> void:
	var role_str: String = str(_ctx.get("role", "player"))
	var accent: Color = UIFactory.get_role_accent(role_str)

	_result_overlay = ColorRect.new()
	_result_overlay.color = Color(0.03, 0.05, 0.09, 0.86)
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var target_layer: Node = _modal_layer if is_instance_valid(_modal_layer) else _hud_layer
	target_layer.add_child(_result_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 16)
	_result_overlay.add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 360)
	card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, accent, UITokens.RADIUS_LG, 22))
	center.add_child(card)
	UIFactory.animate_enter(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var status: String = "ชนะสวยสดงดงาม! (+3 แต้ม)" if bool(res.get("won", false)) else ("เสมอกันไป (+1 แต้ม)" if bool(res.get("drew", false)) else "พ่ายแพ้! (0 แต้ม)")
	v.add_child(UIFactory.make_body_label("จบการแข่งขัน 11v11 — " + status, 22, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIFactory.make_label("%s  %d - %d  %s" % [res["home_name"], res["home_goals"], res["away_goals"], res["away_name"]], 26, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER))

	if role_str == "player":
		v.add_child(UIFactory.make_body_label("ผลงานนักเตะของคุณ: ยิง %d | แอสซิสต์ %d | เรตติ้ง %.1f | โบนัสส่วนตัว +%d บ." % [
			res["player_goals"], res["player_assists"], res["rating"], res["bonus_cash"]
		], 16, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER))
	elif role_str == "coach":
		v.add_child(UIFactory.make_body_label("รายงานหลังเกมโหมดโค้ช: ความเชื่อมั่นจากบอร์ด %s | ครองบอล %d%%" % [
			"เพิ่มขึ้น (+6)" if bool(res.get("won", false)) else "ถูกกดดัน!", analytics["possession_us"]
		], 15, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var club: Dictionary = GameState.get_current_club()
		v.add_child(UIFactory.make_body_label("รายงานห้อง VIP บอร์ดบริหาร: งบสโมสร %d บ. | แฟนบอล %d%%" % [
			int(club.get("club_cash", 0)), int(club.get("fan_loyalty", 50))
		], 15, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var post_b := UIFactory.make_button("อัดฉีดโบนัสหลังเกมให้โค้ช & ทีม (-1,000 งบสโมสร)", UITokens.ROLE_BOARD_ACCENT, 50, 15, "money")
		post_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.pay_team_bonus()
			post_b.text = str(r["message"])
			post_b.disabled = true
		)
		v.add_child(post_b)

	v.add_child(UIFactory.make_body_label("สถิติเกม 11v11: ครองบอล %d%% | ยิง %d - %d | จ่ายบอล %d | เตะมุม %d | ฟาวล์ %d | AI ปฏิเสธคำสั่ง %d" % [
		analytics["possession_us"], analytics["shots_us"], analytics["shots_them"],
		analytics["passes_us"], analytics["corners_us"], analytics["fouls_us"], analytics["refused_passes"]
	], 14, UITokens.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var back_label: String = "กลับสำนักงานบอร์ดบริหาร" if role_str == "board" else ("กลับสำนักงานโค้ช" if role_str == "coach" else "กลับเข้าเมือง (ใช้ชีวิตประจำวันต่อ)")
	var back_icon: String = "board" if role_str == "board" else ("coach" if role_str == "coach" else "home")
	var back_btn := UIFactory.make_button(back_label, UITokens.COL_SUCCESS, 54, 18, back_icon)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
	)
	v.add_child(back_btn)
