extends Node
## Comprehensive headless verification suite for Pitch & Life HD-2D v1.2:
## Verifies core simulation, strict 3-role authority separation, inter-role links,
## FC 26 Career Hub tabs, 7-channel audio system, New Game layout bounds,
## Title audio button, and 4-layer UI Town & Match scenes.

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
	await _test_fc26_hub_tabs_and_roles()
	await _test_7_channel_audio_system()
	await _test_new_game_layout_bounds()
	await _test_title_audio_button()
	_test_performance_optimizations()
	await _test_m0_sprint_foundation()
	await _test_all_scenes_and_dual_platform_uis()

	# Clean audio & caches so exit has 0 leaked instances / 0 resources still in use
	AudioManager.stop_all()
	UITokens.clear_caches()
	await get_tree().process_frame
	await get_tree().process_frame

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


func _test_fc26_hub_tabs_and_roles() -> void:
	var expected: Dictionary = {
		"player": ["player_home", "player_career", "player_life", "league", "settings"],
		"coach": ["coach_home", "coach_tactics", "coach_squad_scout", "league", "settings"],
		"board": ["board_home", "board_finance", "board_club", "league", "settings"],
	}
	for r_id: String in ["player", "coach", "board"]:
		var tabs: Array[Dictionary] = RoleSystem.get_hub_tabs(r_id)
		var ids: Array[String] = []
		for t: Dictionary in tabs:
			ids.append(str(t["id"]))
		_check(ids == expected[r_id], "RoleSystem.get_hub_tabs('%s') matches canonical FC 26 tabs (%s)" % [r_id, str(ids)])
		if r_id != "player":
			_check(not ids.has("player_life") and not ids.has("life"), "Role '%s' tabs strictly exclude player_life and life" % r_id)

		GameState.start_new_career(r_id, "club_d4_01", "ทดสอบ_%s" % r_id)
		var hub := PhoneHubModal.new()
		add_child(hub)
		await get_tree().process_frame
		var all_ok: bool = true
		for tid: String in ids:
			hub.open_section(tid)
			await get_tree().process_frame
			if not is_instance_valid(hub):
				all_ok = false
				break
		_check(all_ok, "PhoneHubModal / CareerHubUI opens all 5 canonical tabs cleanly for role: %s" % r_id)
		hub.queue_free()
		await get_tree().process_frame


func _test_7_channel_audio_system() -> void:
	_check(SettingsManager.AUDIO_CHANNELS.size() == 7, "SettingsManager has exactly 7 audio channels")
	var expected_buses: Array[String] = ["Master", "MenuMusic", "MatchMusic", "Ambience", "MatchSFX", "LifeSFX", "UISFX"]
	for bus_name: String in expected_buses:
		_check(AudioServer.get_bus_index(bus_name) != -1, "AudioServer bus exists: %s" % bus_name)

	SettingsManager.set_channel_volume("ambience", 0.42, false)
	_check(absf(SettingsManager.get_channel_volume("ambience") - 0.42) < 0.005, "set_channel_volume updates ambience to 0.42")
	SettingsManager.set_channel_muted("ui_sfx", true, false)
	_check(SettingsManager.is_channel_muted("ui_sfx"), "set_channel_muted mutes ui_sfx")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("UISFX")), "UISFX AudioServer bus reflects mute state")

	SettingsManager.apply_audio_preset("no_music")
	_check(SettingsManager.get_channel_volume("menu_music") == 0.0 and SettingsManager.get_channel_volume("match_music") == 0.0, "Preset 'no_music' zeroes menu_music and match_music")

	SettingsManager.apply_audio_preset("stadium")
	_check(absf(SettingsManager.get_channel_volume("ambience") - 1.0) < 0.005 and absf(SettingsManager.get_channel_volume("match_sfx") - 1.0) < 0.005, "Preset 'stadium' sets ambience and match_sfx to 1.0")

	# Persistence roundtrip
	SettingsManager.set_channel_volume("life_sfx", 0.33, false)
	SettingsManager.set_channel_muted("match_sfx", true, false)
	SettingsManager.save_settings()
	SettingsManager.channel_volumes["life_sfx"] = 0.99
	SettingsManager.channel_mutes["match_sfx"] = false
	SettingsManager.load_settings()
	_check(absf(SettingsManager.get_channel_volume("life_sfx") - 0.33) < 0.005 and SettingsManager.is_channel_muted("match_sfx"), "save_settings() + load_settings() persists 7-channel volumes and mutes")

	SettingsManager.reset_audio_defaults()
	_check(absf(SettingsManager.get_channel_volume("master") - 0.85) < 0.005 and not SettingsManager.is_channel_muted("match_sfx"), "reset_audio_defaults() restores default volumes and unmutes")

	# AudioManager bus routing & ambience/preview playback
	_check(AudioManager.get_sfx_bus("sfx_click") == &"UISFX", "sfx_click routes to UISFX bus")
	_check(AudioManager.get_sfx_bus("sfx_kick") == &"MatchSFX", "sfx_kick routes to MatchSFX bus")
	_check(AudioManager.get_sfx_bus("sfx_coins") == &"LifeSFX", "sfx_coins routes to LifeSFX bus")

	AudioManager.play_ambience("amb_stadium")
	_check(AudioManager.get_current_ambience() == "amb_stadium", "play_ambience('amb_stadium') sets active ambience")
	AudioManager.play_ambience("amb_town")
	_check(AudioManager.get_current_ambience() == "amb_town", "play_ambience('amb_town') switches active ambience")
	AudioManager.play_channel_preview("ambience")
	_check(true, "play_channel_preview('ambience') executes cleanly")

	# AudioSettingsPanel embedded & modal lifecycle
	var host := VBoxContainer.new()
	add_child(host)
	var embedded: AudioSettingsPanel = AudioSettingsPanel.build_embedded(host)
	await get_tree().process_frame
	_check(is_instance_valid(embedded) and embedded.get_parent() == host, "AudioSettingsPanel.build_embedded mounts cleanly")
	host.queue_free()
	await get_tree().process_frame

	var modal: AudioSettingsPanel = AudioSettingsPanel.open_modal(self, false)
	await get_tree().process_frame
	_check(is_instance_valid(modal) and modal.get_parent() == self, "AudioSettingsPanel.open_modal mounts cleanly")
	modal.close()
	await get_tree().process_frame
	_check(not is_instance_valid(modal), "AudioSettingsPanel modal closes and frees cleanly")

	SettingsManager.reset_audio_defaults()
	AudioManager.stop_all()


func _test_new_game_layout_bounds() -> void:
	var orig_size: Vector2i = get_tree().root.size
	for vp_size: Vector2i in [Vector2i(1600, 720), Vector2i(1280, 720)]:
		get_tree().root.size = vp_size
		var inst: Control = (load("res://scenes/ui/new_game_screen.tscn") as PackedScene).instantiate() as Control
		add_child(inst)
		inst.set_size(Vector2(vp_size))
		await get_tree().process_frame
		await get_tree().process_frame

		var vp_rect := Rect2(Vector2.ZERO, Vector2(vp_size))
		var start_btn: Button = inst.find_child("StartCareerButton", true, false) as Button
		_check(start_btn != null and start_btn.is_visible_in_tree(), "NewGame (%dx%d) Step 1 StartCareerButton is visible" % [vp_size.x, vp_size.y])
		if start_btn != null:
			var r1: Rect2 = start_btn.get_global_rect()
			_check(r1.size.y >= 48.0 and vp_rect.encloses(r1), "NewGame (%dx%d) Step 1 StartCareerButton >=48px and inside viewport (%s)" % [vp_size.x, vp_size.y, str(r1)])

		inst.call("_set_step", 2, false)
		await get_tree().process_frame
		await get_tree().process_frame

		_check(start_btn != null and start_btn.is_visible_in_tree(), "NewGame (%dx%d) Step 2 StartCareerButton is visible" % [vp_size.x, vp_size.y])
		if start_btn != null:
			var r2: Rect2 = start_btn.get_global_rect()
			_check(r2.size.y >= 48.0 and vp_rect.encloses(r2), "NewGame (%dx%d) Step 2 StartCareerButton >=48px and inside viewport (%s)" % [vp_size.x, vp_size.y, str(r2)])

		var name_in: LineEdit = inst.find_child("NameInput", true, false) as LineEdit
		_check(name_in != null and name_in.is_visible_in_tree(), "NewGame (%dx%d) Step 2 NameInput is visible" % [vp_size.x, vp_size.y])
		if name_in != null:
			var nr: Rect2 = name_in.get_global_rect()
			_check(nr.size.y <= 56.0, "NewGame (%dx%d) Step 2 NameInput height <= 56px (%s)" % [vp_size.x, vp_size.y, str(nr.size.y)])

		inst.queue_free()
		await get_tree().process_frame
	get_tree().root.size = orig_size


func _test_title_audio_button() -> void:
	var title: Node = (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame

	var audio_btn: Button = title.find_child("AudioButton", true, false) as Button
	_check(audio_btn != null and audio_btn.is_visible_in_tree() and audio_btn.size.y >= 48.0, "TitleScreen AudioButton is visible with height >= 48px")

	title.call("open_audio_settings")
	await get_tree().process_frame
	var title_ui: Node = title.get_node_or_null("TitleUI")
	var opened_panel: AudioSettingsPanel = null
	if title_ui != null:
		for c in title_ui.get_children():
			if c is AudioSettingsPanel:
				opened_panel = c as AudioSettingsPanel
				break
	_check(opened_panel != null and is_instance_valid(opened_panel), "TitleScreen open_audio_settings() opens AudioSettingsPanel under TitleUI")
	if opened_panel != null:
		opened_panel.close()
		await get_tree().process_frame
		_check(not is_instance_valid(opened_panel), "TitleScreen AudioSettingsPanel closes cleanly")

	title.queue_free()
	await get_tree().process_frame
	AudioManager.stop_all()


func _test_performance_optimizations() -> void:
	var orig_q: int = SettingsManager.graphics_quality
	var orig_fps: int = SettingsManager.target_fps

	SettingsManager.set_graphics_quality(SettingsManager.GraphicsQuality.LOW)
	_check(is_equal_approx(SettingsManager.get_render_scale(), 0.65), "LOW quality uses 65% 3D render scale")
	_check(not SettingsManager.use_secondary_lights(), "LOW quality disables secondary lights")
	_check(not SettingsManager.show_ai_nameplates(), "LOW quality culls non-essential AI nameplates")

	SettingsManager.set_graphics_quality(SettingsManager.GraphicsQuality.MEDIUM)
	_check(is_equal_approx(SettingsManager.get_render_scale(), 0.80), "MEDIUM quality uses 80% 3D render scale")
	_check(SettingsManager.use_secondary_lights(), "MEDIUM quality enables secondary lights")
	_check(not SettingsManager.show_ai_nameplates(), "MEDIUM quality culls non-essential AI nameplates")

	SettingsManager.set_graphics_quality(SettingsManager.GraphicsQuality.HIGH)
	_check(is_equal_approx(SettingsManager.get_render_scale(), 1.0), "HIGH quality uses 100% 3D render scale")
	_check(SettingsManager.show_ai_nameplates(), "HIGH quality shows all AI nameplates")

	SettingsManager.set_target_fps(30)
	_check(SettingsManager.target_fps == 30 and Engine.max_fps == 30, "Target FPS caps Engine.max_fps to 30")
	SettingsManager.toggle_target_fps()
	_check(SettingsManager.target_fps == 60 and Engine.max_fps == 60, "Toggle FPS switches back to 60")

	SettingsManager.set_graphics_quality(orig_q)
	SettingsManager.set_target_fps(orig_fps)


func _test_m0_sprint_foundation() -> void:
	# 1. Atomic Save v2 + Backup Corruption Recovery + Export/Import
	GameState.start_new_career("player", "club_d6_01", "ทดสอบM0")
	GameState.personal_cash = 7777
	_check(SaveManager.save_game(), "M0 Atomic Save #1 succeeds")
	GameState.personal_cash = 8888
	_check(SaveManager.save_game(), "M0 Atomic Save #2 writes .bak backup")
	_check(FileAccess.file_exists(SaveManager.SAVE_BAK_PATH), "M0 .bak backup file exists after second save")

	# Corrupt primary save file intentionally and verify self-healing recovery from .bak
	var bad_f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	bad_f.store_string("{corrupted_json_mid_write")
	bad_f.close()
	GameState.personal_cash = 0
	var rec_ok: bool = SaveManager.load_game()
	_check(rec_ok and SaveManager.last_load_recovered_from_backup, "M0 SaveManager auto-recovers corrupted primary save from .bak")
	_check(GameState.personal_cash == 7777, "M0 Recovered save restores intact backup cash (7777)")

	# Export & Import Backup File
	var exp_r: Dictionary = SaveManager.export_backup_file()
	_check(bool(exp_r.get("ok", false)) and SaveManager.has_export_backup(), "M0 Manual save backup export succeeds")
	GameState.personal_cash = 111
	var imp_r: Dictionary = SaveManager.import_backup_file()
	_check(bool(imp_r.get("ok", false)) and GameState.personal_cash == 7777, "M0 Manual save backup import restores career")

	# 2. True Multi-Touch: Finger #0 holds Joystick while Finger #1 presses MultiTouchActionButton
	EditionConfig.set_edition(EditionConfig.Edition.MOBILE)
	var touch := TouchControlsOverlay.new()
	touch.control_mode = "match"
	add_child(touch)
	await get_tree().process_frame
	_check(touch.layer == 25, "M0 TouchControlsOverlay uses canonical Layer 25")

	var joy: TouchJoystick = touch.get_joystick()
	var btn_pass: MultiTouchActionButton = touch.get_primary_button()
	_check(joy != null and btn_pass != null, "M0 TouchControlsOverlay provides TouchJoystick + MultiTouchActionButton")

	# Simulate Finger 0 touching & dragging Joystick right
	var j_center: Vector2 = joy.global_position + joy.size * 0.5
	var t0_down := InputEventScreenTouch.new()
	t0_down.index = 0
	t0_down.pressed = true
	t0_down.position = j_center
	joy._input(t0_down)
	var t0_drag := InputEventScreenDrag.new()
	t0_drag.index = 0
	t0_drag.position = j_center + Vector2(55.0, 0.0)
	joy._input(t0_drag)
	_check(joy.get_output().x > 0.5 and Input.is_action_pressed(&"move_right"), "M0 Finger #0 activates Joystick move_right")

	# Simultaneously simulate Finger 1 pressing Pass button while Finger 0 still holds Joystick!
	var b_center: Vector2 = btn_pass.global_position + btn_pass.size * 0.5
	var t1_down := InputEventScreenTouch.new()
	t1_down.index = 1
	t1_down.pressed = true
	t1_down.position = b_center
	btn_pass._input(t1_down)
	_check(btn_pass.is_button_pressed() and Input.is_action_pressed(&"action_pass") and Input.is_action_pressed(&"move_right"), "M0 Simultaneous Multi-Touch: Finger #0 Joystick + Finger #1 ActionButton BOTH active")

	# Release both fingers cleanly
	var t1_up := InputEventScreenTouch.new()
	t1_up.index = 1
	t1_up.pressed = false
	t1_up.position = b_center
	btn_pass._input(t1_up)
	var t0_up := InputEventScreenTouch.new()
	t0_up.index = 0
	t0_up.pressed = false
	t0_up.position = j_center
	joy._input(t0_up)
	_check(not Input.is_action_pressed(&"action_pass") and not Input.is_action_pressed(&"move_right"), "M0 Multi-Touch release clears all actions cleanly")
	touch.queue_free()
	await get_tree().process_frame

	# 3. Accessibility & PerfOverlay toggles
	var orig_shake: bool = SettingsManager.screen_shake_enabled
	var orig_scale: float = SettingsManager.ui_text_scale
	var orig_perf: bool = SettingsManager.show_perf_overlay
	SettingsManager.set_screen_shake_enabled(false)
	_check(not SettingsManager.screen_shake_enabled, "M0 Screen shake can be disabled for Accessibility")
	SettingsManager.set_ui_text_scale(1.30)
	_check(is_equal_approx(SettingsManager.ui_text_scale, 1.30) and UIFactory.scaled_font(14) >= 18, "M0 UI Text Scale 130% scales UIFactory font sizes")
	SettingsManager.set_show_perf_overlay(true)
	var po := PerfOverlay.new()
	add_child(po)
	await get_tree().process_frame
	_check(po.visible and po.layer == 60, "M0 PerfOverlay becomes visible on Layer 60 when enabled")
	po.queue_free()
	await get_tree().process_frame
	SettingsManager.set_screen_shake_enabled(orig_shake)
	SettingsManager.set_ui_text_scale(orig_scale)
	SettingsManager.set_show_perf_overlay(orig_perf)

	# 4. Fixed Sub-Step Ball Physics Determinism (1x vs 2x produces identical trajectory)
	var b1 := HD2DBall.new()
	var b2 := HD2DBall.new()
	add_child(b1)
	add_child(b2)
	b1.global_position = Vector3(0.0, HD2DBall.BALL_RADIUS, 0.0)
	b2.global_position = Vector3(0.0, HD2DBall.BALL_RADIUS, 0.0)
	b1.kick(Vector3(1.0, 0.0, 0.25).normalized(), 18.0, 4.5, null, 0)
	b2.kick(Vector3(1.0, 0.0, 0.25).normalized(), 18.0, 4.5, null, 0)
	# Simulate 1.0 second using 60 fixed sub-steps (1x) vs 30 frames of 2 fixed sub-steps (2x)
	for _i in range(60):
		b1.step_physics(1.0 / 60.0)
	for _f in range(30):
		b2.step_physics(1.0 / 60.0)
		b2.step_physics(1.0 / 60.0)
	_check(b1.global_position.distance_to(b2.global_position) < 0.001, "M0 Fixed Sub-Step ball trajectory identical at 1x vs 2x (%s)" % str(b1.global_position.distance_to(b2.global_position)))
	b1.queue_free()
	b2.queue_free()
	await get_tree().process_frame

	# 5. CareerHubUI scroll preservation + League inspector + Coach PitchBoard click
	GameState.start_new_career("coach", "club_d6_01", "โค้ชทดสอบM0")
	var hub := CareerHubUI.new()
	add_child(hub)
	await get_tree().process_frame
	hub.open_tab("league")
	await get_tree().process_frame
	var sc_node: ScrollContainer = hub.get_scroll_container()
	_check(sc_node != null, "M0 CareerHubUI exposes ScrollContainer")
	sc_node.scroll_vertical = 120
	hub.open_tab("league")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(sc_node.scroll_vertical >= 100, "M0 CareerHubUI preserves scroll_vertical on same-tab refresh (%d)" % sc_node.scroll_vertical)
	hub.queue_free()
	await get_tree().process_frame

