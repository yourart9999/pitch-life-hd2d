class_name LeagueSimulator
extends RefCounted
## 2-Tier League Ecosystem Engine for 6 Divisions x 20 Teams (120 Clubs).
## Simulates all 6 divisions in milliseconds using pure RefCounted math (mobile-friendly),
## handles round-robin fixtures, standings, promotion (Top 3), relegation (Bottom 3),
## and season rollover with aging & retirement.

const ROUNDS_PER_SEASON: int = 19 # Complete 20-team single round-robin (19 matches/season)


static func generate_season_fixtures(clubs: Array[Dictionary]) -> Dictionary:
	## Generates round-robin match pairings for all 6 divisions (Circle Method).
	## Returns Dictionary: div_num (int) -> Array of Rounds -> Array of [home_id, away_id]
	var all_fixtures: Dictionary = {}
	for div_num in range(1, WorldData.DIVISION_COUNT + 1):
		var div_ids: Array[String] = []
		for c: Dictionary in clubs:
			if int(c["division"]) == div_num:
				div_ids.append(str(c["id"]))
		all_fixtures[div_num] = _build_round_robin(div_ids)
	return all_fixtures


static func _build_round_robin(team_ids: Array[String]) -> Array:
	var n: int = team_ids.size()
	var list: Array[String] = team_ids.duplicate()
	var rounds: Array = []
	if n < 2:
		return rounds
	for r in range(n - 1):
		var pairs: Array = []
		for i in range(int(n / 2.0)):
			var home: String = list[i]
			var away: String = list[n - 1 - i]
			if r % 2 == 1 and i == 0:
				pairs.append([away, home])
			else:
				pairs.append([home, away])
		rounds.append(pairs)
		# Rotate all except index 0
		var last: String = list.pop_back()
		list.insert(1, last)
	return rounds


static func get_club_fixture_for_week(fixtures: Dictionary, div_num: int, week: int, club_id: String) -> Dictionary:
	var div_rounds: Array = fixtures.get(div_num, [])
	if div_rounds.is_empty():
		return {}
	var r_idx: int = clampi(week - 1, 0, div_rounds.size() - 1)
	var pairs: Array = div_rounds[r_idx]
	for pair in pairs:
		if str(pair[0]) == club_id:
			return {"home_id": str(pair[0]), "away_id": str(pair[1]), "is_home": true, "opponent_id": str(pair[1])}
		if str(pair[1]) == club_id:
			return {"home_id": str(pair[0]), "away_id": str(pair[1]), "is_home": false, "opponent_id": str(pair[0])}
	return {}


static func simulate_week_all_divisions(
	clubs_by_id: Dictionary,
	fixtures: Dictionary,
	week: int,
	skip_club_id: String,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	## Simulates every match across all 6 divisions (120 clubs = 60 matches/week!)
	## Skips the player's own match (which is played live in HD-2D or simulated explicitly).
	var notable_results: Array[Dictionary] = []
	for div_num in range(1, WorldData.DIVISION_COUNT + 1):
		var div_rounds: Array = fixtures.get(div_num, [])
		if week - 1 < 0 or week - 1 >= div_rounds.size():
			continue
		var pairs: Array = div_rounds[week - 1]
		for pair in pairs:
			var h_id: String = str(pair[0])
			var a_id: String = str(pair[1])
			if h_id == skip_club_id or a_id == skip_club_id:
				continue
			var home: Dictionary = clubs_by_id[h_id]
			var away: Dictionary = clubs_by_id[a_id]
			var res: Dictionary = simulate_single_match(home, away, rng, 0)
			apply_match_result(home, away, int(res["home_goals"]), int(res["away_goals"]))
			if div_num == 1 and notable_results.size() < 4:
				notable_results.append({
					"home": home["name"],
					"away": away["name"],
					"hg": res["home_goals"],
					"ag": res["away_goals"],
					"division": div_num,
				})
	return notable_results


static func simulate_single_match(home: Dictionary, away: Dictionary, rng: RandomNumberGenerator, home_bonus_delta: int = 0) -> Dictionary:
	var h_power: float = float(home["strength"]) + 3.0 + float(home_bonus_delta) # Home advantage
	var a_power: float = float(away["strength"])
	var diff: float = (h_power - a_power) / 14.0

	var h_exp: float = clampf(1.25 + diff * 0.55, 0.25, 3.6)
	var a_exp: float = clampf(1.05 - diff * 0.55, 0.20, 3.3)

	var hg: int = _sample_goals(h_exp, rng)
	var ag: int = _sample_goals(a_exp, rng)
	return {"home_goals": hg, "away_goals": ag}


static func _sample_goals(expected: float, rng: RandomNumberGenerator) -> int:
	var goals: int = 0
	for _i in range(6):
		if rng.randf() < (expected / 5.5):
			goals += 1
	return goals


static func apply_match_result(home: Dictionary, away: Dictionary, hg: int, ag: int) -> void:
	home["played"] = int(home["played"]) + 1
	away["played"] = int(away["played"]) + 1
	home["gf"] = int(home["gf"]) + hg
	home["ga"] = int(home["ga"]) + ag
	away["gf"] = int(away["gf"]) + ag
	away["ga"] = int(away["ga"]) + hg
	if hg > ag:
		home["won"] = int(home["won"]) + 1
		home["pts"] = int(home["pts"]) + 3
		away["lost"] = int(away["lost"]) + 1
	elif ag > hg:
		away["won"] = int(away["won"]) + 1
		away["pts"] = int(away["pts"]) + 3
		home["lost"] = int(home["lost"]) + 1
	else:
		home["drawn"] = int(home["drawn"]) + 1
		home["pts"] = int(home["pts"]) + 1
		away["drawn"] = int(away["drawn"]) + 1
		away["pts"] = int(away["pts"]) + 1


static func get_division_standings(clubs: Array[Dictionary], div_num: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for c: Dictionary in clubs:
		if int(c["division"]) == div_num:
			list.append(c)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["pts"]) != int(b["pts"]):
			return int(a["pts"]) > int(b["pts"])
		var gd_a: int = int(a["gf"]) - int(a["ga"])
		var gd_b: int = int(b["gf"]) - int(b["ga"])
		if gd_a != gd_b:
			return gd_a > gd_b
		if int(a["gf"]) != int(b["gf"]):
			return int(a["gf"]) > int(b["gf"])
		return str(a["name"]) < str(b["name"])
	)
	return list


static func process_season_promotion_relegation(clubs: Array[Dictionary]) -> Dictionary:
	## Promotes Top 3 of Div 2..6 up 1 division; relegates Bottom 3 of Div 1..5 down 1 division.
	var promoted_ids: Array[String] = []
	var relegated_ids: Array[String] = []
	var champions: Dictionary = {}

	var tables: Dictionary = {}
	for d in range(1, WorldData.DIVISION_COUNT + 1):
		tables[d] = get_division_standings(clubs, d)
		if not tables[d].is_empty():
			champions[d] = str(tables[d][0]["name"])

	for d in range(1, WorldData.DIVISION_COUNT):
		var upper: Array[Dictionary] = tables[d]
		var lower: Array[Dictionary] = tables[d + 1]
		for k in range(3):
			if upper.size() > k:
				var rel_club: Dictionary = upper[upper.size() - 1 - k]
				rel_club["division"] = d + 1
				relegated_ids.append(str(rel_club["id"]))
			if lower.size() > k:
				var pro_club: Dictionary = lower[k]
				pro_club["division"] = d
				promoted_ids.append(str(pro_club["id"]))

	# Reset season stats for new season
	for c: Dictionary in clubs:
		c["played"] = 0
		c["won"] = 0
		c["drawn"] = 0
		c["lost"] = 0
		c["gf"] = 0
		c["ga"] = 0
		c["pts"] = 0

	return {
		"promoted": promoted_ids,
		"relegated": relegated_ids,
		"champions": champions,
	}


static func compute_season_prize_money(division: int, final_rank: int) -> int:
	var div_idx: int = clampi(division, 1, WorldData.DIVISION_COUNT) - 1
	var rank: int = clampi(final_rank, 1, WorldData.CLUBS_PER_DIVISION)
	var div_pool: float = 48000.0 / pow(2.05, float(div_idx))
	var rank_mult: float = 0.06
	if rank == 1:
		rank_mult = 1.00
	elif rank == 2:
		rank_mult = 0.78
	elif rank == 3:
		rank_mult = 0.64
	elif rank <= 10:
		rank_mult = 0.50 - float(rank - 4) * 0.04
	elif rank <= 17:
		rank_mult = 0.22 - float(rank - 11) * 0.02
	return maxi(150, int(round(div_pool * rank_mult)))


static func get_club_rank(clubs: Array[Dictionary], club_id: String, div_num: int = -1) -> int:
	var target_div: int = div_num
	if target_div <= 0:
		for c: Dictionary in clubs:
			if str(c["id"]) == club_id:
				target_div = int(c["division"])
				break
	if target_div <= 0:
		return -1
	var table: Array[Dictionary] = get_division_standings(clubs, target_div)
	for i in range(table.size()):
		if str(table[i]["id"]) == club_id:
			return i + 1
	return -1


static func get_club_standing_summary(clubs: Array[Dictionary], club_id: String) -> Dictionary:
	var club: Dictionary = {}
	for c: Dictionary in clubs:
		if str(c["id"]) == club_id:
			club = c
			break
	if club.is_empty():
		return {}
	var div_num: int = int(club["division"])
	var table: Array[Dictionary] = get_division_standings(clubs, div_num)
	var rank: int = 1
	for i in range(table.size()):
		if str(table[i]["id"]) == club_id:
			rank = i + 1
			break
	var zone: String = "safe"
	if rank <= 3:
		zone = "promotion"
	elif rank <= 10:
		zone = "top_half"
	elif rank >= 18:
		zone = "relegation" if div_num < WorldData.DIVISION_COUNT else "bottom"
	return {
		"rank": rank,
		"total_teams": table.size(),
		"division": div_num,
		"pts": int(club.get("pts", 0)),
		"gd": int(club.get("gf", 0)) - int(club.get("ga", 0)),
		"played": int(club.get("played", 0)),
		"won": int(club.get("won", 0)),
		"drawn": int(club.get("drawn", 0)),
		"lost": int(club.get("lost", 0)),
		"zone": zone,
	}


static func get_upcoming_fixtures_for_club(
	fixtures: Dictionary,
	div_num: int,
	from_week: int,
	club_id: String,
	count: int = 4
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start_w: int = maxi(1, from_week)
	for w in range(start_w, ROUNDS_PER_SEASON + 1):
		var fix: Dictionary = get_club_fixture_for_week(fixtures, div_num, w, club_id)
		if not fix.is_empty():
			var item: Dictionary = fix.duplicate()
			item["week"] = w
			out.append(item)
			if out.size() >= count:
				break
	return out


static func resolve_quick_sim_match(
	home: Dictionary,
	away: Dictionary,
	is_user_home: bool,
	tactical_bonus: Dictionary,
	rng: RandomNumberGenerator,
	extra_home_delta: int = 0
) -> Dictionary:
	## Non-mutating quick-sim helper for Board VIP Quick Sim.
	## Does NOT call apply_match_result(); caller pipes result into GameState.complete_match().
	var tac_delta: int = int(round((float(tactical_bonus.get("atk_mod", 0.0)) + float(tactical_bonus.get("def_mod", 0.0))) * 0.5))
	var home_delta: int = (tac_delta if is_user_home else -tac_delta) + extra_home_delta
	var score: Dictionary = simulate_single_match(home, away, rng, home_delta)
	var hg: int = int(score["home_goals"])
	var ag: int = int(score["away_goals"])
	var my_g: int = hg if is_user_home else ag
	var opp_g: int = ag if is_user_home else hg
	var poss_mod: float = float(tactical_bonus.get("possession_mod", 0.0))
	var base_poss: int = clampi(int(round(50.0 + float(int(home["strength"]) - int(away["strength"])) * 0.5 + (poss_mod * 100.0 if is_user_home else -poss_mod * 100.0))), 32, 68)
	var rating: float = 7.4 if my_g > opp_g else (6.5 if my_g == opp_g else 5.4)
	return {
		"home_goals": hg,
		"away_goals": ag,
		"player_goals": 0,
		"player_assists": 0,
		"rating": rating,
		"quick_sim": true,
		"analytics": {
			"quick_sim": true,
			"possession": base_poss if is_user_home else (100 - base_poss),
			"shots_home": maxi(hg + 2, rng.randi_range(4, 14)),
			"shots_away": maxi(ag + 2, rng.randi_range(3, 13)),
		},
	}
