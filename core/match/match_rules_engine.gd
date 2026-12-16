class_name MatchRulesEngine
extends RefCounted
## Official 11v11 FIFA/EA FC Football Rules Finite State Machine:
## - Out-of-bounds -> Throw-in, Corner Kick, Goal Kick
## - Offside snapshot on pass release + offside call on receive (with visual offside line!)
## - Standing & Slide Tackle Foul detection (stat-coupled defending & behind/slide risk)
## - Yellow Card (drops AI aggression -65%), 2nd Yellow -> Red Card send-off, Direct Red
## - Penalty Kick when fouled inside defending penalty box; Free Kick outside
## - Halftime at 45' (switch attacking sides + stamina recovery)

enum Phase {
	KICKOFF = 0,
	LIVE_PLAY = 1,
	THROW_IN = 2,
	CORNER_KICK = 3,
	GOAL_KICK = 4,
	FREE_KICK = 5,
	PENALTY_KICK = 6,
	OFFSIDE = 7,
	GOAL_CELEBRATION = 8,
	HALFTIME = 9,
	FULLTIME = 10,
}

var phase: int = Phase.LIVE_PLAY
var phase_timer: float = 0.0
var restart_team: int = 0
var restart_pos: Vector3 = Vector3.ZERO
var second_half: bool = false

# Offside tracking
var offside_line_x: float = 0.0
var offside_line_timer: float = 0.0
var _pending_pass_team: int = -1
var _pending_offside_players: Array = []
var _pending_line_x: float = 0.0

# Match disciplinary & set-piece stats
var fouls_team0: int = 0
var fouls_team1: int = 0
var yellows_team0: int = 0
var yellows_team1: int = 0
var reds_team0: int = 0
var reds_team1: int = 0
var offsides_team0: int = 0
var offsides_team1: int = 0
var corners_team0: int = 0
var corners_team1: int = 0


func get_attack_dir(team_id: int) -> float:
	## Half 1: Team 0 attacks +X, Team 1 attacks -X.
	## Half 2: Teams swap sides cleanly!
	if team_id == 0:
		return -1.0 if second_half else 1.0
	return 1.0 if second_half else -1.0


func get_attacking_goal_x(team_id: int) -> float:
	return get_attack_dir(team_id) * MatchConfig.PITCH_HALF_X


func get_defending_goal_x(team_id: int) -> float:
	return -get_attack_dir(team_id) * MatchConfig.PITCH_HALF_X


func is_in_defending_box(pos: Vector3, defending_team: int) -> bool:
	if absf(pos.z) > MatchConfig.PEN_BOX_HALF_Z:
		return false
	var gx: float = get_defending_goal_x(defending_team)
	if gx < 0.0:
		return pos.x >= -MatchConfig.PITCH_HALF_X and pos.x <= -MatchConfig.PITCH_HALF_X + MatchConfig.PEN_BOX_DEPTH
	return pos.x <= MatchConfig.PITCH_HALF_X and pos.x >= MatchConfig.PITCH_HALF_X - MatchConfig.PEN_BOX_DEPTH


func clear_offside_snapshot() -> void:
	_pending_pass_team = -1
	_pending_offside_players.clear()


func record_pass_offside_snapshot(passer: Node3D, all_players: Array) -> void:
	clear_offside_snapshot()
	if not is_instance_valid(passer):
		return
	var team_id: int = int(passer.get("team_id"))
	var atk_dir: float = get_attack_dir(team_id)
	var px: float = passer.global_position.x

	# Compute 2nd-last opponent X along attack direction
	var opp_proj: Array[float] = []
	for p_v in all_players:
		if not is_instance_valid(p_v):
			continue
		var p: Node3D = p_v as Node3D
		if int(p.get("team_id")) != team_id and not bool(p.get("red_card")):
			opp_proj.append(p.global_position.x * atk_dir)
	if opp_proj.size() < 2:
		return
	opp_proj.sort()
	var second_last_proj: float = opp_proj[opp_proj.size() - 2]
	_pending_line_x = second_last_proj * atk_dir
	_pending_pass_team = team_id

	for p_v in all_players:
		if not is_instance_valid(p_v):
			continue
		var mate: Node3D = p_v as Node3D
		if mate == passer or int(mate.get("team_id")) != team_id or bool(mate.get("red_card")):
			continue
		var mx_proj: float = mate.global_position.x * atk_dir
		if mx_proj > 0.25 and (mx_proj - px * atk_dir) > 0.35 and mx_proj > (second_last_proj + 0.35):
			_pending_offside_players.append(mate)


func check_offside_on_receive(receiver: Node3D) -> Dictionary:
	if not is_instance_valid(receiver) or _pending_pass_team == -1:
		return {"offside": false}
	var recv_team: int = int(receiver.get("team_id"))
	if recv_team != _pending_pass_team:
		clear_offside_snapshot()
		return {"offside": false}
	var is_off: bool = _pending_offside_players.has(receiver)
	var line_x: float = _pending_line_x
	clear_offside_snapshot()
	if not is_off:
		return {"offside": false}

	if recv_team == 0:
		offsides_team0 += 1
	else:
		offsides_team1 += 1
	phase = Phase.OFFSIDE
	phase_timer = 1.35
	restart_team = 1 - recv_team
	restart_pos = Vector3(
		clampf(receiver.global_position.x, -MatchConfig.PITCH_HALF_X + 4.0, MatchConfig.PITCH_HALF_X - 4.0),
		HD2DBall.BALL_RADIUS,
		clampf(receiver.global_position.z, -MatchConfig.PITCH_HALF_Z + 3.0, MatchConfig.PITCH_HALF_Z - 3.0)
	)
	offside_line_x = line_x
	offside_line_timer = 2.8
	return {
		"offside": true,
		"line_x": line_x,
		"restart_team": restart_team,
		"restart_pos": restart_pos,
		"banner": "ล้ำหน้า! (Offside) — ตั้งเตะจากจุดล้ำหน้า",
	}


func process_ball_event(ev: Dictionary) -> Dictionary:
	## Translates HD2DBall.last_event into official Throw-in / Corner Kick / Goal Kick restart!
	if ev.is_empty():
		return {"triggered": false}
	var ev_type: String = str(ev.get("type", ""))
	var ev_pos: Vector3 = ev.get("pos", Vector3.ZERO) as Vector3
	var last_team: int = int(ev.get("last_team", 0))

	if ev_type == "out_touchline":
		clear_offside_snapshot()
		phase = Phase.THROW_IN
		phase_timer = 1.15
		restart_team = 1 - last_team
		restart_pos = Vector3(
			clampf(ev_pos.x, -MatchConfig.PITCH_HALF_X + 2.5, MatchConfig.PITCH_HALF_X - 2.5),
			HD2DBall.BALL_RADIUS,
			signf(ev_pos.z) * (MatchConfig.PITCH_HALF_Z - 0.6)
		)
		return {
			"triggered": true,
			"phase": phase,
			"restart_team": restart_team,
			"restart_pos": restart_pos,
			"banner": "บอลออกข้าง! ฝ่าย%sได้ทุ่มบอล" % ("เรา" if restart_team == 0 else "คู่แข่ง"),
		}

	if ev_type == "out_goal_right" or ev_type == "out_goal_left":
		clear_offside_snapshot()
		var side_sign: float = 1.0 if ev_type == "out_goal_right" else -1.0
		var def_team: int = 0 if signf(get_defending_goal_x(0)) == side_sign else 1
		if last_team == def_team:
			# Defender touched it last -> CORNER KICK for attacking team!
			phase = Phase.CORNER_KICK
			phase_timer = 1.30
			restart_team = 1 - def_team
			if restart_team == 0:
				corners_team0 += 1
			else:
				corners_team1 += 1
			var cz: float = (MatchConfig.PITCH_HALF_Z - 0.85) if ev_pos.z >= 0.0 else -(MatchConfig.PITCH_HALF_Z - 0.85)
			restart_pos = Vector3(side_sign * (MatchConfig.PITCH_HALF_X - 0.85), HD2DBall.BALL_RADIUS, cz)
			return {
				"triggered": true,
				"phase": phase,
				"restart_team": restart_team,
				"restart_pos": restart_pos,
				"banner": "ลูกเตะมุม! (Corner) — ฝ่าย%s" % ("เรา" if restart_team == 0 else "คู่แข่ง"),
			}
		else:
			# Attacker kicked it over -> GOAL KICK for defending team!
			phase = Phase.GOAL_KICK
			phase_timer = 1.25
			restart_team = def_team
			restart_pos = Vector3(side_sign * (MatchConfig.PITCH_HALF_X - 5.5), HD2DBall.BALL_RADIUS, clampf(ev_pos.z * 0.2, -5.0, 5.0))
			return {
				"triggered": true,
				"phase": phase,
				"restart_team": restart_team,
				"restart_pos": restart_pos,
				"banner": "ตั้งเตะจากเขตประตู (Goal Kick)",
			}

	return {"triggered": false}


func evaluate_tackle_foul(
	tackler: Node3D,
	victim: Node3D,
	won_ball_cleanly: bool,
	is_slide: bool,
	from_behind: bool,
	rng: RandomNumberGenerator,
	force_foul: bool = false
) -> Dictionary:
	## Evaluates whether a mistimed standing/slide tackle commits a foul, card, or penalty!
	if not is_instance_valid(tackler) or not is_instance_valid(victim):
		return {"foul": false}
	if won_ball_cleanly and not force_foul:
		return {"foul": false}

	var mind: PlayerMindProfile = tackler.get("mind") as PlayerMindProfile
	var def_stat: float = float(tackler.get("stat_defend"))
	var stamina: float = float(tackler.get("current_stamina"))
	var foul_prob: float = mind.get_tackle_foul_chance(def_stat, stamina, from_behind, is_slide) if mind != null else (0.35 if is_slide else 0.16)
	if not force_foul and rng.randf() > foul_prob:
		return {"foul": false}

	clear_offside_snapshot()
	var tackler_team: int = int(tackler.get("team_id"))
	var victim_team: int = int(victim.get("team_id"))
	if tackler_team == 0:
		fouls_team0 += 1
	else:
		fouls_team1 += 1

	# Determine disciplinary card (Direct Red vs Yellow vs Verbal Warning)
	var card: String = "none" # "none" | "yellow" | "second_yellow_red" | "red"
	var sent_off: bool = false
	var reckless_roll: float = rng.randf()
	var is_yellow: bool = force_foul or is_slide or from_behind or reckless_roll < 0.42
	var is_direct_red: bool = is_slide and from_behind and reckless_roll < 0.24

	if is_direct_red:
		card = "red"
		sent_off = true
		if tackler.has_method("apply_card"):
			tackler.call("apply_card", true)
		if tackler_team == 0:
			reds_team0 += 1
		else:
			reds_team1 += 1
	elif is_yellow:
		var prev_y: int = int(tackler.get("yellow_cards"))
		if tackler.has_method("apply_card"):
			sent_off = bool(tackler.call("apply_card", false))
		else:
			sent_off = (prev_y + 1) >= 2
		if sent_off:
			card = "second_yellow_red"
			if tackler_team == 0:
				yellows_team0 += 1
				reds_team0 += 1
			else:
				yellows_team1 += 1
				reds_team1 += 1
		else:
			card = "yellow"
			if tackler_team == 0:
				yellows_team0 += 1
			else:
				yellows_team1 += 1

	# Check Penalty Kick vs Free Kick!
	var in_box: bool = is_in_defending_box(victim.global_position, tackler_team)
	restart_team = victim_team
	if in_box:
		phase = Phase.PENALTY_KICK
		phase_timer = 1.50
		var gx: float = get_defending_goal_x(tackler_team)
		var inward: float = -signf(gx)
		restart_pos = Vector3(gx + inward * MatchConfig.PEN_SPOT_DIST, HD2DBall.BALL_RADIUS, 0.0)
	else:
		phase = Phase.FREE_KICK
		phase_timer = 1.25
		restart_pos = Vector3(
			clampf(victim.global_position.x, -MatchConfig.PITCH_HALF_X + 3.0, MatchConfig.PITCH_HALF_X - 3.0),
			HD2DBall.BALL_RADIUS,
			clampf(victim.global_position.z, -MatchConfig.PITCH_HALF_Z + 2.5, MatchConfig.PITCH_HALF_Z - 2.5)
		)

	var card_txt: String = ""
	if card == "red":
		card_txt = " — ใบแดงโดยตรง! ไล่ออก!"
	elif card == "second_yellow_red":
		card_txt = " — เหลืองที่ 2 เป็นใบแดง! ไล่ออก!"
	elif card == "yellow":
		card_txt = " — ใบเหลือง!"

	var banner: String = ("จุดโทษ!! (PENALTY!)" if in_box else "ฟาวล์! ฟรีคิก") + card_txt
	return {
		"foul": true,
		"penalty": in_box,
		"card": card,
		"sent_off": sent_off,
		"phase": phase,
		"restart_team": restart_team,
		"restart_pos": restart_pos,
		"banner": banner,
	}


func trigger_halftime() -> Dictionary:
	clear_offside_snapshot()
	second_half = true
	phase = Phase.HALFTIME
	phase_timer = 1.85
	restart_team = 1
	restart_pos = Vector3(0.0, HD2DBall.BALL_RADIUS, 0.0)
	return {
		"banner": "พักครึ่ง 45'! สลับฝั่งสนาม & ฟื้นฟูพละกำลัง +18%",
		"phase": phase,
	}


func step_timers(dt: float) -> bool:
	## Advances pause/restart phase timers and offside line fade.
	## Returns true on the exact tick a set-piece / pause timer expires and play resumes!
	if offside_line_timer > 0.0:
		offside_line_timer = maxf(0.0, offside_line_timer - dt)
	if phase == Phase.LIVE_PLAY or phase == Phase.FULLTIME:
		return false
	phase_timer -= dt
	if phase_timer <= 0.0:
		phase_timer = 0.0
		return true
	return false
