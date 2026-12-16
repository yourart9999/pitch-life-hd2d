extends Node3D
## Live HD-2D 3D Title Screen with animated night-lit stadium background,
## Edition Switcher (Mobile APK vs PC Extended), Graphics Quality toggle, and Continue/New Career.

var _cam: Camera3D
var _orbit_angle: float = 0.0
var _edition_btn: Button
var _gfx_btn: Button
var _continue_btn: Button
var _new_btn: Button
var _ui_layer: CanvasLayer


func _ready() -> void:
	_build_3d_backdrop()
	_build_ui()
	AudioManager.play_bgm("bgm_title")
	AudioManager.play_ambience("amb_stadium")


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
	cl.name = "TitleUI"
	add_child(cl)
	_ui_layer = cl

	# Left-to-right dark gradient so the menu stays readable over the stadium
	var grad_tex := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.05, 0.10, 0.96))
	grad.set_color(1, Color(0.03, 0.05, 0.10, 0.0))
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.5)
	grad_tex.fill_to = Vector2(1.0, 0.5)
	var shade := TextureRect.new()
	shade.texture = grad_tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_right = 0.72
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 28)
	cl.add_child(margin)

	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 440
	rail.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rail.alignment = BoxContainer.ALIGNMENT_CENTER
	rail.add_theme_constant_override("separation", 12)
	margin.add_child(rail)

	var logo := UIFactory.make_label("PITCH & LIFE", 44, UITokens.COL_GOLD)
	logo.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
	logo.add_theme_constant_override("outline_size", 6)
	rail.add_child(logo)
	rail.add_child(UIFactory.make_label("สนามชีวิต HD-2D", UITokens.FONT_H2, UITokens.TEXT_PRIMARY))
	rail.add_child(UIFactory.make_body_label("เลือกเป็น นักเตะ • โค้ช • บอร์ดบริหาร ในลีก 6 ดิวิชั่น 120 สโมสร", UITokens.FONT_SUB, UITokens.TEXT_MUTED))

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 8
	rail.add_child(spacer)

	_new_btn = UIFactory.make_button("เริ่มอาชีพใหม่", UITokens.COL_SUCCESS, 64, 22, "play")
	_new_btn.name = "NewCareerButton"
	_new_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/ui/new_game_screen.tscn")
	)
	rail.add_child(_new_btn)

	_continue_btn = UIFactory.make_button("เล่นต่อจากเซฟล่าสุด", UITokens.COL_INFO, 56, 18, "save")
	_continue_btn.name = "ContinueButton"
	_continue_btn.disabled = not SaveManager.has_save()
	_continue_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		if SaveManager.load_game():
			if SaveManager.last_load_recovered_from_backup:
				GameState.add_news("ระบบกู้คืนเซฟจากไฟล์สำรอง (.bak) อัตโนมัติสำเร็จ!")
			get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
		else:
			_continue_btn.text = "โหลดเซฟไม่สำเร็จ (เริ่มใหม่)"
	)
	rail.add_child(_continue_btn)

	var audio_btn := UIFactory.make_button("ตั้งค่าเสียง (7 หมวด)", UITokens.BG_ELEVATED.lightened(0.1), 52, 17, "audio")
	audio_btn.name = "AudioButton"
	audio_btn.pressed.connect(open_audio_settings)
	rail.add_child(audio_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	rail.add_child(row)

	_gfx_btn = UIFactory.make_button("กราฟิก: " + SettingsManager.get_graphics_name(), UITokens.BG_ELEVATED.lightened(0.1), 48, 14, "settings")
	_gfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		SettingsManager.set_graphics_quality((SettingsManager.graphics_quality + 1) % 3)
		SettingsManager.apply_runtime_performance(get_viewport())
		_gfx_btn.text = "กราฟิก: " + SettingsManager.get_graphics_name()
	)
	row.add_child(_gfx_btn)

	var fps_btn := UIFactory.make_button("เฟรมเรต: " + SettingsManager.get_fps_label(), UITokens.BG_ELEVATED.lightened(0.1), 48, 14, "speed")
	fps_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		SettingsManager.toggle_target_fps()
		fps_btn.text = "เฟรมเรต: " + SettingsManager.get_fps_label()
	)
	row.add_child(fps_btn)

	_edition_btn = UIFactory.make_button(_edition_label(), UITokens.BG_ELEVATED.lightened(0.1), 48, 14)
	_edition_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edition_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		var next_ed: EditionConfig.Edition = EditionConfig.Edition.PC_EXTENDED if EditionConfig.is_mobile_edition() else EditionConfig.Edition.MOBILE
		EditionConfig.set_edition(next_ed)
		SettingsManager.save_settings()
		_edition_btn.text = _edition_label()
	)
	rail.add_child(_edition_btn)

	SettingsManager.apply_runtime_performance(get_viewport())
	rail.add_child(UIFactory.make_label("Demo v1.5 • 11v11 EA FC Pitch Engine (105×68m)", UITokens.FONT_CAPTION, UITokens.TEXT_MUTED))
	UIFactory.animate_enter(rail)


func _edition_label() -> String:
	return "ปุ่มควบคุม: " + ("จอสัมผัส" if EditionConfig.is_mobile_edition() else "คีย์บอร์ด")


func open_audio_settings() -> void:
	AudioManager.play_sfx("sfx_click")
	AudioSettingsPanel.open_modal(_ui_layer)
