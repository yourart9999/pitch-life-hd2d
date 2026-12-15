class_name HD2DBall
extends Node3D
## 3D physics football for HD-2D 2.5D matches with height arc, bounce, turf friction,
## dynamic ground shadow, and smooth dribbling attachment.

const GRAVITY: float = 24.0
const BALL_RADIUS: float = 0.24
const PITCH_HALF_X: float = 15.2
const PITCH_HALF_Z: float = 8.4
const GOAL_HALF_Z: float = 2.45
const GOAL_HEIGHT: float = 2.1

var velocity: Vector3 = Vector3.ZERO
var owner_player: Node3D = null
var last_touch_player: Node3D = null
var last_touch_team: int = 0
var prev_touch_player: Node3D = null
var prev_touch_team: int = -1
var pickup_cooldown: float = 0.0

var _sprite: Sprite3D
var _shadow: Sprite3D


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.texture = load("res://assets/sprites/ball.png")
	_sprite.pixel_size = 0.032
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
	_shadow.modulate = Color(1, 1, 1, 0.85)
	add_child(_shadow)


func reset_center() -> void:
	global_position = Vector3(0, BALL_RADIUS, 0)
	velocity = Vector3.ZERO
	owner_player = null
	last_touch_player = null
	prev_touch_player = null
	prev_touch_team = -1
	pickup_cooldown = 0.25


func record_touch(player: Node3D, team_id: int) -> void:
	if player != last_touch_player:
		prev_touch_player = last_touch_player
		prev_touch_team = last_touch_team
		last_touch_player = player
		last_touch_team = team_id


func kick(dir: Vector3, power: float, loft: float, kicker: Node3D, team_id: int) -> void:
	owner_player = null
	record_touch(kicker, team_id)
	pickup_cooldown = 0.22
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01:
		flat = Vector3(1.0 if team_id == 0 else -1.0, 0.0, 0.0)
	flat = flat.normalized()
	velocity = flat * power + Vector3(0.0, loft, 0.0)
	AudioManager.play_sfx("sfx_kick", 0.08)


func step_physics(delta: float) -> int:
	## Returns 0 if no goal, 1 if Team 0 (Left->Right) scored, -1 if Team 1 (Right->Left) scored.
	if pickup_cooldown > 0.0:
		pickup_cooldown = maxf(0.0, pickup_cooldown - delta)

	if is_instance_valid(owner_player):
		var facing: Vector3 = owner_player.get("facing_dir")
		if facing.length() < 0.05:
			facing = Vector3(1, 0, 0)
		var target_pos: Vector3 = owner_player.global_position + facing.normalized() * 0.58
		global_position = global_position.lerp(Vector3(target_pos.x, BALL_RADIUS, target_pos.z), clampf(delta * 20.0, 0.0, 1.0))
		velocity = Vector3.ZERO
		_update_visuals(delta)
		return 0

	# Free flight / rolling
	velocity.y -= GRAVITY * delta
	global_position += velocity * delta

	# Ground bounce & grass friction
	if global_position.y <= BALL_RADIUS:
		global_position.y = BALL_RADIUS
		if velocity.y < -1.8:
			velocity.y = -velocity.y * 0.45
		else:
			velocity.y = 0.0
		var drag: float = maxf(0.0, 1.0 - 2.6 * delta)
		velocity.x *= drag
		velocity.z *= drag

	# Check Goals BEFORE wall clamping
	if absf(global_position.z) < GOAL_HALF_Z and global_position.y < GOAL_HEIGHT:
		if global_position.x > PITCH_HALF_X + 0.35:
			return 1 # Home / Team 0 scored in Right goal!
		if global_position.x < -PITCH_HALF_X - 0.35:
			return -1 # Away / Team 1 scored in Left goal!

	# Keep ball cleanly inside pitch bounds with crisp lively bounce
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


func _update_visuals(delta: float) -> void:
	if _sprite:
		_sprite.position = Vector3(0, 0, 0)
		var speed: float = Vector2(velocity.x, velocity.z).length()
		if speed > 0.2 or is_instance_valid(owner_player):
			_sprite.rotation.z -= delta * maxf(speed, 4.0) * 1.4
	if _shadow:
		var height: float = maxf(0.0, global_position.y - BALL_RADIUS)
		_shadow.global_position = Vector3(global_position.x, 0.03, global_position.z)
		var s: float = clampf(1.0 - height * 0.14, 0.45, 1.0)
		_shadow.scale = Vector3(s, s, s)
