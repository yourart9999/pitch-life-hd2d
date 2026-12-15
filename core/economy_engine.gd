class_name EconomyEngine
extends RefCounted
## Personal finances (Player-only rent, water, electricity, kit upkeep, outages) AND
## Club finances (Board/Coach mode: 3 ticket tiers, 3 sponsor deals, 4 facilities,
## debt/transfer embargo, cashflow forecast, and interactive contract negotiation).

const DEBT_EMBARGO_CASH_THRESHOLD: int = -5000
const DEBT_INTEREST_RATE: float = 0.02
const MAX_FACILITY_LEVEL: int = 6
const FACILITY_KEYS: Array[String] = ["stadium", "training", "youth", "medical"]


static func compute_weekly_personal_bills(city: Dictionary, housing_index: int, role: String = "player") -> Dictionary:
	if role != "player":
		return {
			"rent": 0,
			"electric": 0,
			"water": 0,
			"kit": 0,
			"total": 0,
			"housing_name": "",
			"applies": false,
		}
	var h_idx: int = clampi(housing_index, 0, WorldData.HOUSING_TIERS.size() - 1)
	var tier: Dictionary = WorldData.HOUSING_TIERS[h_idx]
	var rent: int = int(round(float(city["rent_base"]) * float(tier["rent_mult"])))
	var util: int = int(city["utility_base"])
	var electric: int = int(round(float(util) * 0.62))
	var water: int = int(round(float(util) * 0.38))
	var kit_upkeep: int = 85
	return {
		"rent": rent,
		"electric": electric,
		"water": water,
		"kit": kit_upkeep,
		"total": rent + electric + water + kit_upkeep,
		"housing_name": tier["name"],
		"applies": true,
	}


static func _get_club_facility_level(club: Dictionary, facility_key: String, default_lv: int = 1) -> int:
	var fac_meta: Dictionary = WorldData.get_facility_by_id(facility_key)
	var max_lv: int = int(fac_meta.get("max_level", MAX_FACILITY_LEVEL))
	var flat_field: String = str(fac_meta.get("club_field", facility_key + "_level"))
	if club.has(flat_field):
		return clampi(int(club.get(flat_field, default_lv)), 1, max_lv)
	var facs: Dictionary = club.get("facilities", {})
	if facs.has(facility_key):
		return clampi(int(facs.get(facility_key, default_lv)), 1, max_lv)
	return clampi(default_lv, 1, max_lv)


static func is_under_transfer_embargo(club: Dictionary) -> bool:
	return int(club.get("club_cash", 0)) <= DEBT_EMBARGO_CASH_THRESHOLD or bool(club.get("transfer_embargo", false))


static func compute_weekly_club_finances(
	club: Dictionary,
	home_match: bool,
	win_streak: int,
	last_match_outcome: String = "",
	club_rank: int = 10
) -> Dictionary:
	var div_num: int = clampi(int(club.get("division", 6)), 1, WorldData.DIVISION_COUNT)
	var stadium_lv: int = _get_club_facility_level(club, "stadium", 1)
	var training_lv: int = _get_club_facility_level(club, "training", 1)
	var youth_lv: int = _get_club_facility_level(club, "youth", 1)
	var medical_lv: int = _get_club_facility_level(club, "medical", 1)
	var loyalty: int = int(club.get("fan_loyalty", 50))

	# Ticket tier pricing ("low" | "standard" | "premium" or 0|1|2)
	var tier: Dictionary = WorldData.get_ticket_tier_by_id(club.get("ticket_tier", "standard"))
	if tier.is_empty():
		tier = WorldData.get_ticket_tier_by_id("standard")

	var ticket_income: int = 0
	var ticket_fan_delta: int = 0
	if home_match:
		var base_ticket: float = float(800 + stadium_lv * 650) * (0.6 + float(loyalty) / 100.0) * (1.0 + float(win_streak) * 0.08)
		base_ticket *= (1.6 - float(div_num - 1) * 0.18)
		ticket_income = int(round(base_ticket * float(tier.get("revenue_mult", 1.0))))
		ticket_fan_delta = int(tier.get("fan_loyalty_delta", 0))

	# Sponsor deal (3 catalog tiers from WorldData)
	var deal_id: String = str(club.get("sponsor_deal_id", "local_steady"))
	var deal: Dictionary = WorldData.get_sponsor_deal_by_id(deal_id, true)
	var base_div_sponsor: float = 8500.0 / pow(1.75, float(div_num - 1))
	var sponsor_base: int = int(round(base_div_sponsor * float(deal.get("base_mult", 1.0)))) + stadium_lv * 400
	var sponsor_bonus: int = 0
	var sponsor_penalty: int = 0

	if last_match_outcome == "win":
		sponsor_bonus += int(round(base_div_sponsor * float(deal.get("win_bonus_pct", 0.0))))
	elif last_match_outcome == "loss":
		sponsor_penalty += int(round(base_div_sponsor * float(deal.get("loss_penalty_pct", 0.0))))

	if club_rank > 0 and club_rank <= int(deal.get("bonus_max_rank", 0)):
		sponsor_bonus += int(round(base_div_sponsor * float(deal.get("bonus_weekly_pct", 0.0))))
	elif club_rank > 0 and club_rank >= int(deal.get("penalty_min_rank", 99)):
		sponsor_penalty += int(round(base_div_sponsor * float(deal.get("penalty_weekly_pct", 0.0))))

	var sponsor_income: int = maxi(0, sponsor_base + sponsor_bonus - sponsor_penalty)

	# Club expenses (Lv.1 extra facilities cost 0 extra upkeep to preserve Div 6 solvency)
	var wage_cost: int = int(club.get("weekly_wage_bill", 1800))
	var stadium_upkeep: int = 250 + stadium_lv * 260
	var facility_upkeep: int = (training_lv - 1) * 140 + (youth_lv - 1) * 120 + (medical_lv - 1) * 110
	var debt_interest: int = int(round(float(club.get("debt", 0)) * DEBT_INTEREST_RATE))

	var total_in: int = ticket_income + sponsor_income
	var total_out: int = wage_cost + stadium_upkeep + facility_upkeep + debt_interest
	var net: int = total_in - total_out
	var projected_cash: int = int(club.get("club_cash", 0)) + net
	var embargo_triggered: bool = projected_cash <= DEBT_EMBARGO_CASH_THRESHOLD

	return {
		"ticket_income": ticket_income,
		"sponsor_income": sponsor_income,
		"sponsor_bonus": sponsor_bonus,
		"sponsor_penalty": sponsor_penalty,
		"wage_cost": wage_cost,
		"stadium_upkeep": stadium_upkeep,
		"facility_upkeep": facility_upkeep,
		"debt_interest": debt_interest,
		"total_in": total_in,
		"total_out": total_out,
		"net": net,
		"ticket_fan_delta": ticket_fan_delta,
		"ticket_tier_id": str(tier.get("id", "standard")),
		"sponsor_deal_id": str(deal.get("id", "local_steady")),
		"embargo_triggered": embargo_triggered,
		"embargo_threshold": DEBT_EMBARGO_CASH_THRESHOLD,
	}


static func build_cashflow_forecast(club: Dictionary, weeks: int = 4, club_rank: int = 10) -> Array[Dictionary]:
	## Multi-week club cashflow projection for executive financial planning.
	var rows: Array[Dictionary] = []
	var projected_cash: int = int(club.get("club_cash", 0))
	for w in range(1, weeks + 1):
		var is_home: bool = (w % 2 == 1)
		var f: Dictionary = compute_weekly_club_finances(club, is_home, 0, "", club_rank)
		projected_cash += int(f["net"])
		rows.append({
			"week_offset": w,
			"is_home": is_home,
			"income": int(f["total_in"]),
			"expense": int(f["total_out"]),
			"net": int(f["net"]),
			"ending_cash": projected_cash,
			"embargo_risk": projected_cash <= DEBT_EMBARGO_CASH_THRESHOLD,
		})
	return rows


static func preview_contract_offer(
	npc: Dictionary,
	offered_wage: int,
	years: int,
	goal_bonus: int = 0,
	release_clause: int = 0,
	sell_on_pct: int = 0
) -> Dictionary:
	## Pure non-mutating contract offer evaluator for interactive Board contract UI.
	var current_wage: int = int(npc.get("wage", 300))
	var traits: Array = npc.get("traits", [])
	var bond: int = SocialEngine.get_overall_bond(npc)
	var clamped_years: int = clampi(years, 1, 5)

	var demand_mult: float = 1.12
	if traits.has("หน้าเงิน"):
		demand_mult += 0.22
	if traits.has("ภักดี") and bond >= 25:
		demand_mult -= 0.14
	if bond < 0:
		demand_mult += 0.25
	if bool(npc.get("want_leave", false)):
		demand_mult += 0.15
	if clamped_years >= 4:
		demand_mult += 0.05
	elif clamped_years <= 1:
		demand_mult -= 0.04

	var target_wage: int = maxi(150, int(round(float(current_wage) * demand_mult)))
	var clause_value: int = int(round(float(goal_bonus) * 0.6))
	if release_clause > 0 and release_clause <= int(npc.get("value", 5000)) * 2:
		clause_value += int(current_wage * 0.08)
	if sell_on_pct >= 10:
		clause_value += int(current_wage * 0.06)

	var effective_offer: int = offered_wage + clause_value
	var acceptance_pct: int = clampi(int(round(float(effective_offer) / maxf(1.0, float(target_wage)) * 100.0)), 0, 100)
	return {
		"will_accept": effective_offer >= target_wage,
		"acceptance_pct": acceptance_pct,
		"current_wage": current_wage,
		"offered_wage": offered_wage,
		"target_wage": target_wage,
		"effective_offer": effective_offer,
		"wage_delta": offered_wage - current_wage,
		"years": clamped_years,
	}


static func negotiate_contract(
	npc: Dictionary,
	offered_wage: int,
	years: int,
	goal_bonus: int = 0,
	release_clause: int = 0,
	sell_on_pct: int = 0
) -> Dictionary:
	## Board Mode contract negotiation! Supports base offer and advanced clauses
	## (goal_bonus, release_clause, sell_on_pct) and returns exact wage_delta for club bill sync.
	var preview: Dictionary = preview_contract_offer(npc, offered_wage, years, goal_bonus, release_clause, sell_on_pct)
	var current_wage: int = int(preview["current_wage"])
	var target_wage: int = int(preview["target_wage"])
	var clamped_years: int = int(preview["years"])

	if bool(preview["will_accept"]):
		npc["wage"] = offered_wage
		npc["contract_years"] = clamped_years
		npc["want_leave"] = false
		npc["want_leave_weeks"] = 0
		npc["trust"] = clampi(int(npc.get("trust", 0)) + 10, -100, 100)
		npc["respect"] = clampi(int(npc.get("respect", 0)) + 8, -100, 100)
		return {
			"accepted": true,
			"old_wage": current_wage,
			"new_wage": offered_wage,
			"wage_delta": offered_wage - current_wage,
			"target_wage": target_wage,
			"acceptance_pct": 100,
			"years": clamped_years,
			"message": "%s ตกลงเซ็นสัญญาใหม่ %d ปี ค่าเหนื่อย %d/สัปดาห์!" % [npc["name"], clamped_years, offered_wage],
		}

	npc["trust"] = clampi(int(npc.get("trust", 0)) - 8, -100, 100)
	return {
		"accepted": false,
		"old_wage": current_wage,
		"new_wage": current_wage,
		"wage_delta": 0,
		"target_wage": target_wage,
		"acceptance_pct": int(preview["acceptance_pct"]),
		"years": int(npc.get("contract_years", 1)),
		"message": "%s ปฏิเสธข้อเสนอ! ต้องการอย่างน้อย ~%d/สัปดาห์ (หรือใส่โบนัสสัญญาเพิ่ม)" % [npc["name"], target_wage],
	}
