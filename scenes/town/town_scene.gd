extends Node3D
## Playable HD-2D 3D Open Town & Life Simulation Scene!
## - Dynamically themes buildings, ground, and lighting to whichever of the 10 Cities your club is in.
## - 4 Time-of-Day HD-2D lighting states (Morning / Afternoon / Evening / Night streetlamps).
## - Power outage actually shuts off your Home apartment porch light!
## - 5 Interactive Zones (Home, Shop, Side Job, Training Ground, Stadium Gate) + 6 Walkable NPCs
##   (Family, Coach, Captain, Best Friend, Rival Teammate, Board Director — NO girlfriend!).
## - Full Mobile TouchJoystick + PC Keyboard/Gamepad + PC Extended Live Side Dashboard!

var _player: Node3D
var _player_sprite: Sprite3D
var _player_shadow: Sprite3D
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

# UI Layers
var _hud_layer: CanvasLayer
var _modal_layer: CanvasLayer
var _touch_ui: TouchControlsOverlay
var _active_modal: Control = null

# HUD Controls
var _header_lbl: Label
var _cash_lbl: Label
var _hunger_bar: ProgressBar
var _energy_bar: ProgressBar
var _hygiene_bar: ProgressBar
var _morale_bar: ProgressBar
var _prompt_btn: Button
var _toast_lbl: Label
var _pc_side_panel: PanelContainer
var _pc_side_lbl: Label
var _bill_warn_lbl: Label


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
	EventBus.time_slot_changed.connect(func(_i: int, _n: String) -> void: _apply_time_of_day_lighting())
	EventBus.club_changed.connect(func(_cid: String, _city: String) -> void:
		_rebuild_city_world()
		_apply_time_of_day_lighting()
		_refresh_hud()
	)
	EventBus.graphics_changed.connect(_apply_graphics_quality)
	EventBus.edition_changed.connect(func(_n: String) -> void: _refresh_pc_side_panel())
	EventBus.toast_message.connect(_show_toast)
	EventBus.dilemma_triggered.connect(_open_dilemma_modal)
	EventBus.career_ended.connect(_open_retirement_modal)

	AudioManager.play_bgm("bgm_town")

	# If there's an unresolved weekly dilemma, present it immediately!
	if not GameState.pending_dilemma.is_empty():
		call_deferred("_open_dilemma_modal", GameState.pending_dilemma)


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

	var tag := Label3D.new()
	tag.text = GameState.player_name
	tag.font_size = 22
	tag.pixel_size = 0.0085
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 1.95, 0)
	tag.modulate = UIFactory.COL_GOLD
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

	# Split ground into 2 chunks (West & East) to comfortably obey Mobile Renderer's 8-light-per-mesh rule!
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

	# 5 Interactive HD-2D Town Buildings
	var bldgs: Array[Dictionary] = [
		{"id": "zone_home", "name": "ที่พักของคุณ (%s)" % WorldData.HOUSING_TIERS[GameState.housing_index]["name"], "pos": Vector3(-11.0, 0.0, -5.2), "size": Vector3(5.2, 4.2, 4.0), "col": b_col, "door": Vector3(-11.0, 0.0, -2.5), "is_home": true},
		{"id": "zone_shop", "name": "ร้านค้าเมือง & ของฝาก", "pos": Vector3(-3.8, 0.0, -5.2), "size": Vector3(5.0, 3.8, 3.8), "col": acc_col.lerp(b_col, 0.5), "door": Vector3(-3.8, 0.0, -2.5)},
		{"id": "zone_job", "name": "งานเสริม: %s" % city["side_job_name"], "pos": Vector3(3.8, 0.0, -5.2), "size": Vector3(5.0, 3.8, 3.8), "col": b_col.darkened(0.15), "door": Vector3(3.8, 0.0, -2.5)},
		{"id": "zone_train", "name": "สนามซ้อมสโมสร", "pos": Vector3(11.2, 0.0, -5.2), "size": Vector3(5.6, 2.6, 4.2), "col": Color(0.22, 0.56, 0.34), "door": Vector3(11.2, 0.0, -2.5)},
		{"id": "zone_stadium", "name": "ประตูสนามแข่งขัน (Match Day)", "pos": Vector3(0.0, 0.0, 6.4), "size": Vector3(8.5, 4.6, 3.4), "col": acc_col, "door": Vector3(0.0, 0.0, 4.1)},
	]

	for b: Dictionary in bldgs:
		_spawn_building(b)

	# Decorative Pixel Trees & 3 Streetlamps (Total OmniLights <= 4 -> ultra fast on Android!)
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

	# Spawn Walkable NPCs (Family, Coach, Board, Shopkeeper, Captain, Best Friend, Rival)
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

	# Glowing Door Marker Disc on Ground
	var marker := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.72
	cm.bottom_radius = 0.72
	cm.height = 0.06
	marker.mesh = cm
	marker.position = b["door"] + Vector3(0, 0.03, 0)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = UIFactory.COL_GOLD
	mmat.emission_enabled = true
	mmat.emission = UIFactory.COL_GOLD
	mmat.emission_energy_multiplier = 1.4
	marker.material_override = mmat
	_city_root.add_child(marker)

	# Floating Signboard Label3D
	var lbl := Label3D.new()
	lbl.text = str(b["name"])
	lbl.font_size = 24
	lbl.pixel_size = 0.01
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = b["pos"] + Vector3(0.0, b["size"].y + 0.85, 0.0)
	lbl.modulate = Color(1.0, 0.94, 0.72)
	lbl.outline_size = 8
	_city_root.add_child(lbl)

	if bool(b.get("is_home", false)):
		_home_lamp = OmniLight3D.new()
		_home_lamp.light_color = Color(1.0, 0.86, 0.55)
		_home_lamp.light_energy = 2.5
		_home_lamp.omni_range = 7.5
		_home_lamp.position = b["door"] + Vector3(0, 2.4, 0.2)
		_city_root.add_child(_home_lamp)

	_interactables.append({
		"type": "zone",
		"id": str(b["id"]),
		"name": str(b["name"]),
		"pos": b["door"],
	})


func _spawn_streetlamp(pos: Vector3) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.10
	pm.height = 3.8
	pole.mesh = pm
	pole.position = pos + Vector3(0, 1.9, 0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.20, 0.24, 0.30)
	pole.material_override = pmat
	_city_root.add_child(pole)

	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	bulb.mesh = sm
	bulb.position = pos + Vector3(0, 3.85, 0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.92, 0.65)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.85, 0.45)
	bmat.emission_energy_multiplier = 2.4
	bulb.material_override = bmat
	_city_root.add_child(bulb)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.84, 0.50)
	light.light_energy = 2.8
	light.omni_range = 8.5
	light.position = pos + Vector3(0, 3.5, 0.4)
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

	var lbl := Label3D.new()
	lbl.text = str(npc["name"]).split(" ")[0]
	lbl.font_size = 20
	lbl.pixel_size = 0.0085
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 1.92, 0)
	lbl.modulate = Color(0.65, 0.96, 0.80) if npc.get("role", "") == "FAMILY" else Color(0.86, 0.92, 1.0)
	lbl.outline_size = 6
	holder.add_child(lbl)

	_interactables.append({
		"type": "npc",
		"id": str(npc["id"]),
		"name": str(npc["name"]),
		"pos": pos,
		"sprite": sp,
	})


func _apply_time_of_day_lighting() -> void:
	if not _world_env or not _dir_light:
		return
	var city: Dictionary = GameState.get_current_city()
	var tint: Color = city["ambient_tint"]
	var env: Environment = _world_env.environment
	var slot: int = GameState.time_slot

	match slot:
		0: # Morning
			env.background_color = Color(0.50, 0.72, 0.95).lerp(tint, 0.25)
			env.ambient_light_color = Color(0.74, 0.78, 0.84) * tint
			env.ambient_light_energy = 0.82
			_dir_light.light_color = Color(1.0, 0.95, 0.82)
			_dir_light.light_energy = 1.30
			_dir_light.rotation_degrees = Vector3(-38.0, 42.0, 0.0)
		1: # Afternoon
			env.background_color = Color(0.38, 0.64, 0.92).lerp(tint, 0.20)
			env.ambient_light_color = Color(0.78, 0.82, 0.86) * tint
			env.ambient_light_energy = 0.88
			_dir_light.light_color = Color(1.0, 0.98, 0.90)
			_dir_light.light_energy = 1.45
			_dir_light.rotation_degrees = Vector3(-62.0, 12.0, 0.0)
		2: # Golden Evening Sunset
			env.background_color = Color(0.42, 0.24, 0.28).lerp(tint, 0.15)
			env.ambient_light_color = Color(0.76, 0.50, 0.42)
			env.ambient_light_energy = 0.72
			_dir_light.light_color = Color(1.0, 0.62, 0.34)
			_dir_light.light_energy = 1.15
			_dir_light.rotation_degrees = Vector3(-24.0, -48.0, 0.0)
		_: # HD-2D Atmospheric Night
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
	# Real visual consequence: Electricity cut shuts off apartment porch light!
	if is_instance_valid(_home_lamp):
		_home_lamp.light_energy = 0.0 if GameState.power_outage else (3.4 if slot >= 2 else 0.4)


func _apply_graphics_quality(q: int) -> void:
	var use_blob: bool = (q == SettingsManager.GraphicsQuality.LOW)
	if _dir_light:
		_dir_light.shadow_enabled = not use_blob
	if _world_env and _world_env.environment:
		_world_env.environment.glow_enabled = (q >= SettingsManager.GraphicsQuality.MEDIUM)
	if _player_sprite:
		_player_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use_blob else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for it: Dictionary in _interactables:
		if it.has("sprite") and is_instance_valid(it["sprite"]):
			(it["sprite"] as Sprite3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use_blob else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 15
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

	# Top-left Status Card (Life Sim Bars + Date/City/Role)
	var top_p := PanelContainer.new()
	top_p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.05, 0.08, 0.14, 0.88), UIFactory.COL_GOLD, 12, 10))
	top_p.offset_left = 0
	top_p.offset_top = 0
	top_p.offset_right = 510
	top_p.offset_bottom = 128
	root_c.add_child(top_p)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 5)
	top_p.add_child(tv)

	_header_lbl = UIFactory.make_label("", 15, UIFactory.COL_GOLD)
	tv.add_child(_header_lbl)
	_cash_lbl = UIFactory.make_label("", 14, UIFactory.COL_TEXT)
	tv.add_child(_cash_lbl)

	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 8)
	tv.add_child(bars_row)

	_hunger_bar = _add_stat_chip(bars_row, "อิ่ม", Color(0.92, 0.56, 0.20))
	_energy_bar = _add_stat_chip(bars_row, "แรง", UIFactory.COL_GREEN)
	_hygiene_bar = _add_stat_chip(bars_row, "สะอาด", Color(0.24, 0.74, 0.92))
	_morale_bar = _add_stat_chip(bars_row, "ใจ", UIFactory.COL_GOLD)

	_bill_warn_lbl = UIFactory.make_label("", 13, Color(1.0, 0.45, 0.45))
	_bill_warn_lbl.visible = false
	tv.add_child(_bill_warn_lbl)

	# Top-right Quick Action Buttons (Phone/Management Hub + Match Day Shortcut)
	var tr_box := HBoxContainer.new()
	tr_box.anchor_left = 1.0
	tr_box.anchor_right = 1.0
	tr_box.offset_left = -360
	tr_box.offset_right = 0
	tr_box.offset_top = 0
	tr_box.offset_bottom = 52
	tr_box.add_theme_constant_override("separation", 8)
	root_c.add_child(tr_box)

	var phone_btn := UIFactory.make_button("📱 มือถือ / ลีก / บอร์ด", UIFactory.COL_BLUE, 48, 15)
	phone_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phone_btn.pressed.connect(_open_phone_hub)
	tr_box.add_child(phone_btn)

	var match_btn := UIFactory.make_button("⚽ ลงแข่ง!", UIFactory.COL_GREEN, 48, 15)
	match_btn.custom_minimum_size = Vector2(120, 48)
	match_btn.pressed.connect(_open_stadium_modal)
	tr_box.add_child(match_btn)

	# PC Extended Multi-Panel Right Live Dashboard (FM26 PC Style!)
	_pc_side_panel = PanelContainer.new()
	_pc_side_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.05, 0.08, 0.14, 0.86), UIFactory.COL_BLUE, 12, 10))
	_pc_side_panel.anchor_left = 1.0
	_pc_side_panel.anchor_right = 1.0
	_pc_side_panel.offset_left = -290
	_pc_side_panel.offset_right = 0
	_pc_side_panel.offset_top = 62
	_pc_side_panel.offset_bottom = 278
	root_c.add_child(_pc_side_panel)
	_pc_side_lbl = UIFactory.make_label("", 13, UIFactory.COL_TEXT)
	_pc_side_panel.add_child(_pc_side_lbl)
	_refresh_pc_side_panel()

	# Bottom-center Context Interact Button (clickable directly on both PC and Mobile!)
	_prompt_btn = UIFactory.make_button("", UIFactory.COL_GOLD.darkened(0.15), 50, 17)
	_prompt_btn.anchor_left = 0.5
	_prompt_btn.anchor_right = 0.5
	_prompt_btn.anchor_top = 1.0
	_prompt_btn.anchor_bottom = 1.0
	_prompt_btn.offset_left = -210
	_prompt_btn.offset_right = 210
	_prompt_btn.offset_top = -62
	_prompt_btn.offset_bottom = -10
	_prompt_btn.visible = false
	_prompt_btn.pressed.connect(_trigger_nearest_interaction)
	root_c.add_child(_prompt_btn)

	# Toast Notification Banner
	_toast_lbl = UIFactory.make_label("", 16, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_lbl.anchor_left = 0.5
	_toast_lbl.anchor_right = 0.5
	_toast_lbl.offset_left = -360
	_toast_lbl.offset_right = 360
	_toast_lbl.offset_top = 136
	_toast_lbl.add_theme_constant_override("outline_size", 6)
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.10))
	_toast_lbl.visible = false
	root_c.add_child(_toast_lbl)

	# Mobile Touch Joystick + Interact/Sprint Buttons
	_touch_ui = TouchControlsOverlay.new()
	_touch_ui.control_mode = "town"
	add_child(_touch_ui)


func _add_stat_chip(parent: HBoxContainer, label_s: String, col: Color) -> ProgressBar:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	v.add_child(UIFactory.make_label(label_s, 12, UIFactory.COL_MUTED))
	var pb := UIFactory.make_bar(80.0, 100.0, col, 12)
	v.add_child(pb)
	return pb


func _refresh_hud() -> void:
	var club: Dictionary = GameState.get_current_club()
	var city: Dictionary = GameState.get_current_city()
	if _header_lbl:
		_header_lbl.text = "%s (%s) • เมือง%s • ส.%d %s %s" % [
			club.get("name", "-"), GameState.get_role_label(), city["name"],
			GameState.week, GameState.get_day_label(), GameState.get_time_label()
		]
	if _cash_lbl:
		_cash_lbl.text = "เงินส่วนตัว: %d บาท | งบสโมสร: %d | ดิวิชั่น %d | อายุ %d ปี | ของฝาก: %d ชิ้น" % [
			GameState.personal_cash, int(club.get("club_cash", 0)), int(club.get("division", 6)), GameState.age, GameState.gift_inventory.size()
		]
	if _hunger_bar:
		_hunger_bar.value = GameState.hunger
	if _energy_bar:
		_energy_bar.value = GameState.energy
	if _hygiene_bar:
		_hygiene_bar.value = GameState.hygiene
	if _morale_bar:
		_morale_bar.value = GameState.morale
	if _bill_warn_lbl:
		if GameState.power_outage or GameState.water_outage:
			_bill_warn_lbl.text = "⚠️ โดนตัดน้ำ-ตัดไฟ! ค้างบิล %d บาท — กดปุ่มมือถือเพื่อชำระด่วน" % GameState.unpaid_bills
			_bill_warn_lbl.visible = true
		elif GameState.unpaid_bills > 0:
			_bill_warn_lbl.text = "บิลสัปดาห์นี้ค้างชำระ: %d บาท (จ่ายได้ที่บ้านหรือในมือถือ)" % GameState.unpaid_bills
			_bill_warn_lbl.visible = true
		else:
			_bill_warn_lbl.visible = false
	_apply_time_of_day_lighting()
	_refresh_pc_side_panel()


func _refresh_pc_side_panel() -> void:
	if not _pc_side_panel or not _pc_side_lbl:
		return
	_pc_side_panel.visible = EditionConfig.has_multi_panel_hud()
	if not _pc_side_panel.visible:
		return
	var club: Dictionary = GameState.get_current_club()
	var fix: Dictionary = GameState.get_current_fixture()
	var opp_name: String = "-"
	if not fix.is_empty() and GameState.clubs_by_id.has(fix["opponent_id"]):
		opp_name = str(GameState.clubs_by_id[fix["opponent_id"]]["name"])
	var latest: String = GameState.news_feed[0] if not GameState.news_feed.is_empty() else "-"
	_pc_side_lbl.text = "[PC Dashboard — FM Mode]\nนัดถัดไป: พบ %s (%s)\nคะแนนลีก: %d แต้ม (แข่ง %d)\nฟิต: %d | ยิง: %d | จ่าย: %d | วิ่ง: %d\n\nข่าวล่าสุด:\n%s" % [
		opp_name, "เหย้า" if bool(fix.get("is_home", true)) else "เยือน",
		int(club.get("pts", 0)), int(club.get("played", 0)),
		GameState.fitness, GameState.shooting, GameState.passing, GameState.pace,
		latest
	]


func _show_toast(msg: String, kind: String = "info") -> void:
	if not _toast_lbl:
		return
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", UIFactory.COL_RED if kind == "danger" else (UIFactory.COL_GREEN if kind == "good" else UIFactory.COL_GOLD))
	_toast_lbl.visible = true
	var t: SceneTreeTimer = get_tree().create_timer(2.8)
	t.timeout.connect(func() -> void:
		if is_instance_valid(_toast_lbl) and _toast_lbl.text == msg:
			_toast_lbl.visible = false
	)


func _physics_process(delta: float) -> void:
	if is_instance_valid(_active_modal):
		return

	if Input.is_action_just_pressed(&"action_menu"):
		_open_phone_hub()
		return

	# Shared movement input (Android TouchJoystick + PC Keyboard WASD + Gamepad)
	var mv: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var sprinting: bool = Input.is_action_pressed(&"action_sprint")
	var spd: float = 7.4 if sprinting else 5.0
	if mv.length() > 0.05:
		var dir := Vector3(mv.x, 0.0, mv.y).normalized()
		_player_facing = dir
		_player.position += dir * spd * delta
		_player.position.x = clampf(_player.position.x, -15.5, 15.5)
		_player.position.z = clampf(_player.position.z, -3.2, 5.2)
		_player_anim += delta * (9.0 if sprinting else 6.5)
		_player_sprite.frame = 1 if (int(_player_anim) % 2 == 0) else 2
		if absf(dir.x) > 0.1:
			_player_sprite.flip_h = dir.x < 0.0
	else:
		_player_sprite.frame = 0

	# Smooth HD-2D camera follow
	var cam_target := Vector3(clampf(_player.position.x * 0.65, -8.5, 8.5), 10.2, _player.position.z + 11.8)
	_camera.position = _camera.position.lerp(cam_target, clampf(delta * 5.0, 0.0, 1.0))

	# Nearest interactable check
	var best: Dictionary = {}
	var best_d: float = 2.6
	for it: Dictionary in _interactables:
		var d: float = _player.position.distance_to(it["pos"])
		if d < best_d:
			best_d = d
			best = it

	_nearest_interactable = best
	if not best.is_empty():
		var action_lbl: String = ("คุยกับ " if best["type"] == "npc" else "เข้า ") + str(best["name"])
		_prompt_btn.text = "[E / แตะ] " + action_lbl
		_prompt_btn.visible = true
		if _touch_ui:
			_touch_ui.set_interact_label("คุย!" if best["type"] == "npc" else "เข้า!", true)
		if Input.is_action_just_pressed(&"action_interact"):
			_trigger_nearest_interaction()
	else:
		_prompt_btn.visible = false
		if _touch_ui:
			_touch_ui.set_interact_label("โต้ตอบ", false)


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
		_touch_ui.visible = false


func _close_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null
	if _touch_ui:
		_touch_ui.visible = true
	_refresh_hud()


func _make_modal_card(title: String, min_w: int = 580) -> Dictionary:
	var root := ColorRect.new()
	root.color = Color(0.02, 0.03, 0.07, 0.78)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(min_w, 340)
	card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_BG, UIFactory.COL_GOLD, 16, 18))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	var tl := UIFactory.make_label(title, 20, UIFactory.COL_GOLD)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tl)
	var xbtn := UIFactory.make_button("ปิด ✕", UIFactory.COL_RED, 38, 15)
	xbtn.custom_minimum_size = Vector2(84, 38)
	xbtn.pressed.connect(_close_modal)
	top.add_child(xbtn)

	var msg_lbl := UIFactory.make_label("", 15, Color(0.68, 0.96, 0.76))
	msg_lbl.visible = false
	v.add_child(msg_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(min_w - 40, 320)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	_set_modal(root)
	return {"root": root, "body": body, "msg": msg_lbl}


func _open_phone_hub() -> void:
	if is_instance_valid(_active_modal):
		return
	var hub := PhoneHubModal.new()
	hub.closed.connect(_close_modal)
	_set_modal(hub)


func _open_home_modal() -> void:
	var ui: Dictionary = _make_modal_card("🏠 ที่พักของคุณ — " + WorldData.HOUSING_TIERS[GameState.housing_index]["name"])
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	var status_s: String = "พลังงาน: %d | อิ่ม: %d | สะอาด: %d | บิลค้างจ่าย: %d บาท" % [GameState.energy, GameState.hunger, GameState.hygiene, GameState.unpaid_bills]
	if GameState.power_outage:
		status_s += "\n⚠️ ไฟดับเพราะค้างค่าไฟ! นอนหลับจะฟื้นแรงน้อยลง 45%"
	if GameState.water_outage:
		status_s += "\n⚠️ น้ำไม่ไหลเพราะค้างค่าน้ำ! อาบน้ำไม่ได้จนกว่าจะจ่ายบิล"
	body.add_child(UIFactory.make_label(status_s, 15, UIFactory.COL_TEXT))

	var b_sleep := UIFactory.make_button("🛏️ เข้านอน (ข้ามไปเช้าวันถัดไป + ฟื้นพลังงาน)", UIFactory.COL_BLUE, 50, 16)
	b_sleep.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_sleep()
		_close_modal()
		_show_toast(str(r["message"]), "good")
	)
	body.add_child(b_sleep)

	var b_shower := UIFactory.make_button("🚿 อาบน้ำทำความสะอาด (+55 ความสะอาด)", Color(0.18, 0.62, 0.78), 48, 16)
	b_shower.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_shower()
		msg.text = str(r["message"])
		msg.visible = true
	)
	body.add_child(b_shower)

	var b_cook := UIFactory.make_button("🍳 ทำกับข้าวกินเองประหยัด (-35 บาท, +42 อิ่ม)", UIFactory.COL_GREEN, 48, 16)
	b_cook.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_cook_home()
		msg.text = str(r["message"])
		msg.visible = true
	)
	body.add_child(b_cook)

	if GameState.unpaid_bills > 0:
		var b_pay := UIFactory.make_button("💡 จ่ายบิลค้างชำระทั้งหมด (%d บาท)" % GameState.unpaid_bills, UIFactory.COL_GOLD.darkened(0.2), 48, 16)
		b_pay.pressed.connect(func() -> void:
			var r: Dictionary = GameState.pay_all_bills()
			msg.text = str(r["message"])
			msg.visible = true
			if bool(r["ok"]):
				b_pay.disabled = true
		)
		body.add_child(b_pay)


func _open_shop_modal() -> void:
	var city: Dictionary = GameState.get_current_city()
	var ui: Dictionary = _make_modal_card("🛒 ร้านค้าเมือง%s (เงินสด: %d บาท)" % [city["name"], GameState.personal_cash], 640)
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	body.add_child(UIFactory.make_label("อาหาร & อุปกรณ์ส่วนตัว (ราคาปรับตามค่าครองชีพเมือง x%.2f)" % float(city["food_mult"]), 16, UIFactory.COL_GOLD))
	for item: Dictionary in WorldData.get_shop_consumables():
		var price: int = int(round(float(item["price"]) * float(city["food_mult"])))
		var b := UIFactory.make_button("%s — %d บาท" % [item["name"], price], UIFactory.COL_GREEN, 44, 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.buy_consumable(item)
			msg.text = "%s (เงินเหลือ %d บาท)" % [str(r["message"]), GameState.personal_cash]
			msg.visible = true
		)
		body.add_child(b)

	body.add_child(UIFactory.make_label("ของฝาก / ของขวัญ 12 ชนิด (แต่ละคนในเมืองชอบ-เกลียดไม่เหมือนกัน!)", 16, UIFactory.COL_GOLD))
	for gift: Dictionary in WorldData.get_gifts():
		var b := UIFactory.make_button("🎁 %s (%d บาท) — %s" % [gift["name"], int(gift["price"]), gift["desc"]], UIFactory.COL_BLUE, 44, 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.buy_gift(gift)
			msg.text = "%s (เงินเหลือ %d บาท | ในกระเป๋า %d ชิ้น)" % [str(r["message"]), GameState.personal_cash, GameState.gift_inventory.size()]
			msg.visible = true
		)
		body.add_child(b)


func _open_side_job_modal() -> void:
	var city: Dictionary = GameState.get_current_city()
	var ui: Dictionary = _make_modal_card("💼 งานเสริมประจำเมือง" + str(city["name"]))
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	body.add_child(UIFactory.make_label("งาน: %s\nค่าตอบแทน: +%d บาทเงินสด\nใช้พลังงาน -22 | หิว -14 | ความสะอาด -15 | ข้ามเวลา 1 ช่วง" % [
		city["side_job_name"], int(city["side_job_pay"])
	], 16, UIFactory.COL_TEXT))

	var work_b := UIFactory.make_button("เริ่มทำงานเสริม (+%d บาท)" % int(city["side_job_pay"]), UIFactory.COL_GOLD.darkened(0.18), 52, 18)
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
	var ui: Dictionary = _make_modal_card("🏋️ สนามซ้อมสโมสร (เพิ่มทักษะ & ความประทับใจโค้ช)")
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	body.add_child(UIFactory.make_label("ค่าพลังปัจจุบัน: วิ่ง %d | ยิง %d | จ่าย %d | อึด %d | รับ %d | ความฟิต %d\nซ้อม 1 รอบ: พลังงาน -20, หิว -16, สะอาด -22, ข้ามเวลา 1 ช่วง" % [
		GameState.pace, GameState.shooting, GameState.passing, GameState.stamina_stat, GameState.defending, GameState.fitness
	], 15, UIFactory.COL_TEXT))

	var drills: Array[Dictionary] = [
		{"k": "pace", "name": "ซ้อมสปรินต์ความเร็ว (สปีด +1)"},
		{"k": "shooting", "name": "ซ้อมจบสกอร์หน้าประตู (ยิง +1)"},
		{"k": "passing", "name": "ซ้อมจ่ายบอลทะลุช่อง (จ่าย +1)"},
		{"k": "stamina", "name": "ซ้อมฟิตเนส & เกมรับ (อึด & รับ +1)"},
	]
	for d: Dictionary in drills:
		var b := UIFactory.make_button(str(d["name"]), UIFactory.COL_GREEN, 48, 16)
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
	var ui: Dictionary = _make_modal_card("🏟️ สนามแข่งขัน — โปรแกรมลีกสัปดาห์ที่ %d" % GameState.week)
	var body: VBoxContainer = ui["body"]

	if GameState.match_played_this_week:
		body.add_child(UIFactory.make_label("สัปดาห์นี้แข่งขันเสร็จเรียบร้อยแล้ว! กลับห้องนอนเพื่อขึ้นสัปดาห์ใหม่และรับบิล/ค่าเหนื่อย", 16, UIFactory.COL_GOLD))
		return

	if fix.is_empty():
		body.add_child(UIFactory.make_label("ไม่พบโปรแกรมแข่งขัน", 16, UIFactory.COL_RED))
		return

	var home: Dictionary = GameState.clubs_by_id[fix["home_id"]]
	var away: Dictionary = GameState.clubs_by_id[fix["away_id"]]
	var coach: Dictionary = GameState.get_npc("npc_coach")
	var sel: String = SocialEngine.compute_coach_selection(coach, GameState.fitness, GameState.morale) if (GameState.role == "player" and not coach.is_empty()) else "STARTER"
	var sel_txt: String = "ตัวจริง 11 คนแรก!" if sel == "STARTER" else ("ตัวสำรอง (ความสัมพันธ์โค้ช/ความฟิตต่ำ!)" if sel == "BENCH_SUB" else "เสี่ยงโดนดรอป/ขายทิ้ง!")

	body.add_child(UIFactory.make_label("%s (พลัง %d)  VS  %s (พลัง %d)\nบทบาท: %s | สถานะลงสนาม: %s\nรูปแบบ: สนาม HD-2D %dv%d (%s)" % [
		home["name"], int(home["strength"]), away["name"], int(away["strength"]),
		GameState.get_role_label(), sel_txt,
		EditionConfig.get_default_match_side_size(), EditionConfig.get_default_match_side_size(),
		"แมตช์กลางคืนไฟสปอตไลต์!" if (GameState.week % 2 == 0 or int(home["division"]) <= 2) else "แมตช์กลางวัน"
	], 16, UIFactory.COL_TEXT))

	var play_b := UIFactory.make_button("⚽ ลงสู่สนาม HD-2D 2.5D ทันที!", UIFactory.COL_GREEN, 56, 20)
	play_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_whistle")
		GameState.day_in_week = 4
		GameState.build_match_context()
		get_tree().change_scene_to_file("res://scenes/match/match_scene.tscn")
	)
	body.add_child(play_b)


func _open_npc_modal(npc_id: String) -> void:
	var npc: Dictionary = GameState.get_npc(npc_id)
	if npc.is_empty():
		return
	var ui: Dictionary = _make_modal_card("💬 " + str(npc["name"]), 620)
	var body: VBoxContainer = ui["body"]
	var msg: Label = ui["msg"]

	var bond: int = SocialEngine.get_overall_bond(npc)
	var header_info := UIFactory.make_label("สถานะ: %s (%d) | Trust %d / Closeness %d / Respect %d\nนิสัยเฉพาะตัว: %s\nสตอรี่: %s" % [
		SocialEngine.get_bond_label(npc), bond, int(npc["trust"]), int(npc["closeness"]), int(npc["respect"]),
		", ".join(npc["traits"]), str(npc["backstory"])
	], 14, UIFactory.COL_TEXT)
	body.add_child(header_info)

	# Talk topics row
	var talk_row := HBoxContainer.new()
	talk_row.add_theme_constant_override("separation", 8)
	body.add_child(talk_row)
	var topics: Array[Dictionary] = [
		{"id": "football", "label": "คุยเรื่องฟุตบอล"},
		{"id": "life", "label": "คุยเรื่องชีวิต/บ้าน"},
		{"id": "apologize", "label": "ปรับความเข้าใจ"},
	]
	for t: Dictionary in topics:
		var tb := UIFactory.make_button(str(t["label"]), UIFactory.COL_BLUE, 44, 15)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tid: String = str(t["id"])
		tb.pressed.connect(func() -> void:
			var res: Dictionary = GameState.talk_npc(npc_id, tid)
			msg.text = "\"%s\" (ความสัมพันธ์ %+d)" % [str(res["reply"]), int(res["delta"])]
			msg.visible = true
			_refresh_hud()
		)
		talk_row.add_child(tb)

	# Give Gift Section (Shows 4-tier authentic reactions!)
	body.add_child(UIFactory.make_label("🎁 มอบของขวัญจากกระเป๋า (%d ชิ้น) — ระวัง! แต่ละคนชอบ/เกลียดไม่เหมือนกัน" % GameState.gift_inventory.size(), 15, UIFactory.COL_GOLD))
	if GameState.gift_inventory.is_empty():
		body.add_child(UIFactory.make_label("กระเป๋าว่างเปล่า — ไปซื้อของฝากได้ที่ร้านค้าในเมือง!", 14, UIFactory.COL_MUTED))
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
			var gb := UIFactory.make_button("ให้ '%s' (มี %d ชิ้น)" % [gdata["name"], count], Color(0.56, 0.34, 0.72), 44, 15)
			var target_gid: String = gid
			gb.pressed.connect(func() -> void:
				var res: Dictionary = GameState.give_gift_to_npc(npc_id, target_gid)
				msg.text = "\"%s\" (ความสัมพันธ์ %+d)" % [str(res["reply"]), int(res["delta"])]
				msg.add_theme_color_override("font_color", UIFactory.COL_GREEN if int(res["delta"]) > 0 else UIFactory.COL_RED)
				msg.visible = true
				_open_npc_modal(npc_id)
				_show_toast(msg.text, "good" if int(res["delta"]) > 0 else "danger")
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
	var ui: Dictionary = _make_modal_card("⚡ เหตุการณ์สำคัญประจำสัปดาห์ (ทุกการเลือกมีผลตามมา!)", 620)
	var body: VBoxContainer = ui["body"]
	body.add_child(UIFactory.make_label(str(dilemma.get("title", "")), 19, UIFactory.COL_GOLD))
	body.add_child(UIFactory.make_label(str(dilemma.get("desc", "")), 16, UIFactory.COL_TEXT))

	for opt: Dictionary in dilemma.get("options", []):
		var col: Color = UIFactory.COL_RED if str(opt.get("id", "")) == "ignore" else UIFactory.COL_BLUE
		var b := UIFactory.make_button(str(opt["label"]), col, 52, 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var chosen: Dictionary = opt
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			var txt: String = GameState.resolve_dilemma(chosen)
			_close_modal()
			_show_toast(txt, "good" if str(chosen.get("id", "")) != "ignore" else "danger")
		)
		body.add_child(b)


func _open_retirement_modal(summary: Dictionary) -> void:
	var ui: Dictionary = _make_modal_card("🏆 วาระอำลาสนามในฐานะนักเตะ (อายุ %d ปี)" % int(summary.get("age", 35)))
	var body: VBoxContainer = ui["body"]
	body.add_child(UIFactory.make_label("สถิติตลอดอาชีพ: ลงสนาม %d นัด | ยิง %d ประตู | แอสซิสต์ %d ครั้ง\nคุณสามารถเลือกเส้นทางชีวิตบทใหม่ในลีกเดิมได้ทันที!" % [
		int(summary.get("matches", 0)), int(summary.get("goals", 0)), int(summary.get("assists", 0))
	], 16, UIFactory.COL_TEXT))

	var b_coach := UIFactory.make_button("ผันตัวเป็น 'โค้ชผู้จัดการทีม' ต่อในเซฟนี้!", UIFactory.COL_BLUE, 50, 17)
	b_coach.pressed.connect(func() -> void:
		GameState.role = "coach"
		_close_modal()
		_show_toast("เริ่มต้นบทใหม่ในฐานะโค้ชผู้จัดการทีม!", "good")
	)
	body.add_child(b_coach)

	var b_board := UIFactory.make_button("ผันตัวเป็น 'บอร์ดบริหารสโมสร' ต่อในเซฟนี้!", UIFactory.COL_GOLD.darkened(0.15), 50, 17)
	b_board.pressed.connect(func() -> void:
		GameState.role = "board"
		_close_modal()
		_show_toast("เริ่มต้นบทใหม่ในฐานะบอร์ดบริหารสโมสร!", "good")
	)
	body.add_child(b_board)
