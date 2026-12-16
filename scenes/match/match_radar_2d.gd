class_name MatchRadar2D
extends Control
## Translucent EA FC Tactical 2D Pitch Radar for 11v11 (105m x 68m):
## Plots all 22 players, ball, gold ring for User Player, pulsing cyan halo for
## Second-Man Presser, and red dashed Offside Line when offside is called!

var _players: Array[HD2DFootballer] = []
var _ball: HD2DBall = null
var _user_player: HD2DFootballer = null
var _rules: MatchRulesEngine = null
var _second_press: AICallEvaluator.SecondManPressController = null
var _redraw_accum: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(216, 136)
	size = Vector2(216, 136)


func bind_match(
	players: Array[HD2DFootballer],
	ball: HD2DBall,
	user_p: HD2DFootballer,
	rules: MatchRulesEngine,
	second_press: AICallEvaluator.SecondManPressController
) -> void:
	_players = players
	_ball = ball
	_user_player = user_p
	_rules = rules
	_second_press = second_press
	queue_redraw()


func set_user_player(user_p: HD2DFootballer) -> void:
	_user_player = user_p


func _process(delta: float) -> void:
	_redraw_accum += delta
	if _redraw_accum >= 0.05: # 20 Hz radar refresh -> silky & zero mobile overhead
		_redraw_accum = 0.0
		queue_redraw()


func _world_to_radar(world_pos: Vector3, rect: Rect2) -> Vector2:
	var nx: float = clampf((world_pos.x + MatchConfig.PITCH_HALF_X) / MatchConfig.PITCH_LENGTH, 0.0, 1.0)
	var ny: float = clampf((world_pos.z + MatchConfig.PITCH_HALF_Z) / MatchConfig.PITCH_WIDTH, 0.0, 1.0)
	return Vector2(rect.position.x + nx * rect.size.x, rect.position.y + ny * rect.size.y)


func _draw() -> void:
	var pad: float = 6.0
	var r := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	if r.size.x <= 10.0 or r.size.y <= 10.0:
		return

	# Translucent FC Dark Pitch Backing
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.08, 0.07, 0.72), true)
	draw_rect(r, Color(0.09, 0.28, 0.14, 0.78), true)

	# Pitch Markings
	var line_c := Color(0.88, 0.96, 0.90, 0.58)
	draw_rect(r, line_c, false, 1.4)
	var mid_x: float = r.position.x + r.size.x * 0.5
	var mid_y: float = r.position.y + r.size.y * 0.5
	draw_line(Vector2(mid_x, r.position.y), Vector2(mid_x, r.end.y), line_c, 1.2)
	draw_arc(Vector2(mid_x, mid_y), r.size.y * (MatchConfig.CENTER_RADIUS / MatchConfig.PITCH_WIDTH), 0.0, TAU, 24, line_c, 1.2)

	# Penalty boxes
	var box_w: float = r.size.x * (MatchConfig.PEN_BOX_DEPTH / MatchConfig.PITCH_LENGTH)
	var box_h: float = r.size.y * ((MatchConfig.PEN_BOX_HALF_Z * 2.0) / MatchConfig.PITCH_WIDTH)
	draw_rect(Rect2(r.position.x, mid_y - box_h * 0.5, box_w, box_h), line_c, false, 1.1)
	draw_rect(Rect2(r.end.x - box_w, mid_y - box_h * 0.5, box_w, box_h), line_c, false, 1.1)

	# Offside Line (bright red dashed line when offside triggered!)
	if _rules != null and _rules.offside_line_timer > 0.0:
		var ox: float = _world_to_radar(Vector3(_rules.offside_line_x, 0.0, 0.0), r).x
		draw_dashed_line(Vector2(ox, r.position.y), Vector2(ox, r.end.y), Color(1.0, 0.25, 0.28, 0.95), 2.0, 5.0)

	# Plot all 22 players
	var presser_node: Node3D = _second_press.presser if _second_press != null else null
	for p: HD2DFootballer in _players:
		if not is_instance_valid(p) or p.red_card:
			continue
		var pt: Vector2 = _world_to_radar(p.global_position, r)
		if is_instance_valid(presser_node) and p == presser_node:
			draw_arc(pt, 6.2, 0.0, TAU, 16, Color(0.20, 0.96, 1.0, 0.95), 1.8)
		if p == _user_player:
			draw_circle(pt, 4.8, Color(1.0, 0.86, 0.20, 1.0))
			draw_arc(pt, 6.2, 0.0, TAU, 16, Color(1.0, 0.95, 0.65, 0.95), 1.4)
		elif p.team_id == 0:
			var c0: Color = Color(0.45, 0.95, 0.55) if p.is_goalkeeper else Color(0.28, 0.72, 1.0)
			draw_circle(pt, 3.4, c0)
		else:
			var c1: Color = Color(1.0, 0.72, 0.25) if p.is_goalkeeper else Color(0.98, 0.34, 0.36)
			var sz: float = 3.8
			var diamond := PackedVector2Array([
				pt + Vector2(0, -sz),
				pt + Vector2(sz, 0),
				pt + Vector2(0, sz),
				pt + Vector2(-sz, 0),
			])
			draw_colored_polygon(diamond, c1)

	# Plot Ball
	if is_instance_valid(_ball):
		var bp: Vector2 = _world_to_radar(_ball.global_position, r)
		draw_circle(bp, 3.0, Color.WHITE)
		draw_arc(bp, 3.8, 0.0, TAU, 12, Color(0.05, 0.05, 0.08, 0.85), 1.0)
