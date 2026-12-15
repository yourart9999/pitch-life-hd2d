class_name HD2DFootballer
extends CharacterBody3D
## 2.5D HD-2D Pixel Art Footballer in a 3D stadium with real shadow + Blob Shadow fallback,
## 4-frame animation, floating social thought bubbles, and relationship-aware passing AI!

var team_id: int = 0 # 0 = Player's side (attacks +X), 1 = Opponent (attacks -X)
var is_user_controlled: bool = false
var is_goalkeeper: bool = false
var display_name: String = "นักเตะ"
var npc_id: String = ""
var home_anchor: Vector3 = Vector3.ZERO
var facing_dir: Vector3 = Vector3(1, 0, 0)

# Football attributes (0-100)
var stat_pace: float = 65.0
var stat_shoot: float = 65.0
var stat_pass: float = 65.0
var stat_stamina: float = 65.0
var pass_willingness: float = 0.75 # Directly driven by SocialEngine (Trust)!
var pc_instruction: String = "balanced"

# Runtime match state
var current_stamina: float = 100.0
var tackle_cooldown: float = 0.0
var ai_think_timer: float = 0.0
var kick_anim_timer: float = 0.0
var bubble_timer: float = 0.0
var _anim_accum: float = 0.0

var _sprite: Sprite3D
var _blob_shadow: Sprite3D
var _ring: MeshInstance3D
var _name_label: Label3D
var _bubble_label: Label3D


func setup(
	p_team: int,
	p_name: String,
	sprite_path: String,
	p_anchor: Vector3,
	p_is_user: bool,
	p_is_gk: bool,
	jersey_tint: Color,
	stats: Dictionary,
	p_pass_will: float = 0.75,
	p_npc_id: String = "",
	p_instruction: String = "balanced"
) -> void:
	team_id = p_team
	display_name = p_name
	home_anchor = p_anchor
	is_user_controlled = p_is_user
	is_goalkeeper = p_is_gk
	pass_willingness = p_pass_will
	npc_id = p_npc_id
	pc_instruction = p_instruction
	facing_dir = Vector3(1, 0, 0) if team_id == 0 else Vector3(-1, 0, 0)

	stat_pace = float(stats.get("pace", 62))
	stat_shoot = float(stats.get("shooting", 62))
	stat_pass = float(stats.get("passing", 62))
	stat_stamina = float(stats.get("stamina", 65))
	current_stamina = 100.0

	# Collision shape
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.2
	col.shape = cap
	col.position = Vector3(0, 0.6, 0)
	add_child(col)

	# Crisp HD-2D Pixel Art Sprite3D (Shaded + Nearest + Cast Shadow + Fixed Y Billboard)
	_sprite = Sprite3D.new()
	_sprite.texture = load(sprite_path)
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.pixel_size = 0.052
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.position = Vector3(0, 0.84, 0)
	if not p_is_gk and not p_is_user:
		# Subtle tint toward club jersey while keeping pixel details readable
		_sprite.modulate = Color.WHITE.lerp(jersey_tint, 0.32)
	add_child(_sprite)

	# Ground Blob Shadow (always subtle AO + primary shadow on Mobile Low graphics)
	_blob_shadow = Sprite3D.new()
	_blob_shadow.texture = load("res://assets/textures/blob_shadow.png")
	_blob_shadow.pixel_size = 0.018
	_blob_shadow.axis = Vector3.AXIS_Y
	_blob_shadow.position = Vector3(0, 0.025, 0)
	_blob_shadow.modulate = Color(1, 1, 1, 0.65)
	add_child(_blob_shadow)

	# Golden ring indicator under user-controlled player
	if is_user_controlled:
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.48
		torus.outer_radius = 0.62
		_ring.mesh = torus
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(0.98, 0.82, 0.22, 0.92)
		rmat.emission_enabled = true
		rmat.emission = Color(0.98, 0.82, 0.22)
		rmat.emission_energy_multiplier = 1.6
		_ring.material_override = rmat
		_ring.position = Vector3(0, 0.04, 0)
		add_child(_ring)

	# Name tag
	_name_label = Label3D.new()
	_name_label.text = display_name.split(" ")[0]
	_name_label.font_size = 22
	_name_label.pixel_size = 0.0085
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position = Vector3(0, 1.85, 0)
	_name_label.modulate = Color(1.0, 0.90, 0.35) if is_user_controlled else (Color(0.75, 0.90, 1.0) if team_id == 0 else Color(1.0, 0.72, 0.72))
	_name_label.outline_size = 6
	add_child(_name_label)

	# Floating Social Thought Bubble ("ไม่ส่งให้หรอก!" / "จัดไปเพื่อน!")
	_bubble_label = Label3D.new()
	_bubble_label.text = ""
	_bubble_label.font_size = 26
	_bubble_label.pixel_size = 0.009
	_bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_label.position = Vector3(0, 2.35, 0)
	_bubble_label.modulate = Color(1.0, 0.96, 0.65)
	_bubble_label.outline_size = 8
	_bubble_label.visible = false
	add_child(_bubble_label)

	position = home_anchor
	apply_shadow_quality(SettingsManager.use_blob_shadows())
	set_nameplate_visible(is_user_controlled or SettingsManager.show_ai_nameplates())


func set_nameplate_visible(v: bool) -> void:
	if _name_label:
		_name_label.visible = v


func apply_shadow_quality(use_blob_only: bool) -> void:
	if _sprite:
		_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use_blob_only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _blob_shadow:
		_blob_shadow.modulate = Color(1, 1, 1, 0.88 if use_blob_only else 0.45)


func set_user_controlled(enabled: bool, new_name: String = "", new_sprite_path: String = "") -> void:
	is_user_controlled = enabled
	if new_name != "":
		display_name = new_name
	if _name_label:
		_name_label.text = display_name.split(" ")[0]
		_name_label.modulate = Color(1.0, 0.90, 0.35) if is_user_controlled else (Color(0.75, 0.90, 1.0) if team_id == 0 else Color(1.0, 0.72, 0.72))
	if _sprite and new_sprite_path != "" and ResourceLoader.exists(new_sprite_path):
		_sprite.texture = load(new_sprite_path)
		if is_user_controlled:
			_sprite.modulate = Color.WHITE
	if is_user_controlled:
		if not is_instance_valid(_ring):
			_ring = MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.48
			torus.outer_radius = 0.62
			_ring.mesh = torus
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.albedo_color = Color(0.98, 0.82, 0.22, 0.92)
			rmat.emission_enabled = true
			rmat.emission = Color(0.98, 0.82, 0.22)
			rmat.emission_energy_multiplier = 1.6
			_ring.material_override = rmat
			_ring.position = Vector3(0, 0.04, 0)
			add_child(_ring)
		_ring.visible = true
	elif is_instance_valid(_ring):
		_ring.visible = false


func set_home_anchor(new_anchor: Vector3) -> void:
	home_anchor = new_anchor


func show_bubble(text: String, col: Color = Color(1.0, 0.94, 0.45), duration: float = 1.6) -> void:
	if _bubble_label:
		_bubble_label.text = text
		_bubble_label.modulate = col
		_bubble_label.visible = true
		bubble_timer = duration


func trigger_kick_anim() -> void:
	kick_anim_timer = 0.22


func get_move_speed(sprinting: bool) -> float:
	var base: float = 4.3 + (stat_pace / 100.0) * 2.4
	if sprinting and current_stamina > 8.0:
		base *= 1.32
	if current_stamina < 20.0:
		base *= 0.80
	return base


func update_visuals(delta: float, moving_speed: float) -> void:
	if tackle_cooldown > 0.0:
		tackle_cooldown = maxf(0.0, tackle_cooldown - delta)
	if bubble_timer > 0.0:
		bubble_timer -= delta
		if bubble_timer <= 0.0 and _bubble_label:
			_bubble_label.visible = false
	if kick_anim_timer > 0.0:
		kick_anim_timer -= delta
		if _sprite:
			_sprite.frame = 3
	elif _sprite:
		if moving_speed > 0.35:
			_anim_accum += delta * (6.0 + moving_speed * 0.7)
			_sprite.frame = 1 if (int(_anim_accum) % 2 == 0) else 2
		else:
			_sprite.frame = 0
		if absf(facing_dir.x) > 0.15:
			_sprite.flip_h = facing_dir.x < 0.0


func move_planar(dir: Vector3, speed: float, delta: float, sprinting: bool) -> void:
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.05:
		flat = flat.normalized()
		facing_dir = facing_dir.lerp(flat, clampf(delta * 12.0, 0.0, 1.0)).normalized()
		velocity = flat * speed
		if sprinting:
			current_stamina = maxf(0.0, current_stamina - delta * (14.0 - stat_stamina * 0.06))
		else:
			current_stamina = minf(100.0, current_stamina + delta * 3.5)
	else:
		velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		current_stamina = minf(100.0, current_stamina + delta * 9.0)

	global_position += velocity * delta
	global_position.y = 0.0
	global_position.x = clampf(global_position.x, -HD2DBall.PITCH_HALF_X + 0.3, HD2DBall.PITCH_HALF_X - 0.3)
	global_position.z = clampf(global_position.z, -HD2DBall.PITCH_HALF_Z + 0.3, HD2DBall.PITCH_HALF_Z - 0.3)
	update_visuals(delta, velocity.length())
