extends Node3D
## Complete HD-2D 2.5D Football Match Scene supporting all 3 roles:
## - Player Mode: Control your footballer live (or watch from bench if Coach benched you, sub-in at 60')
## - Coach Mode: Touchline live tactics shouts + speed toggle (1x / 2x / Sim)
## - Board Mode: VIP Box stadium view + financial preview + speed toggle
## Features: 4 Corner Floodlights + Fake Volumetric Light Beams + HDR Glow,
## SocialEngine-driven teammate passing AI (refuses to pass when Trust is low!),
## and PC Extended Match Analytics panel.

var _ctx: Dictionary = {}
var _ball: HD2DBall
var _players: Array[HD2DFootballer] = []
var _user_player: HD2DFootballer = null
var _camera: Camera3D
var _dir_light: DirectionalLight3D
var _world_env: WorldEnvironment
var _touch_ui: TouchControlsOverlay

# Match state
var _match_seconds_total: float = 90.0
var _elapsed: float = 0.0
var _sim_speed: float = 1.0
var _score_home: int = 0
var _score_away: int = 0
var _player_goals: int = 0
var _player_assists: int = 0
var _match_over: bool = false
var _goal_pause_timer: float = 0.0
var _shake_amount: float = 0.0
var _shot_charge: float = 0.0
var _is_charging_shot: bool = false
var _call_ball_timer: float = 0.0
var _on_bench: bool = false
var _benched_notified: bool = false
var _is_home: bool = true

# Analytics (shown richly in PC Extended Edition + summary)
var _shots_us: int = 0
var _shots_them: int = 0
var _passes_us: int = 0
var _refused_passes: int = 0
var _poss_us_time: float = 0.0
var _poss_them_time: float = 0.0
var _live_mentality: int = 1
var _live_pressing: int = 1

# HUD & 4-Layer UI references
var _meta_overlay: MetaOverlay
var _aim_arrow: MeshInstance3D
var _arc_dots: Array[MeshInstance3D] = []
var _hud_layer: CanvasLayer
var _score_lbl: Label
var _clock_lbl: Label
var _stamina_bar: ProgressBar
var _charge_bar: ProgressBar
var _banner_lbl: Label
var _bench_panel: PanelContainer
var _analytics_lbl: Label
var _coach_bar: HBoxContainer
var _result_overlay: Control


func _ready() -> void:
	if not GameState.is_active:
		GameState.start_new_career("player", "")
	_ctx = GameState.pending_match if not GameState.pending_match.is_empty() else GameState.build_match_context()
	_is_home = bool(_ctx.get("is_home", true))
	_match_seconds_total = SettingsManager.match_duration_seconds
	_live_mentality = int(_ctx.get("tactics", {}).get("mentality", 1))
	_live_pressing = int(_ctx.get("tactics", {}).get("pressing", 1))

	if str(_ctx.get("role", "player")) == "player" and str(_ctx.get("selection", "STARTER")) != "STARTER":
		_on_bench = true

	_build_hd2d_stadium()
	_spawn_teams()
	_build_hud()
	_apply_graphics_quality(SettingsManager.graphics_quality)
	EventBus.graphics_changed.connect(_apply_graphics_quality)

	AudioManager.play_bgm("bgm_match")
	AudioManager.play_sfx("sfx_whistle")
	_show_banner("เริ่มการแข่งขัน! " + str(_ctx["home"]["name"]) + " vs " + str(_ctx["away"]["name"]), 2.2)


func _build_hd2d_stadium() -> void:
	var night_match: bool = bool(_ctx.get("night_match", true))

	# Camera tilted at classic HD-2D 35 deg diorama angle
	_camera = Camera3D.new()
	_camera.fov = 38.0
	_camera.position = Vector3(0.0, 14.5, 19.5)
	_camera.rotation_degrees = Vector3(-36.0, 0.0, 0.0)
	add_child(_camera)

	# WorldEnvironment with ACES Tonemapping & HD-2D HDR Glow
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.12) if night_match else Color(0.46, 0.68, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.30, 0.44) if night_match else Color(0.76, 0.80, 0.84)
	env.ambient_light_energy = 0.65 if night_match else 0.82
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = SettingsManager.use_glow()
	env.glow_intensity = 0.65
	env.glow_bloom = 0.28
	env.glow_hdr_threshold = 0.95
	_world_env.environment = env
	add_child(_world_env)

	# Single DirectionalLight3D (sun or moonlight) — optimal for Mobile Renderer shadow atlas
	_dir_light = DirectionalLight3D.new()
	_dir_light.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	_dir_light.light_color = Color(0.72, 0.82, 1.0) if night_match else Color(1.0, 0.94, 0.80)
	_dir_light.light_energy = 0.72 if night_match else 1.35
	_dir_light.shadow_enabled = not SettingsManager.use_blob_shadows()
	_dir_light.shadow_bias = 0.06
	add_child(_dir_light)

	# Outer stadium apron
	var apron := MeshInstance3D.new()
	var apron_m := BoxMesh.new()
	apron_m.size = Vector3(44.0, 0.3, 28.0)
	apron.mesh = apron_m
	apron.position = Vector3(0, -0.18, 0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.11, 0.24, 0.14)
	amat.roughness = 0.95
	apron.material_override = amat
	add_child(apron)

	# Main Pixel-Art Striped Pitch (32m x 18m)
	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(32.0, 18.0)
	pitch.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = load("res://assets/textures/pitch_grass.png")
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pmat.roughness = 0.90
	pitch.material_override = pmat
	add_child(pitch)

	# Left & Right 3D Goals with posts + crossbar + translucent net
	_build_goal(-HD2DBall.PITCH_HALF_X - 0.1, -1.0)
	_build_goal(HD2DBall.PITCH_HALF_X + 0.1, 1.0)

	# North Bleacher Stands with Pixel Crowd + Ad Boards
	var stand_rows: int = 2 if EditionConfig.is_pc_extended() else 1
	for r in range(stand_rows):
		var stand := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(34.0, 2.2, 1.8)
		stand.mesh = sm
		stand.position = Vector3(0.0, 1.1 + r * 1.9, -11.2 - r * 2.0)
		var st_mat := StandardMaterial3D.new()
		st_mat.albedo_texture = load("res://assets/textures/stadium_crowd.png")
		st_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		st_mat.uv1_scale = Vector3(4.0, 1.0, 1.0)
		st_mat.roughness = 0.88
		stand.material_override = st_mat
		add_child(stand)

	# Advertising perimeter boards along north side
	var ad := MeshInstance3D.new()
	var adm := BoxMesh.new()
	adm.size = Vector3(31.0, 0.72, 0.22)
	ad.mesh = adm
	ad.position = Vector3(0.0, 0.36, -9.4)
	var ad_mat := StandardMaterial3D.new()
	ad_mat.albedo_color = Color(0.14, 0.22, 0.38)
	ad_mat.emission_enabled = true
	ad_mat.emission = Color(0.24, 0.42, 0.78)
	ad_mat.emission_energy_multiplier = 0.6
	ad.material_override = ad_mat
	add_child(ad)

	# 4 Corner Stadium Floodlight Towers + SpotLight3D (4 total -> well within Mobile Renderer 8-light cap!)
	# Plus HD-2D Fake Volumetric Light Beams (additive translucent cones!)
	var corners: Array[Vector3] = [
		Vector3(-16.5, 0.0, -9.8),
		Vector3(16.5, 0.0, -9.8),
		Vector3(-16.5, 0.0, 9.8),
		Vector3(16.5, 0.0, 9.8),
	]
	for pos: Vector3 in corners:
		_build_floodlight_tower(pos, night_match)

	# Football
	_ball = HD2DBall.new()
	add_child(_ball)
	_ball.reset_center()


func _build_goal(x_pos: float, side_sign: float) -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.95, 0.97, 1.0)
	post_mat.roughness = 0.35

	var half_z: float = HD2DBall.GOAL_HALF_Z
	var h: float = HD2DBall.GOAL_HEIGHT
	for z_s in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = h
		post.mesh = cm
		post.material_override = post_mat
		post.position = Vector3(x_pos, h * 0.5, z_s * half_z)
		add_child(post)

	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.14, half_z * 2.0 + 0.14)
	bar.mesh = bm
	bar.material_override = post_mat
	bar.position = Vector3(x_pos, h, 0.0)
	add_child(bar)

	# Translucent goal net box
	var net := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(1.15, h, half_z * 2.0)
	net.mesh = nm
	var nmat := StandardMaterial3D.new()
	nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nmat.albedo_color = Color(0.92, 0.96, 1.0, 0.24)
	nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.material_override = nmat
	net.position = Vector3(x_pos + side_sign * 0.58, h * 0.5, 0.0)
	add_child(net)


func _build_floodlight_tower(base_pos: Vector3, night_match: bool) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.14
	pm.bottom_radius = 0.22
	pm.height = 9.5
	pole.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.24, 0.28, 0.36)
	pole.material_override = pmat
	pole.position = base_pos + Vector3(0, 4.75, 0)
	add_child(pole)

	# Glowing Floodlight Head
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.6, 0.65, 0.45)
	head.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.96, 0.80)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.92, 0.68)
	hmat.emission_energy_multiplier = 3.2 if night_match else 0.7
	head.material_override = hmat
	head.position = base_pos + Vector3(0, 9.6, 0)
	head.look_at_from_position(head.position, Vector3(0, 0, 0), Vector3.UP)
	add_child(head)

	# Real 3D SpotLight3D shining onto pitch (no shadow on spotlight -> keeps Mobile GPU blazing fast!)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.94, 0.78)
	spot.light_energy = 7.5 if night_match else 2.2
	spot.spot_range = 30.0
	spot.spot_angle = 48.0
	spot.shadow_enabled = false
	spot.position = base_pos + Vector3(0, 9.4, 0)
	spot.look_at_from_position(spot.position, Vector3(base_pos.x * 0.25, 0.0, base_pos.z * 0.25), Vector3.UP)
	add_child(spot)

	# Fake Volumetric HD-2D Light Beam (only visible on night matches!)
	if night_match:
		var beam := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.35
		cone.bottom_radius = 4.2
		cone.height = 11.5
		beam.mesh = cone
		var bmat := StandardMaterial3D.new()
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.albedo_color = Color(1.0, 0.92, 0.66, 0.065)
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bmat
		var start_p: Vector3 = base_pos + Vector3(0, 9.2, 0)
		var end_p: Vector3 = Vector3(base_pos.x * 0.42, 0.2, base_pos.z * 0.42)
		var mid_p: Vector3 = (start_p + end_p) * 0.5
		beam.position = mid_p
		var dir: Vector3 = (end_p - start_p).normalized()
		beam.basis = Basis(Quaternion(Vector3.DOWN, dir))
		add_child(beam)


func _spawn_teams() -> void:
	var side_size: int = EditionConfig.get_default_match_side_size() # 5v5 on Mobile, 7v7 on PC Extended
	var my_club: Dictionary = _ctx["home"] if _is_home else _ctx["away"]
	var opp_club: Dictionary = _ctx["away"] if _is_home else _ctx["home"]
	var my_col: Color = Color.html(str(my_club.get("primary_color", "2563eb")))
	var opp_col: Color = Color.html(str(opp_club.get("primary_color", "dc2626")))
	var role_str: String = str(_ctx.get("role", "player"))
	var teammates: Array = _ctx.get("teammates", [])

	var our_anchors: Array[Vector3] = _get_anchors(side_size, -1.0)
	var opp_anchors: Array[Vector3] = _get_anchors(side_size, 1.0)

	# Spawn Our Team (Team 0 — attacks Left to Right)
	for i in range(side_size):
		var fb := HD2DFootballer.new()
		var is_gk: bool = (i == 0)
		var is_user: bool = (role_str == "player" and i == side_size - 1 and not _on_bench)
		var tm_data: Dictionary = teammates[i % teammates.size()] if not teammates.is_empty() else {}
		var sp_path: String = "res://assets/sprites/gk.png" if is_gk else ("res://assets/sprites/player.png" if is_user else "res://assets/sprites/%s.png" % str(tm_data.get("sprite_key", "teammate_a")))
		var p_name: String = GameState.player_name if is_user else str(tm_data.get("name", "เพื่อนร่วมทีม %d" % i))
		var stats: Dictionary = _ctx.get("player_stats", {}) if is_user else tm_data
		var pass_w: float = float(tm_data.get("pass_willingness", 0.72))
		var instr: String = str(tm_data.get("instruction", "balanced"))

		fb.setup(0, p_name, sp_path, our_anchors[i], is_user, is_gk, my_col, stats, pass_w, str(tm_data.get("id", "")), instr)
		# Hunger/Morale life-sim penalties apply directly to user player!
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

	# Spawn Opponent Team (Team 1 — attacks Right to Left)
	var opp_ovr: int = int(opp_club.get("strength", 55))
	for i in range(side_size):
		var fb := HD2DFootballer.new()
		var is_gk: bool = (i == 0)
		var sp_path: String = "res://assets/sprites/opponent_gk.png" if is_gk else "res://assets/sprites/opponent.png"
		var opp_stats: Dictionary = {
			"pace": opp_ovr + (i % 3) * 2,
			"shooting": opp_ovr,
			"passing": opp_ovr,
			"stamina": opp_ovr + 4,
		}
		fb.setup(1, "คู่แข่ง #%d" % (i + 1), sp_path, opp_anchors[i], false, is_gk, opp_col, opp_stats, 0.75)
		add_child(fb)
		_players.append(fb)


func _get_anchors(side_size: int, side_sign: float) -> Array[Vector3]:
	if side_size >= 7:
		return [
			Vector3(side_sign * 13.8, 0, 0.0),
			Vector3(side_sign * 9.5, 0, -4.4),
			Vector3(side_sign * 9.5, 0, 4.4),
			Vector3(side_sign * 5.2, 0, -3.5),
			Vector3(side_sign * 5.2, 0, 0.0),
			Vector3(side_sign * 5.2, 0, 3.5),
			Vector3(side_sign * 1.8, 0, 0.0),
		]
	# 5v5 crisp spacing
	return [
		Vector3(side_sign * 13.8, 0, 0.0),
		Vector3(side_sign * 8.6, 0, -3.8),
		Vector3(side_sign * 8.6, 0, 3.8),
		Vector3(side_sign * 4.4, 0, 2.2),
		Vector3(side_sign * 2.2, 0, -1.5),
	]


func _build_hud() -> void:
	# 1. Meta UI Layer (Goal flash & low stamina fatigue border)
	_meta_overlay = MetaOverlay.new()
	add_child(_meta_overlay)

	# 2. Spatial UI (3D Ground Aim Arrow + 6-Dot Shot Trajectory Arc when charging shot!)
	_aim_arrow = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.42, 0.56, 0.12)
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
		sm.radius = 0.14
		dm.mesh = sm
		dm.material_override = dot_mat
		dm.visible = false
		add_child(dm)
		_arc_dots.append(dm)

	# 3. Non-Diegetic HUD Layer (Strictly Separated per Role & Platform!)
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 20
	add_child(_hud_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIFactory.apply_safe_area_margin(margin, 10)
	_hud_layer.add_child(margin)

	var root_box := Control.new()
	root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_box)

	var role_str: String = str(_ctx.get("role", "player"))
	var role_accent: Color = UIFactory.get_role_accent(role_str)

	# Top Broadcast Scoreboard
	var sb_panel := PanelContainer.new()
	sb_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.05, 0.08, 0.15, 0.92), role_accent, 14, 8))
	sb_panel.anchor_left = 0.5
	sb_panel.anchor_right = 0.5
	sb_panel.offset_left = -290
	sb_panel.offset_right = 290
	sb_panel.offset_top = 0
	sb_panel.offset_bottom = 64
	root_box.add_child(sb_panel)

	var sb_h := HBoxContainer.new()
	sb_h.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_h.add_theme_constant_override("separation", 16)
	sb_panel.add_child(sb_h)

	_score_lbl = UIFactory.make_label("", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	sb_h.add_child(_score_lbl)
	_clock_lbl = UIFactory.make_label("00'", 20, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	sb_h.add_child(_clock_lbl)

	# Top-Right Speed & Skip Match Controls
	var top_r := HBoxContainer.new()
	top_r.anchor_left = 1.0
	top_r.anchor_right = 1.0
	top_r.offset_left = -225
	top_r.offset_right = 0
	top_r.offset_top = 4
	top_r.offset_bottom = 50
	top_r.add_theme_constant_override("separation", 8)
	root_box.add_child(top_r)

	var speed_btn := UIFactory.make_button("1x", UIFactory.COL_BLUE, 44, 15)
	speed_btn.custom_minimum_size = Vector2(66, 44)
	speed_btn.pressed.connect(func() -> void:
		_sim_speed = 2.0 if _sim_speed < 1.5 else 1.0
		speed_btn.text = "%dx" % int(_sim_speed)
	)
	top_r.add_child(speed_btn)

	var sim_btn := UIFactory.make_button("ข้ามจบเกม", UIFactory.COL_GOLD.darkened(0.18), 44, 15)
	sim_btn.custom_minimum_size = Vector2(138, 44)
	sim_btn.pressed.connect(_fast_finish_match)
	top_r.add_child(sim_btn)

	# Top-Left Role-Specific Panel (Player=Stamina/Charge | Coach=Tactics | Board=VIP Finance!)
	var tl_panel := PanelContainer.new()
	tl_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.05, 0.08, 0.15, 0.88), role_accent, 12, 8))
	tl_panel.offset_left = 0
	tl_panel.offset_top = 0
	tl_panel.offset_right = 264
	tl_panel.offset_bottom = 96
	root_box.add_child(tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 5)
	tl_panel.add_child(tl_v)
	tl_v.add_child(UIFactory.make_role_badge(role_str))

	if role_str == "player":
		_stamina_bar = UIFactory.make_bar(100.0, 100.0, UIFactory.COL_GREEN, 12)
		tl_v.add_child(_stamina_bar)
		_charge_bar = UIFactory.make_bar(0.0, 100.0, UIFactory.COL_RED, 10)
		tl_v.add_child(_charge_bar)
	elif role_str == "coach":
		tl_v.add_child(UIFactory.make_label("คุมข้างสนาม: %s\nสั่งแท็กติกสดได้ที่แถบด้านล่าง" % TacticsEngine.FORMATIONS[int(GameState.tactics["formation"])], 13, UIFactory.COL_TEXT))
	else:
		var club: Dictionary = GameState.get_current_club()
		var est_fin: Dictionary = EconomyEngine.compute_weekly_club_finances(club, _is_home, GameState.win_streak)
		tl_v.add_child(UIFactory.make_label("ห้องรับรอง VIP บอร์ดบริหาร\nคาดการณ์ตั๋วนัดนี้: +%d บ. | แฟนบอล %d%%" % [
			int(est_fin["ticket_income"]), int(club.get("fan_loyalty", 50))
		], 13, UIFactory.COL_GOLD))

	# PC Extended Live Match Analytics Box (FM26 PC Style!)
	if EditionConfig.has_match_analytics_heatmap():
		var ana_p := PanelContainer.new()
		ana_p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.05, 0.08, 0.15, 0.88), UIFactory.COL_BLUE, 10, 8))
		ana_p.offset_left = 0
		ana_p.offset_top = 104
		ana_p.offset_right = 264
		ana_p.offset_bottom = 228
		root_box.add_child(ana_p)
		_analytics_lbl = UIFactory.make_label("PC Match Analytics", 13, UIFactory.COL_TEXT)
		ana_p.add_child(_analytics_lbl)

	# COACH-ONLY Touchline Tactical Shout Bar (NOT shown in Board or Player mode!)
	if role_str == "coach":
		_coach_bar = HBoxContainer.new()
		_coach_bar.anchor_left = 0.5
		_coach_bar.anchor_right = 0.5
		_coach_bar.anchor_top = 1.0
		_coach_bar.anchor_bottom = 1.0
		_coach_bar.offset_left = -320
		_coach_bar.offset_right = 320
		_coach_bar.offset_top = -66
		_coach_bar.offset_bottom = -10
		_coach_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_coach_bar.add_theme_constant_override("separation", 10)
		root_box.add_child(_coach_bar)

		var shouts: Array[Dictionary] = [
			{"label": "🛡️ รับแน่น!", "m": 0, "p": 0, "col": UIFactory.COL_BLUE},
			{"label": "⚖️ สมดุล", "m": 1, "p": 1, "col": UIFactory.COL_GREEN},
			{"label": "⚔️ บุกเต็มตัว!", "m": 2, "p": 2, "col": UIFactory.COL_RED},
			{"label": "🔥 ปลุกใจทีม!", "m": -1, "p": -1, "col": UIFactory.COL_GOLD},
		]
		for sh: Dictionary in shouts:
			var b := UIFactory.make_button(str(sh["label"]), sh["col"], 50, 15)
			b.custom_minimum_size = Vector2(146, 50)
			b.pressed.connect(func() -> void:
				AudioManager.play_sfx("sfx_whistle")
				if int(sh["m"]) >= 0:
					_live_mentality = int(sh["m"])
					_live_pressing = int(sh["p"])
					_show_banner("สั่งการข้างสนาม: %s" % str(sh["label"]), 1.6)
				else:
					for p: HD2DFootballer in _players:
						if p.team_id == 0:
							p.current_stamina = minf(100.0, p.current_stamina + 25.0)
							p.show_bubble("ลุยเลย!", Color(0.5, 1.0, 0.6), 1.3)
					_show_banner("โค้ชตะโกนปลุกใจ! ลูกทีมฮึกเหิมขึ้น!", 1.6)
			)
			_coach_bar.add_child(b)

	# Bench notification banner if Coach benched the Player
	if _on_bench:
		_bench_panel = PanelContainer.new()
		_bench_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.28, 0.08, 0.10, 0.94), UIFactory.COL_RED, 12, 12))
		_bench_panel.anchor_left = 0.5
		_bench_panel.anchor_right = 0.5
		_bench_panel.anchor_top = 1.0
		_bench_panel.anchor_bottom = 1.0
		_bench_panel.offset_left = -300
		_bench_panel.offset_right = 300
		_bench_panel.offset_top = -106
		_bench_panel.offset_bottom = -14
		root_box.add_child(_bench_panel)
		var bv := VBoxContainer.new()
		_bench_panel.add_child(bv)
		bv.add_child(UIFactory.make_label("โค้ชจับคุณนั่งสำรอง! (ความสัมพันธ์โค้ชหรือความฟิตต่ำ) — จะได้ลงนาที 60'", 15, Color(1.0, 0.85, 0.55), HORIZONTAL_ALIGNMENT_CENTER))
		var sub_fast := UIFactory.make_button("เร่งเวลาถึงนาทีเปลี่ยนตัวลงสนาม (60')", UIFactory.COL_GOLD, 42, 15)
		sub_fast.pressed.connect(func() -> void:
			_elapsed = maxf(_elapsed, _match_seconds_total * 0.65)
		)
		bv.add_child(sub_fast)

	# Center Goal / Event Banner
	_banner_lbl = UIFactory.make_label("", 32, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_lbl.anchor_left = 0.5
	_banner_lbl.anchor_right = 0.5
	_banner_lbl.anchor_top = 0.22
	_banner_lbl.offset_left = -420
	_banner_lbl.offset_right = 420
	_banner_lbl.add_theme_constant_override("outline_size", 8)
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.10))
	_banner_lbl.visible = false
	root_box.add_child(_banner_lbl)

	# Player Mode Controls: Touch Controls on Mobile vs Crisp Key Hints on PC!
	if role_str == "player":
		_touch_ui = TouchControlsOverlay.new()
		_touch_ui.control_mode = "match"
		add_child(_touch_ui)
		if EditionConfig.is_pc_extended() and not EditionConfig.should_show_touch_controls():
			var pc_keys := PanelContainer.new()
			pc_keys.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.04, 0.06, 0.11, 0.80), Color(0.24, 0.30, 0.42, 0.6), 8, 6, false))
			pc_keys.anchor_left = 0.5
			pc_keys.anchor_right = 0.5
			pc_keys.anchor_top = 1.0
			pc_keys.anchor_bottom = 1.0
			pc_keys.offset_left = -280
			pc_keys.offset_right = 280
			pc_keys.offset_top = -38
			pc_keys.offset_bottom = 0
			pc_keys.add_child(UIFactory.make_label("[WASD] วิ่ง  •  [J/Space] ส่ง/แย่ง  •  [K ค้าง] ยิง  •  [Q] ขอบอล  •  [Shift] สปรินต์", 13, UIFactory.COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
			root_box.add_child(pc_keys)

	_update_scoreboard_text()


func _apply_graphics_quality(q: int) -> void:
	var use_blob: bool = (q == SettingsManager.GraphicsQuality.LOW)
	if _dir_light:
		_dir_light.shadow_enabled = not use_blob
	if _world_env and _world_env.environment:
		_world_env.environment.glow_enabled = (q >= SettingsManager.GraphicsQuality.MEDIUM)
	for p: HD2DFootballer in _players:
		p.apply_shadow_quality(use_blob)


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

	var dt: float = delta * _sim_speed
	if _goal_pause_timer > 0.0:
		_goal_pause_timer -= delta
		_update_camera(delta)
		return

	_elapsed += dt
	var minute: int = clampi(int((_elapsed / _match_seconds_total) * 90.0), 0, 90)
	_clock_lbl.text = "%02d'" % minute

	# Sub in benched player at minute 60'
	if _on_bench and minute >= 60 and not _benched_notified:
		_benched_notified = true
		_on_bench = false
		if is_instance_valid(_bench_panel):
			_bench_panel.visible = false
		for p: HD2DFootballer in _players:
			if p.team_id == 0 and not p.is_goalkeeper:
				p.is_user_controlled = true
				p.display_name = GameState.player_name
				_user_player = p
				p.show_bubble("ลงสนามแล้ว!", Color(0.4, 1.0, 0.5), 2.0)
				break
		AudioManager.play_sfx("sfx_whistle")
		_show_banner("เปลี่ยนตัวนาที 60'! คุณถูกส่งลงสนามแล้ว!", 2.2)

	if _elapsed >= _match_seconds_total:
		_finish_match()
		return

	if _call_ball_timer > 0.0:
		_call_ball_timer -= delta

	# Handle user input (Player Mode)
	if is_instance_valid(_user_player) and not _on_bench:
		_process_user_player(dt)

	# Handle all AI players
	for p: HD2DFootballer in _players:
		if p != _user_player:
			_process_ai_player(p, dt)
		_check_ball_pickup(p)

	# Track possession for Analytics
	if is_instance_valid(_ball.owner_player):
		var op: HD2DFootballer = _ball.owner_player as HD2DFootballer
		if op.team_id == 0:
			_poss_us_time += dt
		else:
			_poss_them_time += dt

	# Step ball physics & check Goals!
	var goal_result: int = _ball.step_physics(dt)
	if goal_result != 0:
		_on_goal_scored(goal_result)

	_update_camera(delta)
	_update_live_hud()


func _process_user_player(dt: float) -> void:
	var move_v: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var sprinting: bool = Input.is_action_pressed(&"action_sprint")
	var spd: float = _user_player.get_move_speed(sprinting)
	_user_player.move_planar(Vector3(move_v.x, 0.0, move_v.y), spd, dt, sprinting)

	var has_ball: bool = (_ball.owner_player == _user_player)

	# Call for ball when teammate has possession!
	if Input.is_action_just_pressed(&"action_call_ball") and not has_ball:
		_call_ball_timer = 1.6
		_user_player.show_bubble("ส่งมาตรงนี้!", Color(0.55, 0.92, 1.0), 1.0)
		AudioManager.play_sfx("sfx_click")

	# Pass or Tackle
	if Input.is_action_just_pressed(&"action_pass"):
		if has_ball:
			_execute_pass(_user_player)
		else:
			_attempt_tackle(_user_player)

	# Charge & Release Shoot (or Slide Tackle if defending)
	if Input.is_action_pressed(&"action_shoot"):
		if has_ball:
			_is_charging_shot = true
			_shot_charge = minf(100.0, _shot_charge + dt * 115.0)
		elif Input.is_action_just_pressed(&"action_shoot"):
			_attempt_tackle(_user_player)
	elif _is_charging_shot:
		_is_charging_shot = false
		if has_ball:
			var power: float = 13.5 + (_shot_charge / 100.0) * 11.5 + (_user_player.stat_shoot * 0.05)
			var loft: float = 2.8 + (_shot_charge / 100.0) * 4.4
			var aim: Vector3 = _user_player.facing_dir
			# Slight goal assist toward right goal
			var to_goal: Vector3 = (Vector3(HD2DBall.PITCH_HALF_X, 0.0, 0.0) - _user_player.global_position).normalized()
			if aim.dot(to_goal) > 0.35:
				aim = aim.lerp(to_goal, 0.45).normalized()
			_ball.kick(aim, power, loft, _user_player, 0)
			_user_player.trigger_kick_anim()
			_shots_us += 1
			_shake_amount = 0.25
		_shot_charge = 0.0


func _execute_pass(passer: HD2DFootballer) -> void:
	var best: HD2DFootballer = null
	var best_score: float = -999.0
	for p: HD2DFootballer in _players:
		if p == passer or p.team_id != passer.team_id or p.is_goalkeeper:
			continue
		var diff: Vector3 = p.global_position - passer.global_position
		var dist: float = diff.length()
		if dist < 1.2 or dist > 20.0:
			continue
		var align: float = diff.normalized().dot(passer.facing_dir)
		var score: float = align * 10.0 - dist * 0.22
		if score > best_score:
			best_score = score
			best = p
	var dir: Vector3 = passer.facing_dir
	var pwr: float = 12.5
	if is_instance_valid(best):
		dir = (best.global_position + best.velocity * 0.22 - passer.global_position).normalized()
		pwr = clampf(best.global_position.distance_to(passer.global_position) * 1.35 + 4.5, 9.0, 17.5)
	_ball.kick(dir, pwr, 1.2, passer, passer.team_id)
	passer.trigger_kick_anim()
	if passer.team_id == 0:
		_passes_us += 1


func _attempt_tackle(tackler: HD2DFootballer) -> void:
	if tackler.tackle_cooldown > 0.0:
		return
	tackler.tackle_cooldown = 0.75
	tackler.trigger_kick_anim()
	if is_instance_valid(_ball.owner_player) and _ball.owner_player != tackler:
		var victim: HD2DFootballer = _ball.owner_player as HD2DFootballer
		if victim.team_id != tackler.team_id and tackler.global_position.distance_to(victim.global_position) < 2.2:
			_ball.owner_player = tackler
			_ball.last_touch_player = tackler
			_ball.last_touch_team = tackler.team_id
			_ball.pickup_cooldown = 0.25
			AudioManager.play_sfx("sfx_kick")
			tackler.show_bubble("ตัดบอลสวย!", Color(0.5, 1.0, 0.7), 0.9)


func _process_ai_player(p: HD2DFootballer, dt: float) -> void:
	var has_ball: bool = (_ball.owner_player == p)
	var attack_dir: float = 1.0 if p.team_id == 0 else -1.0
	var goal_pos: Vector3 = Vector3(attack_dir * HD2DBall.PITCH_HALF_X, 0.0, 0.0)

	# 1. Goalkeeper AI
	if p.is_goalkeeper:
		if has_ball:
			p.ai_think_timer -= dt
			if p.ai_think_timer <= 0.0:
				var clear_dir: Vector3 = Vector3(attack_dir, 0.0, randf_range(-0.35, 0.35)).normalized()
				_ball.kick(clear_dir, 16.5, 5.5, p, p.team_id)
				p.trigger_kick_anim()
			return
		var target_z: float = clampf(_ball.global_position.z, -HD2DBall.GOAL_HALF_Z + 0.3, HD2DBall.GOAL_HALF_Z - 0.3)
		var target_x: float = -attack_dir * (HD2DBall.PITCH_HALF_X - 1.1)
		var move: Vector3 = Vector3(target_x, 0.0, target_z) - p.global_position
		p.move_planar(move if move.length() > 0.2 else Vector3.ZERO, p.get_move_speed(false) * 0.92, dt, false)
		return

	# 2. Outfield AI WITH ball
	if has_ball:
		var dist_to_goal: float = p.global_position.distance_to(goal_pos)
		p.ai_think_timer -= dt

		# Check if Player is calling for ball -> SocialEngine Trust check!!
		if p.team_id == 0 and is_instance_valid(_user_player) and _call_ball_timer > 0.0 and p.ai_think_timer <= 0.2:
			_call_ball_timer = 0.0
			if p.pass_willingness < 0.22:
				# LOW TRUST CONSEQUENCE: Teammate refuses to pass!
				_refused_passes += 1
				p.show_bubble("ไม่ส่งให้หรอก!", Color(1.0, 0.38, 0.38), 1.8)
				p.ai_think_timer = 0.75
			else:
				var to_user: Vector3 = (_user_player.global_position + _user_player.velocity * 0.25 - p.global_position).normalized()
				var dist_u: float = p.global_position.distance_to(_user_player.global_position)
				_ball.kick(to_user, clampf(dist_u * 1.35 + 4.5, 9.0, 17.0), 1.1, p, 0)
				p.trigger_kick_anim()
				p.show_bubble("จัดไปเพื่อน!", Color(0.55, 1.0, 0.65), 1.1)
				_passes_us += 1
				return

		# Shoot if in range (PC instruction "shoot_on_sight" increases range!)
		var shoot_range: float = 11.2 if p.pc_instruction == "shoot_on_sight" else 9.0
		if dist_to_goal < shoot_range and p.ai_think_timer <= 0.0:
			var aim_z: float = randf_range(-HD2DBall.GOAL_HALF_Z * 0.78, HD2DBall.GOAL_HALF_Z * 0.78)
			var shot_dir: Vector3 = (Vector3(goal_pos.x, 0.0, aim_z) - p.global_position).normalized()
			_ball.kick(shot_dir, 15.5 + p.stat_shoot * 0.07, 3.6, p, p.team_id)
			p.trigger_kick_anim()
			if p.team_id == 0:
				_shots_us += 1
			else:
				_shots_them += 1
			p.ai_think_timer = 0.6
			return

		# Periodic smart pass decision (weighted by SocialEngine Trust for user player!)
		if p.ai_think_timer <= 0.0:
			p.ai_think_timer = randf_range(0.55, 1.15)
			var best_mate: HD2DFootballer = _pick_ai_pass_target(p, goal_pos)
			if is_instance_valid(best_mate) and randf() < 0.45:
				var d: Vector3 = (best_mate.global_position - p.global_position).normalized()
				_ball.kick(d, clampf(p.global_position.distance_to(best_mate.global_position) * 1.3 + 4.5, 9.0, 16.5), 1.0, p, p.team_id)
				p.trigger_kick_anim()
				if p.team_id == 0:
					_passes_us += 1
				return

		# Dribble toward goal
		var drib: Vector3 = (goal_pos - p.global_position).normalized()
		p.move_planar(drib, p.get_move_speed(false) * 0.88, dt, false)
		return

	# 3. Outfield AI WITHOUT ball
	var team_has_ball: bool = is_instance_valid(_ball.owner_player) and (_ball.owner_player as HD2DFootballer).team_id == p.team_id
	var closest_chaser: HD2DFootballer = _find_closest_ai_to_ball(p.team_id)

	if not team_has_ball and p == closest_chaser:
		var to_ball: Vector3 = _ball.global_position - p.global_position
		var press_sprint: bool = (_live_pressing >= 2 and p.team_id == 0)
		p.move_planar(to_ball, p.get_move_speed(press_sprint), dt, press_sprint)
		if is_instance_valid(_ball.owner_player) and to_ball.length() < 1.35:
			_attempt_tackle(p)
		return

	# Tactical positioning relative to ball & mentality
	var shift_x: float = _ball.global_position.x * 0.42
	if p.team_id == 0:
		shift_x += float(_live_mentality - 1) * 2.5
		if p.pc_instruction == "stay_forward":
			shift_x += 3.5
	var desired: Vector3 = Vector3(
		clampf(p.home_anchor.x + shift_x, -HD2DBall.PITCH_HALF_X + 2.0, HD2DBall.PITCH_HALF_X - 2.0),
		0.0,
		clampf(p.home_anchor.z + _ball.global_position.z * 0.28, -HD2DBall.PITCH_HALF_Z + 1.2, HD2DBall.PITCH_HALF_Z - 1.2)
	)
	var to_pos: Vector3 = desired - p.global_position
	p.move_planar(to_pos if to_pos.length() > 0.6 else Vector3.ZERO, p.get_move_speed(false) * 0.82, dt, false)


func _pick_ai_pass_target(passer: HD2DFootballer, goal_pos: Vector3) -> HD2DFootballer:
	var best: HD2DFootballer = null
	var best_score: float = -999.0
	for mate: HD2DFootballer in _players:
		if mate == passer or mate.team_id != passer.team_id or mate.is_goalkeeper:
			continue
		var dist: float = passer.global_position.distance_to(mate.global_position)
		if dist < 2.2 or dist > 16.0:
			continue
		var goal_gain: float = passer.global_position.distance_to(goal_pos) - mate.global_position.distance_to(goal_pos)
		var score: float = goal_gain * 1.4
		# SocialEngine Trust penalty/bonus when passing to user player!
		if mate == _user_player:
			if passer.pass_willingness < 0.22:
				score -= 40.0 # Refuses to pass to disliked player!
			else:
				score += (passer.pass_willingness - 0.5) * 12.0
		if score > best_score:
			best_score = score
			best = mate
	return best


func _find_closest_ai_to_ball(team: int) -> HD2DFootballer:
	var best: HD2DFootballer = null
	var best_d: float = 9999.0
	for p: HD2DFootballer in _players:
		if p.team_id != team or p.is_goalkeeper or p == _user_player:
			continue
		var d: float = p.global_position.distance_to(_ball.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _check_ball_pickup(p: HD2DFootballer) -> void:
	if _ball.pickup_cooldown > 0.0 or is_instance_valid(_ball.owner_player):
		return
	var reach: float = 1.35 if p.is_goalkeeper else 0.95
	if _ball.global_position.y < (1.8 if p.is_goalkeeper else 1.2):
		var flat_d: float = Vector2(p.global_position.x - _ball.global_position.x, p.global_position.z - _ball.global_position.z).length()
		if flat_d < reach:
			_ball.owner_player = p
			_ball.last_touch_player = p
			_ball.last_touch_team = p.team_id
			p.ai_think_timer = 0.45 if p.is_goalkeeper else 0.35


func _on_goal_scored(side: int) -> void:
	# side == 1 means Team 0 (Us) scored; side == -1 means Team 1 (Opponent) scored
	AudioManager.play_sfx("sfx_goal")
	_shake_amount = 0.55
	_goal_pause_timer = 2.0

	var scorer: HD2DFootballer = _ball.last_touch_player as HD2DFootballer
	var scorer_name: String = scorer.display_name if is_instance_valid(scorer) else "นักเตะ"
	if side == 1:
		if _meta_overlay:
			_meta_overlay.trigger_flash(UIFactory.COL_GOLD, 0.50)
		if _is_home:
			_score_home += 1
		else:
			_score_away += 1
		if is_instance_valid(_user_player) and scorer == _user_player:
			_player_goals += 1
			_show_banner("GOOOAL!! คุณยิงประตูสุดสวย! (%s)" % scorer_name, 2.0)
		else:
			if is_instance_valid(_user_player) and _passes_us > 0 and randf() < 0.45:
				_player_assists += 1
			_show_banner("GOAL!! %s ยิงให้ทีมขึ้นนำ!" % scorer_name, 2.0)
	else:
		if _meta_overlay:
			_meta_overlay.trigger_flash(UIFactory.COL_RED, 0.42)
		if _is_home:
			_score_away += 1
		else:
			_score_home += 1
		_show_banner("เสียประตู! คู่แข่งยิงเข้าไปได้", 2.0)

	_update_scoreboard_text()
	_reset_kickoff()


func _reset_kickoff() -> void:
	_ball.reset_center()
	for p: HD2DFootballer in _players:
		p.global_position = p.home_anchor
		p.velocity = Vector3.ZERO


func _update_camera(delta: float) -> void:
	if not _camera or not _ball:
		return
	var target_x: float = clampf(_ball.global_position.x * 0.58, -7.5, 7.5)
	var target_z: float = clampf(_ball.global_position.z * 0.35 + 18.5, 16.0, 21.5)
	var desired := Vector3(target_x, 14.2, target_z)
	if _shake_amount > 0.01:
		desired += Vector3(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount) * 0.5, 0.0)
		_shake_amount = maxf(0.0, _shake_amount - delta * 1.8)
	_camera.position = _camera.position.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))


func _update_scoreboard_text() -> void:
	if _score_lbl:
		_score_lbl.text = "%s  %d - %d  %s" % [str(_ctx["home"]["name"]), _score_home, _score_away, str(_ctx["away"]["name"])]


func _update_live_hud() -> void:
	if _stamina_bar and is_instance_valid(_user_player):
		_stamina_bar.value = _user_player.current_stamina
		if _meta_overlay:
			_meta_overlay.set_match_fatigue(_user_player.current_stamina)
	if _charge_bar:
		_charge_bar.value = _shot_charge

	# Update 3D Spatial Aim Arrow & 6-Dot Shot Trajectory Arc!
	var user_has_ball: bool = is_instance_valid(_user_player) and _ball.owner_player == _user_player
	if _aim_arrow:
		_aim_arrow.visible = user_has_ball
		if user_has_ball:
			var fdir: Vector3 = _user_player.facing_dir.normalized()
			_aim_arrow.global_position = _user_player.global_position + fdir * 1.35 + Vector3(0, 0.12, 0)
			_aim_arrow.rotation = Vector3(PI * 0.5, atan2(fdir.x, fdir.z), 0.0)
	for i in range(_arc_dots.size()):
		var dot: MeshInstance3D = _arc_dots[i]
		if user_has_ball and _is_charging_shot:
			dot.visible = true
			var t: float = float(i + 1) * 0.11
			var power: float = 13.5 + (_shot_charge / 100.0) * 11.5
			var loft: float = 2.8 + (_shot_charge / 100.0) * 4.4
			var aim: Vector3 = _user_player.facing_dir.normalized()
			var p0: Vector3 = _ball.global_position
			var pos_t := Vector3(
				p0.x + aim.x * power * t,
				maxf(0.18, p0.y + loft * t - 0.5 * HD2DBall.GRAVITY * t * t),
				p0.z + aim.z * power * t
			)
			dot.global_position = pos_t
		else:
			dot.visible = false

	if _analytics_lbl:
		var tot_p: float = maxf(0.1, _poss_us_time + _poss_them_time)
		var our_pct: int = int(round((_poss_us_time / tot_p) * 100.0))
		_analytics_lbl.text = "PC Match Analytics (FM Style)\nครองบอล: %d%% vs %d%%\nโอกาสยิง: %d vs %d\nส่งบอลสำเร็จ: %d\nเพื่อนเมินไม่ส่งให้: %d" % [
			our_pct, 100 - our_pct, _shots_us, _shots_them, _passes_us, _refused_passes
		]


func _fast_finish_match() -> void:
	if _match_over:
		return
	var rem_frac: float = clampf(1.0 - (_elapsed / _match_seconds_total), 0.0, 1.0)
	if rem_frac > 0.1:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var home: Dictionary = _ctx["home"]
		var away: Dictionary = _ctx["away"]
		var tac_b: int = int(round(float(_ctx.get("tactical_bonus", {}).get("atk_mod", 0.0))))
		var extra: Dictionary = LeagueSimulator.simulate_single_match(home, away, rng, tac_b if _is_home else -tac_b)
		_score_home += int(round(float(extra["home_goals"]) * rem_frac))
		_score_away += int(round(float(extra["away_goals"]) * rem_frac))
	_update_scoreboard_text()
	_finish_match()


func _finish_match() -> void:
	if _match_over:
		return
	_match_over = true
	AudioManager.play_sfx("sfx_whistle")
	if _touch_ui:
		_touch_ui.visible = false

	var tot_p: float = maxf(0.1, _poss_us_time + _poss_them_time)
	var our_pct: int = int(round((_poss_us_time / tot_p) * 100.0))
	var rating: float = clampf(6.4 + float(_player_goals) * 1.2 + float(_player_assists) * 0.7 - (0.5 if _refused_passes >= 2 else 0.0), 4.5, 10.0)
	var analytics: Dictionary = {
		"possession_us": our_pct,
		"shots_us": _shots_us,
		"shots_them": _shots_them,
		"passes_us": _passes_us,
		"refused_passes": _refused_passes,
	}
	var res: Dictionary = GameState.complete_match(_score_home, _score_away, _player_goals, _player_assists, rating, analytics)
	_show_fulltime_overlay(res, analytics)


func _show_fulltime_overlay(res: Dictionary, analytics: Dictionary) -> void:
	var role_str: String = str(_ctx.get("role", "player"))
	var accent: Color = UIFactory.get_role_accent(role_str)

	_result_overlay = ColorRect.new()
	_result_overlay.color = Color(0.03, 0.05, 0.09, 0.84)
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.add_child(_result_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 390)
	card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_BG, accent, 16, 22))
	center.add_child(card)
	UIFactory.animate_enter(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var status: String = "ชนะสวยสดงดงาม! (+3 แต้ม)" if bool(res.get("won", false)) else ("เสมอกันไป (+1 แต้ม)" if bool(res.get("drew", false)) else "พ่ายแพ้! (0 แต้ม)")
	v.add_child(UIFactory.make_label("จบการแข่งขัน — " + status, 23, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIFactory.make_label("%s  %d - %d  %s" % [res["home_name"], res["home_goals"], res["away_goals"], res["away_name"]], 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))

	if role_str == "player":
		v.add_child(UIFactory.make_label("ผลงานนักเตะของคุณ: ยิง %d | แอสซิสต์ %d | เรตติ้ง %.1f | โบนัสส่วนตัว +%d บ." % [
			res["player_goals"], res["player_assists"], res["rating"], res["bonus_cash"]
		], 16, UIFactory.COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	elif role_str == "coach":
		v.add_child(UIFactory.make_label("รายงานหลังเกมโหมดโค้ช: ความเชื่อมั่นจากบอร์ด %s | ครองบอล %d%%" % [
			"เพิ่มขึ้น (+6)" if bool(res.get("won", false)) else "ถูกกดดัน!", analytics["possession_us"]
		], 15, UIFactory.COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var club: Dictionary = GameState.get_current_club()
		v.add_child(UIFactory.make_label("รายงานห้อง VIP บอร์ดบริหาร: งบสโมสร %d บ. | แฟนบอล %d%%" % [
			int(club.get("club_cash", 0)), int(club.get("fan_loyalty", 50))
		], 15, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var post_b := UIFactory.make_button("🔥 อัดฉีดโบนัสหลังเกมให้โค้ช & ทีม (-1,000 งบสโมสร)", UIFactory.COL_AMBER, 46, 15)
		post_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.pay_team_bonus()
			post_b.text = str(r["message"])
			post_b.disabled = true
		)
		v.add_child(post_b)

	v.add_child(UIFactory.make_label("สถิติเกม: ครองบอล %d%% | ยิง %d - %d | จ่ายบอล %d | เพื่อนเมินไม่ส่งให้ %d ครั้ง" % [
		analytics["possession_us"], analytics["shots_us"], analytics["shots_them"], analytics["passes_us"], analytics["refused_passes"]
	], 14, UIFactory.COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	if role_str == "player" and int(analytics["refused_passes"]) > 0:
		v.add_child(UIFactory.make_label("หมายเหตุ: เพื่อนร่วมทีมเมินส่งบอลให้คุณ %d ครั้งเพราะ Trust ต่ำ! ลองไปคุยหรือซื้อของฝากที่เมืองดู" % int(analytics["refused_passes"]), 14, Color(1.0, 0.55, 0.45), HORIZONTAL_ALIGNMENT_CENTER))

	var back_btn := UIFactory.make_button("กลับเข้าเมือง (ใช้ชีวิตประจำวันต่อ)", UIFactory.COL_GREEN, 54, 19)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
	)
	v.add_child(back_btn)
