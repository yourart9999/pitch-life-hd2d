extends Node3D
## Live HD-2D 3D Title Screen with animated night-lit stadium background,
## Edition Switcher (Mobile APK vs PC Extended), Graphics Quality toggle, and Continue/New Career.

var _cam: Camera3D
var _orbit_angle: float = 0.0
var _edition_btn: Button
var _gfx_btn: Button
var _continue_btn: Button


func _ready() -> void:
	_build_3d_backdrop()
	_build_ui()
	AudioManager.play_bgm("bgm_title")


func _build_3d_backdrop() -> void:
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.position = Vector3(0, 9.5, 16.0)
	_cam.look_at_from_position(_cam.position, Vector3(0, 0.5, 0), Vector3.UP)
	add_child(_cam)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.30, 0.45)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = SettingsManager.use_glow()
	env.glow_intensity = 0.7
	env.glow_bloom = 0.32
	we.environment = env
	add_child(we)

	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-42, 30, 0)
	dl.light_color = Color(0.75, 0.85, 1.0)
	dl.light_energy = 0.8
	dl.shadow_enabled = not SettingsManager.use_blob_shadows()
	add_child(dl)

	# Striped Pixel Pitch centerpiece
	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(24.0, 14.0)
	pitch.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = load("res://assets/textures/pitch_grass.png")
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pmat.roughness = 0.88
	pitch.material_override = pmat
	add_child(pitch)

	# 2 Glowing Floodlights + Additive Beams
	for x_s in [-1.0, 1.0]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(x_s * 11.5, 8.5, -7.2)
		spot.light_color = Color(1.0, 0.92, 0.70)
		spot.light_energy = 9.0
		spot.spot_range = 26.0
		spot.spot_angle = 52.0
		spot.look_at_from_position(spot.position, Vector3(0, 0, 0), Vector3.UP)
		add_child(spot)

		var beam := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.3
		cone.bottom_radius = 4.4
		cone.height = 12.0
		beam.mesh = cone
		var bm := StandardMaterial3D.new()
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bm.albedo_color = Color(1.0, 0.92, 0.68, 0.08)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bm
		var s_p: Vector3 = spot.position
		var e_p: Vector3 = Vector3(x_s * 2.5, 0.0, 0.5)
		beam.position = (s_p + e_p) * 0.5
		beam.basis = Basis(Quaternion(Vector3.DOWN, (e_p - s_p).normalized()))
		add_child(beam)

	# Showcase pixel characters on the pitch (Player, Coach, Board, Teammates)
	var showcase: Array[Dictionary] = [
		{"tex": "res://assets/sprites/player.png", "pos": Vector3(-1.4, 0.85, 1.0)},
		{"tex": "res://assets/sprites/teammate_a.png", "pos": Vector3(-3.8, 0.85, -1.2)},
		{"tex": "res://assets/sprites/opponent.png", "pos": Vector3(2.2, 0.85, 0.6)},
		{"tex": "res://assets/sprites/coach.png", "pos": Vector3(-5.8, 0.85, -3.5)},
		{"tex": "res://assets/sprites/board.png", "pos": Vector3(5.8, 0.85, -3.5)},
	]
	for item: Dictionary in showcase:
		var sp := Sprite3D.new()
		sp.texture = load(str(item["tex"]))
		sp.hframes = 4
		sp.frame = 0
		sp.pixel_size = 0.056
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.position = item["pos"]
		add_child(sp)

	var ball := Sprite3D.new()
	ball.texture = load("res://assets/sprites/ball.png")
	ball.pixel_size = 0.036
	ball.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ball.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ball.position = Vector3(0.0, 0.3, 0.8)
	add_child(ball)


func _process(delta: float) -> void:
	_orbit_angle += delta * 0.16
	if _cam:
		_cam.position = Vector3(sin(_orbit_angle) * 5.2, 8.8, 15.2 + cos(_orbit_angle) * 1.4)
		_cam.look_at(Vector3(0, 0.6, 0), Vector3.UP)


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 24)
	cl.add_child(margin)

	var center := CenterContainer.new()
	margin.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 450)
	card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.05, 0.08, 0.14, 0.90), UIFactory.COL_GOLD, 20, 26))
	center.add_child(card)
	UIFactory.animate_enter(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	v.add_child(UIFactory.make_label("PITCH & LIFE HD-2D", 38, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIFactory.make_label("สนามชีวิตฟุตบอล 2.5D — 3 บทบาทแยกอำนาจชัดเจน (นักเตะ • โค้ช • บอร์ด)\n6 ดิวิชั่น 120 สโมสร • 10 เมือง • ชีวิตประจำวัน & ความสัมพันธ์", 15, UIFactory.COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER))

	var new_btn := UIFactory.make_button("⚽ เริ่มอาชีพใหม่ (เลือกบทบาท & สโมสร)", UIFactory.COL_GREEN, 56, 20)
	new_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/ui/new_game_screen.tscn")
	)
	v.add_child(new_btn)

	_continue_btn = UIFactory.make_button("▶ เล่นต่อจากเซฟล่าสุด", UIFactory.COL_BLUE, 52, 18)
	_continue_btn.disabled = not SaveManager.has_save()
	_continue_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		if SaveManager.load_game():
			get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
	)
	v.add_child(_continue_btn)

	# Dual-Edition Switcher & Graphics Preset Row
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)

	_edition_btn = UIFactory.make_button("UI แพลตฟอร์ม: " + EditionConfig.get_edition_name(), Color(0.42, 0.28, 0.72), 48, 15)
	_edition_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edition_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		var next_ed: EditionConfig.Edition = EditionConfig.Edition.PC_EXTENDED if EditionConfig.is_mobile_edition() else EditionConfig.Edition.MOBILE
		EditionConfig.set_edition(next_ed)
		SettingsManager.save_settings()
		_edition_btn.text = "UI แพลตฟอร์ม: " + EditionConfig.get_edition_name()
	)
	row.add_child(_edition_btn)

	_gfx_btn = UIFactory.make_button("กราฟิก: " + SettingsManager.get_graphics_name(), Color(0.24, 0.34, 0.48), 48, 15)
	_gfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		SettingsManager.set_graphics_quality((SettingsManager.graphics_quality + 1) % 3)
		_gfx_btn.text = "กราฟิก: " + SettingsManager.get_graphics_name()
	)
	row.add_child(_gfx_btn)

	v.add_child(UIFactory.make_label("Demo v1.1 | แยก UI มือถือ (สมาร์ทโฟนแอป) vs PC (สถานีทำงาน FM26) + 4 เลเยอร์ UI ครบชุด", 13, UIFactory.COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
