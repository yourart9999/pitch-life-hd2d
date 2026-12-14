class_name EconomyEngine
extends RefCounted
## Personal finances (rent, water, electricity, kit upkeep, outages) AND
## Club finances (Board/Coach mode: tickets, sponsors, wages, contract negotiation,
## PC Extended cashflow forecast & advanced contract clauses).


static func compute_weekly_personal_bills(city: Dictionary, housing_index: int) -> Dictionary:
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
	}


static func compute_weekly_club_finances(club: Dictionary, home_match: bool, win_streak: int) -> Dictionary:
	var div_num: int = int(club.get("division", 6))
	var stadium_lv: int = int(club.get("stadium_level", 1))
	var loyalty: int = int(club.get("fan_loyalty", 50))

	var ticket_income: int = 0
	if home_match:
		ticket_income = int((800 + stadium_lv * 650) * (0.6 + float(loyalty) / 100.0) * (1.0 + float(win_streak) * 0.08))
		ticket_income = int(float(ticket_income) * (1.6 - float(div_num - 1) * 0.18))

	var sponsor_income: int = int(round(8500.0 / pow(1.75, float(div_num - 1)))) + stadium_lv * 400
	var wage_cost: int = int(club.get("weekly_wage_bill", 1800))
	var stadium_upkeep: int = 250 + stadium_lv * 260
	var debt_interest: int = int(round(float(club.get("debt", 0)) * 0.02))

	var total_in: int = ticket_income + sponsor_income
	var total_out: int = wage_cost + stadium_upkeep + debt_interest
	var net: int = total_in - total_out

	return {
		"ticket_income": ticket_income,
		"sponsor_income": sponsor_income,
		"wage_cost": wage_cost,
		"stadium_upkeep": stadium_upkeep,
		"debt_interest": debt_interest,
		"total_in": total_in,
		"total_out": total_out,
		"net": net,
	}


static func build_cashflow_forecast(club: Dictionary, weeks: int = 4) -> Array[Dictionary]:
	## PC Extended feature (FM-style 4-week club cashflow projection)
	var rows: Array[Dictionary] = []
	var projected_cash: int = int(club.get("club_cash", 0))
	for w in range(1, weeks + 1):
		var is_home: bool = (w % 2 == 1)
		var f: Dictionary = compute_weekly_club_finances(club, is_home, 0)
		projected_cash += int(f["net"])
		rows.append({
			"week_offset": w,
			"is_home": is_home,
			"income": int(f["total_in"]),
			"expense": int(f["total_out"]),
			"net": int(f["net"]),
			"ending_cash": projected_cash,
		})
	return rows


static func negotiate_contract(
	npc: Dictionary,
	offered_wage: int,
	years: int,
	goal_bonus: int = 0,
	release_clause: int = 0,
	sell_on_pct: int = 0
) -> Dictionary:
	## Board Mode contract negotiation! Supports streamlined Mobile offer AND
	## PC Extended clauses (goal_bonus, release_clause, sell_on_pct).
	var current_wage: int = int(npc.get("wage", 300))
	var traits: Array = npc.get("traits", [])
	var bond: int = SocialEngine.get_overall_bond(npc)

	var demand_mult: float = 1.12
	if traits.has("หน้าเงิน"):
		demand_mult += 0.22
	if traits.has("ภักดี") and bond >= 25:
		demand_mult -= 0.14
	if bond < 0:
		demand_mult += 0.25

	var target_wage: int = int(round(float(current_wage) * demand_mult))
	# PC Extended clauses sweeten the deal!
	var clause_value: int = int(round(float(goal_bonus) * 0.6))
	if release_clause > 0 and release_clause <= int(npc.get("value", 5000)) * 2:
		clause_value += int(current_wage * 0.08)
	if sell_on_pct >= 10:
		clause_value += int(current_wage * 0.06)

	var effective_offer: int = offered_wage + clause_value

	if effective_offer >= target_wage:
		npc["wage"] = offered_wage
		npc["contract_years"] = clampi(years, 1, 5)
		npc["want_leave"] = false
		npc["trust"] = clampi(int(npc["trust"]) + 10, -100, 100)
		npc["respect"] = clampi(int(npc["respect"]) + 8, -100, 100)
		return {
			"accepted": true,
			"target_wage": target_wage,
			"message": "%s ตกลงเซ็นสัญญาใหม่ %d ปี ค่าเหนื่อย %d/สัปดาห์!" % [npc["name"], years, offered_wage],
		}

	npc["trust"] = clampi(int(npc["trust"]) - 8, -100, 100)
	return {
		"accepted": false,
		"target_wage": target_wage,
		"message": "%s ปฏิเสธข้อเสนอ! ต้องการอย่างน้อย ~%d/สัปดาห์ (หรือใส่โบนัสสัญญาเพิ่ม)" % [npc["name"], target_wage],
	}
