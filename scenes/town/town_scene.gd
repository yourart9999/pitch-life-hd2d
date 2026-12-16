extends Node3D
## Redesigned HD-2D Open Town & Life Sim Scene applying ALL 4 Game UI Types:
## 1. Diegetic UI: In-world Smartphone launcher (Mobile) / Workstation (PC), power-outage dim home lamp
## 2. Non-Diegetic UI: Clean Role-Colored HUD, Persona-5-style Next Objective Card, Separate Mobile vs PC layout
## 3. Spatial UI: 3D Waypoint Pointer Arrow around player feet + 3D NPC Relationship Rings (Green/Gold/Red)
## 4. Meta UI: Screen-edge vignette overlay for hunger/exhaustion/power outage
## Plus strictly Role-Specific Building Actions (Player vs Coach vs Board)!

var _player: Node3D
var _player_sprite: Sprite3D
var _player_shadow: Sprite3D
var _waypoint_arrow: MeshInstance3D
var _player_anim: float = 0.0
var _player_facing: Vector3 = Vector3(0, 0, 1)

var _camera: Camera3D
var _dir_light: DirectionalLight3D
var _world_env: WorldEnvironment
var _home_lamp: OmniLight3D
var _street_lamps: Array[OmniLight3D] = []
var _city_root: Node3D
var _interactables: Array[Dictionary] = []
var _nearest_interactable: Dictionary = {}
var _last_prompt_id: String = "__init__"
var _cached_waypoint_pos: Vector3 = Vector3.ZERO
var _has_waypoint_target: bool = false
var _tap_target_item: Dictionary = {}
var _has_tap_target: bool = false
var _shared_door_mesh: CylinderMesh
var _shared_door_mat: StandardMaterial3D
var _shared_lamp_pole_mesh: CylinderMesh
var _shared_lamp_pole_mat: StandardMaterial3D
var _shared_lamp_bulb_mesh: SphereMesh
var _shared_lamp_bulb_mat: StandardMaterial3D

# UI Layers
var _meta_overlay: MetaOverlay
var _perf_overlay: PerfOverlay
var _hud_layer: CanvasLayer
var _modal_layer: CanvasLayer
var _touch_ui: TouchControlsOverlay
var _active_modal: Control = null

# Non-Diegetic HUD Controls
var _top_card: PanelContainer
var _role_badge_slot: Control
var _header_lbl: Label
var _cash_lbl: Label
var _bars_row: HBoxContainer
var _hud_bars_role: String = ""
var _hunger_bar: ProgressBar
var _energy_bar: ProgressBar
var _hygiene_bar: ProgressBar
var _morale_bar: ProgressBar
var _coach_morale_bar: ProgressBar
var _coach_board_bar: ProgressBar
var _board_fan_bar: ProgressBar
var _board_fin_bar: ProgressBar
var _objective_panel: PanelContainer
var _objective_lbl: Label
var _hub_btn: Button
var _match_btn: Button
var _audio_btn: Button
var _prompt_btn: Button
var _toast_lbl: Label
var _pc_side_panel: PanelContainer
var _pc_side_lbl: Label
var _pc_hint_bar: PanelContainer


func _ready() -> void:
	if not GameState.is_active:
		GameState.start_new_career("player", "")

	_build_base_lighting()
	_build_player()
	_rebuild_city_world()
	_build_hud()
	_apply_time_of_day_lighting()
	_apply_graphics_quality(SettingsManager.graphics_quality)
	_refresh_hud()

	EventBus.stats_updated.connect(_refresh_hud)
	EventBus.relation_changed.connect(_on_relation_changed)
	EventBus.time_slot_changed.connect(_on_time_slot_changed)
	EventBus.club_changed.connect(_on_club_changed)
	EventBus.graphics_changed.connect(_apply_graphics_quality)
	EventBus.edition_changed.connect(_on_edition_changed)
	EventBus.toast_message.connect(_show_toast)
	EventBus.dilemma_triggered.connect(_open_dilemma_modal)
	EventBus.career_ended.connect(_open_retirement_modal)

	AudioManager.play_bgm("bgm_town")
	AudioManager.play_ambience("amb_town")

	if not GameState.pending_dilemma.is_empty():
		call_deferred("_open_dilemma_modal", GameState.pending_dilemma)


func _exit_tree() -> void:
	if has_node("/root/EventBus"):
		if EventBus.stats_updated.is_connected(_refresh_hud):
			EventBus.stats_updated.disconnect(_refresh_hud)
		if EventBus.relation_changed.is_connected(_on_relation_changed):
			EventBus.relation_changed.disconnect(_on_relation_changed)
		if EventBus.time_slot_changed.is_connected(_on_time_slot_changed):
			EventBus.time_slot_changed.disconnect(_on_time_slot_changed)
		if EventBus.club_changed.is_connected(_on_club_changed):
			EventBus.club_changed.disconnect(_on_club_changed)
		if EventBus.graphics_changed.is_connected(_apply_graphics_quality):
			EventBus.graphics_changed.disconnect(_apply_graphics_quality)
		if EventBus.edition_changed.is_connected(_on_edition_changed):
			EventBus.edition_changed.disconnect(_on_edition_changed)
		if EventBus.toast_message.is_connected(_show_toast):
			EventBus.toast_message.disconnect(_show_toast)
		if EventBus.dilemma_triggered.is_connected(_open_dilemma_modal):
			EventBus.dilemma_triggered.disconnect(_open_dilemma_modal)
		if EventBus.career_ended.is_connected(_open_retirement_modal):
			EventBus.career_ended.disconnect(_open_retirement_modal)


func _on_relation_changed(_npc_id: String, _delta: int) -> void:
	_update_npc_rings()


func _on_time_slot_changed(_slot_idx: int, _slot_name: String) -> void:
	_apply_time_of_day_lighting()


func _on_club_changed(_club_id: String, _city_id: String) -> void:
	_rebuild_city_world()
	_apply_time_of_day_lighting()
	_refresh_hud()


func _on_edition_changed(_edition_name: String) -> void:
	_refresh_platform_hud()


func _build_base_lighting() -> void:
	_camera = Camera3D.new()
	_camera.fov = 38.0
	_camera.position = Vector3(0.0, 10.5, 13.5)
	_camera.rotation_degrees = Vector3(-37.0, 0.0, 0.0)
	add_child(_camera)

	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = SettingsManager.use_glow()
	env.glow_intensity = 0.65
	env.glow_bloom = 0.28
	env.glow_hdr_threshold = 0.92
	_world_env.environment = env
	add_child(_world_env)

	_dir_light = DirectionalLight3D.new()
	_dir_light.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
	_dir_light.shadow_enabled = not SettingsManager.use_blob_shadows()
	_dir_light.shadow_bias = 0.05
	add_child(_dir_light)


func _build_player() -> void:
	_player = Node3D.new()
	_player.position = Vector3(0.0, 0.0, 1.5)
	add_child(_player)

	var sp_path: String = "res://assets/sprites/player.png"
	if GameState.role == "coach":
		sp_path = "res://assets/sprites/coach.png"
	elif GameState.role == "board":
		sp_path = "res://assets/sprites/board.png"

	_player_sprite = Sprite3D.new()
	_player_sprite.texture = load(sp_path)
	_player_sprite.hframes = 4
	_player_sprite.pixel_size = 0.056
	_player_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_player_sprite.shaded = true
	_player_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_player_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_player_sprite.position = Vector3(0, 0.88, 0)
	_player.add_child(_player_sprite)

	_player_shadow = Sprite3D.new()
	_player_shadow.texture = load("res://assets/textures/blob_shadow.png")
	_player_shadow.pixel_size = 0.019
	_player_shadow.axis = Vector3.AXIS_Y
	_player_shadow.position = Vector3(0, 0.03, 0)
	_player.add_child(_player_shadow)

	# SPATIAL UI: 3D Objective Waypoint Pointer orbiting player feet!
	_waypoint_arrow = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.36, 0.48, 0.14)
	_waypoint_arrow.mesh = prism
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = UIFactory.get_role_accent(GameState.role)
	wmat.emission_enabled = true
	wmat.emission = UIFactory.get_role_accent(GameState.role)
	wmat.emission_energy_multiplier = 1.8
	_waypoint_arrow.material_override = wmat
	_waypoint_arrow.position = Vector3(0, 0.08, 1.0)
	_player.add_child(_waypoint_arrow)

	var tag := Label3D.new()
	tag.text = GameState.player_name
	tag.font_size = 22
	tag.pixel_size = 0.0085
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 1.95, 0)
	tag.modulate = UIFactory.get_role_accent(GameState.role).lightened(0.25)
	tag.outline_size = 7
	_player.add_child(tag)


func _rebuild_city_world() -> void:
	if is_instance_valid(_city_root):
		_city_root.queue_free()
	_city_root = Node3D.new()
	add_child(_city_root)
	_interactables.clear()
	_street_lamps.clear()
	_home_lamp = null

	var city: Dictionary = GameState.get_current_city()
	var g_col: Color = city["ground_color"]
	var b_col: Color = city["building_color"]
	var acc_col: Color = city["accent_color"]
	var h_name: String = str(WorldData.HOUSING_TIERS[GameState.housing_index]["name"])

	# Split ground into 2 chunks to stay well under Mobile Renderer's 8-light-per-mesh limit
	for chunk_x in [-9.0, 9.0]:
		var ground := MeshInstance3D.new()
		var gm := PlaneMesh.new()
		gm.size = Vector2(18.0, 18.0)
		ground.mesh = gm
		ground.position = Vector3(chunk_x, 0.0, 0.0)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_texture = load("res://assets/textures/town_ground.png")
		gmat.albedo_color = Color.WHITE.lerp(g_col, 0.35)
		gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		gmat.uv1_scale = Vector3(2.0, 2.0, 1.0)
		gmat.roughness = 0.92
		ground.material_override = gmat
		_city_root.add_child(ground)

	# 5 Role-Specific HD-2D Buildings
	var bldgs: Array[Dictionary] = [
		{"id": "zone_home", "pos": Vector3(-11.0, 0.0, -5.2), "size": Vector3(5.2, 4.2, 4.0), "col": b_col, "door": Vector3(-11.0, 0.0, -2.5), "is_home": true},
		{"id": "zone_shop", "pos": Vector3(-3.8, 0.0, -5.2), "size": Vector3(5.0, 3.8, 3.8), "col": acc_col.lerp(b_col, 0.5), "door": Vector3(-3.8, 0.0, -2.5)},
		{"id": "zone_job", "pos": Vector3(3.8, 0.0, -5.2), "size": Vector3(5.0, 3.8, 3.8), "col": b_col.darkened(0.15), "door": Vector3(3.8, 0.0, -2.5)},
		{"id": "zone_train", "pos": Vector3(11.2, 0.0, -5.2), "size": Vector3(5.6, 2.6, 4.2), "col": Color(0.22, 0.56, 0.34), "door": Vector3(11.2, 0.0, -2.5)},
		{"id": "zone_stadium", "pos": Vector3(0.0, 0.0, 6.4), "size": Vector3(8.5, 4.6, 3.4), "col": acc_col, "door": Vector3(0.0, 0.0, 4.1)},
	]
	for b: Dictionary in bldgs:
		var meta: Dictionary = RoleSystem.get_building_role_meta(str(b["id"]), GameState.role, city, h_name)
		b["name"] = meta["name"]
		b["hint"] = meta["hint"]
		_spawn_building(b)

	for tx in [-15.2, -7.4, 0.0, 7.6, 15.2]:
		var tree := Sprite3D.new()
		tree.texture = load("res://assets/sprites/tree.png")
		tree.pixel_size = 0.068
		tree.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tree.shaded = true
		tree.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		tree.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		tree.position = Vector3(tx, 1.55, -7.8)
		_city_root.add_child(tree)

	for lx in [-7.5, 0.0, 7.5]:
		_spawn_streetlamp(Vector3(lx, 0.0, -1.8))

	# Walkable NPCs with Spatial Relationship Rings!
	var npc_spots: Dictionary = {
		"npc_family": Vector3(-13.2, 0.0, -1.4),
		"npc_shop": Vector3(-5.8, 0.0, -1.6),
		"npc_coach": Vector3(12.2, 0.0, -1.2),
		"npc_board": Vector3(3.4, 0.0, 4.0),
		"tm_captain": Vector3(-3.4, 0.0, 3.8),
		"tm_friend": Vector3(1.8, 0.0, -1.2),
		"tm_rival": Vector3(7.4, 0.0, 3.6),
	}
	for npc: Dictionary in GameState.cast:
		var nid: String = str(npc["id"])
		if not npc_spots.has(nid) or bool(npc.get("retired", false)):
			continue
		_spawn_town_npc(npc, npc_spots[nid])


func _spawn_building(b: Dictionary) -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = b["size"]
	box.mesh = bm
	box.position = b["pos"] + Vector3(0.0, b["size"].y * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/building_wall.png")
	mat.albedo_color = b["col"]
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.85
	box.material_override = mat
	_city_root.add_child(box)

	if _shared_door_mesh == null:
		_shared_door_mesh = CylinderMesh.new()
		_shared_door_mesh.top_radius = 0.72
		_shared_door_mesh.bottom_radius = 0.72
		_shared_door_mesh.height = 0.06
		_shared_door_mesh.radial_segments = 16
	if _shared_door_mat == null:
		_shared_door_mat = StandardMaterial3D.new()
		_shared_door_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_door_mat.albedo_color = UIFactory.COL_GOLD
		_shared_door_mat.emission_enabled = true
		_shared_door_mat.emission = UIFactory.COL_GOLD
		_shared_door_mat.emission_energy_multiplier = 1.4
	var marker := MeshInstance3D.new()
	marker.mesh = _shared_door_mesh
	marker.position = b["door"] + Vector3(0, 0.03, 0)
	marker.material_override = _shared_door_mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_city_root.add_child(marker)

	var lbl := Label3D.new()
	lbl.text = "%s\n(%s)" % [str(b["name"]), str(b["hint"])]
	lbl.font_size = 20
	lbl.pixel_size = 0.0095
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = b["pos"] + Vector3(0.0, b["size"].y + 0.95, 0.0)
	lbl.modulate = Color(1.0, 0.95, 0.74)
	lbl.outline_size = 8
	_city_root.add_child(lbl)

	if bool(b.get("is_home", false)):
		_home_lamp = OmniLight3D.new()
		_home_lamp.light_color = Color(1.0, 0.86, 0.55)
		_home_lamp.light_energy = 2.5
		_home_lamp.omni_range = 7.5
		_home_lamp.position = b["door"] + Vector3(0, 2.4, 0.2)
		_home_lamp.visible = SettingsManager.use_secondary_lights()
		_city_root.add_child(_home_lamp)

	_interactables.append({
		"type": "zone",
		"id": str(b["id"]),
		"name": str(b["name"]),
		"pos": b["door"],
	})


func _spawn_streetlamp(pos: Vector3) -> void:
	if _shared_lamp_pole_mesh == null:
		_shared_lamp_pole_mesh = CylinderMesh.new()
		_shared_lamp_pole_mesh.top_radius = 0.07
		_shared_lamp_pole_mesh.bottom_radius = 0.10
		_shared_lamp_pole_mesh.height = 3.8
		_shared_lamp_pole_mesh.radial_segments = 10
		_shared_lamp_pole_mat = StandardMaterial3D.new()
		_shared_lamp_pole_mat.albedo_color = Color(0.20, 0.24, 0.30)
		_shared_lamp_bulb_mesh = SphereMesh.new()
		_shared_lamp_bulb_mesh.radius = 0.22
		_shared_lamp_bulb_mesh.radial_segments = 10
		_shared_lamp_bulb_mesh.rings = 6
		_shared_lamp_bulb_mat = StandardMaterial3D.new()
		_shared_lamp_bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_lamp_bulb_mat.albedo_color = Color(1.0, 0.92, 0.65)
		_shared_lamp_bulb_mat.emission_enabled = true
		_shared_lamp_bulb_mat.emission = Color(1.0, 0.85, 0.45)
		_shared_lamp_bulb_mat.emission_energy_multiplier = 2.4

	var pole := MeshInstance3D.new()
	pole.mesh = _shared_lamp_pole_mesh
	pole.position = pos + Vector3(0, 1.9, 0)
	pole.material_override = _shared_lamp_pole_mat
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_city_root.add_child(pole)

	var bulb := MeshInstance3D.new()
	bulb.mesh = _shared_lamp_bulb_mesh
	bulb.position = pos + Vector3(0, 3.85, 0)
	bulb.material_override = _shared_lamp_bulb_mat
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_city_root.add_child(bulb)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.84, 0.50)
	light.light_energy = 2.8
	light.omni_range = 8.5
	light.position = pos + Vector3(0, 3.5, 0.4)
	light.visible = SettingsManager.use_secondary_lights()
	_city_root.add_child(light)
	_street_lamps.append(light)


func _spawn_town_npc(npc: Dictionary, pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	_city_root.add_child(holder)

	var sp := Sprite3D.new()
	sp.texture = load("res://assets/sprites/%s.png" % str(npc.get("sprite_key", "teammate_a")))
	sp.hframes = 4
	sp.frame = 0
	sp.pixel_size = 0.055
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.position = Vector3(0, 0.86, 0)
	holder.add_child(sp)

	var sh := Sprite3D.new()
	sh.texture = load("res://assets/textures/blob_shadow.png")
	sh.pixel_size = 0.018
	sh.axis = Vector3.AXIS_Y
	sh.position = Vector3(0, 0.03, 0)
	holder.add_child(sh)

	# SPATIAL UI: Color-coded 3D Relationship Ring under NPC feet (Green=Ally, Gold=Neutral, Red=Hostile)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48
	torus.outer_radius = 0.58
	ring.mesh = torus
	ring.position = Vector3(0, 0.04, 0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = _bond_ring_color(npc)
	rmat.emission_enabled = true
	rmat.emission = rmat.albedo_color
	rmat.emission_energy_multiplier = 1.2
	ring.material_override = rmat
	holder.add_child(ring)

	var lbl := Label3D.new()
	lbl.text = str(npc["name"]).split(" ")[0]
	lbl.font_size = 20
	lbl.pixel_size = 0.0085
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 1.92, 0)
	lbl.modulate = _bond_ring_color(npc).lightened(0.35)
	lbl.outline_size = 6
	holder.add_child(lbl)

	_interactables.append({
		"type": "npc",
		"id": str(npc["id"]),
		"name": str(npc["name"]),
		"pos": pos,
		"sprite": sp,
		"ring_mat": rmat,
	})


func _bond_ring_color(npc: Dictionary) -> Color:
	var bond: int = SocialEngine.get_overall_bond(npc)
	if bond >= 30:
		return UIFactory.COL_GREEN
	if bond >= 0:
		return UIFactory.COL_GOLD
	return UIFactory.COL_RED


func _update_npc_rings() -> void:
	for it: Dictionary in _interactables:
		if it["type"] == "npc" and it.has("ring_mat"):
			var npc: Dictionary = GameState.get_npc(str(it["id"]))
			if not npc.is_empty():
				var col: Color = _bond_ring_color(npc)
				var mat: StandardMaterial3D = it["ring_mat"]
				mat.albedo_color = col
				mat.emission = col


func _apply_time_of_day_lighting() -> void:
	if not _world_env or not _dir_light:
		return
	var city: Dictionary = GameState.get_current_city()
	var tint: Color = city["ambient_tint"]
	var env: Environment = _world_env.environment
	var slot: int = GameState.time_slot

	match slot:
		0:
			env.background_color = Color(0.50, 0.72, 0.95).lerp(tint, 0.25)
			env.ambient_light_color = Color(0.74, 0.78, 0.84) * tint
			env.ambient_light_energy = 0.82
			_dir_light.light_color = Color(1.0, 0.95, 0.82)
			_dir_light.light_energy = 1.30
			_dir_light.rotation_degrees = Vector3(-38.0, 42.0, 0.0)
		1:
			env.background_color = Color(0.38, 0.64, 0.92).lerp(tint, 0.20)
			env.ambient_light_color = Color(0.78, 0.82, 0.86) * tint
			env.ambient_light_energy = 0.88
			_dir_light.light_color = Color(1.0, 0.98, 0.90)
			_dir_light.light_energy = 1.45
			_dir_light.rotation_degrees = Vector3(-62.0, 12.0, 0.0)
		2:
			env.background_color = Color(0.42, 0.24, 0.28).lerp(tint, 0.15)
			env.ambient_light_color = Color(0.76, 0.50, 0.42)
			env.ambient_light_energy = 0.72
			_dir_light.light_color = Color(1.0, 0.62, 0.34)
			_dir_light.light_energy = 1.15
			_dir_light.rotation_degrees = Vector3(-24.0, -48.0, 0.0)
		_:
			env.background_color = Color(0.04, 0.06, 0.13)
			env.ambient_light_color = Color(0.20, 0.26, 0.42) * tint
			env.ambient_light_energy = 0.58
			_dir_light.light_color = Color(0.62, 0.76, 1.0)
			_dir_light.light_energy = 0.52
			_dir_light.rotation_degrees = Vector3(-48.0, -24.0, 0.0)

	var lamp_energy: float = 3.2 if slot >= 2 else 0.0
	for l: OmniLight3D in _street_lamps:
		if is_instance_valid(l):
			l.light_energy = lamp_energy
	if is_instance_valid(_home_lamp):
		_home_lamp.light_energy = 0.0 if GameState.power_outage else (3.4 if slot >= 2 else 0.4)


func _apply_graphics_quality(q: int) -> void:
	SettingsManager.apply_runtime_performance(get_viewport())
	var use_blob: bool = (q == SettingsManager.GraphicsQuality.LOW)
	var use_lights: bool = SettingsManager.use_secondary_lights()
	if _dir_light:
		_dir_light.shadow_enabled = not use_blob
	if _world_env and _world_env.environment:
		_world_env.environment.glow_enabled = SettingsManager.use_glow()
	if is_instance_valid(_home_lamp):
		_home_lamp.visible = use_lights
	for l: OmniLight3D in _street_lamps:
		if is_instance_valid(l):
			l.visible = use_lights
	if _player_sprite:
		_player_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use_blob else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for it: Dictionary in _interactables:
		if it.has("sprite") and is_instance_valid(it["sprite"]):
			(it["sprite"] as Sprite3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use_blob else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _build_hud() -> void:
	# 1. Meta UI Layer (screen-edge status feedback)
	_meta_overlay = MetaOverlay.new()
	add_child(_meta_overlay)

	# 2. Non-Diegetic HUD Layer
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 16
	add_child(_hud_layer)

	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 40
	add_child(_modal_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIFactory.apply_safe_area_margin(margin, 10)
	_hud_layer.add_child(margin)

	var root_c := Control.new()
	root_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_c)

	var accent: Color = UIFactory.get_role_accent(GameState.role)

	# Top-Left FC 26 Auto-Sizing Accent Card (Strictly Role-Separated!)
	_top_card = UIFactory.make_accent_card(accent, 10)
	_top_card.custom_minimum_size = Vector2(380, 0)
	_top_card.anchor_left = 0.0
	_top_card.anchor_top = 0.0
	_top_card.offset_left = 0
	_top_card.offset_top = 0
	root_c.add_child(_top_card)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 5)
	_top_card.add_child(tv)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 8)
	tv.add_child(top_line)
	_role_badge_slot = HBoxContainer.new()
	top_line.add_child(_role_badge_slot)
	_role_badge_slot.add_child(UIFactory.make_role_badge(GameState.role))

	_header_lbl = UIFactory.make_label("", 14, UITokens.TEXT_PRIMARY)
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.clip_text = true
	_header_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_line.add_child(_header_lbl)

	_cash_lbl = UIFactory.make_label("", 13, UITokens.COL_GOLD)
	_cash_lbl.clip_text = true
	_cash_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(_cash_lbl)

	_bars_row = HBoxContainer.new()
	_bars_row.add_theme_constant_override("separation", 8)
	tv.add_child(_bars_row)
	_rebuild_hud_bars()

	# Top-Right Action Bar (Career Hub + Match Day + Audio Settings + Objective Guide)
	var tr_v := VBoxContainer.new()
	tr_v.anchor_left = 1.0
	tr_v.anchor_right = 1.0
	tr_v.offset_left = -430
	tr_v.offset_right = 0
	tr_v.offset_top = 0
	tr_v.add_theme_constant_override("separation", 6)
	root_c.add_child(tr_v)

	var tr_btns := HBoxContainer.new()
	tr_btns.add_theme_constant_override("separation", 8)
	tr_v.add_child(tr_btns)

	_hub_btn = UIFactory.make_button("ศูนย์อาชีพ", accent, 48, 15, UITokens.role_theme(GameState.role)["icon_key"])
	_hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_btn.pressed.connect(_open_phone_hub)
	tr_btns.add_child(_hub_btn)

	_match_btn = UIFactory.make_button("วันแข่ง", UITokens.COL_SUCCESS, 48, 15, "stadium")
	_match_btn.custom_minimum_size = Vector2(114, 48)
	_match_btn.pressed.connect(_open_stadium_modal)
	tr_btns.add_child(_match_btn)

	_audio_btn = UIFactory.make_button("เสียง", UITokens.BG_ELEVATED, 48, 14, "audio")
	_audio_btn.name = "TownAudioButton"
	_audio_btn.custom_minimum_size = Vector2(98, 48)
	_audio_btn.pressed.connect(_open_audio_modal)
	tr_btns.add_child(_audio_btn)

	# Next Objective Guide Card (interactive! tap to jump directly to objective!)
	_objective_panel = PanelContainer.new()
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_objective_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_objective_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, UITokens.COL_GOLD, 10, 8, false))
	_objective_panel.gui_input.connect(func(ev: InputEvent) -> void:
		var tapped: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
		if tapped:
			_activate_current_objective()
	)
	tr_v.add_child(_objective_panel)
	_objective_lbl = UIFactory.make_body_label("", 13, UITokens.TEXT_PRIMARY)
	_objective_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.add_child(_objective_lbl)

	# PC Extended Only: Role-Specific Live Right Mini-Dashboard
	_pc_side_panel = UIFactory.make_accent_card(accent, 10)
	_pc_side_panel.anchor_left = 1.0
	_pc_side_panel.anchor_right = 1.0
	_pc_side_panel.offset_left = -310
	_pc_side_panel.offset_right = 0
	_pc_side_panel.offset_top = 148
	root_c.add_child(_pc_side_panel)
	_pc_side_lbl = UIFactory.make_body_label("", 13, UITokens.TEXT_PRIMARY)
	_pc_side_panel.add_child(_pc_side_lbl)

	# Bottom-Left PC Key Hints Strip (PC Only — Hidden on Mobile APK!)
	_pc_hint_bar = PanelContainer.new()
	_pc_hint_bar.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.04, 0.06, 0.11, 0.80), Color(0.24, 0.30, 0.42, 0.6), 8, 6, false))
	_pc_hint_bar.anchor_left = 0.0
	_pc_hint_bar.anchor_top = 1.0
	_pc_hint_bar.anchor_bottom = 1.0
	_pc_hint_bar.offset_left = 0
	_pc_hint_bar.offset_top = -38
	_pc_hint_bar.offset_right = 440
	_pc_hint_bar.offset_bottom = 0
	_pc_hint_bar.add_child(UIFactory.make_label("[WASD] เดิน  •  [Shift] วิ่ง  •  [E] โต้ตอบ  •  [Tab] ศูนย์อาชีพ", 12, UITokens.TEXT_MUTED))
	root_c.add_child(_pc_hint_bar)

	# Bottom-Center Spatial Context Action Pill (clickable directly!)
	_prompt_btn = UIFactory.make_button("", UITokens.COL_GOLD.darkened(0.12), 52, 16)
	_prompt_btn.anchor_left = 0.5
	_prompt_btn.anchor_right = 0.5
	_prompt_btn.anchor_top = 1.0
	_prompt_btn.anchor_bottom = 1.0
	_prompt_btn.offset_left = -225
	_prompt_btn.offset_right = 225
	_prompt_btn.offset_top = -66
	_prompt_btn.offset_bottom = -12
	_prompt_btn.visible = false
	_prompt_btn.pressed.connect(_trigger_nearest_interaction)
	root_c.add_child(_prompt_btn)

	# Center Toast Notification (wrapping body label)
	_toast_lbl = UIFactory.make_body_label("", 16, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_lbl.anchor_left = 0.5
	_toast_lbl.anchor_right = 0.5
	_toast_lbl.offset_left = -360
	_toast_lbl.offset_right = 360
	_toast_lbl.offset_top = 132
	_toast_lbl.add_theme_constant_override("outline_size", 6)
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.10))
	_toast_lbl.visible = false
	root_c.add_child(_toast_lbl)

	# Mobile Touch Controls (auto-hides on PC!)
	_touch_ui = TouchControlsOverlay.new()
	_touch_ui.control_mode = "town"
	add_child(_touch_ui)

	_perf_overlay = PerfOverlay.new()
	add_child(_perf_overlay)

	_refresh_platform_hud()


func _rebuild_hud_bars() -> void:
	if not _bars_row:
		return
	_hud_bars_role = GameState.role
	for ch in _bars_row.get_children():
		ch.queue_free()
	_hunger_bar = null
	_energy_bar = null
	_hygiene_bar = null
	_morale_bar = null
	_coach_morale_bar = null
	_coach_board_bar = null
	_board_fan_bar = null
	_board_fin_bar = null

	if GameState.role == "coach":
		_coach_morale_bar = _add_stat_chip(_bars_row, "ขวัญทีม", UITokens.COL_SUCCESS)
		_coach_board_bar = _add_stat_chip(_bars_row, "ความเชื่อมั่นบอร์ด", UITokens.COL_INFO)
	elif GameState.role == "board":
		_board_fan_bar = _add_stat_chip(_bars_row, "ศรัทธาแฟนบอล", UITokens.COL_WARNING)
		_board_fin_bar = _add_stat_chip(_bars_row, "ความมั่นคงการเงิน", UITokens.COL_SUCCESS)
	else:
		_hunger_bar = _add_stat_chip(_bars_row, "อิ่ม", Color(0.92, 0.56, 0.20))
		_energy_bar = _add_stat_chip(_bars_row, "แรง", UITokens.COL_SUCCESS)
		_hygiene_bar = _add_stat_chip(_bars_row, "สะอาด", Color(0.24, 0.74, 0.92))
		_morale_bar = _add_stat_chip(_bars_row, "ใจ", UITokens.COL_GOLD)


func _add_stat_chip(parent: HBoxContainer, label_s: String, col: Color) -> ProgressBar:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	v.add_child(UIFactory.make_label(label_s, 11, UITokens.TEXT_MUTED))
	var pb := UIFactory.make_progress_bar(80.0, 100.0, col, 10)
	v.add_child(pb)
	return pb


func _refresh_platform_hud() -> void:
	var is_pc: bool = EditionConfig.is_pc_extended()
	if _hub_btn:
		_hub_btn.text = "ศูนย์อาชีพ [Tab]" if is_pc else "ศูนย์อาชีพ"
		_hub_btn.icon = UITokens.get_icon(str(UITokens.role_theme(GameState.role)["icon_key"]))
	if _pc_side_panel:
		_pc_side_panel.visible = is_pc
	if _pc_hint_bar:
		_pc_hint_bar.visible = is_pc and not EditionConfig.should_show_touch_controls()
	_refresh_pc_side_panel()


func _refresh_hud() -> void:
	var club: Dictionary = GameState.get_current_club()
	var city: Dictionary = GameState.get_current_city()
	var accent: Color = UIFactory.get_role_accent(GameState.role)

	if _hud_bars_role != GameState.role:
		_rebuild_hud_bars()
		_refresh_platform_hud()
		if _top_card:
			var sb := StyleBoxFlat.new()
			sb.bg_color = UITokens.BG_CARD.lerp(accent, 0.08)
			sb.border_color = Color(accent.r, accent.g, accent.b, 0.88)
			sb.border_width_left = 4
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.set_corner_radius_all(UITokens.RADIUS_MD)
			sb.content_margin_left = 14
			sb.content_margin_right = 10
			sb.content_margin_top = 10
			sb.content_margin_bottom = 10
			_top_card.add_theme_stylebox_override("panel", sb)

	if _role_badge_slot:
		for ch in _role_badge_slot.get_children():
			ch.queue_free()
		_role_badge_slot.add_child(UIFactory.make_role_badge(GameState.role))

	if _header_lbl:
		_header_lbl.text = "%s • เมือง%s • ส.%d %s %s" % [
			club.get("name", "-"), city["name"], GameState.week, GameState.get_day_label(), GameState.get_time_label()
		]

	if _cash_lbl:
		match GameState.role:
			"coach":
				var f_idx: int = clampi(int(GameState.tactics.get("formation", 0)), 0, TacticsEngine.FORMATIONS.size() - 1)
				_cash_lbl.text = "พลังทีม: %d | งบสโมสร: %d บ. | แผน: %s" % [
					int(club.get("strength", 55)), int(club.get("club_cash", 0)), TacticsEngine.FORMATIONS[f_idx]
				]
			"board":
				_cash_lbl.text = "คลังสโมสร: %d บ. | หนี้: %d บ. | สนาม Lv.%d" % [
					int(club.get("club_cash", 0)), int(club.get("debt", 0)), int(club.get("stadium_level", 1))
				]
			_:
				_cash_lbl.text = "เงินส่วนตัว: %d บ. | บิลค้าง: %d บ. | ของฝาก: %d ชิ้น" % [
					GameState.personal_cash, GameState.unpaid_bills, GameState.gift_inventory.size()
				]

	if GameState.role == "coach":
		if _coach_morale_bar:
			var sum_m: float = 0.0
			var cnt_m: int = 0
			for npc: Dictionary in GameState.cast:
				if str(npc.get("role", "")) == "TEAMMATE" and not bool(npc.get("retired", false)):
					sum_m += float(npc.get("morale", 65))
					cnt_m += 1
			_coach_morale_bar.value = (sum_m / float(cnt_m)) if cnt_m > 0 else float(GameState.morale)
		if _coach_board_bar:
			var board_npc: Dictionary = GameState.get_npc("npc_board")
			var b_trust: int = int(board_npc.get("trust", 25)) if not board_npc.is_empty() else 25
			_coach_board_bar.value = clampf(float(b_trust + 100) * 0.5, 0.0, 100.0)
	elif GameState.role == "board":
		if _board_fan_bar:
			_board_fan_bar.value = clampf(float(club.get("fan_loyalty", 50)), 0.0, 100.0)
		if _board_fin_bar:
			var cash_v: float = float(club.get("club_cash", 0))
			var debt_v: float = float(club.get("debt", 0))
			var stab: float = clampf(50.0 + (cash_v - debt_v) / 200.0, 0.0, 100.0)
			_board_fin_bar.value = stab
	else:
		if _hunger_bar:
			_hunger_bar.value = GameState.hunger
		if _energy_bar:
			_energy_bar.value = GameState.energy
		if _hygiene_bar:
			_hygiene_bar.value = GameState.hygiene
		if _morale_bar:
			_morale_bar.value = GameState.morale

	# Update Next Objective Guide & cache 3D waypoint target (avoids 60Hz objective allocations)
	var obj: Dictionary = RoleSystem.get_next_objective(GameState)
	_has_waypoint_target = false
	var target_zone_id: String = str(obj.get("target_zone", ""))
	if target_zone_id != "":
		for it: Dictionary in _interactables:
			if str(it["id"]) == target_zone_id:
				_cached_waypoint_pos = it["pos"]
				_has_waypoint_target = true
				break
	if _objective_lbl and _objective_panel:
		var urg: String = str(obj["urgency"])
		var b_col: Color = UITokens.COL_DANGER if urg == "danger" else (UITokens.COL_WARNING if urg == "warn" else (UITokens.COL_SUCCESS if urg == "good" else accent))
		_objective_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, b_col, 10, 8, false))
		_objective_lbl.text = "ภารกิจแนะนำ:\n" + str(obj["text"])

	# Update Meta UI Vignette (strictly Player survival alerts only)
	if _meta_overlay:
		if GameState.role == "player":
			_meta_overlay.set_vital_state(GameState.hunger, GameState.energy, GameState.power_outage)
		else:
			_meta_overlay.set_vital_state(100, 100, false)

	_apply_time_of_day_lighting()
	_refresh_pc_side_panel()


func _refresh_pc_side_panel() -> void:
	if not _pc_side_panel or not _pc_side_lbl or not _pc_side_panel.visible:
		return
	var club: Dictionary = GameState.get_current_club()
	var fix: Dictionary = GameState.get_current_fixture()
	var opp_name: String = "-"
	if not fix.is_empty() and GameState.clubs_by_id.has(fix["opponent_id"]):
		opp_name = str(GameState.clubs_by_id[fix["opponent_id"]]["name"])
	var latest: String = GameState.news_feed[0] if not GameState.news_feed.is_empty() else "-"

	var role_lines: String = ""
	match GameState.role:
		"coach":
			role_lines = "แผน: %s (%s)\nพลังทีม: %d (รุก %d / รับ %d)\nงบซื้อตัว: %d บ." % [
				TacticsEngine.FORMATIONS[int(GameState.tactics["formation"])],
				TacticsEngine.MENTALITIES[int(GameState.tactics["mentality"])],
				int(club.get("strength", 55)), int(club.get("attack", 55)), int(club.get("defense", 55)),
				int(club.get("club_cash", 0))
			]
		"board":
			role_lines = "คลังสโมสร: %d บ. (หนี้ %d)\nสนาม Lv.%d | ศรัทธาแฟนบอล %d%%\nค่าเหนื่อยรวม: -%d/ส." % [
				int(club.get("club_cash", 0)), int(club.get("debt", 0)),
				int(club.get("stadium_level", 1)), int(club.get("fan_loyalty", 50)),
				int(club.get("weekly_wage_bill", 1500))
			]
		_:
			var coach: Dictionary = GameState.get_npc("npc_coach")
			var sel: String = SocialEngine.compute_coach_selection(coach, GameState.fitness, GameState.morale) if not coach.is_empty() else "STARTER"
			role_lines = "สถานะตัวจริง: %s\nวิ่ง %d | ยิง %d | จ่าย %d | ฟิต %d%%\nยิงรวมอาชีพ: %d ประตู" % [
				"ตัวจริง" if sel == "STARTER" else "สำรอง!",
				GameState.pace, GameState.shooting, GameState.passing, GameState.fitness, GameState.career_goals
			]

	_pc_side_lbl.text = "สรุปสโมสร — %s\nนัดถัดไป: พบ %s (%s)\nอันดับลีก D%d: %d แต้ม (%d นัด)\n%s\n\nข่าวล่าสุด: %s" % [
		RoleSystem.get_role_profile(GameState.role)["badge"],
		opp_name, "เหย้า" if bool(fix.get("is_home", true)) else "เยือน",
		int(club.get("division", 6)), int(club.get("pts", 0)), int(club.get("played", 0)),
		role_lines, latest
	]


func _show_toast(msg: String, kind: String = "info") -> void:
	if not _toast_lbl:
		return
	AudioManager.play_sfx("sfx_notify")
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", UITokens.COL_DANGER if kind == "danger" else (UITokens.COL_SUCCESS if kind == "good" else UITokens.COL_GOLD))
	_toast_lbl.visible = true
	var t: SceneTreeTimer = get_tree().create_timer(2.8)
	t.timeout.connect(func() -> void:
		if is_instance_valid(_toast_lbl) and _toast_lbl.text == msg:
			_toast_lbl.visible = false
	)


func _has_blocking_modal() -> bool:
	return is_instance_valid(_active_modal) and not _active_modal.is_queued_for_deletion()


func _activate_current_objective() -> void:
	if _has_blocking_modal():
		return
	AudioManager.play_sfx("sfx_tab")
	var obj: Dictionary = RoleSystem.get_next_objective(GameState)
	var zone: String = str(obj.get("target_zone", ""))
	var tab: String = str(obj.get("hub_tab", ""))
	if zone == "zone_stadium":
		_open_stadium_modal()
	elif tab != "":
		_open_phone_hub_section(tab)
	else:
		_open_phone_hub()


func _unhandled_input(event: InputEvent) -> void:
	if _has_blocking_modal() or not is_instance_valid(_camera):
		return
	var tap_pos := Vector2(-1.0, -1.0)
	if event is InputEventScreenTouch and event.pressed:
		tap_pos = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_pos = (event as InputEventMouseButton).position
	else:
		return

	# Raycast tap onto ground plane (y = 0) and match nearest building/NPC
	var ro: Vector3 = _camera.project_ray_origin(tap_pos)
	var rd: Vector3 = _camera.project_ray_normal(tap_pos)
	if absf(rd.y) < 0.001:
		return
	var t: float = -ro.y / rd.y
	if t <= 0.0 or t > 80.0:
		return
	var hit: Vector3 = ro + rd * t
	var picked: Dictionary = {}
	var best_d: float = 4.0
	for it: Dictionary in _interactables:
		var max_r: float = 2.0 if str(it["type"]) == "npc" else 3.8
		var d: float = Vector2(hit.x - it["pos"].x, hit.z - it["pos"].z).length()
		if d < max_r and d < best_d:
			best_d = d
			picked = it
	if not picked.is_empty():
		var dist_player: float = _player.position.distance_to(picked["pos"])
		if dist_player <= 3.0:
			_nearest_interactable = picked
			_trigger_nearest_interaction()
		else:
			_tap_target_item = picked
			_has_tap_target = true
			_show_toast("กำลังเดินไปหา %s..." % str(picked["name"]), "info")
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _has_blocking_modal():
		return

	if Input.is_action_just_pressed(&"action_menu"):
		_open_phone_hub()
		return

	var mv: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var sprinting: bool = Input.is_action_pressed(&"action_sprint")
	var spd: float = 7.4 if sprinting else 5.0
	if mv.length() > 0.05:
		_has_tap_target = false
		var dir := Vector3(mv.x, 0.0, mv.y).normalized()
		_player_facing = dir
		_player.position += dir * spd * delta
		_player.position.x = clampf(_player.position.x, -15.5, 15.5)
		_player.position.z = clampf(_player.position.z, -3.2, 5.2)
		_player_anim += delta * (9.0 if sprinting else 6.5)
		_player_sprite.frame = 1 if (int(_player_anim) % 2 == 0) else 2
		if absf(dir.x) > 0.1:
			_player_sprite.flip_h = dir.x < 0.0
	elif _has_tap_target and not _tap_target_item.is_empty():
		var diff: Vector3 = _tap_target_item["pos"] - _player.position
		diff.y = 0.0
		if diff.length() <= 2.1:
			_has_tap_target = false
			_nearest_interactable = _tap_target_item
			_player_sprite.frame = 0
			_trigger_nearest_interaction()
			return
		var dir: Vector3 = diff.normalized()
		_player_facing = dir
		_player.position += dir * 6.2 * delta
		_player.position.x = clampf(_player.position.x, -15.5, 15.5)
		_player.position.z = clampf(_player.position.z, -3.2, 5.2)
		_player_anim += delta * 7.8
		_player_sprite.frame = 1 if (int(_player_anim) % 2 == 0) else 2
		if absf(dir.x) > 0.1:
			_player_sprite.flip_h = dir.x < 0.0
	else:
		_player_sprite.frame = 0

	# Update 3D Spatial Waypoint Arrow toward Next Objective
	_update_spatial_waypoint()

	# Smooth HD-2D camera follow
	var cam_target := Vector3(clampf(_player.position.x * 0.65, -8.5, 8.5), 10.2, _player.position.z + 11.8)
	_camera.position = _camera.position.lerp(cam_target, clampf(delta * 5.0, 0.0, 1.0))

	# Nearest interactable check (squared distance + dirty-checked UI prompt to avoid 60Hz Thai text re-shaping)
	var best: Dictionary = {}
	var best_d_sq: float = 2.6 * 2.6
	for it: Dictionary in _interactables:
		var d_sq: float = _player.position.distance_squared_to(it["pos"])
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			best = it

	_nearest_interactable = best
	var next_prompt_id: String = str(best.get("id", "")) if not best.is_empty() else ""
	if next_prompt_id != _last_prompt_id:
		_last_prompt_id = next_prompt_id
		if not best.is_empty():
			var verb: String = "คุยกับ " if best["type"] == "npc" else "เข้า "
			var prefix: String = "[E] " if EditionConfig.is_pc_extended() else "แตะเพื่อ "
			_prompt_btn.text = prefix + verb + str(best["name"])
			_prompt_btn.visible = true
			if _touch_ui:
				_touch_ui.set_interact_label("คุย!" if best["type"] == "npc" else "เข้า!", true)
		else:
			_prompt_btn.visible = false
			if _touch_ui:
				_touch_ui.set_interact_label("โต้ตอบ", false)
	if not best.is_empty() and Input.is_action_just_pressed(&"action_interact"):
		_trigger_nearest_interaction()


func _update_spatial_waypoint() -> void:
	if not is_instance_valid(_waypoint_arrow):
		return
	if not _has_waypoint_target:
		_waypoint_arrow.visible = false
		return
	var diff: Vector3 = _cached_waypoint_pos - _player.position
	diff.y = 0.0
	if diff.length_squared() < 2.2 * 2.2:
		_waypoint_arrow.visible = false
		return
	_waypoint_arrow.visible = true
	var dir: Vector3 = diff.normalized()
	_waypoint_arrow.position = dir * 1.15 + Vector3(0, 0.12, 0)
	_waypoint_arrow.rotation = Vector3(PI * 0.5, atan2(dir.x, dir.z), 0.0)


func _trigger_nearest_interaction() -> void:
	if _nearest_interactable.is_empty() or is_instance_valid(_active_modal):
		return
	AudioManager.play_sfx("sfx_click")
	if _nearest_interactable["type"] == "npc":
		_open_npc_modal(str(_nearest_interactable["id"]))
	else:
		match str(_nearest_interactable["id"]):
			"zone_home":
				_open_home_modal()
			"zone_shop":
				_open_shop_modal()
			"zone_job":
				_open_side_job_modal()
			"zone_train":
				_open_training_modal()
			"zone_stadium":
				_open_stadium_modal()


func _set_modal(m: Control) -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
	_active_modal = m
	_modal_layer.add_child(m)
	if _touch_ui:
		_touch_ui.reset_inputs()
		_touch_ui.visible = false


func _close_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null
	if _touch_ui:
		_touch_ui.visible = true
	_refresh_hud()


func _get_building_title(zone_id: String) -> String:
	var city: Dictionary = GameState.get_current_city()
	var h_name: String = str(WorldData.HOUSING_TIERS[GameState.housing_index]["name"])
	return str(RoleSystem.get_building_role_meta(zone_id, GameState.role, city, h_name)["name"])


func _make_modal_card(title: String, min_w: int = 580, icon_key: String = "") -> Dictionary:
	AudioManager.play_sfx("sfx_tab")
	var accent: Color = UIFactory.get_role_accent(GameState.role)
	var root := ColorRect.new()
	root.color = Color(0.02, 0.03, 0.07, 0.80)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 16)
	root.add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(min_w, 340)
	card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, accent, UITokens.RADIUS_LG, 16))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	if icon_key != "":
		var ic := UIFactory.make_icon_rect(icon_key, 24)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(ic)
	var tl := UIFactory.make_label(title, 19, UITokens.COL_GOLD)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(tl)
	var xbtn := UIFactory.make_button("ปิด", UITokens.COL_DANGER, 48, 15, "back")
	xbtn.custom_minimum_size = Vector2(104, 48)
	xbtn.pressed.connect(_close_modal)
	top.add_child(xbtn)

	var msg_lbl := UIFactory.make_body_label("", 15, Color(0.68, 0.96, 0.76))
	msg_lbl.visible = false
	v.add_child(msg_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(min_w - 40, 300)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	_set_modal(root)
	UIFactory.animate_enter(card)
	return {"root": root, "body": body, "msg": msg_lbl, "title_lbl": tl}


func _open_phone_hub() -> void:
	if _has_blocking_modal():
		return
	AudioManager.play_sfx("sfx_tab")
	var hub := PhoneHubModal.new()
	hub.closed.connect(_close_modal)
	_set_modal(hub)


func _open_phone_hub_section(section_id: String) -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null
	AudioManager.play_sfx("sfx_tab")
	var hub := PhoneHubModal.new()
	hub.closed.connect(_close_modal)
	_set_modal(hub)
	hub.call_deferred("open_section", section_id)


func _open_audio_modal() -> void:
	if _has_blocking_modal():
		return
	AudioManager.play_sfx("sfx_tab")
	if _touch_ui:
		_touch_ui.reset_inputs()
		_touch_ui.visible = false
	var panel := AudioSettingsPanel.open_modal(_modal_layer, false)
	_active_modal = panel
	panel.closed.connect(func() -> void:
		if _active_modal == panel:
			_active_modal = null
		if _touch_ui:
			_touch_ui.visible = true
		_refresh_hud()
	)


func _open_home_modal() -> void:
	var heading: String = _get_building_title("zone_home")

	if GameState.role == "coach":
		var ui_c: Dictionary = _make_modal_card(heading, 580, "coach")
		var body_c: VBoxContainer = ui_c["body"]
		var club_c: Dictionary = GameState.get_current_club()
		var f_idx: int = clampi(int(GameState.tactics.get("formation", 0)), 0, TacticsEngine.FORMATIONS.size() - 1)
		body_c.add_child(UIFactory.make_body_label(
			"สัปดาห์ที่ %d (%s) | แผนปัจจุบัน: %s | พลังทีม: %d | งบสโมสร: %d บาท\nจัดการแท็กติก ตรวจแมวมอง หรือพักเพื่อเลื่อนวันสู่นัดถัดไป:" % [
				GameState.week, GameState.get_day_label(), TacticsEngine.FORMATIONS[f_idx],
				int(club_c.get("strength", 55)), int(club_c.get("club_cash", 0))
			], 15, UITokens.TEXT_PRIMARY
		))
		var b_next_c := UIFactory.make_button("พักและเลื่อนวันใหม่ (เข้าสู่วันถัดไป)", UITokens.ROLE_COACH_ACCENT, 50, 16, "calendar")
		b_next_c.pressed.connect(func() -> void:
			var r: Dictionary = GameState.do_sleep()
			_close_modal()
			var ok_c: bool = bool(r.get("ok", true))
			var msg_c: String = "เข้าสู่วันใหม่เรียบร้อย (สัปดาห์ที่ %d %s)" % [GameState.week, GameState.get_day_label()] if ok_c else str(r.get("message", ""))
			_show_toast(msg_c, "good" if ok_c else "bad")
		)
		body_c.add_child(b_next_c)
		var b_tac := UIFactory.make_button("เปิดศูนย์แท็กติกและจัดตัวจริง", UITokens.COL_SUCCESS, 48, 15, "tactics")
		b_tac.pressed.connect(func() -> void: _open_phone_hub_section("coach_tactics"))
		body_c.add_child(b_tac)
		var b_sc := UIFactory.make_button("เปิดศูนย์แมวมองและตลาดนักเตะ", UITokens.COL_WARNING, 48, 15, "scout")
		b_sc.pressed.connect(func() -> void: _open_phone_hub_section("coach_squad_scout"))
		body_c.add_child(b_sc)
		return

	if GameState.role == "board":
		var ui_b: Dictionary = _make_modal_card(heading, 580, "board")
		var body_b: VBoxContainer = ui_b["body"]
		var club_b: Dictionary = GameState.get_current_club()
		body_b.add_child(UIFactory.make_body_label(
			"สัปดาห์ที่ %d (%s) | คลังสโมสร: %d บาท | หนี้สิน: %d บาท | สนาม Lv.%d\nบริหารการเงิน อนุมัติคำขอ หรือเลื่อนปฏิทินสโมสร:" % [
				GameState.week, GameState.get_day_label(), int(club_b.get("club_cash", 0)),
				int(club_b.get("debt", 0)), int(club_b.get("stadium_level", 1))
			], 15, UITokens.TEXT_PRIMARY
		))
		var b_next_b := UIFactory.make_button("ปิดประชุมและเลื่อนวันใหม่", UITokens.ROLE_BOARD_ACCENT, 50, 16, "calendar")
		b_next_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.do_sleep()
			_close_modal()
			var ok_b: bool = bool(r.get("ok", true))
			var msg_b: String = "เข้าสู่วันใหม่เรียบร้อย (สัปดาห์ที่ %d %s)" % [GameState.week, GameState.get_day_label()] if ok_b else str(r.get("message", ""))
			_show_toast(msg_b, "good" if ok_b else "bad")
		)
		body_b.add_child(b_next_b)
		var b_bh := UIFactory.make_button("ภาพรวมบอร์ดบริหารและคำขอรออนุมัติ", UITokens.COL_INFO, 48, 15, "board")
		b_bh.pressed.connect(func() -> void: _open_phone_hub_section("board_home"))
		body_b.add_child(b_bh)
		var b_bf := UIFactory.make_button("คลังการเงิน งบประมาณ และสัญญา", UITokens.COL_SUCCESS, 48, 15, "finance")
		b_bf.pressed.connect(func() -> void: _open_phone_hub_section("board_finance"))
		body_b.add_child(b_bf)
		var b_bc := UIFactory.make_button("จัดการสโมสร สนาม และหัวหน้าโค้ช", UITokens.COL_WARNING, 48, 15, "stadium")
		b_bc.pressed.connect(func() -> void: _open_phone_hub_section("board_club"))
		body_b.add_child(b_bc)
		return

	# Player Mode: Personal 24h Life Sim Home (with live-updating status readout!)
	var ui: Dictionary = _make_modal_card(heading, 580, "home")
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	var status_lbl := UIFactory.make_body_label("", 15, UITokens.TEXT_PRIMARY)
	var sync_home_status := func() -> void:
		var s: String = "เงินส่วนตัว: %d บ. | พลังงาน: %d | อิ่ม: %d | สะอาด: %d | บิลค้างจ่าย: %d บ." % [
			GameState.personal_cash, GameState.energy, GameState.hunger, GameState.hygiene, GameState.unpaid_bills
		]
		if GameState.power_outage:
			s += "\n[คำเตือน] ไฟดับเพราะค้างค่าไฟ! นอนหลับฟื้นแรงน้อยลง 45%"
		if GameState.water_outage:
			s += "\n[คำเตือน] น้ำไม่ไหลเพราะค้างค่าน้ำ! อาบน้ำไม่ได้จนกว่าจะจ่ายบิล"
		status_lbl.text = s
	sync_home_status.call()
	body.add_child(status_lbl)

	var b_sleep := UIFactory.make_button("เข้านอน (ขึ้นวันใหม่ + ฟื้นพลังงาน)", UITokens.COL_INFO, 50, 16, "sleep")
	b_sleep.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_sleep()
		_close_modal()
		_show_toast(str(r["message"]), "good")
	)
	body.add_child(b_sleep)

	var b_shower := UIFactory.make_button("อาบน้ำ (+55 ความสะอาด)", Color(0.18, 0.62, 0.78), 48, 16, "shower")
	b_shower.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_shower()
		msg.text = str(r["message"])
		msg.add_theme_color_override("font_color", UITokens.COL_SUCCESS if bool(r.get("ok", false)) else UITokens.COL_DANGER)
		msg.visible = true
		sync_home_status.call()
		_refresh_hud()
	)
	body.add_child(b_shower)

	var b_cook := UIFactory.make_button("ทำกับข้าวกินเอง (-35 บาท, +42 อิ่ม)", UITokens.COL_SUCCESS, 48, 16, "shop")
	b_cook.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_cook_home()
		msg.text = str(r["message"])
		msg.add_theme_color_override("font_color", UITokens.COL_SUCCESS if bool(r.get("ok", false)) else UITokens.COL_DANGER)
		msg.visible = true
		sync_home_status.call()
		_refresh_hud()
	)
	body.add_child(b_cook)

	if GameState.unpaid_bills > 0:
		var b_pay := UIFactory.make_button("จ่ายบิลส่วนตัวทั้งหมด (%d บาท)" % GameState.unpaid_bills, UITokens.COL_WARNING, 48, 16, "money")
		b_pay.pressed.connect(func() -> void:
			var r: Dictionary = GameState.pay_all_bills()
			msg.text = str(r["message"])
			msg.add_theme_color_override("font_color", UITokens.COL_SUCCESS if bool(r.get("ok", false)) else UITokens.COL_DANGER)
			msg.visible = true
			if bool(r["ok"]):
				b_pay.disabled = true
			sync_home_status.call()
			_refresh_hud()
		)
		body.add_child(b_pay)


func _open_shop_modal() -> void:
	var city: Dictionary = GameState.get_current_city()
	var heading: String = _get_building_title("zone_shop")
	var ui: Dictionary = _make_modal_card("%s (เงินส่วนตัว: %d บาท)" % [heading, GameState.personal_cash], 640, "shop")
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]
	var title_lbl: Label = ui["title_lbl"]
	var sync_shop_hdr := func() -> void:
		title_lbl.text = "%s (เงินส่วนตัว: %d บาท | กระเป๋าของฝาก: %d ชิ้น)" % [heading, GameState.personal_cash, GameState.gift_inventory.size()]
		_refresh_hud()

	if GameState.role == "player":
		body.add_child(UIFactory.make_body_label("อาหาร & อุปกรณ์ (ค่าครองชีพเมือง x%.2f)" % float(city["food_mult"]), 15, UITokens.COL_GOLD))
		for item: Dictionary in WorldData.get_shop_consumables():
			var price: int = int(round(float(item["price"]) * float(city["food_mult"])))
			var b := UIFactory.make_button("%s — %d บาท" % [item["name"], price], UITokens.COL_SUCCESS, 48, 15, "shop")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(func() -> void:
				var r: Dictionary = GameState.buy_consumable(item)
				msg.text = "%s (เงินเหลือ %d บาท)" % [str(r["message"]), GameState.personal_cash]
				msg.add_theme_color_override("font_color", UITokens.COL_SUCCESS if bool(r.get("ok", false)) else UITokens.COL_DANGER)
				msg.visible = true
				sync_shop_hdr.call()
			)
			body.add_child(b)

	var gift_hdr: String = "ของขวัญ / ของฝาก 12 ชนิด (แต่ละคนในเมืองชอบ-เกลียดไม่เหมือนกัน!)" if GameState.role == "player" else "ของฝาก / ของรับรอง 12 ชนิด (เลือกให้เหมาะกับนิสัยแต่ละคนเพื่อสร้างความสัมพันธ์)"
	body.add_child(UIFactory.make_body_label(gift_hdr, 15, UITokens.COL_GOLD))
	for gift: Dictionary in WorldData.get_gifts():
		var b := UIFactory.make_button("%s (%d บาท) — %s" % [gift["name"], int(gift["price"]), gift["desc"]], UITokens.COL_INFO, 48, 14, "star")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.buy_gift(gift)
			msg.text = "%s (ในกระเป๋า %d ชิ้น)" % [str(r["message"]), GameState.gift_inventory.size()]
			msg.add_theme_color_override("font_color", UITokens.COL_SUCCESS if bool(r.get("ok", false)) else UITokens.COL_DANGER)
			msg.visible = true
			sync_shop_hdr.call()
		)
		body.add_child(b)


func _open_side_job_modal() -> void:
	var city: Dictionary = GameState.get_current_city()
	var heading: String = _get_building_title("zone_job")

	if GameState.role == "board":
		var ui_b: Dictionary = _make_modal_card(heading, 600, "finance")
		var body_b: VBoxContainer = ui_b["body"]
		var msg_b: Label = ui_b["msg"]
		var club: Dictionary = GameState.get_current_club()
		var est: int = 900 + int(club.get("stadium_level", 1)) * 320
		body_b.add_child(UIFactory.make_body_label(
			"เข้าพบนักธุรกิจในเมือง%s เพื่อปิดดีลสปอนเซอร์รายสัปดาห์\n• รายได้เข้าสโมสร: +%d บาท\n• เบี้ยเลี้ยงผู้บริหาร: +260 บาท\n• ใช้เวลา 1 ช่วง" % [city["name"], est],
			15, UITokens.TEXT_PRIMARY
		))
		var pitch_b := UIFactory.make_button("เจรจาดีลสปอนเซอร์ (+%d เข้าสโมสร)" % est, UITokens.ROLE_BOARD_ACCENT, 52, 16, "money")
		pitch_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.do_board_sponsor_pitch()
			if bool(r["ok"]):
				_close_modal()
				_show_toast(str(r["message"]), "good")
			else:
				msg_b.text = str(r["message"])
				msg_b.visible = true
		)
		body_b.add_child(pitch_b)
		return

	if GameState.role == "coach":
		var ui_c: Dictionary = _make_modal_card(heading, 600, "scout")
		var body_c: VBoxContainer = ui_c["body"]
		var msg_c: Label = ui_c["msg"]
		var club_c: Dictionary = GameState.get_current_club()
		var total_scouts: int = GameState.scout_pool.size()
		var scouted_cnt: int = 0
		for sp: Dictionary in GameState.scout_pool:
			if bool(sp.get("scouted", false)):
				scouted_cnt += 1
		body_c.add_child(UIFactory.make_body_label(
			"ศูนย์เครือข่ายแมวมองเมือง%s — สอดส่องนักเตะทั่ว 6 ดิวิชั่น\n• รายชื่อในตลาดตอนนี้: %d คน (สเกาต์ข้อมูลแล้ว %d คน)\n• งบเสริมทัพสโมสรปัจจุบัน: %d บาท" % [
				city["name"], total_scouts, scouted_cnt, int(club_c.get("club_cash", 0))
			], 15, UITokens.TEXT_PRIMARY
		))
		var open_sc_b := UIFactory.make_button("เปิดหน้าต่างแมวมอง & ซื้อขายนักเตะ", UITokens.ROLE_COACH_ACCENT, 50, 16, "scout")
		open_sc_b.pressed.connect(func() -> void: _open_phone_hub_section("coach_squad_scout"))
		body_c.add_child(open_sc_b)
		var req_b := UIFactory.make_button("ยื่นเรื่องของบเสริมทัพเพิ่มจากบอร์ด (+2,200 บ.)", UITokens.COL_WARNING, 48, 15, "money")
		req_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.request_board_extra_budget()
			msg_c.text = str(r["message"])
			msg_c.visible = true
		)
		body_c.add_child(req_b)
		return

	# Player Mode: City Side-Job
	var ui: Dictionary = _make_modal_card(heading, 580, "briefcase")
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]
	body.add_child(UIFactory.make_body_label("งาน: %s\nค่าตอบแทนเข้ากระเป๋าส่วนตัว: +%d บาท\nใช้พลังงาน -22 | หิว -14 | ความสะอาด -15 | ข้ามเวลา 1 ช่วง" % [
		city["side_job_name"], int(city["side_job_pay"])
	], 15, UITokens.TEXT_PRIMARY))
	var work_b := UIFactory.make_button("เริ่มทำงานเสริม (+%d บาท)" % int(city["side_job_pay"]), UITokens.COL_WARNING, 52, 16, "briefcase")
	work_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_side_job()
		if bool(r["ok"]):
			_close_modal()
			_show_toast(str(r["message"]), "good")
		else:
			msg.text = str(r["message"])
			msg.visible = true
	)
	body.add_child(work_b)


func _open_training_modal() -> void:
	var heading: String = _get_building_title("zone_train")
	# Strictly Role-Specific Training Ground!
	if GameState.role == "coach":
		var ui_c: Dictionary = _make_modal_card(heading, 600, "tactics")
		var body_c: VBoxContainer = ui_c["body"]
		var msg_c: Label = ui_c["msg"]
		var club: Dictionary = GameState.get_current_club()
		body_c.add_child(UIFactory.make_body_label("พลังทีมปัจจุบัน: รวม %d | เกมรุก %d | เกมรับ %d\nเลือกโปรแกรมซ้อมให้ลูกทีมวันนี้ (ข้ามเวลา 1 ช่วง):" % [
			int(club["strength"]), int(club["attack"]), int(club["defense"])
		], 15, UITokens.TEXT_PRIMARY))
		var c_drills: Array[Dictionary] = [
			{"k": "attack", "label": "ติวเข้มเกมรุกและจบสกอร์ (Attack +2, พลังทีม +1)", "icon": "ball"},
			{"k": "defense", "label": "ติวเข้มเกมรับและยืนโซน (Defense +2, พลังทีม +1)", "icon": "tactics"},
			{"k": "teamwork", "label": "ซ้อมจูนทีมเวิร์ก (+ขวัญกำลังใจ & Trust ลูกทีมทุกคน)", "icon": "team"},
		]
		for d: Dictionary in c_drills:
			var b := UIFactory.make_button(str(d["label"]), UITokens.ROLE_COACH_ACCENT, 48, 15, str(d["icon"]))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(func() -> void:
				var r: Dictionary = GameState.do_team_training(str(d["k"]))
				if bool(r["ok"]):
					_close_modal()
					_show_toast(str(r["message"]), "good")
				else:
					msg_c.text = str(r["message"])
					msg_c.visible = true
			)
			body_c.add_child(b)
		return

	if GameState.role == "board":
		var ui_b: Dictionary = _make_modal_card(heading, 600, "board")
		var body_b: VBoxContainer = ui_b["body"]
		var msg_b: Label = ui_b["msg"]
		var club: Dictionary = GameState.get_current_club()
		body_b.add_child(UIFactory.make_body_label("ในฐานะบอร์ดบริหาร คุณไม่ได้ลงไปฝึกซ้อมเอง แต่สามารถอนุมัติงบพัฒนาศูนย์ฝึกและอัดฉีดทีมได้!\n• ระดับสนาม & ศูนย์ฝึกปัจจุบัน: Lv.%d/6\n• งบสโมสรคงเหลือ: %d บาท" % [
			int(club["stadium_level"]), int(club["club_cash"])
		], 15, UITokens.TEXT_PRIMARY))
		var up_b := UIFactory.make_button("อนุมัติงบอัปเกรดศูนย์ฝึก & สนาม (-%d)" % (3500 * int(club["stadium_level"])), UITokens.COL_SUCCESS, 48, 15, "stadium")
		up_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.upgrade_stadium()
			msg_b.text = str(r["message"])
			msg_b.visible = true
		)
		body_b.add_child(up_b)
		var bon_b := UIFactory.make_button("อัดฉีดโบนัสให้โค้ชและนักเตะ (-1,000)", UITokens.ROLE_BOARD_ACCENT, 48, 15, "money")
		bon_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.pay_team_bonus()
			msg_b.text = str(r["message"])
			msg_b.visible = true
		)
		body_b.add_child(bon_b)
		return

	# Player Mode: Personal Skill Drills
	var ui: Dictionary = _make_modal_card(heading, 600, "train")
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]
	body.add_child(UIFactory.make_body_label("ค่าพลังของคุณ: วิ่ง %d | ยิง %d | จ่าย %d | อึด %d | รับ %d | ความฟิต %d%%\nซ้อม 1 รอบ: พลังงาน -20, หิว -16, สะอาด -22, โค้ชเคารพ +5" % [
		GameState.pace, GameState.shooting, GameState.passing, GameState.stamina_stat, GameState.defending, GameState.fitness
	], 15, UITokens.TEXT_PRIMARY))
	var drills: Array[Dictionary] = [
		{"k": "pace", "name": "ซ้อมสปรินต์ความเร็ว (สปีด +1)", "icon": "speed"},
		{"k": "shooting", "name": "ซ้อมจบสกอร์หน้าประตู (ยิง +1)", "icon": "ball"},
		{"k": "passing", "name": "ซ้อมจ่ายบอลทะลุช่อง (จ่าย +1)", "icon": "tactics"},
		{"k": "stamina", "name": "ซ้อมฟิตเนส & เกมรับ (อึด & รับ +1)", "icon": "energy"},
	]
	for d: Dictionary in drills:
		var b := UIFactory.make_button(str(d["name"]), UITokens.COL_SUCCESS, 48, 15, str(d["icon"]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.do_train(str(d["k"]))
			if bool(r["ok"]):
				_close_modal()
				_show_toast(str(r["message"]), "good")
			else:
				msg.text = str(r["message"])
				msg.visible = true
		)
		body.add_child(b)


func _open_stadium_modal() -> void:
	var fix: Dictionary = GameState.get_current_fixture()
	var prof: Dictionary = RoleSystem.get_role_profile(GameState.role)
	var heading: String = _get_building_title("zone_stadium")
	var ui: Dictionary = _make_modal_card("%s — สัปดาห์ที่ %d [%s]" % [heading, GameState.week, prof["title"]], 600, "stadium")
	var body: VBoxContainer = ui["body"]

	if GameState.match_played_this_week:
		var done_msg: String = "สัปดาห์นี้แข่งเสร็จแล้ว! กลับที่พักเข้านอนเพื่อขึ้นสัปดาห์ใหม่และรับค่าเหนื่อย/บิล" if GameState.role == "player" else "สัปดาห์นี้แข่งเสร็จแล้ว! กลับสำนักงานเพื่อเลื่อนวันเข้าสู่สัปดาห์การแข่งขันถัดไป"
		body.add_child(UIFactory.make_body_label(done_msg, 16, UITokens.COL_GOLD))
		return
	if fix.is_empty():
		body.add_child(UIFactory.make_body_label("ไม่พบโปรแกรมแข่งขัน", 16, UITokens.COL_DANGER))
		return

	var home: Dictionary = GameState.clubs_by_id[fix["home_id"]]
	var away: Dictionary = GameState.clubs_by_id[fix["away_id"]]
	var role_note: String = ""
	match GameState.role:
		"coach":
			role_note = "บทบาทวันแข่ง: คุมแท็กติกข้างสนาม 2.5D (เปลี่ยนแผน/สั่งบุก-รับ/ปลุกใจทีมแบบเรียลไทม์)"
		"board":
			role_note = "บทบาทวันแข่ง: ชมจากห้อง VIP ดูรายได้ตั๋ว กระแสแฟนบอล และตัดสินใจอัดฉีดหลังจบเกม"
		_:
			var coach: Dictionary = GameState.get_npc("npc_coach")
			var sel: String = SocialEngine.compute_coach_selection(coach, GameState.fitness, GameState.morale) if not coach.is_empty() else "STARTER"
			role_note = "สถานะจากโค้ช: %s" % ("ได้ลงตัวจริง!" if sel == "STARTER" else "โดนจับนั่งสำรอง (ลงนาที 60')!")

	body.add_child(UIFactory.make_body_label("%s (พลัง %d)  VS  %s (พลัง %d)\n%s\nรูปแบบ: สนาม HD-2D %dv%d (%s)" % [
		home["name"], int(home["strength"]), away["name"], int(away["strength"]),
		role_note,
		EditionConfig.get_default_match_side_size(), EditionConfig.get_default_match_side_size(),
		"แมตช์กลางคืนไฟสปอตไลต์" if (GameState.week % 2 == 0 or int(home["division"]) <= 2) else "แมตช์กลางวัน"
	], 15, UITokens.TEXT_PRIMARY))

	var play_b := UIFactory.make_button("เข้าสู่สนาม HD-2D 2.5D ทันที", prof["accent"], 56, 18, "whistle")
	play_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_whistle")
		if _touch_ui:
			_touch_ui.reset_inputs()
		GameState.day_in_week = 4
		GameState.build_match_context()
		get_tree().change_scene_to_file("res://scenes/match/match_scene.tscn")
	)
	body.add_child(play_b)


func _open_npc_modal(npc_id: String) -> void:
	var npc: Dictionary = GameState.get_npc(npc_id)
	if npc.is_empty():
		return
	var ui: Dictionary = _make_modal_card(str(npc["name"]), 640, "team")
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	var bond: int = SocialEngine.get_overall_bond(npc)
	body.add_child(UIFactory.make_body_label("ความสัมพันธ์: %s (%d) | Trust %d / Closeness %d / Respect %d\nนิสัย: %s\nสตอรี่: %s" % [
		SocialEngine.get_bond_label(npc), bond, int(npc["trust"]), int(npc["closeness"]), int(npc["respect"]),
		", ".join(npc["traits"]), str(npc["backstory"])
	], 14, UITokens.TEXT_PRIMARY))

	var topics: Array[Dictionary] = SocialEngine.get_available_topics(GameState.role, npc)
	for t: Dictionary in topics:
		var tid: String = str(t.get("id", "life"))
		var ic_key: String = str(t.get("icon_key", "team"))
		var lbl_txt: String = str(t.get("label", "พูดคุย"))
		var desc_txt: String = str(t.get("desc", ""))
		var tb := UIFactory.make_button("%s — %s" % [lbl_txt, desc_txt] if desc_txt != "" else lbl_txt, UITokens.COL_INFO, 48, 14, ic_key)
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.pressed.connect(func() -> void:
			var res: Dictionary = GameState.talk_npc(npc_id, tid)
			msg.text = "\"%s\" (ความสัมพันธ์ %+d)" % [str(res["reply"]), int(res["delta"])]
			msg.visible = true
			_refresh_hud()
		)
		body.add_child(tb)

	body.add_child(UIFactory.make_body_label("มอบของขวัญ (%d ชิ้นในกระเป๋า — ระวัง! แต่ละคนชอบ/เกลียดต่างกัน)" % GameState.gift_inventory.size(), 15, UITokens.COL_GOLD))
	if GameState.gift_inventory.is_empty():
		body.add_child(UIFactory.make_body_label("ไม่มีของขวัญในกระเป๋า — ซื้อได้ที่ร้านค้าเมือง", 14, UITokens.TEXT_MUTED))
	else:
		var seen: Dictionary = {}
		for gid: String in GameState.gift_inventory:
			if seen.has(gid):
				continue
			seen[gid] = true
			var gdata: Dictionary = _get_gift_data(gid)
			if gdata.is_empty():
				continue
			var count: int = GameState.gift_inventory.count(gid)
			var gb := UIFactory.make_button("ให้ '%s' (มี %d ชิ้น)" % [gdata["name"], count], Color(0.56, 0.34, 0.72), 48, 15, "star")
			gb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var target_gid: String = gid
			gb.pressed.connect(func() -> void:
				var res: Dictionary = GameState.give_gift_to_npc(npc_id, target_gid)
				_open_npc_modal(npc_id)
				_show_toast("\"%s\" (%+d)" % [str(res["reply"]), int(res["delta"])], "good" if int(res["delta"]) > 0 else "danger")
			)
			body.add_child(gb)


func _get_gift_data(gid: String) -> Dictionary:
	for g: Dictionary in WorldData.get_gifts():
		if str(g["id"]) == gid:
			return g
	return {}


func _open_dilemma_modal(dilemma: Dictionary) -> void:
	if dilemma.is_empty():
		return
	var ui: Dictionary = _make_modal_card("เหตุการณ์ตัดสินใจประจำสัปดาห์ [%s]" % RoleSystem.get_role_profile(GameState.role)["title"], 620, "warn")
	var body: VBoxContainer = ui["body"]
	body.add_child(UIFactory.make_body_label(str(dilemma.get("title", "")), 18, UITokens.COL_GOLD))
	body.add_child(UIFactory.make_body_label(str(dilemma.get("desc", "")), 15, UITokens.TEXT_PRIMARY))
	for opt: Dictionary in dilemma.get("options", []):
		var col: Color = UITokens.COL_DANGER if str(opt.get("id", "")) == "ignore" else UIFactory.get_role_accent(GameState.role)
		var b := UIFactory.make_button(str(opt["label"]), col, 52, 15, "check")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var chosen: Dictionary = opt
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			var txt: String = GameState.resolve_dilemma(chosen)
			_close_modal()
			_show_toast(txt, "good" if str(chosen.get("id", "")) != "ignore" else "danger")
		)
		body.add_child(b)


func _apply_role_transition(new_role: String, toast_msg: String) -> void:
	GameState.role = new_role
	var theme: Dictionary = UITokens.role_theme(new_role)
	if _player_sprite and ResourceLoader.exists(str(theme["sprite_path"])):
		_player_sprite.texture = load(str(theme["sprite_path"]))
	if _waypoint_arrow and _waypoint_arrow.material_override is StandardMaterial3D:
		var wmat := _waypoint_arrow.material_override as StandardMaterial3D
		wmat.albedo_color = theme["accent"] as Color
		wmat.emission = theme["accent"] as Color
	_rebuild_city_world()
	_close_modal()
	if has_node("/root/SaveManager"):
		SaveManager.save_game()
	_show_toast(toast_msg, "good")


func _open_retirement_modal(summary: Dictionary) -> void:
	var ui: Dictionary = _make_modal_card("วาระอำลาสนามในฐานะนักเตะ (อายุ %d ปี)" % int(summary.get("age", 35)), 600, "trophy")
	var body: VBoxContainer = ui["body"]
	body.add_child(UIFactory.make_body_label("สถิติตลอดอาชีพ: ลงสนาม %d นัด | ยิง %d ประตู | แอสซิสต์ %d ครั้ง\nเลือกบทบาทใหม่เพื่อสานต่อเรื่องราวในลีกเดิมได้ทันที:" % [
		int(summary.get("matches", 0)), int(summary.get("goals", 0)), int(summary.get("assists", 0))
	], 15, UITokens.TEXT_PRIMARY))
	var b_coach := UIFactory.make_button("ผันตัวเป็น 'โค้ชผู้จัดการทีม' ต่อในเซฟนี้", UITokens.ROLE_COACH_ACCENT, 50, 16, "coach")
	b_coach.pressed.connect(func() -> void: _apply_role_transition("coach", "เริ่มต้นบทใหม่ในฐานะโค้ชผู้จัดการทีม!"))
	body.add_child(b_coach)
	var b_board := UIFactory.make_button("ผันตัวเป็น 'บอร์ดบริหารสโมสร' ต่อในเซฟนี้", UITokens.ROLE_BOARD_ACCENT, 50, 16, "board")
	b_board.pressed.connect(func() -> void: _apply_role_transition("board", "เริ่มต้นบทใหม่ในฐานะบอร์ดบริหารสโมสร!"))
	body.add_child(b_board)
