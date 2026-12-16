class_name AICallEvaluator
extends RefCounted
## Autonomous EA FC Player-Lock Evaluators:
## 1. evaluate_offball_call(): Teammate AI evaluates Risk vs Reward when user calls for
##    Ground Pass / Through Ball / Lob-Cross / Shoot — and REFUSES with a clear Thai reason
##    if offside, lane blocked, too far for carrier's vision/passing stat, own shot is better,
##    or SocialEngine trust (pass_willingness) is low.
## 2. SecondManPressController: Assigns nearest eligible teammate to press the opponent ball
##    carrier for a minimum of 4.0 seconds, then tapers intensity and recovers back to zone
##    if dragged beyond zone_leash_radius OR if opponents create a numerical overload in the zone.
## 3. evaluate_gk_rush(): Goalkeeper evaluates time-to-ball (t_gk vs t_att), defender cover,
##    distance from goal, sweeper_tendency, and stat perception — refusing if rushing out
##    risks more than holding the angle.

enum CallType {
	GROUND_PASS = 0,
	THROUGH_BALL = 1,
	LOB_CROSS = 2,
	CALL_SHOOT = 3,
}


static func is_player_offside(
	candidate: Node3D,
	passer: Node3D,
	all_players: Array,
	attack_dir: float
) -> bool:
	## Official FIFA offside check:
	## - Only applies in the opponent's half (attack_dir * x > 0)
	## - Candidate must be ahead of the ball/passer AND ahead of the second-last opponent!
	var cx: float = candidate.global_position.x
	var px: float = passer.global_position.x
	if cx * attack_dir <= 0.2:
		return false
	if (cx - px) * attack_dir <= 0.35:
		return false

	var passer_team: int = int(passer.get("team_id"))
	var opp_xs: Array[float] = []
	for p_v in all_players:
		if not is_instance_valid(p_v):
			continue
		var p: Node3D = p_v as Node3D
		if int(p.get("team_id")) != passer_team and not bool(p.get("red_card")):
			opp_xs.append(p.global_position.x * attack_dir)

	if opp_xs.size() < 2:
		return false
	opp_xs.sort() # Ascending along attack direction; last element is deepest (usually GK), [-2] is 2nd-last defender
	var second_last_line: float = opp_xs[opp_xs.size() - 2]
	return (cx * attack_dir) > (second_last_line + 0.35)


static func compute_lane_interception_risk(
	from_pos: Vector3,
	to_pos: Vector3,
	all_players: Array,
	passer_team: int,
	is_aerial: bool = false
) -> float:
	## Computes [0.0..1.5] interception danger along pass segment from_pos -> to_pos.
	var seg_a := Vector2(from_pos.x, from_pos.z)
	var seg_b := Vector2(to_pos.x, to_pos.z)
	var seg_len: float = seg_a.distance_to(seg_b)
	if seg_len < 0.5:
		return 0.0

	var risk: float = 0.0
	for p_v in all_players:
		if not is_instance_valid(p_v):
			continue
		var p: Node3D = p_v as Node3D
		if int(p.get("team_id")) == passer_team or bool(p.get("red_card")):
			continue
		var opp2 := Vector2(p.global_position.x, p.global_position.z)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(opp2, seg_a, seg_b)
		var along_t: float = seg_a.distance_to(closest) / seg_len
		# Ignore opponents right behind passer
		if along_t < 0.08:
			continue
		var perp_d: float = opp2.distance_to(closest)
		var corridor: float = 2.1 if is_aerial else 3.2
		if perp_d < corridor:
			var local_r: float = (1.0 - perp_d / corridor)
			if is_aerial and along_t > 0.22 and along_t < 0.78:
				local_r *= 0.35 # Lob clears mid-flight defenders
			risk += local_r
	return clampf(risk, 0.0, 1.5)


static func evaluate_offball_call(
	caller: Node3D,
	carrier: Node3D,
	call_type: int,
	all_players: Array,
	attack_dir: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Autonomous AI risk-reward evaluator for user's off-ball commands.
	if not is_instance_valid(caller) or not is_instance_valid(carrier):
		return {"accepted": false, "reason_th": "ไม่มีเพื่อนถือบอล", "score": -1.0, "lead_pos": Vector3.ZERO, "loft": 1.0}

	var mind: PlayerMindProfile = carrier.get("mind") as PlayerMindProfile
	var pass_stat: float = float(carrier.get("stat_pass"))
	var shoot_stat: float = float(carrier.get("stat_shoot"))
	var stamina: float = float(carrier.get("current_stamina"))
	var pass_will: float = float(carrier.get("pass_willingness"))
	var team_id: int = int(carrier.get("team_id"))
	var goal_pos := Vector3(attack_dir * MatchConfig.PITCH_HALF_X, 0.0, 0.0)

	# 1. Special Case: CALL_SHOOT ("สั่งเพื่อนยิง!")
	if call_type == CallType.CALL_SHOOT:
		var dist_g: float = carrier.global_position.distance_to(goal_pos)
		if dist_g > 32.0:
			return {"accepted": false, "reason_th": "ไกลเกิน! ยิงไม่ถึง", "score": -0.6, "lead_pos": goal_pos, "loft": 3.5}
		var shot_lane_risk: float = compute_lane_interception_risk(carrier.global_position, goal_pos, all_players, team_id, false)
		var angle_dot: float = (goal_pos - carrier.global_position).normalized().dot(Vector3(attack_dir, 0.0, 0.0))
		var true_s: float = (1.0 - clampf((dist_g - 12.0) / 22.0, 0.0, 1.0)) * 0.85 + angle_dot * 0.35 - shot_lane_risk * 0.55
		if mind != null:
			true_s += (mind.selfishness - 0.4) * 0.25 + (mind.risk_appetite - 0.5) * 0.18
			true_s = mind.perceive_score(true_s, shoot_stat, stamina, rng)
		if true_s < 0.38:
			var r_txt: String = "โดนบังทางยิง!" if shot_lane_risk > 0.65 else "มุมไม่เปิด! ขอรอก่อน"
			return {"accepted": false, "reason_th": r_txt, "score": true_s, "lead_pos": goal_pos, "loft": 3.5}
		return {"accepted": true, "reason_th": "จัดไป! ซัดเลย!", "score": true_s, "lead_pos": goal_pos, "loft": 3.8}

	# 2. Pass Calls (GROUND_PASS / THROUGH_BALL / LOB_CROSS)
	# Hard Social Trust Gate: very low Trust refuses!
	if pass_will < 0.22:
		return {"accepted": false, "reason_th": "ไม่ส่งให้หรอก!", "score": -0.9, "lead_pos": caller.global_position, "loft": 1.0}

	var dist: float = carrier.global_position.distance_to(caller.global_position)
	var scan_r: float = mind.get_scan_radius(pass_stat, stamina) if mind != null else 30.0
	if dist > scan_r * 1.15:
		return {"accepted": false, "reason_th": "ไกลเกิน! มองไม่เห็น", "score": -0.7, "lead_pos": caller.global_position, "loft": 1.0}

	# Compute intended target point (through-ball leads ahead into space)
	var caller_vel: Vector3 = caller.get("velocity") if caller.get("velocity") != null else Vector3.ZERO
	var lead_pos: Vector3 = caller.global_position
	var is_aerial: bool = (call_type == CallType.LOB_CROSS)
	var loft: float = 1.1
	if call_type == CallType.THROUGH_BALL:
		var run_dir: Vector3 = caller_vel if caller_vel.length() > 1.2 else Vector3(attack_dir, 0.0, 0.0)
		lead_pos = caller.global_position + run_dir.normalized() * clampf(dist * 0.32 + 3.5, 4.0, 11.0)
		lead_pos.x = clampf(lead_pos.x, -MatchConfig.PITCH_HALF_X + 2.5, MatchConfig.PITCH_HALF_X - 2.5)
		lead_pos.z = clampf(lead_pos.z, -MatchConfig.PITCH_HALF_Z + 2.0, MatchConfig.PITCH_HALF_Z - 2.0)
		loft = 1.35
	elif call_type == CallType.LOB_CROSS:
		lead_pos = caller.global_position + caller_vel * 0.45
		loft = clampf(4.8 + dist * 0.14, 5.2, 9.2)
	else:
		lead_pos = caller.global_position + caller_vel * 0.22
		loft = 1.05

	# Offside check (high vision/passing spots offside reliably; low vision might still misjudge!)
	var offside_now: bool = is_player_offside(caller, carrier, all_players, attack_dir)
	if offside_now:
		var spot_prob: float = clampf(0.45 + (PlayerMindProfile.effective_stat(pass_stat, stamina) / 100.0) * 0.50, 0.45, 0.97)
		if rng.randf() < spot_prob:
			return {"accepted": false, "reason_th": "ล้ำหน้า! ขยับมาก่อน", "score": -0.8, "lead_pos": lead_pos, "loft": loft}

	# Lane blockage & marker check
	var lane_risk: float = compute_lane_interception_risk(carrier.global_position, lead_pos, all_players, team_id, is_aerial)
	var nearest_marker: float = 99.0
	for p_v in all_players:
		if not is_instance_valid(p_v):
			continue
		var op: Node3D = p_v as Node3D
		if int(op.get("team_id")) != team_id and not bool(op.get("red_card")):
			var md: float = op.global_position.distance_to(lead_pos)
			if md < nearest_marker:
				nearest_marker = md

	# Carrier's own shot temptation (if carrier is in prime shooting range & selfish, may refuse!)
	var carrier_goal_d: float = carrier.global_position.distance_to(goal_pos)
	var caller_goal_d: float = lead_pos.distance_to(goal_pos)
	var own_shot_val: float = 0.0
	if carrier_goal_d < 19.0:
		var self_trait: float = mind.selfishness if mind != null else 0.35
		own_shot_val = (1.0 - carrier_goal_d / 19.0) * (0.45 + self_trait * 0.75)

	# Net pass utility score
	var progress_gain: float = clampf((carrier_goal_d - caller_goal_d) / 28.0, -0.35, 0.55)
	var space_bonus: float = clampf((nearest_marker - 2.2) / 7.5, -0.35, 0.42)
	var trust_mod: float = (pass_will - 0.55) * 0.65
	var risk_bonus: float = ((mind.risk_appetite - 0.5) * 0.25) if mind != null else 0.0
	var dist_pen: float = clampf((dist - scan_r * 0.78) / 18.0, 0.0, 0.45)

	var true_utility: float = 0.48 + progress_gain + space_bonus + trust_mod + risk_bonus - lane_risk * 0.72 - own_shot_val - dist_pen
	var perceived: float = mind.perceive_score(true_utility, pass_stat, stamina, rng) if mind != null else true_utility

	if perceived < 0.26:
		var reason: String = "ทางนั้นตัน!"
		if own_shot_val >= 0.55:
			reason = "ขอยิงเอง!"
		elif nearest_marker < 2.1:
			reason = "โดนประกบแน่น!"
		elif lane_risk > 0.60:
			reason = "โดนดักทางจ่าย!"
		elif pass_will < 0.42:
			reason = "ยังไม่ไว้ใจ!"
		return {"accepted": false, "reason_th": reason, "score": perceived, "lead_pos": lead_pos, "loft": loft}

	var ok_msg: String = "แทงให้แล้ว!" if call_type == CallType.THROUGH_BALL else ("โยนให้แล้ว!" if call_type == CallType.LOB_CROSS else "จัดไปเพื่อน!")
	return {"accepted": true, "reason_th": ok_msg, "score": perceived, "lead_pos": lead_pos, "loft": loft}


static func evaluate_gk_rush(
	gk: Node3D,
	ball_pos: Vector3,
	attacker: Node3D,
	all_players: Array,
	goal_x: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Autonomous Goalkeeper Rush Evaluator:
	## Compares GK arrival time vs attacker arrival time, checks goal-side defender cover,
	## distance from goal line, GK sweeper_tendency & stat-coupled judgment.
	## Refuses when rushing creates more risk than holding the goal angle!
	if not is_instance_valid(gk):
		return {"accepted": false, "reason_th": "ไม่มีโกล์", "score": -1.0, "intercept_pos": ball_pos}

	var gk_team: int = int(gk.get("team_id"))
	var dist_from_goal: float = absf(ball_pos.x - goal_x)
	if dist_from_goal > 24.0:
		return {"accepted": false, "reason_th": "ไกลเกิน! ไม่คุ้มออก", "score": -0.85, "intercept_pos": ball_pos}

	var mind: PlayerMindProfile = gk.get("mind") as PlayerMindProfile
	var gk_stat: float = float(gk.get("stat_gk_reflex"))
	if gk_stat < 10.0:
		gk_stat = float(gk.get("stat_pace"))
	var stamina: float = float(gk.get("current_stamina"))
	var gk_spd: float = maxf(5.5, 4.8 + (float(gk.get("stat_pace")) / 100.0) * 2.8)
	var d_gk: float = gk.global_position.distance_to(ball_pos)
	var t_gk: float = d_gk / gk_spd

	# Attacker arrival time & threat
	var t_att: float = 9.0
	var att_pos: Vector3 = ball_pos
	if is_instance_valid(attacker):
		att_pos = attacker.global_position
		var att_spd: float = maxf(6.0, 4.8 + (float(attacker.get("stat_pace")) / 100.0) * 3.1)
		t_att = att_pos.distance_to(ball_pos) / att_spd

	# Count teammate defenders already providing goal-side cover near attacker
	var cover_count: int = 0
	for p_v in all_players:
		if not is_instance_valid(p_v):
			continue
		var p: Node3D = p_v as Node3D
		if p == gk or int(p.get("team_id")) != gk_team or bool(p.get("red_card")):
			continue
		var d_to_att: float = p.global_position.distance_to(att_pos)
		var is_goal_side: bool = absf(p.global_position.x - goal_x) <= absf(att_pos.x - goal_x) + 1.5
		if d_to_att < 4.8 and is_goal_side:
			cover_count += 1

	# Time advantage: positive means GK arrives first or simultaneously to smother!
	var time_margin: float = t_att - t_gk
	var sweeper_bias: float = ((mind.sweeper_tendency - 0.5) * 0.45) if mind != null else 0.0
	var box_bonus: float = 0.35 if dist_from_goal <= MatchConfig.PEN_BOX_DEPTH else -0.30
	var cover_pen: float = float(cover_count) * 0.48
	var dist_pen: float = clampf((dist_from_goal - 12.0) / 14.0, 0.0, 0.65)

	var true_score: float = time_margin * 0.72 + box_bonus + sweeper_bias - cover_pen - dist_pen
	var perceived: float = mind.perceive_score(true_score, gk_stat, stamina, rng) if mind != null else true_score

	if perceived < 0.10:
		var reason: String = "ไม่คุ้ม! รอปิดมุม"
		if cover_count >= 1:
			reason = "กองหลังคุมอยู่! รอหน้าเส้น"
		elif time_margin < -0.35:
			reason = "วิ่งไม่ทัน! เสี่ยงโดนชิป"
		return {"accepted": false, "reason_th": reason, "score": perceived, "intercept_pos": ball_pos}

	return {"accepted": true, "reason_th": "โกล์ออกมาตัด!", "score": perceived, "intercept_pos": ball_pos}


class SecondManPressController extends RefCounted:
	## Manages the "Call Nearest Teammate Press" command:
	## - Picks the nearest eligible outfield teammate to the opponent ball carrier
	## - Presses for at least min_duration (4.0s)
	## - Monitors zone_drift (distance from zone_anchor / zone_leash_radius) and numerical overload
	##   in the presser's tactical zone. If dragged out of zone or opponents overload the zone,
	##   press_intensity drops and the teammate transitions to RECOVER_ZONE to sprint back!
	var presser: Node3D = null
	var target_carrier: Node3D = null
	var elapsed: float = 0.0
	var min_duration: float = 4.0
	var max_duration: float = 6.5
	var press_intensity: float = 0.0
	var state: String = "IDLE" # "IDLE" | "PRESSING" | "TAPERING" | "RECOVER_ZONE"
	var last_reason_th: String = ""
	var _taper_notified: bool = false

	func clear() -> void:
		if is_instance_valid(presser) and presser.has_method("set_press_ring"):
			presser.call("set_press_ring", false)
		presser = null
		target_carrier = null
		elapsed = 0.0
		press_intensity = 0.0
		state = "IDLE"
		_taper_notified = false

	func request_press(
		ball_owner: Node3D,
		ball_pos: Vector3,
		all_players: Array,
		team_id: int,
		user_player: Node3D
	) -> Dictionary:
		clear()
		var ref_pos: Vector3 = ball_owner.global_position if is_instance_valid(ball_owner) else ball_pos
		var best: Node3D = null
		var best_score: float = 99999.0
		for p_v in all_players:
			if not is_instance_valid(p_v):
				continue
			var p: Node3D = p_v as Node3D
			if int(p.get("team_id")) != team_id or bool(p.get("is_goalkeeper")) or p == user_player or bool(p.get("red_card")):
				continue
			var d: float = p.global_position.distance_to(ref_pos)
			# Slight preference for players whose own zone is near the ball
			var z_anchor: Vector3 = p.get("zone_anchor") if p.get("zone_anchor") != null else p.global_position
			var zone_d: float = z_anchor.distance_to(ref_pos)
			var score: float = d + zone_d * 0.20
			if score < best_score:
				best_score = score
				best = p

		if not is_instance_valid(best):
			return {"ok": false, "presser": null, "reason_th": "ไม่มีเพื่อนว่างเข้าเพรส"}

		presser = best
		target_carrier = ball_owner
		elapsed = 0.0
		press_intensity = 1.0
		state = "PRESSING"
		last_reason_th = "เข้าบีบ 4 วิ!"
		_taper_notified = false
		if presser.has_method("set_press_ring"):
			presser.call("set_press_ring", true)
		return {"ok": true, "presser": presser, "reason_th": last_reason_th}

	func update(dt: float, ball_owner: Node3D, ball_pos: Vector3, all_players: Array, team_id: int) -> Dictionary:
		if state == "IDLE" or not is_instance_valid(presser) or bool(presser.get("red_card")):
			clear()
			return {"state": "IDLE", "intensity": 0.0, "reason_th": ""}

		# If our team regained possession, stop pressing immediately
		if is_instance_valid(ball_owner) and int(ball_owner.get("team_id")) == team_id:
			clear()
			return {"state": "IDLE", "intensity": 0.0, "reason_th": ""}

		elapsed += dt
		target_carrier = ball_owner if is_instance_valid(ball_owner) else null
		var z_anchor: Vector3 = presser.get("zone_anchor") if presser.get("zone_anchor") != null else presser.global_position
		var leash: float = maxf(6.0, float(presser.get("zone_leash_radius")))
		var zone_drift: float = presser.global_position.distance_to(z_anchor) / leash

		# Compute numerical overload in presser's tactical zone (18m radius around zone_anchor).
		# Count presser as 1 defender so a fair 1v1 inside the zone is overload=0,
		# while 2v1 (extra attacker entering presser's zone) is overload=1 and 3v1 is severe overload=2!
		var opp_in_zone: int = 0
		var ally_in_zone: int = 1
		for p_v in all_players:
			if not is_instance_valid(p_v):
				continue
			var p: Node3D = p_v as Node3D
			if p == presser or bool(p.get("is_goalkeeper")) or bool(p.get("red_card")):
				continue
			if p.global_position.distance_to(z_anchor) <= 18.0:
				if int(p.get("team_id")) == team_id:
					ally_in_zone += 1
				else:
					opp_in_zone += 1
		var overload: int = opp_in_zone - ally_in_zone

		# Stat-coupled awareness: disciplined / high-defending players spot drift & overloads cleanly
		var mind: PlayerMindProfile = presser.get("mind") as PlayerMindProfile
		var def_s: float = float(presser.get("stat_defend"))
		var stam: float = float(presser.get("current_stamina"))
		var awareness: float = mind.get_zone_overload_awareness(def_s, stam) if mind != null else 0.70

		# Handle RECOVER_ZONE state
		if state == "RECOVER_ZONE":
			press_intensity = 0.0
			if presser.global_position.distance_to(z_anchor) < 3.2 or elapsed >= max_duration + 3.0:
				clear()
				return {"state": "IDLE", "intensity": 0.0, "reason_th": ""}
			return {"state": "RECOVER_ZONE", "intensity": 0.0, "reason_th": last_reason_th, "zone_drift": zone_drift, "overload": overload}

		# Severe overload (>= 2 extra attackers) OR far outside zone -> taper sharply or recover!
		var out_of_zone: bool = zone_drift > 1.0
		var overloaded: bool = overload >= 1
		var severe_overload: bool = overload >= 2

		if severe_overload and awareness >= 0.45 and elapsed >= 1.2:
			press_intensity = 0.15
			state = "RECOVER_ZONE"
			last_reason_th = "คู่แข่งโถมหนัก! ถอยคุมโซน"
			if not _taper_notified and presser.has_method("show_bubble"):
				_taper_notified = true
				presser.call("show_bubble", last_reason_th, Color(1.0, 0.72, 0.35), 1.5)
			return {"state": state, "intensity": press_intensity, "reason_th": last_reason_th, "zone_drift": zone_drift, "overload": overload}

		if out_of_zone or overloaded:
			var drift_pen: float = maxf(0.0, zone_drift - 1.0) * 0.95
			var ov_pen: float = float(maxi(0, overload)) * 0.38
			var reduction: float = (drift_pen + ov_pen) * awareness
			press_intensity = clampf(1.0 - reduction, 0.22, 0.78)
			state = "TAPERING"
			last_reason_th = "คู่แข่งโถม! ถอยกั๊กก่อน" if overloaded else "หลุดโซน! ไล่น้อยลง"
			if not _taper_notified and presser.has_method("show_bubble"):
				_taper_notified = true
				presser.call("show_bubble", last_reason_th, Color(1.0, 0.82, 0.42), 1.4)
			# After minimum 4.0s press window, recover cleanly to tactical anchor!
			if elapsed >= min_duration:
				state = "RECOVER_ZONE"
				press_intensity = 0.0
				last_reason_th = "กลับตำแหน่งโซน!"
		else:
			press_intensity = 1.0
			state = "PRESSING"
			if elapsed >= max_duration:
				state = "RECOVER_ZONE"
				press_intensity = 0.0
				last_reason_th = "หมดช่วงเพรส กลับโซน"

		var target_p: Vector3 = target_carrier.global_position if is_instance_valid(target_carrier) else ball_pos
		return {
			"state": state,
			"intensity": press_intensity,
			"reason_th": last_reason_th,
			"zone_drift": zone_drift,
			"overload": overload,
			"target_pos": target_p,
		}
