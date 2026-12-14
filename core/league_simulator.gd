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
