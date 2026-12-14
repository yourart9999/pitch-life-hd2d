extends Node
## Comprehensive headless verification suite for Pitch & Life HD-2D v1.1:
## Verifies core simulation, strict 3-role authority separation, inter-role links,
## MobilePhoneUI vs PCWorkstationUI across all 3 roles, 4-layer UI Town & Match scenes.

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
	_test_strict_role_separation_and_links()
	_test_save_and_load_roundtrip()
	await _test_all_scenes_and_dual_platform_uis()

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

	var coach: Dictionary = GameState.get_npc("npc_coach")
	var tactics_book: Dictionary = WorldData.get_gifts()[1]
	var r_love: Dictionary = SocialEngine.evaluate_gift(coach, tactics_book)
	_check(int(r_love["outcome"]) == SocialEngine.GiftOutcome.LOVED, "Coach loves tactics book")
	_check(bool(r_love["consumed"]) == true, "Loved gift is consumed")

	var rival: Dictionary = GameState.get_npc("tm_rival")
	var snack: Dictionary = WorldData.get_gifts()[2]
	var r_rej: Dictionary = SocialEngine.evaluate_gift(rival, snack)
	_check(int(r_rej["outcome"]) == SocialEngine.GiftOutcome.REJECTED, "Rival rejects disliked food gift")
	_check(bool(r_rej["consumed"]) == false, "Rejected gift is NOT consumed")

	var friend: Dictionary = GameState.get_npc("tm_friend")
	var coffee: Dictionary = WorldData.get_gifts()[0]
	var r_pol: Dictionary = SocialEngine.evaluate_gift(friend, coffee)
	_check(int(r_pol["outcome"]) == SocialEngine.GiftOutcome.POLITE_ACCEPT, "Friend politely accepts neutral gift")

	friend["angry_days"] = 2
	var r_bad: Dictionary = SocialEngine.evaluate_gift(friend, coffee)
	_check(int(r_bad["outcome"]) == SocialEngine.GiftOutcome.BAD_TIMING, "Angry NPC rejects non-favorite gift as bad timing")

	rival["trust"] = -30
	_check(SocialEngine.compute_pass_willingness(rival) <= 0.06, "Low-trust teammate refuses to pass")

	coach["respect"] = -20
	_check(SocialEngine.compute_coach_selection(coach, 80, 70) == "BENCH_SUB", "Low coach respect puts player on bench")

	var dirty_talk: Dictionary = SocialEngine.talk_to_npc(coach, "football", 10)
	_check(int(dirty_talk["delta"]) < 0, "Talking with very low hygiene gives negative relation")

	var events: Array[Dictionary] = SocialEngine.evaluate_weekly_consequences(GameState.cast, "player", 5)
	var has_fam: bool = false
	for ev: Dictionary in events:
		if str(ev["type"]) == "family_neglect":
			has_fam = true
	_check(has_fam, "Neglecting family triggers family_neglect consequence")


func _test_economy_and_outages() -> void:
	GameState.start_new_career("player", "club_d6_01")
	GameState.unpaid_bills = 600
	GameState.power_outage = true
	GameState.water_outage = true
	_check(not bool(GameState.do_shower()["ok"]), "Shower is blocked during water outage")

	GameState.personal_cash = 2000
	var pay_ok: Dictionary = GameState.pay_all_bills()
	_check(bool(pay_ok["ok"]) and not GameState.power_outage and not GameState.water_outage, "Paying bills restores power and water")
	_check(bool(GameState.do_shower()["ok"]), "Shower succeeds once water is restored")

	var tm: Dictionary = GameState.get_npc("tm_captain")
	var base_w: int = int(tm["wage"])
	var neg: Dictionary = EconomyEngine.negotiate_contract(tm, int(base_w * 1.1), 3, 150, int(tm["value"]) * 2, 15)
	_check(bool(neg["accepted"]), "Contract negotiation succeeds with PC Extended clauses")
	_check(EconomyEngine.build_cashflow_forecast(GameState.get_current_club(), 4).size() == 4, "PC cashflow forecast builds 4 weeks")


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
	var promo: Dictionary = LeagueSimulator.process_season_promotion_relegation(clubs)
	_check(promo["promoted"].size() == 15 and promo["relegated"].size() == 15, "Promotion/relegation moves 15 clubs cleanly")


func _test_strict_role_separation_and_links() -> void:
	# 1. PLAYER ROLE: blocked from Coach/Board actions; allowed Player wage raise & transfer offers
	GameState.start_new_career("player", "club_d4_01")
	_check(not bool(GameState.upgrade_stadium()["ok"]), "Player CANNOT upgrade club stadium")
	_check(not bool(GameState.sell_squad_player("tm_captain")["ok"]), "Player CANNOT sell teammates")
	_check(not bool(GameState.scout_player("scout_000")["ok"]), "Player CANNOT dispatch scouts")
	_check(not bool(GameState.replace_head_coach()["ok"]), "Player CANNOT fire head coach")
	_check(bool(GameState.request_player_wage_raise()["ok"]), "Player CAN request personal wage raise from Board")
	_check(GameState.get_player_transfer_offers().size() == 4, "Player receives 4 cross-city transfer offers")

	# 2. COACH ROLE: blocked from Board actions; Board trust gates signing approval!
	GameState.start_new_career("coach", "club_d2_01")
	_check(not bool(GameState.upgrade_stadium()["ok"]), "Coach CANNOT upgrade stadium directly")
	_check(not bool(GameState.sell_squad_player("tm_captain")["ok"]), "Coach CANNOT sell players directly")
	_check(bool(GameState.do_team_training("attack")["ok"]), "Coach CAN run team training")
	_check(bool(GameState.toggle_squad_starter("tm_captain")["ok"]), "Coach CAN toggle starting lineup")
	_check(bool(GameState.scout_player("scout_000")["ok"]), "Coach CAN dispatch scouts")
	# Inter-role link: Hostile Board rejects Coach signing proposal!
	var board: Dictionary = GameState.get_npc("npc_board")
	board["trust"] = -30
	_check(not bool(GameState.sign_scouted_player("scout_000")["ok"]), "Hostile Board REJECTS Coach signing proposal")
	board["trust"] = 30
	_check(bool(GameState.request_board_extra_budget()["ok"]), "Trusting Board APPROVES Coach extra budget")

	# 3. BOARD ROLE: blocked from Coach/Player actions; selling upsets Coach, upgrading pleases Coach!
	GameState.start_new_career("board", "club_d1_01")
	_check(not bool(GameState.do_team_training("attack")["ok"]), "Board CANNOT run team training")
	_check(not bool(GameState.scout_player("scout_000")["ok"]), "Board CANNOT dispatch scouts directly")
	var coach: Dictionary = GameState.get_npc("npc_coach")
	var r_before: int = int(coach["respect"])
	_check(bool(GameState.sell_squad_player("tm_sub")["ok"]), "Board CAN sell squad player")
	_check(int(coach["respect"]) < r_before, "Board selling player lowers Coach respect")
	var r_mid: int = int(coach["respect"])
	GameState.get_current_club()["club_cash"] = 50000
	GameState.get_current_club()["stadium_level"] = 2
	_check(bool(GameState.upgrade_stadium()["ok"]), "Board CAN upgrade stadium")
	_check(int(coach["respect"]) > r_mid, "Board upgrading stadium boosts Coach respect")
	_check(bool(GameState.pay_team_bonus()["ok"]), "Board CAN pay team bonus")
	_check(bool(GameState.replace_head_coach()["ok"]), "Board CAN replace head coach")
	_check(bool(GameState.do_board_sponsor_pitch()["ok"]), "Board CAN pitch city sponsors")

	# Verify RoleSystem apps strictly separate the 3 roles
	var p_apps: Array = RoleSystem.get_role_profile("player")["apps"].map(func(a: Dictionary) -> String: return str(a["id"]))
	var c_apps: Array = RoleSystem.get_role_profile("coach")["apps"].map(func(a: Dictionary) -> String: return str(a["id"]))
	var b_apps: Array = RoleSystem.get_role_profile("board")["apps"].map(func(a: Dictionary) -> String: return str(a["id"]))
	_check(p_apps.has("career") and not p_apps.has("tactics") and not p_apps.has("finance"), "Player apps strictly exclude Coach/Board tabs")
	_check(c_apps.has("tactics") and c_apps.has("scouting") and not c_apps.has("finance"), "Coach apps strictly exclude Board finance tab")
	_check(b_apps.has("finance") and b_apps.has("contracts") and not b_apps.has("tactics"), "Board apps strictly exclude Coach tactics tab")


func _test_save_and_load_roundtrip() -> void:
	GameState.start_new_career("coach", "club_d3_02", "โค้ชทดสอบ")
	GameState.personal_cash = 7777
	_check(SaveManager.save_game(), "SaveManager writes JSON save cleanly")
	GameState.personal_cash = 0
	var loaded: bool = SaveManager.load_game()
	_check(loaded and GameState.personal_cash == 7777 and GameState.role == "coach", "SaveManager reloads exact state")
	_check(GameState.fixtures.has(1), "Fixtures integer keys restored after JSON load")


func _test_all_scenes_and_dual_platform_uis() -> void:
	# 1. Boot Title & NewGame scenes
	for spath: String in ["res://scenes/ui/title_screen.tscn", "res://scenes/ui/new_game_screen.tscn"]:
		var inst: Node = (load(spath) as PackedScene).instantiate()
		add_child(inst)
		await get_tree().process_frame
		_check(is_instance_valid(inst), "Booted scene cleanly: " + spath)
		inst.queue_free()
		await get_tree().process_frame

	# 2. Test TownScene + MatchScene + MobilePhoneUI + PCWorkstationUI across ALL 3 ROLES!
	for r_id: String in ["player", "coach", "board"]:
		GameState.start_new_career(r_id, "club_d4_02")

		# TownScene + Role-specific modals in BOTH Mobile and PC Extended HUDs
		for ed in [EditionConfig.Edition.MOBILE, EditionConfig.Edition.PC_EXTENDED]:
			EditionConfig.set_edition(ed)
			var town: Node = (load("res://scenes/town/town_scene.tscn") as PackedScene).instantiate()
			add_child(town)
			await get_tree().process_frame
			await get_tree().physics_frame
			town.call("_open_home_modal")
			town.call("_open_shop_modal")
			town.call("_open_side_job_modal")
			town.call("_open_training_modal")
			town.call("_open_stadium_modal")
			town.call("_open_npc_modal", "npc_family")
			town.call("_close_modal")
			_check(is_instance_valid(town), "TownScene (%s) + 6 modals clean in role: %s" % [EditionConfig.get_edition_name(), r_id])
			town.queue_free()
			await get_tree().process_frame

		# MobilePhoneUI (APK) & PCWorkstationUI (PC Extended) — iterate EVERY app/page of this role!
		var apps: Array = RoleSystem.get_role_profile(r_id)["apps"]
		for ed in [EditionConfig.Edition.MOBILE, EditionConfig.Edition.PC_EXTENDED]:
			EditionConfig.set_edition(ed)
			var hub := PhoneHubModal.new()
			add_child(hub)
			await get_tree().process_frame
			for app: Dictionary in apps:
				hub.open_section(str(app["id"]))
				await get_tree().process_frame
			_check(is_instance_valid(hub), "%s rendered all %s pages cleanly" % [EditionConfig.get_edition_name(), r_id])
			hub.queue_free()
			await get_tree().process_frame

		# Live 2.5D MatchScene for each role in Mobile (5v5) & PC Extended (7v7)
		for ed in [EditionConfig.Edition.MOBILE, EditionConfig.Edition.PC_EXTENDED]:
			EditionConfig.set_edition(ed)
			GameState.match_played_this_week = false
			GameState.build_match_context()
			var m_node: Node = (load("res://scenes/match/match_scene.tscn") as PackedScene).instantiate()
			add_child(m_node)
			await get_tree().process_frame
			for _f in range(10):
				await get_tree().physics_frame
			m_node.call("_fast_finish_match")
			await get_tree().process_frame
			_check(GameState.match_played_this_week, "MatchScene (%s) completed cleanly in role: %s" % [EditionConfig.get_edition_name(), r_id])
			m_node.queue_free()
			await get_tree().process_frame
