class_name PlayerMindProfile
extends RefCounted
## Individualized, Stat-Coupled Football AI Cognitive Profile & Live Adaptation Tracker.
## Every player on the 11v11 pitch receives:
## - A tactical Archetype (12 authentic roles)
## - 7 Cognitive Traits (vision, selfishness, risk_appetite, aggression, composure, work_rate, tactical_discipline)
## - A unique per-match mindset roll so the same player varies realistically from match to match
## - Stat-Driven Brain & Execution Coupling: lower attribute in any domain degrades BOTH
##   decision perception (noise, scan radius, softmax temperature) AND physical execution
##   (pass/shot scatter, heavy first touch, mistimed tackles/fouls, GK reaction delay).

const ARCHETYPE_TRAITS: Dictionary = {
	"sweeper_keeper": {
		"label_th": "โกล์สวีปเปอร์", "vision": 0.72, "selfishness": 0.15, "risk_appetite": 0.70,
		"aggression": 0.62, "composure": 0.75, "work_rate": 0.68, "tactical_discipline": 0.74, "sweeper": 0.85,
	},
	"shot_stopper": {
		"label_th": "โกล์จอมเซฟ", "vision": 0.56, "selfishness": 0.12, "risk_appetite": 0.28,
		"aggression": 0.35, "composure": 0.80, "work_rate": 0.58, "tactical_discipline": 0.86, "sweeper": 0.32,
	},
	"ball_playing_cb": {
		"label_th": "เซ็นเตอร์ออกบอล", "vision": 0.76, "selfishness": 0.18, "risk_appetite": 0.58,
		"aggression": 0.54, "composure": 0.78, "work_rate": 0.68, "tactical_discipline": 0.82, "sweeper": 0.0,
	},
	"stopper_cb": {
		"label_th": "เซ็นเตอร์ชนดุดัน", "vision": 0.48, "selfishness": 0.14, "risk_appetite": 0.26,
		"aggression": 0.82, "composure": 0.60, "work_rate": 0.72, "tactical_discipline": 0.85, "sweeper": 0.0,
	},
	"wing_back": {
		"label_th": "วิงแบ็คจอมเติม", "vision": 0.65, "selfishness": 0.32, "risk_appetite": 0.66,
		"aggression": 0.60, "composure": 0.62, "work_rate": 0.88, "tactical_discipline": 0.66, "sweeper": 0.0,
	},
	"destroyer_dm": {
		"label_th": "กลางรับตัดเกม", "vision": 0.58, "selfishness": 0.16, "risk_appetite": 0.34,
		"aggression": 0.84, "composure": 0.68, "work_rate": 0.86, "tactical_discipline": 0.88, "sweeper": 0.0,
	},
	"deep_playmaker": {
		"label_th": "จอมทัพคุมจังหวะ", "vision": 0.90, "selfishness": 0.20, "risk_appetite": 0.74,
		"aggression": 0.40, "composure": 0.86, "work_rate": 0.66, "tactical_discipline": 0.78, "sweeper": 0.0,
	},
	"box_to_box": {
		"label_th": "มิดฟิลด์ไดนาโม", "vision": 0.70, "selfishness": 0.36, "risk_appetite": 0.58,
		"aggression": 0.66, "composure": 0.70, "work_rate": 0.92, "tactical_discipline": 0.74, "sweeper": 0.0,
	},
	"inside_forward": {
		"label_th": "ปีกตัดเข้าใน", "vision": 0.64, "selfishness": 0.72, "risk_appetite": 0.76,
		"aggression": 0.52, "composure": 0.72, "work_rate": 0.74, "tactical_discipline": 0.54, "sweeper": 0.0,
	},
	"touchline_winger": {
		"label_th": "ปีกกระชากริมเส้น", "vision": 0.68, "selfishness": 0.44, "risk_appetite": 0.72,
		"aggression": 0.46, "composure": 0.64, "work_rate": 0.80, "tactical_discipline": 0.60, "sweeper": 0.0,
	},
	"target_man": {
		"label_th": "หน้าเป้าพักบอล", "vision": 0.66, "selfishness": 0.52, "risk_appetite": 0.48,
		"aggression": 0.70, "composure": 0.76, "work_rate": 0.68, "tactical_discipline": 0.64, "sweeper": 0.0,
	},
	"poacher": {
		"label_th": "เพชฌฆาตจบสกอร์", "vision": 0.56, "selfishness": 0.78, "risk_appetite": 0.68,
		"aggression": 0.56, "composure": 0.82, "work_rate": 0.64, "tactical_discipline": 0.52, "sweeper": 0.0,
	},
}

const MINDSET_MODS: Dictionary = {
	"sharp": {"label_th": "เฉียบคม", "vision": 0.08, "risk_appetite": 0.06, "composure": 0.08, "aggression": 0.02},
	"calm": {"label_th": "สุขุม", "vision": 0.04, "risk_appetite": -0.06, "composure": 0.12, "aggression": -0.08},
	"cautious": {"label_th": "รัดกุม", "vision": -0.02, "risk_appetite": -0.14, "composure": 0.04, "aggression": -0.12},
	"fiery": {"label_th": "ดุดัน", "vision": -0.04, "risk_appetite": 0.12, "composure": -0.08, "aggression": 0.18},
}

var archetype: String = "box_to_box"
var archetype_label_th: String = "มิดฟิลด์ไดนาโม"
var mindset: String = "calm"
var mindset_label_th: String = "สุขุม"

# 7 Cognitive Traits [0.05..0.98]
var vision: float = 0.65
var selfishness: float = 0.35
var risk_appetite: float = 0.50
var aggression: float = 0.55
var base_aggression: float = 0.55
var composure: float = 0.65
var work_rate: float = 0.70
var tactical_discipline: float = 0.70
var sweeper_tendency: float = 0.50

# Live match psychological state
var has_yellow_card: bool = false
var confidence: float = 0.0 # [-0.25 .. +0.25] shifts from goals/tackles/mistakes
var match_seed: int = 1


static func build_for_player(
	p_archetype: String,
	stats: Dictionary,
	p_match_seed: int,
	slot_index: int
) -> PlayerMindProfile:
	var prof := PlayerMindProfile.new()
	prof.archetype = p_archetype if ARCHETYPE_TRAITS.has(p_archetype) else "box_to_box"
	prof.match_seed = p_match_seed
	var base: Dictionary = ARCHETYPE_TRAITS[prof.archetype]
	prof.archetype_label_th = str(base["label_th"])

	var rng := RandomNumberGenerator.new()
	rng.seed = int(p_match_seed * 7919 + slot_index * 104729 + prof.archetype.hash())

	# Roll per-match mindset so the same player plays slightly differently each match
	var mindsets: Array[String] = ["sharp", "calm", "cautious", "fiery"]
	prof.mindset = mindsets[rng.randi_range(0, mindsets.size() - 1)]
	var mmod: Dictionary = MINDSET_MODS[prof.mindset]
	prof.mindset_label_th = str(mmod["label_th"])

	# Couple baseline traits directly to player stats so lower-rated players think & read worse!
	var pass_s: float = float(stats.get("passing", 62.0))
	var shoot_s: float = float(stats.get("shooting", 62.0))
	var def_s: float = float(stats.get("defending", stats.get("pace", 60.0)))
	var stam_s: float = float(stats.get("stamina", 65.0))
	var ovr_shift: float = ((pass_s + shoot_s + def_s) / 3.0 - 65.0) * 0.0045

	prof.vision = clampf(float(base["vision"]) + (pass_s - 65.0) * 0.006 + float(mmod["vision"]) + rng.randf_range(-0.08, 0.08), 0.12, 0.96)
	prof.selfishness = clampf(float(base["selfishness"]) + (shoot_s - pass_s) * 0.004 + rng.randf_range(-0.10, 0.10), 0.06, 0.94)
	prof.risk_appetite = clampf(float(base["risk_appetite"]) + float(mmod["risk_appetite"]) + rng.randf_range(-0.10, 0.10), 0.08, 0.95)
	prof.aggression = clampf(float(base["aggression"]) + float(mmod["aggression"]) + rng.randf_range(-0.10, 0.10), 0.10, 0.95)
	prof.base_aggression = prof.aggression
	prof.composure = clampf(float(base["composure"]) + ovr_shift + float(mmod["composure"]) + rng.randf_range(-0.08, 0.08), 0.15, 0.96)
	prof.work_rate = clampf(float(base["work_rate"]) + (stam_s - 65.0) * 0.004 + rng.randf_range(-0.07, 0.07), 0.22, 0.96)
	prof.tactical_discipline = clampf(float(base["tactical_discipline"]) + (def_s - 65.0) * 0.005 + rng.randf_range(-0.08, 0.08), 0.15, 0.96)
	prof.sweeper_tendency = clampf(float(base.get("sweeper", 0.5)) + rng.randf_range(-0.12, 0.12), 0.12, 0.95)
	return prof


static func effective_stat(base_stat: float, stamina: float) -> float:
	## Fatigue degrades BOTH cognitive perception and physical execution once stamina drops below 55%.
	var clamped_base: float = clampf(base_stat, 20.0, 99.0)
	var stam: float = clampf(stamina, 0.0, 100.0)
	if stam >= 55.0:
		return clamped_base
	var fatigue_t: float = clampf((55.0 - stam) / 55.0, 0.0, 1.0)
	return clamped_base * (1.0 - fatigue_t * 0.32)


func perceive_score(true_score: float, domain_stat: float, stamina: float, rng: RandomNumberGenerator) -> float:
	## Stat-Coupled Cognitive Noise: low stat in this domain makes utility judgment noisier.
	var eff: float = effective_stat(domain_stat, stamina)
	var deficit: float = clampf(1.0 - (eff / 100.0), 0.0, 0.85)
	var composure_damp: float = lerpf(1.20, 0.78, composure)
	var sigma: float = (0.025 + deficit * deficit * 0.54) * composure_damp
	return true_score + rng.randfn(0.0, sigma)


func get_scan_radius(pass_stat: float, stamina: float) -> float:
	## Low passing/vision players only spot nearby teammates; playmakers see cross-field switches!
	var eff: float = effective_stat(pass_stat, stamina)
	var t: float = clampf((eff - 35.0) / 60.0, 0.0, 1.0)
	return lerpf(16.0, 44.0, clampf(t * 0.75 + vision * 0.25, 0.0, 1.0))


func get_decision_temperature(domain_stat: float, stamina: float) -> float:
	## Softmax temperature: high-stat + calm players pick optimal plays consistently;
	## low-stat or rattled players make more unpredictable/suboptimal choices.
	var eff: float = effective_stat(domain_stat, stamina)
	var skill_t: float = clampf((eff - 30.0) / 68.0, 0.0, 1.0)
	return clampf(lerpf(0.42, 0.14, skill_t) * lerpf(1.22, 0.82, composure), 0.10, 0.55)


func get_execution_error_deg(domain_stat: float, stamina: float, pressure: float = 0.0) -> float:
	## Physical execution angular scatter in degrees (for passing, shooting, crossing).
	## Stat 95 -> ~1.2 deg; Stat 40 -> ~9.2 deg; pressure amplifies scatter if composure is low.
	var eff: float = effective_stat(domain_stat, stamina)
	var deficit: float = clampf((96.0 - eff) / 56.0, 0.0, 1.25)
	var base_err: float = 1.15 + deficit * 8.05
	var press_mult: float = 1.0 + clampf(pressure, 0.0, 1.5) * lerpf(0.65, 0.16, composure)
	return base_err * press_mult


func get_power_error_ratio(domain_stat: float, stamina: float) -> float:
	## Underhit / overhit speed error fraction.
	var eff: float = effective_stat(domain_stat, stamina)
	var deficit: float = clampf((96.0 - eff) / 56.0, 0.0, 1.2)
	return 0.025 + deficit * 0.195


func get_first_touch_scatter(control_stat: float, stamina: float, incoming_speed: float) -> float:
	## Heavy first-touch bounce distance (meters) when trapping a fast pass.
	var eff: float = effective_stat(control_stat, stamina)
	var deficit: float = clampf((95.0 - eff) / 55.0, 0.0, 1.2)
	var speed_factor: float = clampf((incoming_speed - 8.0) / 18.0, 0.0, 1.4)
	return clampf(0.08 + deficit * 1.15 * maxf(0.25, speed_factor), 0.05, 2.2)


func get_tackle_foul_chance(defend_stat: float, stamina: float, from_behind: bool, is_slide: bool) -> float:
	## Probability that a mistimed tackle results in a foul. Lower defending = much clumsier tackles!
	var eff: float = effective_stat(defend_stat, stamina)
	var deficit: float = clampf((95.0 - eff) / 58.0, 0.0, 1.2)
	var p: float = 0.06 + deficit * 0.28 + aggression * 0.12
	if is_slide:
		p += 0.14
	if from_behind:
		p += 0.22
	if has_yellow_card:
		p *= 0.65
	return clampf(p, 0.03, 0.85)


func get_gk_reaction_delay(gk_stat: float, stamina: float, diff_gk_delay: float) -> float:
	## Goalkeeper reaction latency before diving (seconds). Lower GK stat = slower dive start.
	var eff: float = effective_stat(gk_stat, stamina)
	var t: float = clampf((eff - 35.0) / 60.0, 0.0, 1.0)
	return clampf(diff_gk_delay * lerpf(1.85, 0.62, t), 0.04, 0.55)


func get_zone_overload_awareness(defend_stat: float, stamina: float) -> float:
	## Higher defending + tactical discipline spots zone drift & overloads much faster [0.35..1.0].
	var eff: float = effective_stat(defend_stat, stamina)
	return clampf((eff / 100.0) * 0.55 + tactical_discipline * 0.45, 0.30, 1.0)


func on_yellow_card() -> void:
	has_yellow_card = true
	aggression = maxf(0.05, base_aggression * 0.35)


func adjust_confidence(delta_conf: float) -> void:
	confidence = clampf(confidence + delta_conf, -0.25, 0.25)


func sample_softmax_index(scores: Array[float], temperature: float, rng: RandomNumberGenerator) -> int:
	## Top-3 Softmax sampling so AI chooses smart plays with authentic human-like variety.
	if scores.is_empty():
		return -1
	if scores.size() == 1:
		return 0
	var max_s: float = scores[0]
	for s: float in scores:
		if s > max_s:
			max_s = s
	var tau: float = maxf(0.05, temperature)
	var weights: Array[float] = []
	var total_w: float = 0.0
	for s: float in scores:
		var w: float = exp(clampf((s - max_s) / tau, -20.0, 0.0))
		weights.append(w)
		total_w += w
	var roll: float = rng.randf() * total_w
	var acc: float = 0.0
	for i in range(weights.size()):
		acc += weights[i]
		if roll <= acc:
			return i
	return weights.size() - 1


class MatchAdaptation extends RefCounted:
	## Live tactical adaptation tracker: opponent AI observes user patterns during the match
	## and adjusts defensive shading / defensive line depth proportionally to team discipline.
	var user_cut_inside_count: int = 0
	var user_through_call_count: int = 0
	var flank_left_attacks: int = 0
	var flank_right_attacks: int = 0
	var high_press_breaks: int = 0

	func record_user_cut_inside() -> void:
		user_cut_inside_count += 1

	func record_through_call() -> void:
		user_through_call_count += 1

	func record_flank_attack(z_pos: float) -> void:
		if z_pos < -10.0:
			flank_left_attacks += 1
		elif z_pos > 10.0:
			flank_right_attacks += 1

	func get_defensive_line_drop(avg_team_discipline: float) -> float:
		## If user repeatedly calls through-balls, disciplined defenses drop their line deeper (up to 6.5m).
		if user_through_call_count < 2:
			return 0.0
		var raw: float = minf(6.5, float(user_through_call_count - 1) * 1.8)
		return raw * clampf(avg_team_discipline, 0.25, 1.0)

	func get_inside_shade_bias(avg_team_discipline: float) -> float:
		## Positive bias means defenders shade inside to block cut-inside shots (0.0 .. 1.0).
		if user_cut_inside_count < 2:
			return 0.0
		return clampf(float(user_cut_inside_count - 1) * 0.25 * avg_team_discipline, 0.0, 0.90)

	func get_flank_shift_z(avg_team_discipline: float) -> float:
		var diff: int = flank_right_attacks - flank_left_attacks
		if absi(diff) < 3:
			return 0.0
		return clampf(float(diff) * 0.85 * avg_team_discipline, -5.0, 5.0)
