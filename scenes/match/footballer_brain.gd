class_name FootballerBrain
extends RefCounted
## Smart 11v11 Football AI Coordinator & 8-Action Stat-Coupled Utility Brain:
## - Anti-Clumping Team Tactical Coordinator (1 Primary Presser + 1 Cover + Zonal Shape)
## - Staggered 4-Group 15 Hz Utility AI with Softmax top-3 sampling (60 FPS mobile budget!)
## - Stat-Coupled Perception & Execution (scatter angle, power error, scan radius, GK dive delay)
## - Live MatchAdaptation awareness (drops defensive line vs repeated through-balls, shades inside)
## - Pro Goalkeeper AI (angle bisector, sweeper rush, reaction delay, Catch vs Parry rebounds!)

const ON_BALL_ACTIONS: Array[String] = [
	"SHOOT",
	"THROUGH_PASS",
	"SHORT_PASS",
	"SWITCH_PLAY",
	"CROSS",
	"DRIBBLE_SPACE",
	"SHIELD_HOLD",
	"CLEAR",
]


static func apply_execution_scatter(
	dir: Vector3,
	power: float,
	mind: PlayerMindProfile,
	domain_stat: float,
	stamina: float,
	pressure: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Applies Stat-Coupled angular & power error so lower-rated or exhausted players
	## visibly misplace passes/shots more often than elite players!
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.001:
		flat = Vector3(1.0, 0.0, 0.0)
	flat = flat.normalized()
	if mind == null:
		return {"dir": flat, "power": power}
	var err_deg: float = mind.get_execution_error_deg(domain_stat, stamina, pressure)
	var angle_rad: float = deg_to_rad(rng.randfn(0.0, err_deg * 0.55))
	var rotated: Vector3 = flat.rotated(Vector3.UP, clampf(angle_rad, -0.45, 0.45)).normalized()
	var pwr_err: float = mind.get_power_error_ratio(domain_stat, stamina)
	var mult: float = clampf(1.0 + rng.randfn(0.0, pwr_err * 0.55), 0.72, 1.24)
	return {"dir": rotated, "power": power * mult}


static func compute_pressure_on_player(p: HD2DFootballer, all_players: Array[HD2DFootballer]) -> float:
	var pressure: float = 0.0
	for op: HD2DFootballer in all_players:
		if op.team_id == p.team_id or op.red_card:
			continue
		var d: float = p.global_position.distance_to(op.global_position)
		if d < 5.2:
			pressure += (1.0 - d / 5.2)
	return clampf(pressure, 0.0, 1.5)


static func compute_defensive_assignments(
	all_players: Array[HD2DFootballer],
	ball: HD2DBall,
	team_id: int,
	user_player: HD2DFootballer,
	second_press_node: Node3D
) -> Dictionary:
	## Anti-Clumping Coordinator: assigns at most ONE Primary Presser and ONE Cover Defender per team!
	var presser: HD2DFootballer = null
	var cover: HD2DFootballer = null
	var best_d: float = 99999.0
	var second_d: float = 99999.0
	var ref_p: Vector3 = ball.global_position
	for p: HD2DFootballer in all_players:
		if p.team_id != team_id or p.is_goalkeeper or p.red_card or p == user_player:
			continue
		if is_instance_valid(second_press_node) and p == second_press_node:
			continue
		var d: float = p.global_position.distance_to(ref_p)
		if d < best_d:
			second_d = best_d
			cover = presser
			best_d = d
			presser = p
		elif d < second_d:
			second_d = d
			cover = p
	return {"presser": presser, "cover": cover}


static func evaluate_on_ball_utility(
	p: HD2DFootballer,
	all_players: Array[HD2DFootballer],
	rules: MatchRulesEngine,
	user_player: HD2DFootballer,
	mentality: int,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Scores all 8 On-Ball football actions using Stat-Coupled perception + archetype personality,
	## then selects from the top-3 candidates via Softmax sampling so AI plays intelligently yet never identically!
	var atk_dir: float = rules.get_attack_dir(p.team_id)
	var goal_pos := Vector3(atk_dir * MatchConfig.PITCH_HALF_X, 0.0, 0.0)
	var dist_goal: float = p.global_position.distance_to(goal_pos)
	var pressure: float = compute_pressure_on_player(p, all_players)
	var mind: PlayerMindProfile = p.mind
	var scan_r: float = mind.get_scan_radius(p.stat_pass, p.current_stamina) if mind != null else 28.0
	var in_own_box: bool = rules.is_in_defending_box(p.global_position, p.team_id)
	var near_wing: bool = absf(p.global_position.z) > 19.0 and (p.global_position.x * atk_dir) > 22.0

	# Scan teammates within stat-coupled vision radius
	var best_short: HD2DFootballer = null
	var best_short_s: float = -1.0
	var best_through: HD2DFootballer = null
	var best_through_pos: Vector3 = Vector3.ZERO
	var best_through_s: float = -1.0
	var best_switch: HD2DFootballer = null
	var best_switch_s: float = -1.0
	var best_cross: HD2DFootballer = null
	var best_cross_s: float = -1.0

	for mate: HD2DFootballer in all_players:
		if mate == p or mate.team_id != p.team_id or mate.is_goalkeeper or mate.red_card:
			continue
		var d: float = p.global_position.distance_to(mate.global_position)
		if d < 3.5 or d > scan_r:
			continue
		var trust_bias: float = 0.0
		if mate == user_player:
			if p.pass_willingness < 0.22:
				continue # Low Social Trust -> ignores user!
			trust_bias = (p.pass_willingness - 0.55) * 0.35

		var is_off: bool = AICallEvaluator.is_player_offside(mate, p, all_players, atk_dir)
		var prog: float = clampf((dist_goal - mate.global_position.distance_to(goal_pos)) / 30.0, -0.25, 0.55)
		var lane_r: float = AICallEvaluator.compute_lane_interception_risk(p.global_position, mate.global_position, all_players, p.team_id, false)

		# Short progressive pass
		if d <= 24.0 and not is_off:
			var ss: float = 0.48 + prog + trust_bias - lane_r * 0.65 - absf(d - 12.0) * 0.012
			if ss > best_short_s:
				best_short_s = ss
				best_short = mate

		# Through ball behind defense
		if d >= 8.0 and d <= scan_r * 0.92 and not is_off and (mate.global_position.x * atk_dir) > (p.global_position.x * atk_dir - 2.0):
			var lead: Vector3 = mate.global_position + Vector3(atk_dir * clampf(d * 0.34, 4.5, 11.0), 0.0, mate.velocity.z * 0.25)
			lead.x = clampf(lead.x, -MatchConfig.PITCH_HALF_X + 3.0, MatchConfig.PITCH_HALF_X - 3.0)
			lead.z = clampf(lead.z, -MatchConfig.PITCH_HALF_Z + 2.5, MatchConfig.PITCH_HALF_Z - 2.5)
			var th_lane: float = AICallEvaluator.compute_lane_interception_risk(p.global_position, lead, all_players, p.team_id, false)
			var ts: float = 0.32 + prog * 1.15 + trust_bias + ((mind.risk_appetite - 0.45) * 0.38 if mind != null else 0.0) - th_lane * 0.72
			if ts > best_through_s:
				best_through_s = ts
				best_through = mate
				best_through_pos = lead

		# Cross-field switch (requires wide vision >= 26m!)
		if scan_r >= 26.0 and d >= 22.0 and absf(mate.global_position.z - p.global_position.z) >= 20.0 and not is_off:
			var sw_lane: float = AICallEvaluator.compute_lane_interception_risk(p.global_position, mate.global_position, all_players, p.team_id, true)
			var sws: float = 0.36 + ((mind.vision - 0.5) * 0.45 if mind != null else 0.0) - sw_lane * 0.50
			if sws > best_switch_s:
				best_switch_s = sws
				best_switch = mate

		# Cross into penalty box from wide flank
		if near_wing and not is_off and absf(mate.global_position.z) < 12.0 and (mate.global_position.x * atk_dir) > (MatchConfig.PITCH_HALF_X - 18.0):
			var cr_s: float = 0.62 + trust_bias + (0.18 if mind != null and mind.archetype == "touchline_winger" else 0.0)
			if cr_s > best_cross_s:
				best_cross_s = cr_s
				best_cross = mate

	# 1. SHOOT utility
	var shoot_s: float = -0.5
	if dist_goal < 29.0:
		var shot_lane: float = AICallEvaluator.compute_lane_interception_risk(p.global_position, goal_pos, all_players, p.team_id, false)
		var angle_q: float = maxf(0.0, (goal_pos - p.global_position).normalized().dot(Vector3(atk_dir, 0.0, 0.0)))
		var self_b: float = (mind.selfishness * 0.42 + (0.16 if p.pc_instruction == "shoot_on_sight" else 0.0)) if mind != null else 0.15
		shoot_s = (1.0 - clampf((dist_goal - 10.0) / 20.0, 0.0, 1.0)) * 0.92 + angle_q * 0.30 + self_b - shot_lane * 0.45
		if mind != null and mind.archetype == "poacher" and dist_goal < 20.0:
			shoot_s += 0.20

	# 2. DRIBBLE_SPACE utility
	var drib_s: float = 0.46 + (0.20 if mentality >= 2 else 0.0) - pressure * 0.42
	if mind != null and (mind.archetype == "inside_forward" or mind.archetype == "touchline_winger" or mind.archetype == "box_to_box"):
		drib_s += 0.16
	if p.line_group == "DEF" and pressure > 0.5:
		drib_s -= 0.35

	# 3. SHIELD_HOLD utility
	var shield_s: float = 0.24 + pressure * 0.36 + (0.20 if mind != null and mind.archetype == "target_man" else 0.0)

	# 4. CLEAR utility (emergency clearance when pressed inside/near own penalty box!)
	var clear_s: float = -0.6
	if in_own_box and pressure > 0.35:
		clear_s = 0.72 + pressure * 0.38 - ((mind.risk_appetite * 0.25) if mind != null and mind.archetype == "ball_playing_cb" else 0.0)

	# Build candidate list with Stat-Coupled perception noise
	var cands: Array[Dictionary] = [
		{"act": "SHOOT", "score": _perceive(mind, shoot_s, p.stat_shoot, p.current_stamina, rng), "target": null, "pos": goal_pos},
		{"act": "THROUGH_PASS", "score": _perceive(mind, best_through_s, p.stat_pass, p.current_stamina, rng), "target": best_through, "pos": best_through_pos},
		{"act": "SHORT_PASS", "score": _perceive(mind, best_short_s, p.stat_pass, p.current_stamina, rng), "target": best_short, "pos": best_short.global_position if best_short else goal_pos},
		{"act": "SWITCH_PLAY", "score": _perceive(mind, best_switch_s, p.stat_pass, p.current_stamina, rng), "target": best_switch, "pos": best_switch.global_position if best_switch else goal_pos},
		{"act": "CROSS", "score": _perceive(mind, best_cross_s, p.stat_pass, p.current_stamina, rng), "target": best_cross, "pos": best_cross.global_position if best_cross else goal_pos},
		{"act": "DRIBBLE_SPACE", "score": _perceive(mind, drib_s, p.stat_dribble, p.current_stamina, rng), "target": null, "pos": goal_pos},
		{"act": "SHIELD_HOLD", "score": _perceive(mind, shield_s, p.stat_control, p.current_stamina, rng), "target": null, "pos": p.global_position},
		{"act": "CLEAR", "score": _perceive(mind, clear_s, p.stat_defend, p.current_stamina, rng), "target": null, "pos": Vector3(atk_dir * 35.0, 0.0, p.global_position.z * 0.5)},
	]

	# Sort descending & Softmax sample from top 3 viable candidates!
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var top_k: int = mini(3, cands.size())
	var scores: Array[float] = []
	for i in range(top_k):
		scores.append(float(cands[i]["score"]))
	var tau: float = mind.get_decision_temperature((p.stat_pass + p.stat_dribble) * 0.5, p.current_stamina) if mind != null else 0.22
	var pick_i: int = mind.sample_softmax_index(scores, tau, rng) if mind != null else 0
	var chosen: Dictionary = cands[clampi(pick_i, 0, top_k - 1)]
	chosen["pressure"] = pressure
	return chosen


static func _perceive(mind: PlayerMindProfile, raw_s: float, stat_v: float, stam: float, rng: RandomNumberGenerator) -> float:
	if raw_s <= -0.45:
		return raw_s
	return mind.perceive_score(raw_s, stat_v, stam, rng) if mind != null else raw_s


static func step_goalkeeper_ai(
	gk: HD2DFootballer,
	ball: HD2DBall,
	rules: MatchRulesEngine,
	all_players: Array[HD2DFootballer],
	diff_meta: Dictionary,
	dt: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Pro Goalkeeper AI:
	## - Angle bisector positioning along goal line / 6-yard arc
	## - Active Sweeper Rush when commanded (gk_rush_timer > 0) or loose ball inside box
	## - Stat-coupled reaction delay + directional dive on incoming shots
	## - Catch vs Parry Rebound depending on shot speed & gk_reflex
	var atk_dir: float = rules.get_attack_dir(gk.team_id)
	var goal_x: float = rules.get_defending_goal_x(gk.team_id)
	var has_ball: bool = (ball.owner_player == gk)

	if has_ball:
		gk.ai_think_timer -= dt
		if gk.ai_think_timer <= 0.0:
			# Distribute to an open outfield teammate (short rollout for sweeper_keeper, long kick if pressed!)
			var best_mate: HD2DFootballer = null
			var best_s: float = -99.0
			for m: HD2DFootballer in all_players:
				if m == gk or m.team_id != gk.team_id or m.red_card:
					continue
				var d: float = gk.global_position.distance_to(m.global_position)
				if d < 10.0 or d > 44.0:
					continue
				var lr: float = AICallEvaluator.compute_lane_interception_risk(gk.global_position, m.global_position, all_players, gk.team_id, d > 24.0)
				var s: float = (1.0 - lr) * 1.4 - absf(d - 22.0) * 0.02
				if s > best_s:
					best_s = s
					best_mate = m
			var k_dir: Vector3 = Vector3(atk_dir, 0.0, rng.randf_range(-0.35, 0.35)).normalized()
			var k_spd: float = 24.0
			var k_loft: float = 7.2
			if is_instance_valid(best_mate):
				k_dir = (best_mate.global_position - gk.global_position).normalized()
				var dm: float = gk.global_position.distance_to(best_mate.global_position)
				k_spd = clampf(dm * 0.72 + 8.5, 13.0, 26.5)
				k_loft = 1.8 if dm < 22.0 else 6.5
			var sc: Dictionary = apply_execution_scatter(k_dir, k_spd, gk.mind, gk.stat_pass, gk.current_stamina, 0.2, rng)
			ball.kick(sc["dir"], float(sc["power"]), k_loft, gk, gk.team_id, Vector3.ZERO, true)
			gk.trigger_kick_anim()
			return {"event": "gk_distribute"}
		gk.move_planar(Vector3.ZERO, 0.0, dt, false)
		return {"event": ""}

	# 1. Check active Sweeper Rush (commanded by user OR loose ball close inside 6-yard box)
	var dist_ball: float = gk.global_position.distance_to(ball.global_position)
	var ball_in_own_box: bool = rules.is_in_defending_box(ball.global_position, gk.team_id)
	if gk.gk_rush_timer > 0.0 or (ball_in_own_box and not is_instance_valid(ball.owner_player) and dist_ball < 9.0):
		var to_b: Vector3 = ball.global_position - gk.global_position
		gk.move_planar(to_b, gk.get_move_speed(true), dt, true)
		if dist_ball < 1.55 and ball.global_position.y < 2.1:
			# Attempt smother/steal!
			if is_instance_valid(ball.owner_player) and (ball.owner_player as HD2DFootballer).team_id != gk.team_id:
				var win_p: float = clampf(0.45 + (gk.get_effective_stat(gk.stat_gk_reflex) / 100.0) * 0.42, 0.35, 0.90)
				if rng.randf() < win_p:
					ball.owner_player = gk
					ball.record_touch(gk, gk.team_id)
					gk.ai_think_timer = 0.65
					gk.gk_rush_timer = 0.0
					gk.show_bubble("โกล์คว้าไว้ได้!", Color(0.45, 1.0, 0.65), 1.3)
					return {"event": "gk_save"}
		return {"event": ""}

	# 2. Shot Interception / Dive Check (when fast ball heads toward GK's goal!)
	var moving_toward_goal: bool = (ball.velocity.x * (-atk_dir) > 6.5) and not is_instance_valid(ball.owner_player)
	var dist_x_goal: float = absf(ball.global_position.x - goal_x)
	if moving_toward_goal and dist_x_goal < 26.0:
		if gk.gk_react_timer <= 0.0 and gk.gk_dive_timer <= 0.0:
			var diff_delay: float = float(diff_meta.get("gk_delay", 0.18))
			gk.gk_react_timer = gk.mind.get_gk_reaction_delay(gk.stat_gk_reflex, gk.current_stamina, diff_delay) if gk.mind != null else diff_delay
		elif gk.gk_react_timer > 0.0:
			gk.gk_react_timer = maxf(0.0, gk.gk_react_timer - dt)
			if gk.gk_react_timer <= 0.0:
				# Predict crossing Z at goal line and dive!
				var t_arr: float = absf(goal_x - ball.global_position.x) / maxf(4.0, absf(ball.velocity.x))
				var pred_z: float = clampf(ball.global_position.z + ball.velocity.z * t_arr, -MatchConfig.GOAL_HALF_Z, MatchConfig.GOAL_HALF_Z)
				var dz: float = pred_z - gk.global_position.z
				if absf(dz) > 0.85:
					gk.gk_dive_dir = Vector3(0.0, 0.0, signf(dz))
					gk.gk_dive_timer = 0.45

		# Reach check (Stat-coupled dive reach + Catch vs Parry rebound!)
		var save_reach: float = 1.45 + (gk.get_effective_stat(gk.stat_gk_reflex) / 100.0) * 0.95
		var flat_d: float = Vector2(gk.global_position.x - ball.global_position.x, gk.global_position.z - ball.global_position.z).length()
		if flat_d < save_reach and ball.global_position.y < (MatchConfig.GOAL_HEIGHT + 0.15):
			var shot_spd: float = ball.velocity.length()
			var catch_chance: float = clampf(0.85 - (shot_spd - 14.0) * 0.04 + (gk.get_effective_stat(gk.stat_gk_reflex) - 65.0) * 0.008, 0.18, 0.92)
			if rng.randf() < catch_chance:
				ball.owner_player = gk
				ball.record_touch(gk, gk.team_id)
				ball.velocity = Vector3.ZERO
				gk.ai_think_timer = 0.65
				gk.show_bubble("รับติดมือ!", Color(0.45, 1.0, 0.72), 1.2)
				return {"event": "gk_catch"}
			else:
				# Dramatic Parry / Rebound! Low GK stat spills into dangerous area; elite parries wide!
				var parry_z: float = signf(ball.global_position.z) if absf(ball.global_position.z) > 0.4 else (1.0 if rng.randf() > 0.5 else -1.0)
				var wide_bias: float = lerpf(0.25, 0.85, clampf((gk.get_effective_stat(gk.stat_gk_reflex) - 40.0) / 55.0, 0.0, 1.0))
				var pdir := Vector3(atk_dir * (1.0 - wide_bias * 0.4), 0.0, parry_z * wide_bias).normalized()
				ball.kick(pdir, clampf(shot_spd * 0.42, 6.5, 13.5), 2.2, gk, gk.team_id, Vector3.ZERO, false)
				gk.show_bubble("ปัดทิ้ง!", Color(1.0, 0.88, 0.40), 1.1)
				return {"event": "gk_parry"}

	# 3. Standard Angle-Bisector Positioning
	var bx_dist: float = clampf(absf(ball.global_position.x - goal_x), 2.0, 60.0)
	var step_out: float = clampf(1.8 + (28.0 - minf(28.0, bx_dist)) * 0.14, 1.6, 5.2)
	var target_x: float = goal_x + atk_dir * step_out
	var target_z: float = clampf(ball.global_position.z * (step_out / maxf(step_out + 4.0, bx_dist)), -MatchConfig.GOAL_HALF_Z + 0.35, MatchConfig.GOAL_HALF_Z - 0.35)
	var to_p: Vector3 = Vector3(target_x, 0.0, target_z) - gk.global_position
	gk.move_planar(to_p if to_p.length() > 0.25 else Vector3.ZERO, gk.get_move_speed(false) * 0.96, dt, false)
	return {"event": ""}


static func compute_offball_target(
	p: HD2DFootballer,
	ball: HD2DBall,
	rules: MatchRulesEngine,
	team_has_ball: bool,
	mentality: int,
	pressing: int,
	is_cover: bool,
	adaptation: PlayerMindProfile.MatchAdaptation,
	avg_opp_discipline: float
) -> Dictionary:
	## Computes authentic 105m x 68m zonal off-ball positioning with live tactical adaptation!
	var atk_dir: float = rules.get_attack_dir(p.team_id)
	var bx: float = ball.global_position.x
	var bz: float = ball.global_position.z

	# Cover defender shadows behind the ball carrier toward own goal
	if is_cover and not team_has_ball:
		var cov_x: float = bx - atk_dir * 6.5
		var cov_z: float = lerpf(bz, 0.0, 0.35)
		if p.team_id == 1 and adaptation != null:
			# Shade inside to stop repeated cut-inside attacks
			cov_z = lerpf(cov_z, 0.0, adaptation.get_inside_shade_bias(avg_opp_discipline) * 0.45)
		return {
			"pos": Vector3(clampf(cov_x, -MatchConfig.PITCH_HALF_X + 4.0, MatchConfig.PITCH_HALF_X - 4.0), 0.0, clampf(cov_z, -MatchConfig.PITCH_HALF_Z + 2.5, MatchConfig.PITCH_HALF_Z - 2.5)),
			"sprint": pressing >= 2,
		}

	# Base zonal shift along full 105m pitch
	var x_shift: float = bx * 0.46
	if team_has_ball:
		x_shift += atk_dir * (8.5 + float(mentality - 1) * 5.0)
		if p.mind != null:
			if p.mind.archetype == "wing_back":
				x_shift += atk_dir * 9.0
			elif p.mind.archetype == "poacher" or p.mind.archetype == "inside_forward":
				x_shift += atk_dir * 7.5
		if p.pc_instruction == "stay_forward":
			x_shift += atk_dir * 8.0
	else:
		x_shift += atk_dir * (float(mentality - 1) * 4.5 + float(pressing - 1) * 3.2)
		# Opponent adaptation: drop defensive line deeper if user spams through-balls!
		if p.team_id == 1 and p.line_group == "DEF" and adaptation != null:
			x_shift -= atk_dir * adaptation.get_defensive_line_drop(avg_opp_discipline)

	var z_shift: float = bz * 0.34
	if p.team_id == 1 and adaptation != null:
		z_shift += adaptation.get_flank_shift_z(avg_opp_discipline)
	# Inside forwards tuck slightly inward when attacking; touchline wingers hold width!
	if team_has_ball and p.mind != null:
		if p.mind.archetype == "inside_forward":
			z_shift -= signf(p.home_anchor.z) * 4.5
		elif p.mind.archetype == "touchline_winger":
			z_shift += signf(p.home_anchor.z) * 3.0

	var tx: float = clampf(p.home_anchor.x + x_shift, -MatchConfig.PITCH_HALF_X + 3.0, MatchConfig.PITCH_HALF_X - 3.0)
	var tz: float = clampf(p.home_anchor.z + z_shift, -MatchConfig.PITCH_HALF_Z + 2.0, MatchConfig.PITCH_HALF_Z - 2.0)

	# Keep forwards from camping lazily offside when attacking
	if team_has_ball and p.line_group == "FWD":
		var max_safe: float = MatchConfig.PITCH_HALF_X - 4.0
		if tx * atk_dir > max_safe:
			tx = atk_dir * max_safe

	var dist_to_target: float = Vector2(tx - p.global_position.x, tz - p.global_position.z).length()
	var should_sprint: bool = dist_to_target > 14.0 and (p.mind == null or p.mind.work_rate > 0.58)
	return {"pos": Vector3(tx, 0.0, tz), "sprint": should_sprint}
