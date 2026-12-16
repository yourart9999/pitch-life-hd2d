class_name HD2DBall
extends Node3D
## Pro 3D Ball Physics Engine for full-size 105m x 68m FIFA/EA FC pitch:
## - Fixed Sub-Step safe integration
## - Magnus Effect aerodynamic spin/curve (side-curl & topspin dip)
## - Swept continuous collision against Goalposts, Crossbar & Goal Line (zero tunneling!)
## - Weather-aware grass friction, bounce restitution & crosswind
## - Dribble Touch physics (knock-on separation when sprinting) & First-Touch trap error
## - Real out-of-bounds event detection (Touchline Throw-in, Corner, Goal Kick, Post Hit)

const GRAVITY: float = 24.0
const BALL_RADIUS: float = 0.24
const MAGNUS_COEFF: float = 0.24
const AIR_DRAG: float = 0.16

# Full-size FIFA/EA FC 105m x 68m pitch aliases (referenced across match modules)
const PITCH_HALF_X: float = MatchConfig.PITCH_HALF_X
const PITCH_HALF_Z: float = MatchConfig.PITCH_HALF_Z
const GOAL_HALF_Z: float = MatchConfig.GOAL_HALF_Z
const GOAL_HEIGHT: float = MatchConfig.GOAL_HEIGHT
const POST_RADIUS: float = MatchConfig.POST_RADIUS

var velocity: Vector3 = Vector3.ZERO
var spin: Vector3 = Vector3.ZERO # spin.y = side curl, spin.x = topspin/backspin
var owner_player: Node3D = null
var last_touch_player: Node3D = null
var last_touch_team: int = 0
var prev_touch_player: Node3D = null
var prev_touch_team: int = -1
var pickup_cooldown: float = 0.0

# Weather physics modifiers (set by Stadium/MatchScene from MatchConfig.WEATHER_META)
var weather_friction: float = 1.0
var weather_bounce: float = 0.52
var weather_wind: Vector3 = Vector3.ZERO

# Structured event populated whenever ball crosses goal line / out-of-bounds / hits woodwork
var rules_out_of_bounds_enabled: bool = true
var last_event: Dictionary = {}

# Offside snapshot recorded at the instant a pass is kicked
var last_kick_pos: Vector3 = Vector3.ZERO
var last_kick_team: int = -1
var last_kick_was_pass: bool = false

var _sprite: Sprite3D
var _shadow: Sprite3D
var _dribble_phase: float = 0.0


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.texture = load("res://assets/sprites/ball.png")
	_sprite.pixel_size = 0.036
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.position = Vector3(0, BALL_RADIUS, 0)
	add_child(_sprite)

	_shadow = Sprite3D.new()
	_shadow.texture = load("res://assets/textures/blob_shadow.png")
	_shadow.pixel_size = 0.011
	_shadow.axis = Vector3.AXIS_Y
	_shadow.position = Vector3(0, 0.03, 0)
	_shadow.modulate = Color(1, 1, 1, 0.72)
	add_child(_shadow)


func apply_weather(weather_dict: Dictionary) -> void:
	weather_friction = float(weather_dict.get("friction", 1.0))
	weather_bounce = float(weather_dict.get("bounce", 0.52))
	weather_wind = weather_dict.get("wind", Vector3.ZERO) as Vector3


func record_touch(player: Node3D, team_id: int) -> void:
	if player != last_touch_player:
		prev_touch_player = last_touch_player
		prev_touch_team = last_touch_team
		last_touch_player = player
		last_touch_team = team_id


func kick(
	dir: Vector3,
	speed: float,
	loft: float,
	kicker: Node3D,
	team_id: int,
	p_spin: Vector3 = Vector3.ZERO,
	is_pass: bool = false
) -> void:
	owner_player = null
	record_touch(kicker, team_id)
	var flat_dir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3(1, 0, 0) if team_id == 0 else Vector3(-1, 0, 0)
	flat_dir = flat_dir.normalized()
	velocity = flat_dir * speed + Vector3(0.0, loft, 0.0)
	spin = p_spin
	pickup_cooldown = 0.16
	last_kick_pos = global_position
	last_kick_team = team_id
	last_kick_was_pass = is_pass
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("sfx_kick", 0.08)


func reset_center(pos: Vector3 = Vector3.ZERO) -> void:
	owner_player = null
	velocity = Vector3.ZERO
	spin = Vector3.ZERO
	pickup_cooldown = 0.0
	last_event.clear()
	global_position = Vector3(pos.x, BALL_RADIUS, pos.z)
	_update_visuals(0.016)


func step_physics(delta: float) -> int:
	## Advances ball physics by one fixed step.
	## Returns: 0 = in play (check last_event for out/post), 1 = scored in +X goal, -1 = scored in -X goal.
	last_event.clear()
	if pickup_cooldown > 0.0:
		pickup_cooldown = maxf(0.0, pickup_cooldown - delta)

	# 1. Dribble Touch Physics when owned by a player
	if is_instance_valid(owner_player):
		var facing: Vector3 = owner_player.get("facing_dir")
		if facing.length_squared() < 0.0025:
			facing = Vector3(1, 0, 0)
		else:
			facing = facing.normalized()
		var pvel: Vector3 = owner_player.get("velocity") if owner_player.get("velocity") != null else Vector3.ZERO
		var pspeed: float = Vector2(pvel.x, pvel.z).length()
		var sprinting_touch: bool = pspeed > 6.8
		_dribble_phase += delta * (10.0 if sprinting_touch else 5.5)
		var lead_dist: float = (1.02 + sin(_dribble_phase) * 0.22) if sprinting_touch else (0.58 + sin(_dribble_phase) * 0.08)
		var target_pos: Vector3 = owner_player.global_position + facing * lead_dist
		var follow_rate: float = 13.0 if sprinting_touch else 22.0
		global_position = global_position.lerp(Vector3(target_pos.x, BALL_RADIUS, target_pos.z), clampf(delta * follow_rate, 0.0, 1.0))
		velocity = pvel * 0.65
		spin = Vector3.ZERO
		_update_visuals(delta)
		return 0

	var prev_pos: Vector3 = global_position

	# 2. Aerodynamics: Gravity + Magnus Curve + Wind + Air Drag
	velocity.y -= GRAVITY * delta
	if spin.length_squared() > 0.0001:
		var magnus_acc: Vector3 = spin.cross(velocity) * MAGNUS_COEFF
		velocity += magnus_acc * delta
		spin *= maxf(0.0, 1.0 - 0.65 * delta)
	if global_position.y > BALL_RADIUS + 0.05:
		velocity += weather_wind * delta
		velocity *= maxf(0.0, 1.0 - AIR_DRAG * delta)

	var next_pos: Vector3 = prev_pos + velocity * delta

	# 3. Ground Bounce & Weather Grass Friction
	if next_pos.y <= BALL_RADIUS:
		next_pos.y = BALL_RADIUS
		if velocity.y < -1.6:
			velocity.y = -velocity.y * weather_bounce
			spin *= 0.65
		else:
			velocity.y = 0.0
		var drag: float = maxf(0.0, 1.0 - (1.85 * weather_friction) * delta)
		velocity.x *= drag
		velocity.z *= drag

	# 4. Swept Continuous Goalpost / Crossbar Collision (prevents high-speed tunneling!)
	var hit_woodwork: bool = _check_woodwork_collision(prev_pos, next_pos)
	if hit_woodwork:
		next_pos = global_position
		last_event = {"type": "hit_post", "pos": global_position}
	else:
		global_position = next_pos

	# 5. Swept Goal-Line Crossing Check (handles "hits inside post and goes in = GOAL!")
	var goal_res: int = _check_swept_goal(prev_pos, global_position)
	if goal_res != 0:
		last_event = {"type": "goal_right" if goal_res == 1 else "goal_left", "pos": global_position}
		_update_visuals(delta)
		return goal_res

	# 6. Out-of-Bounds Detection (Real Football Rules vs optional arcade containment)
	if rules_out_of_bounds_enabled:
		if absf(global_position.z) > PITCH_HALF_Z + BALL_RADIUS:
			var out_z: float = signf(global_position.z) * PITCH_HALF_Z
			var out_p := Vector3(clampf(global_position.x, -PITCH_HALF_X + 1.0, PITCH_HALF_X - 1.0), BALL_RADIUS, out_z)
			last_event = {"type": "out_touchline", "pos": out_p, "last_team": last_touch_team}
			velocity *= 0.25
		elif global_position.x > PITCH_HALF_X + BALL_RADIUS:
			last_event = {"type": "out_goal_right", "pos": Vector3(PITCH_HALF_X, BALL_RADIUS, global_position.z), "last_team": last_touch_team}
			velocity *= 0.25
		elif global_position.x < -PITCH_HALF_X - BALL_RADIUS:
			last_event = {"type": "out_goal_left", "pos": Vector3(-PITCH_HALF_X, BALL_RADIUS, global_position.z), "last_team": last_touch_team}
			velocity *= 0.25
	else:
		if global_position.x > PITCH_HALF_X:
			global_position.x = PITCH_HALF_X
			velocity.x = -absf(velocity.x) * 0.6
		elif global_position.x < -PITCH_HALF_X:
			global_position.x = -PITCH_HALF_X
			velocity.x = absf(velocity.x) * 0.6
		if global_position.z > PITCH_HALF_Z:
			global_position.z = PITCH_HALF_Z
			velocity.z = -absf(velocity.z) * 0.65
		elif global_position.z < -PITCH_HALF_Z:
			global_position.z = -PITCH_HALF_Z
			velocity.z = absf(velocity.z) * 0.65

	_update_visuals(delta)
	return 0


func _check_woodwork_collision(prev_pos: Vector3, next_pos: Vector3) -> bool:
	var r_sum: float = BALL_RADIUS + POST_RADIUS
	var r_sum_sq: float = r_sum * r_sum
	for gx: float in [PITCH_HALF_X, -PITCH_HALF_X]:
		if absf(prev_pos.x - gx) > 3.5 and absf(next_pos.x - gx) > 3.5:
			continue
		# Two vertical goalposts
		for pz: float in [-GOAL_HALF_Z, GOAL_HALF_Z]:
			if next_pos.y <= GOAL_HEIGHT + r_sum:
				var p2d_a := Vector2(prev_pos.x, prev_pos.z)
				var p2d_b := Vector2(next_pos.x, next_pos.z)
				var post2d := Vector2(gx, pz)
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment(post2d, p2d_a, p2d_b)
				var diff: Vector2 = closest - post2d
				if diff.length_squared() <= r_sum_sq:
					var n2d: Vector2 = diff.normalized() if diff.length_squared() > 0.0001 else Vector2(-signf(gx), 0.0)
					var n3d := Vector3(n2d.x, 0.0, n2d.y)
					global_position = Vector3(post2d.x + n2d.x * (r_sum + 0.02), next_pos.y, post2d.y + n2d.y * (r_sum + 0.02))
					velocity = velocity.bounce(n3d) * 0.72
					spin *= 0.4
					if has_node("/root/AudioManager"):
						AudioManager.play_sfx("sfx_kick", 0.25)
					return true
		# Horizontal crossbar
		if absf(next_pos.z) <= GOAL_HALF_Z + r_sum:
			var bar_a := Vector2(prev_pos.x, prev_pos.y)
			var bar_b := Vector2(next_pos.x, next_pos.y)
			var bar_c := Vector2(gx, GOAL_HEIGHT)
			var closest_b: Vector2 = Geometry2D.get_closest_point_to_segment(bar_c, bar_a, bar_b)
			var diff_b: Vector2 = closest_b - bar_c
			if diff_b.length_squared() <= r_sum_sq:
				var nb2: Vector2 = diff_b.normalized() if diff_b.length_squared() > 0.0001 else Vector2(-signf(gx), 0.2).normalized()
				var nb3 := Vector3(nb2.x, nb2.y, 0.0)
				global_position = Vector3(bar_c.x + nb2.x * (r_sum + 0.02), maxf(BALL_RADIUS, bar_c.y + nb2.y * (r_sum + 0.02)), next_pos.z)
				velocity = velocity.bounce(nb3) * 0.70
				spin *= 0.4
				if has_node("/root/AudioManager"):
					AudioManager.play_sfx("sfx_kick", 0.25)
				return true
	return false


func _check_swept_goal(prev_pos: Vector3, cur_pos: Vector3) -> int:
	# Right goal (+X)
	if cur_pos.x > PITCH_HALF_X + BALL_RADIUS:
		var t: float = clampf((PITCH_HALF_X - prev_pos.x) / maxf(0.0001, cur_pos.x - prev_pos.x), 0.0, 1.0)
		var cross_p: Vector3 = prev_pos.lerp(cur_pos, t)
		if absf(cross_p.z) < (GOAL_HALF_Z - POST_RADIUS) and cross_p.y < (GOAL_HEIGHT - POST_RADIUS):
			return 1
	# Left goal (-X)
	if cur_pos.x < -PITCH_HALF_X - BALL_RADIUS:
		var t2: float = clampf((-PITCH_HALF_X - prev_pos.x) / minf(-0.0001, cur_pos.x - prev_pos.x), 0.0, 1.0)
		var cross_p2: Vector3 = prev_pos.lerp(cur_pos, t2)
		if absf(cross_p2.z) < (GOAL_HALF_Z - POST_RADIUS) and cross_p2.y < (GOAL_HEIGHT - POST_RADIUS):
			return -1
	return 0


func _update_visuals(delta: float) -> void:
	if _sprite:
		_sprite.position = Vector3(0, 0, 0)
		var speed: float = Vector2(velocity.x, velocity.z).length()
		if speed > 0.2 or is_instance_valid(owner_player):
			_sprite.rotation.z -= delta * maxf(speed, 4.0) * 1.4
	if _shadow:
		var height: float = maxf(0.0, global_position.y - BALL_RADIUS)
		_shadow.global_position = Vector3(global_position.x, 0.03, global_position.z)
		var s: float = clampf(1.0 - height * 0.09, 0.40, 1.0)
		_shadow.scale = Vector3(s, s, s)
