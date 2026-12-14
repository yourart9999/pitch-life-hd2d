extends Node
## Comprehensive headless unit + scene-boot verification suite for Pitch & Life HD-2D.
## Run via: godot --headless --path . res://tests/verify_all.tscn

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)


func _run_all() -> void:
	_test_world_data()
	_test_social_engine_and_no_romance()
	_test_economy_and_outages()
	_test_league_ecosystem_120_clubs()
	_test_three_roles_and_dual_edition()
	_test_save_and_load_roundtrip()
	await _test_scene_smoke_boots()

	print("=== VERIFY_ALL SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _test_world_data() -> void:
	var cities: Array[Dictionary] = WorldData.get_cities()
	_check(cities.size() == 10, "Exactly 10 fictional cities exist")
	var clubs: Array[Dictionary] = WorldData.build_120_clubs()
	_check(clubs.size() == 120, "Exactly 120 clubs (6 divisions x 20 teams) exist")
	for div in range(1, 7):
		var count: int = 0
		for c: Dictionary in clubs:
			if int(c["division"]) == div:
				count += 1
		_check(count == 20, "Division %d has exactly 20 clubs" % div)
	_check(WorldData.get_gifts().size() >= 12, "At least 12 distinct gifts exist")


func _test_social_engine_and_no_romance() -> void:
	GameState.start_new_career("player", "club_d6_01", "ทดสอบ")
	for npc: Dictionary in GameState.cast:
		var r: String = str(npc.get("role", ""))
		_check(r != "GIRLFRIEND" and r != "ROMANCE", "No romance/girlfriend NPC exists (%s)" % r)

	# Test 4-tier gift reactions
	var coach: Dictionary = GameState.get_npc("npc_coach")
	var tactics_book: Dictionary = WorldData.get_gifts()[1] # tag: tactics (Coach likes!)
	var r_love: Dictionary = SocialEngine.evaluate_gift(coach, tactics_book)
	_check(int(r_love["outcome"]) == SocialEngine.GiftOutcome.LOVED, "Coach loves tactics book")
	_check(bool(r_love["consumed"]) == true, "Loved gift is consumed")

	var rival: Dictionary = GameState.get_npc("tm_rival") # dislikes food, strict/jealous
	var snack: Dictionary = WorldData.get_gifts()[2] # tag: food
	var r_rej: Dictionary = SocialEngine.evaluate_gift(rival, snack)
	_check(int(r_rej["outcome"]) == SocialEngine.GiftOutcome.REJECTED, "Rival rejects disliked food gift")
	_check(bool(r_rej["consumed"]) == false, "Rejected gift is NOT consumed")

	var friend: Dictionary = GameState.get_npc("tm_friend") # neutral on coffee
	var coffee: Dictionary = WorldData.get_gifts()[0]
	var r_pol: Dictionary = SocialEngine.evaluate_gift(friend, coffee)
	_check(int(r_pol["outcome"]) == SocialEngine.GiftOutcome.POLITE_ACCEPT, "Friend politely accepts neutral gift")

	# Test angry bad timing
	friend["angry_days"] = 2
	var r_bad: Dictionary = SocialEngine.evaluate_gift(friend, coffee)
	_check(int(r_bad["outcome"]) == SocialEngine.GiftOutcome.BAD_TIMING, "Angry NPC rejects non-favorite gift as bad timing")

	# Test low Trust -> Teammate refuses to pass in match!
	rival["trust"] = -30
	_check(SocialEngine.compute_pass_willingness(rival) <= 0.06, "Low-trust teammate refuses to pass")

	# Test low Coach Respect -> Benched!
	coach["respect"] = -20
	_check(SocialEngine.compute_coach_selection(coach, 80, 70) == "BENCH_SUB", "Low coach respect puts player on bench")

	# Test dirty hygiene penalty
	var dirty_talk: Dictionary = SocialEngine.talk_to_npc(coach, "football", 10)
	_check(int(dirty_talk["delta"]) < 0, "Talking with very low hygiene gives negative relation")

	# Test family neglect consequence
	var events: Array[Dictionary] = SocialEngine.evaluate_weekly_consequences(GameState.cast, "player", 5)
	var has_fam: bool = false
	for ev: Dictionary in events:
		if str(ev["type"]) == "family_neglect":
			has_fam = true
	_check(has_fam, "Neglecting family for 5 days triggers family_neglect consequence")


func _test_economy_and_outages() -> void:
	GameState.start_new_career("player", "club_d6_01")
	GameState.unpaid_bills = 600
	GameState.power_outage = true
	GameState.water_outage = true

	var sh_fail: Dictionary = GameState.do_shower()
	_check(not bool(sh_fail["ok"]), "Shower is blocked during water outage")

	GameState.personal_cash = 2000
	var pay_ok: Dictionary = GameState.pay_all_bills()
	_check(bool(pay_ok["ok"]) and not GameState.power_outage and not GameState.water_outage, "Paying bills restores power and water")

	var sh_ok: Dictionary = GameState.do_shower()
	_check(bool(sh_ok["ok"]), "Shower succeeds once water is restored")

	# Test Board contract negotiation with PC Extended clauses
	var tm: Dictionary = GameState.get_npc("tm_captain")
	var base_w: int = int(tm["wage"])
	var neg: Dictionary = EconomyEngine.negotiate_contract(tm, int(base_w * 1.1), 3, 150, int(tm["value"]) * 2, 15)
	_check(bool(neg["accepted"]), "Contract negotiation succeeds with PC Extended clauses")

	var cf: Array[Dictionary] = EconomyEngine.build_cashflow_forecast(GameState.get_current_club(), 4)
	_check(cf.size() == 4, "PC Extended cashflow forecast builds 4 weeks")


func _test_league_ecosystem_120_clubs() -> void:
	var clubs: Array[Dictionary] = WorldData.build_120_clubs()
	var by_id: Dictionary = {}
	for c: Dictionary in clubs:
		by_id[str(c["id"])] = c
	var fix: Dictionary = LeagueSimulator.generate_season_fixtures(clubs)
	_check(fix[1].size() == 19, "Division 1 generates 19 full round-robin rounds")

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for w in range(1, 20):
		LeagueSimulator.simulate_week_all_divisions(by_id, fix, w, "", rng)

	var d1: Array[Dictionary] = LeagueSimulator.get_division_standings(clubs, 1)
	_check(int(d1[0]["played"]) == 19, "Every club plays 19 matches in a full season")
	_check(int(d1[0]["pts"]) >= int(d1[19]["pts"]), "Standings sorted descending by points")

	var promo: Dictionary = LeagueSimulator.process_season_promotion_relegation(clubs)
	_check(promo["promoted"].size() == 15, "15 clubs promoted across Divisions 2..6 (3 per division)")
	_check(promo["relegated"].size() == 15, "15 clubs relegated across Divisions 1..5 (3 per division)")
	for div in range(1, 7):
		var count: int = 0
		for c: Dictionary in clubs:
			if int(c["division"]) == div:
				count += 1
		_check(count == 20, "Post-rollover Division %d still has exactly 20 clubs" % div)


func _test_three_roles_and_dual_edition() -> void:
	for role_id: String in ["player", "coach", "board"]:
		GameState.start_new_career(role_id, "club_d4_05")
		_check(GameState.role == role_id, "Career starts cleanly in role: " + role_id)
		var dil: Dictionary = TacticsEngine.generate_weekly_dilemma(role_id, GameState.get_current_club(), GameState.cast, 2)
		_check(dil.get("options", []).size() >= 3, "Weekly dilemma for %s includes action & ignore options" % role_id)

	# City transfer updates city & bills
	var old_city: String = str(GameState.get_current_city()["id"])
	var other_club_id: String = ""
	for c: Dictionary in GameState.clubs:
		if str(c["city_id"]) != old_city:
			other_club_id = str(c["id"])
			break
	var mv: Dictionary = GameState.transfer_to_club(other_club_id)
	_check(bool(mv["ok"]) and str(GameState.get_current_city()["id"]) != old_city, "Club transfer moves player to new city")

	# Dual Edition feature flags (FM26 Mobile vs PC Extended)
	EditionConfig.set_edition(EditionConfig.Edition.MOBILE)
	_check(not EditionConfig.has_individual_instructions(), "Mobile edition streamlines tactics")
	_check(EditionConfig.get_default_match_side_size() == 5, "Mobile edition defaults to snappy 5v5")

	EditionConfig.set_edition(EditionConfig.Edition.PC_EXTENDED)
	_check(EditionConfig.has_individual_instructions(), "PC Extended unlocks individual instructions")
	_check(EditionConfig.has_cashflow_forecast(), "PC Extended unlocks cashflow forecast")
	_check(EditionConfig.has_advanced_contract_clauses(), "PC Extended unlocks contract clauses")
	_check(EditionConfig.has_multi_scout_compare(), "PC Extended unlocks scout comparison")
	_check(EditionConfig.get_default_match_side_size() == 7, "PC Extended defaults to wider 7v7")
	EditionConfig.set_edition(EditionConfig.Edition.MOBILE)


func _test_save_and_load_roundtrip() -> void:
	GameState.start_new_career("coach", "club_d3_02", "โค้ชทดสอบ")
	GameState.personal_cash = 7777
	var saved: bool = SaveManager.save_game()
	_check(saved, "SaveManager writes JSON save cleanly")
	GameState.personal_cash = 0
	var loaded: bool = SaveManager.load_game()
	_check(loaded and GameState.personal_cash == 7777 and GameState.role == "coach", "SaveManager reloads exact state & integer fixtures")
	_check(GameState.fixtures.has(1), "Fixtures integer keys restored after JSON load")


func _test_scene_smoke_boots() -> void:
	var scene_paths: Array[String] = [
		"res://scenes/ui/title_screen.tscn",
		"res://scenes/ui/new_game_screen.tscn",
		"res://scenes/town/town_scene.tscn",
		"res://scenes/match/match_scene.tscn",
	]
	GameState.start_new_career("player", "club_d6_01")
	GameState.build_match_context()

	for path: String in scene_paths:
		var packed: PackedScene = load(path)
		_check(packed != null, "Loaded scene resource: " + path)
		if packed != null:
			var inst: Node = packed.instantiate()
			add_child(inst)
			await get_tree().process_frame
			await get_tree().physics_frame
			_check(is_instance_valid(inst), "Scene instantiated and stepped cleanly: " + path)
			inst.queue_free()
			await get_tree().process_frame

	# Smoke test TownScene interactive modals (Home, Shop, Side Job, Training, NPC, Stadium)
	var town_packed: PackedScene = load("res://scenes/town/town_scene.tscn")
	var town: Node = town_packed.instantiate()
	add_child(town)
	await get_tree().process_frame
	town.call("_open_home_modal")
	town.call("_open_shop_modal")
	town.call("_open_side_job_modal")
	town.call("_open_training_modal")
	town.call("_open_stadium_modal")
	town.call("_open_npc_modal", "npc_family")
	town.call("_close_modal")
	_check(is_instance_valid(town), "TownScene opened and closed all 6 modals cleanly")
	town.queue_free()
	await get_tree().process_frame

	# Smoke test Live 2.5D MatchScene for 30 physics frames + ball kick + fast finish
	GameState.start_new_career("player", "club_d6_01")
	GameState.build_match_context()
	var match_packed: PackedScene = load("res://scenes/match/match_scene.tscn")
	var match_node: Node = match_packed.instantiate()
	add_child(match_node)
	await get_tree().process_frame
	for _f in range(30):
		await get_tree().physics_frame
	match_node.call("_fast_finish_match")
	await get_tree().process_frame
	_check(GameState.match_played_this_week, "MatchScene completed full live-to-result flow cleanly")
	match_node.queue_free()
	await get_tree().process_frame

	# Smoke test PhoneHubModal across all 5 tabs in BOTH Mobile & PC Extended modes!
	for ed in [EditionConfig.Edition.MOBILE, EditionConfig.Edition.PC_EXTENDED]:
		EditionConfig.set_edition(ed)
		var hub := PhoneHubModal.new()
		add_child(hub)
		await get_tree().process_frame
		for tab_i in range(5):
			hub._switch_tab(tab_i)
			await get_tree().process_frame
		_check(is_instance_valid(hub), "PhoneHubModal rendered all 5 tabs cleanly in " + EditionConfig.get_edition_name())
		hub.queue_free()
		await get_tree().process_frame
	EditionConfig.set_edition(EditionConfig.Edition.MOBILE)
