class_name HD2DFootballer
extends CharacterBody3D
## 2.5D HD-2D Pixel Art Footballer for full 11v11 (105m x 68m) stadium:
## - Extended attributes (Pace, Shoot, Pass, Dribble, Defend, Control, GK Reflex, Stamina)
## - Individualized PlayerMindProfile + Zone Anchor & Leash Radius
## - Staggered AI scheduling group (0..3 -> 15 Hz Utility AI, 60 Hz locomotion)
## - Slide tackle, Skill burst, Goalkeeper Dive & Rush states
## - Yellow / Red card disciplinary state (yellow drops AI aggression -65%, red sends off!)
## - Cyan Second-Man Press ring indicator + Gold user ring + Floating Thai thought bubbles

var team_id: int = 0 # 0 = Player's side, 1 = Opponent
var is_user_controlled: bool = false
var is_goalkeeper: bool = false
var display_name: String = "นักเตะ"
var npc_id: String = ""
var home_anchor: Vector3 = Vector3.ZERO
var zone_anchor: Vector3 = Vector3.ZERO
var zone_leash_radius: float = 18.0
var role_code: String = "CM"
var line_group: String = "MID" # "GK" | "DEF" | "MID" | "FWD"
var ai_group: int = 0 # 0..3 staggered Utility AI tick slot
var facing_dir: Vector3 = Vector3(1, 0, 0)

# Football attributes (0-100)
var stat_pace: float = 65.0
var stat_shoot: float = 65.0
var stat_pass: float = 65.0
var stat_dribble: float = 64.0
var stat_defend: float = 62.0
var stat_control: float = 64.0
var stat_gk_reflex: float = 62.0
var stat_stamina: float = 65.0
var pass_willingness: float = 0.75 # Directly driven by SocialEngine (Trust)!
var pc_instruction: String = "balanced"

# Individual Cognitive Brain Profile
var mind: PlayerMindProfile = null

# Runtime match state
var current_stamina: float = 100.0
var tackle_cooldown: float = 0.0
var skill_cooldown: float = 0.0
var ai_think_timer: float = 0.0
var kick_anim_timer: float = 0.0
var bubble_timer: float = 0.0
var stun_timer: float = 0.0
var slide_timer: float = 0.0
var slide_dir: Vector3 = Vector3.ZERO
var gk_dive_timer: float = 0.0
var gk_dive_dir: Vector3 = Vector3.ZERO
var gk_react_timer: float = 0.0
var gk_rush_timer: float = 0.0
var gk_rush_target: Vector3 = Vector3.ZERO
var is_pressing_assigned: bool = false
var yellow_cards: int = 0
var red_card: bool = false

# Cached 15 Hz Utility AI decision target
var cached_ai_action: String = "POSITION"
var cached_move_target: Vector3 = Vector3.ZERO
var cached_sprint: bool = false

var _anim_accum: float = 0.0
var _sprite: Sprite3D
var _blob_shadow: Sprite3D
var _ring: MeshInstance3D
var _press_ring: MeshInstance3D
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
	zone_anchor = p_anchor
	is_user_controlled = p_is_user
	is_goalkeeper = p_is_gk
	pass_willingness = p_pass_will
	npc_id = p_npc_id
	pc_instruction = p_instruction
	facing_dir = Vector3(1, 0, 0) if team_id == 0 else Vector3(-1, 0, 0)

	stat_pace = float(stats.get("pace", 62.0))
	stat_shoot = float(stats.get("shooting", 62.0))
	stat_pass = float(stats.get("passing", 62.0))
	stat_dribble = float(stats.get("dribbling", (stat_pace + stat_pass) * 0.5))
	stat_defend = float(stats.get("defending", stats.get("stamina", 60.0)))
	stat_control = float(stats.get("control", (stat_pass + stat_dribble) * 0.5))
	stat_gk_reflex = float(stats.get("gk_reflex", (stat_pace + stat_defend) * 0.52))
	stat_stamina = float(stats.get("stamina", 65.0))
	current_stamina = 100.0

	if mind == null:
		var def_arch: String = "sweeper_keeper" if p_is_gk else "box_to_box"
		mind = PlayerMindProfile.build_for_player(def_arch, stats, 101 + p_team, abs(p_name.hash()) % 99)

	# Collision shape
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.25
	col.shape = cap
	col.position = Vector3(0, 0.62, 0)
	add_child(col)

	# Crisp HD-2D Pixel Art Sprite3D (Shaded + Nearest + Cast Shadow + Fixed Y Billboard)
	_sprite = Sprite3D.new()
	_sprite.texture = load(sprite_path)
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.pixel_size = 0.056
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.position = Vector3(0, 0.88, 0)
	if not p_is_gk and not p_is_user:
		_sprite.modulate = Color.WHITE.lerp(jersey_tint, 0.34)
	add_child(_sprite)

	# Ground Blob Shadow (always subtle AO + primary shadow on Mobile Low graphics)
	_blob_shadow = Sprite3D.new()
	_blob_shadow.texture = load("res://assets/textures/blob_shadow.png")
	_blob_shadow.pixel_size = 0.019
	_blob_shadow.axis = Vector3.AXIS_Y
	_blob_shadow.position = Vector3(0, 0.025, 0)
	_blob_shadow.modulate = Color(1, 1, 1, 0.65)
	add_child(_blob_shadow)

	# Golden ring indicator under user-controlled player
	if is_user_controlled:
		_ensure_user_ring()

	# Name tag
	_name_label = Label3D.new()
	_name_label.text = display_name.split(" ")[0]
	_name_label.font_size = 24
	_name_label.pixel_size = 0.009
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position = Vector3(0, 1.95, 0)
	_name_label.modulate = Color(1.0, 0.90, 0.35) if is_user_controlled else (Color(0.75, 0.90, 1.0) if team_id == 0 else Color(1.0, 0.72, 0.72))
	_name_label.outline_size = 6
	add_child(_name_label)

	# Floating AI Decision / Social Thought Bubble
	_bubble_label = Label3D.new()
	_bubble_label.text = ""
	_bubble_label.font_size = 28
	_bubble_label.pixel_size = 0.0095
	_bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_label.position = Vector3(0, 2.48, 0)
	_bubble_label.modulate = Color(1.0, 0.96, 0.65)
	_bubble_label.outline_size = 8
	_bubble_label.visible = false
	add_child(_bubble_label)

	position = home_anchor
	apply_shadow_quality(SettingsManager.use_blob_shadows())
	set_nameplate_visible(is_user_controlled or SettingsManager.show_ai_nameplates())


func configure_tactics(p_role: String, p_line: String, p_leash: float, p_mind: PlayerMindProfile, p_group: int) -> void:
	role_code = p_role
	line_group = p_line
	zone_leash_radius = p_leash
	zone_anchor = home_anchor
	mind = p_mind
	ai_group = p_group % 4


func _ensure_user_ring() -> void:
	if is_instance_valid(_ring):
		return
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.68
	_ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.98, 0.82, 0.22, 0.94)
	rmat.emission_enabled = true
	rmat.emission = Color(0.98, 0.82, 0.22)
	rmat.emission_energy_multiplier = 1.6
	_ring.material_override = rmat
	_ring.position = Vector3(0, 0.04, 0)
	add_child(_ring)


func set_press_ring(active: bool) -> void:
	is_pressing_assigned = active
	if active:
		if not is_instance_valid(_press_ring):
			_press_ring = MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.56
			torus.outer_radius = 0.74
			_press_ring.mesh = torus
			var pmat := StandardMaterial3D.new()
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pmat.albedo_color = Color(0.20, 0.92, 1.0, 0.95)
			pmat.emission_enabled = true
			pmat.emission = Color(0.20, 0.92, 1.0)
			pmat.emission_energy_multiplier = 1.8
			_press_ring.material_override = pmat
			_press_ring.position = Vector3(0, 0.05, 0)
			add_child(_press_ring)
		_press_ring.visible = true
	elif is_instance_valid(_press_ring):
		_press_ring.visible = false


func apply_card(is_red: bool) -> bool:
	## Applies Yellow or Direct Red card. Returns true if the player is sent off!
	if is_red:
		red_card = true
		visible = false
		set_press_ring(false)
		return true
	yellow_cards += 1
	if yellow_cards >= 2:
		red_card = true
		visible = false
		set_press_ring(false)
		return true
	if mind != null:
		mind.on_yellow_card()
	if _name_label:
		_name_label.text = "[เหลือง] " + display_name.split(" ")[0]
	show_bubble("โดนใบเหลือง! ต้องระวัง", Color(1.0, 0.86, 0.18), 1.8)
	return false


func mirror_for_second_half() -> void:
	home_anchor = Vector3(-home_anchor.x, 0.0, -home_anchor.z)
	zone_anchor = home_anchor
	facing_dir = -facing_dir


func get_effective_stat(base: float) -> float:
	return PlayerMindProfile.effective_stat(base, current_stamina)


func set_nameplate_visible(v: bool) -> void:
	if _name_label:
		_name_label.visible = v and not red_card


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
		var prefix: String = "[เหลือง] " if yellow_cards == 1 else ""
		_name_label.text = prefix + display_name.split(" ")[0]
		_name_label.modulate = Color(1.0, 0.90, 0.35) if is_user_controlled else (Color(0.75, 0.90, 1.0) if team_id == 0 else Color(1.0, 0.72, 0.72))
	if _sprite and new_sprite_path != "" and ResourceLoader.exists(new_sprite_path):
		_sprite.texture = load(new_sprite_path)
		if is_user_controlled:
			_sprite.modulate = Color.WHITE
	if is_user_controlled:
		_ensure_user_ring()
		_ring.visible = true
	elif is_instance_valid(_ring):
		_ring.visible = false


func set_home_anchor(new_anchor: Vector3) -> void:
	home_anchor = new_anchor
	zone_anchor = new_anchor


func show_bubble(text: String, col: Color = Color(1.0, 0.94, 0.45), duration: float = 1.6) -> void:
	if _bubble_label and not red_card:
		_bubble_label.text = text
		_bubble_label.modulate = col
		_bubble_label.visible = true
		bubble_timer = duration


func trigger_kick_anim() -> void:
	kick_anim_timer = 0.22


func trigger_slide(dir: Vector3) -> void:
	slide_timer = 0.42
	slide_dir = Vector3(dir.x, 0.0, dir.z).normalized() if dir.length_squared() > 0.01 else facing_dir.normalized()
	facing_dir = slide_dir
	tackle_cooldown = 1.15
	kick_anim_timer = 0.36


func get_move_speed(sprinting: bool) -> float:
	# Authentic 105m pitch velocities (~5.4 m/s jog, ~8.2-9.6 m/s sprint depending on pace & stamina)
	var eff_pace: float = get_effective_stat(stat_pace)
	var base: float = 4.9 + (eff_pace / 100.0) * 2.55
	if sprinting and current_stamina > 8.0:
		base *= 1.34
	if current_stamina < 20.0:
		base *= 0.80
	return base


func update_visuals(delta: float, moving_speed: float) -> void:
	if tackle_cooldown > 0.0:
		tackle_cooldown = maxf(0.0, tackle_cooldown - delta)
	if skill_cooldown > 0.0:
		skill_cooldown = maxf(0.0, skill_cooldown - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if gk_rush_timer > 0.0:
		gk_rush_timer = maxf(0.0, gk_rush_timer - delta)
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
			_anim_accum += delta * (6.0 + moving_speed * 0.65)
			_sprite.frame = 1 if (int(_anim_accum) % 2 == 0) else 2
		else:
			_sprite.frame = 0
		if absf(facing_dir.x) > 0.15:
			_sprite.flip_h = facing_dir.x < 0.0


func move_planar(dir: Vector3, speed: float, delta: float, sprinting: bool, stamina_drain_mult: float = 1.0) -> void:
	if red_card:
		velocity = Vector3.ZERO
		return
	if slide_timer > 0.0:
		slide_timer = maxf(0.0, slide_timer - delta)
		velocity = slide_dir * (speed * 1.18 * maxf(0.35, slide_timer / 0.42))
		global_position += velocity * delta
		global_position.y = 0.0
		global_position.x = clampf(global_position.x, -HD2DBall.PITCH_HALF_X + 0.3, HD2DBall.PITCH_HALF_X - 0.3)
		global_position.z = clampf(global_position.z, -HD2DBall.PITCH_HALF_Z + 0.3, HD2DBall.PITCH_HALF_Z - 0.3)
		update_visuals(delta, velocity.length())
		return
	if gk_dive_timer > 0.0:
		gk_dive_timer = maxf(0.0, gk_dive_timer - delta)
		velocity = gk_dive_dir * (speed * 1.35 * maxf(0.25, gk_dive_timer / 0.45))
		global_position += velocity * delta
		global_position.y = 0.0
		global_position.x = clampf(global_position.x, -HD2DBall.PITCH_HALF_X + 0.3, HD2DBall.PITCH_HALF_X - 0.3)
		global_position.z = clampf(global_position.z, -HD2DBall.PITCH_HALF_Z + 0.3, HD2DBall.PITCH_HALF_Z - 0.3)
		update_visuals(delta, velocity.length())
		return
	if stun_timer > 0.0:
		velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		update_visuals(delta, 0.0)
		return

	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.05:
		flat = flat.normalized()
		facing_dir = facing_dir.lerp(flat, clampf(delta * 12.0, 0.0, 1.0)).normalized()
		velocity = flat * speed
		if sprinting:
			current_stamina = maxf(0.0, current_stamina - delta * (12.5 - stat_stamina * 0.055) * stamina_drain_mult)
		else:
			current_stamina = minf(100.0, current_stamina + delta * 3.8)
	else:
		velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		current_stamina = minf(100.0, current_stamina + delta * 9.5)

	global_position += velocity * delta
	global_position.y = 0.0
	global_position.x = clampf(global_position.x, -HD2DBall.PITCH_HALF_X + 0.3, HD2DBall.PITCH_HALF_X - 0.3)
	global_position.z = clampf(global_position.z, -HD2DBall.PITCH_HALF_Z + 0.3, HD2DBall.PITCH_HALF_Z - 0.3)
	update_visuals(delta, velocity.length())
