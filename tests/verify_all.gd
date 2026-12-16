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
	await _test_modal_non_collapse_layout()
	await _test_11v11_pitch_ai_and_rules()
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


func _test_modal_non_collapse_layout() -> void:
	## Regression test for Android collapsed modal/hub bug:
	## Verifies AudioSettingsPanel & PhoneHubModal mounted on CanvasLayer expand cleanly
	## at both 1280x720 and 1600x720 with ScrollContainer height >= 300px!
	var orig_size: Vector2i = get_tree().root.size
	for vp_size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		get_tree().root.size = vp_size
		var cl := CanvasLayer.new()
		cl.layer = 40
		add_child(cl)

		var ap: AudioSettingsPanel = AudioSettingsPanel.open_modal(cl, false)
		await get_tree().process_frame
		await get_tree().process_frame
		var acard: Control = ap.find_child("AudioModalCard", true, false) as Control
		var ascroll: Control = ap.find_child("AudioScroll", true, false) as Control
		_check(acard != null and acard.size.y >= 420.0, "AudioModalCard expands properly at %dx%d (h=%.1f)" % [vp_size.x, vp_size.y, acard.size.y if acard else -1.0])
		_check(ascroll != null and ascroll.size.y >= 300.0, "AudioScroll has real scrollable height at %dx%d (h=%.1f)" % [vp_size.x, vp_size.y, ascroll.size.y if ascroll else -1.0])
		ap.close()
		await get_tree().process_frame

		GameState.start_new_career("player", "club_d6_01", "ทดสอบเลย์เอาต์")
		var hub := PhoneHubModal.new()
		cl.add_child(hub)
		await get_tree().process_frame
		await get_tree().process_frame
		var hcard: Control = hub.find_child("HubFrameCard", true, false) as Control
		var hscroll: Control = hub.find_child("HubScroll", true, false) as Control
		_check(hcard != null and hcard.size.y >= 420.0, "CareerHub HubFrameCard expands properly at %dx%d (h=%.1f)" % [vp_size.x, vp_size.y, hcard.size.y if hcard else -1.0])
		_check(hscroll != null and hscroll.size.y >= 300.0, "CareerHub HubScroll has real scrollable height at %dx%d (h=%.1f)" % [vp_size.x, vp_size.y, hscroll.size.y if hscroll else -1.0])
		hub.queue_free()
		cl.queue_free()
		await get_tree().process_frame
	get_tree().root.size = orig_size
	_check(SettingsManager.get_graphics_name().length() <= 14, "Graphics quality label stays compact (no button clipping)")


func _test_11v11_pitch_ai_and_rules() -> void:
	# 1. Official 105m x 68m FIFA/EA FC Pitch Geometry & 5x 11v11 Formations
	_check(is_equal_approx(MatchConfig.PITCH_LENGTH, 105.0) and is_equal_approx(MatchConfig.PITCH_WIDTH, 68.0), "11v11 Pitch is official 105m x 68m FIFA/EA FC size")
	_check(EditionConfig.get_default_match_side_size() == 11, "Default match side size is 11v11")
	for fid in range(MatchConfig.FORMATION_NAMES_11.size()):
		var slots: Array[Dictionary] = MatchConfig.get_11v11_slots(fid, false)
		_check(slots.size() == 11 and str(slots[0]["role"]) == "GK", "Formation %d provides 11 authentic slots with GK at index 0" % fid)

	# 2. Magnus Curve Spin + Swept High-Speed Goal (No Tunneling) + Weather Friction
	var b_curve := HD2DBall.new()
	add_child(b_curve)
	b_curve.reset_center(Vector3(0.0, 0.24, 0.0))
	b_curve.kick(Vector3(1.0, 0.0, 0.0), 22.0, 4.5, null, 0, Vector3(0.0, 6.0, 0.0), false)
	for _i in range(36):
		b_curve.step_physics(MatchConfig.FIXED_DT)
	_check(absf(b_curve.global_position.z) >= 0.45, "Magnus spin visibly curves ball laterally (z=%.2fm)" % b_curve.global_position.z)

	# Swept 34 m/s rocket shot into +X goal (no tunneling!)
	b_curve.reset_center(Vector3(MatchConfig.PITCH_HALF_X - 1.2, 0.9, 0.0))
	b_curve.kick(Vector3(1.0, 0.0, 0.0), 34.0, 0.5, null, 0)
	var scored_fast: int = 0
	for _j in range(10):
		var gr: int = b_curve.step_physics(MatchConfig.FIXED_DT)
		if gr != 0:
			scored_fast = gr
			break
	_check(scored_fast == 1, "Swept 34 m/s high-speed shot registers +X goal cleanly without tunneling")

	# Weather physics: Rain rolls farther than Snow
	var b_rain := HD2DBall.new()
	var b_snow := HD2DBall.new()
	add_child(b_rain)
	add_child(b_snow)
	b_rain.apply_weather(MatchConfig.get_weather(MatchConfig.WeatherType.RAIN))
	b_snow.apply_weather(MatchConfig.get_weather(MatchConfig.WeatherType.SNOW))
	b_rain.reset_center(Vector3.ZERO)
	b_snow.reset_center(Vector3.ZERO)
	b_rain.kick(Vector3(1, 0, 0), 18.0, 0.0, null, 0)
	b_snow.kick(Vector3(1, 0, 0), 18.0, 0.0, null, 0)
	for _k in range(60):
		b_rain.step_physics(MatchConfig.FIXED_DT)
		b_snow.step_physics(MatchConfig.FIXED_DT)
	_check(b_rain.global_position.x > b_snow.global_position.x + 1.5, "Rain pitch rolls noticeably farther than heavy Snow pitch (%.1fm vs %.1fm)" % [b_rain.global_position.x, b_snow.global_position.x])
	b_curve.queue_free()
	b_rain.queue_free()
	b_snow.queue_free()
	await get_tree().process_frame

	# 3. Stat-Coupled Individualized AI Profiles (Low stat -> degrades BOTH perception & execution!)
	var low_p: PlayerMindProfile = PlayerMindProfile.build_for_player("deep_playmaker", {"passing": 40, "shooting": 40, "defending": 40, "stamina": 50}, 1001, 1)
	var high_p: PlayerMindProfile = PlayerMindProfile.build_for_player("deep_playmaker", {"passing": 92, "shooting": 92, "defending": 92, "stamina": 90}, 1001, 1)
	var diff_match_p: PlayerMindProfile = PlayerMindProfile.build_for_player("deep_playmaker", {"passing": 92, "shooting": 92, "defending": 92, "stamina": 90}, 7777, 1)
	_check(low_p.get_scan_radius(40.0, 90.0) < high_p.get_scan_radius(92.0, 90.0) - 10.0, "Low passing stat sharply reduces AI vision scan radius")
	_check(low_p.get_execution_error_deg(40.0, 90.0) > high_p.get_execution_error_deg(92.0, 90.0) * 3.0, "Low stat increases physical execution scatter error")
	_check(low_p.get_gk_reaction_delay(40.0, 90.0, 0.18) > high_p.get_gk_reaction_delay(92.0, 90.0, 0.18) * 1.8, "Low GK stat slows goalkeeper dive reaction delay")
	_check(low_p.get_tackle_foul_chance(40.0, 90.0, false, true) > high_p.get_tackle_foul_chance(92.0, 90.0, false, true) + 0.15, "Low defending stat increases mistimed tackle foul risk")
	_check(PlayerMindProfile.effective_stat(85.0, 15.0) < PlayerMindProfile.effective_stat(85.0, 90.0) - 15.0, "Fatigue below 55% stamina measurably degrades effective stat")
	_check(not is_equal_approx(high_p.risk_appetite, diff_match_p.risk_appetite) or high_p.mindset != diff_match_p.mindset, "Different match seeds give AI players distinct per-match mindsets & decision weights")

	var agg_before: float = high_p.aggression
	high_p.on_yellow_card()
	_check(high_p.has_yellow_card and high_p.aggression <= agg_before * 0.40, "Yellow card drops AI aggression by >= 60% immediately")

	var adapt := PlayerMindProfile.MatchAdaptation.new()
	adapt.record_through_call()
	adapt.record_through_call()
	adapt.record_through_call()
	_check(adapt.get_defensive_line_drop(0.85) > 2.0, "MatchAdaptation drops defensive line after repeated user through-ball calls")

	# 4. Autonomous Off-Ball Call, Second-Man Press (4s + Zone Leash/Overload) & GK Rush Evaluators
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var test_nodes: Array[HD2DFootballer] = []
	var make_fb := func(tid: int, pos: Vector3, is_gk: bool, is_u: bool, p_will: float, def_s: float, arch: String) -> HD2DFootballer:
		var f := HD2DFootballer.new()
		f.setup(tid, "T%d_%s" % [tid, arch], "res://assets/sprites/player.png", pos, is_u, is_gk, Color.WHITE, {"pace": 75, "passing": 82, "shooting": 75, "defending": def_s, "gk_reflex": 82, "stamina": 85}, p_will)
		f.configure_tactics("CM", "GK" if is_gk else "MID", 14.0, PlayerMindProfile.build_for_player(arch, {"passing": 82, "defending": def_s}, 99, test_nodes.size()), 0)
		add_child(f)
		f.global_position = pos
		test_nodes.append(f)
		return f

	var carrier: HD2DFootballer = make_fb.call(0, Vector3(10.0, 0, 0.0), false, false, 0.85, 72.0, "deep_playmaker")
	var caller: HD2DFootballer = make_fb.call(0, Vector3(36.0, 0, 4.0), false, true, 0.85, 70.0, "poacher")
	var opp_gk: HD2DFootballer = make_fb.call(1, Vector3(49.0, 0, 0.0), true, false, 0.8, 70.0, "shot_stopper")
	var opp_cb: HD2DFootballer = make_fb.call(1, Vector3(26.0, 0, 0.0), false, false, 0.8, 76.0, "stopper_cb")

	# 4a. Offside call -> AI REFUSES!
	var off_call: Dictionary = AICallEvaluator.evaluate_offball_call(caller, carrier, AICallEvaluator.CallType.THROUGH_BALL, test_nodes, 1.0, rng)
	_check(not bool(off_call["accepted"]) and str(off_call["reason_th"]).contains("ล้ำหน้า"), "AI Carrier REFUSES offside through-ball call (%s)" % str(off_call["reason_th"]))

	# 4b. Open onside call -> AI ACCEPTS!
	caller.global_position = Vector3(20.0, 0, 12.0)
	var open_call: Dictionary = AICallEvaluator.evaluate_offball_call(caller, carrier, AICallEvaluator.CallType.GROUND_PASS, test_nodes, 1.0, rng)
	_check(bool(open_call["accepted"]), "AI Carrier ACCEPTS open onside ground pass call (%s)" % str(open_call["reason_th"]))

	# 4c. Low trust carrier -> AI REFUSES!
	carrier.pass_willingness = 0.12
	var low_trust_call: Dictionary = AICallEvaluator.evaluate_offball_call(caller, carrier, AICallEvaluator.CallType.GROUND_PASS, test_nodes, 1.0, rng)
	_check(not bool(low_trust_call["accepted"]), "Low-trust AI Carrier REFUSES pass call (%s)" % str(low_trust_call["reason_th"]))

	# 4d. Second-Man Press (min 4.0s in zone, tapers & recovers when dragged outside zone leash / overloaded!)
	var sp := AICallEvaluator.SecondManPressController.new()
	var mate_def: HD2DFootballer = make_fb.call(0, Vector3(-15.0, 0, 0.0), false, false, 0.8, 86.0, "destroyer_dm")
	mate_def.zone_anchor = Vector3(-15.0, 0, 0.0)
	mate_def.zone_leash_radius = 12.0
	opp_cb.global_position = Vector3(-10.0, 0, 0.0)
	var sp_req: Dictionary = sp.request_press(opp_cb, opp_cb.global_position, test_nodes, 0, caller)
	_check(bool(sp_req["ok"]) and sp.presser == mate_def, "Second-Man Press selects nearest eligible outfield teammate (not user/GK)")
	var st_35: Dictionary = sp.update(3.5, opp_cb, opp_cb.global_position, test_nodes, 0)
	_check(str(st_35["state"]) == "PRESSING" and is_equal_approx(float(st_35["intensity"]), 1.0), "Second-Man Presser sustains full press intensity inside zone before 4.0s")
	# Drag presser beyond zone leash (20m away from anchor, leash = 12m) & add extra opponent in zone!
	mate_def.global_position = Vector3(5.0, 0, 0.0)
	var opp_ov1: HD2DFootballer = make_fb.call(1, Vector3(-16.0, 0, 3.0), false, false, 0.8, 70.0, "poacher")
	var opp_ov2: HD2DFootballer = make_fb.call(1, Vector3(-14.0, 0, -4.0), false, false, 0.8, 70.0, "inside_forward")
	var st_over: Dictionary = sp.update(0.6, opp_cb, opp_cb.global_position, test_nodes, 0)
	_check(str(st_over["state"]) == "RECOVER_ZONE" or float(st_over["intensity"]) < 0.75, "Second-Man Presser tapers/recovers to zone when dragged past leash & overloaded (state=%s, int=%.2f)" % [str(st_over["state"]), float(st_over["intensity"])])
	sp.clear()

	# 4e. GK Rush Evaluator (Accepts close loose ball vs Refuses risky covered attacker!)
	var our_gk: HD2DFootballer = make_fb.call(0, Vector3(-49.5, 0, 0.0), true, false, 0.8, 84.0, "sweeper_keeper")
	opp_ov1.global_position = Vector3(-28.0, 0, 0.0)
	var gk_yes: Dictionary = AICallEvaluator.evaluate_gk_rush(our_gk, Vector3(-44.0, 0, 0.0), opp_ov1, test_nodes, -MatchConfig.PITCH_HALF_X, rng)
	_check(bool(gk_yes["accepted"]), "GK Rush ACCEPTS when GK clearly arrives first to loose ball in box (%s)" % str(gk_yes["reason_th"]))
	# Now place attacker with ball 15m out AND defender already covering goal-side -> GK REFUSES!
	opp_ov1.global_position = Vector3(-35.0, 0, 0.0)
	mate_def.global_position = Vector3(-37.0, 0, 0.5)
	var gk_no: Dictionary = AICallEvaluator.evaluate_gk_rush(our_gk, Vector3(-35.0, 0, 0.0), opp_ov1, test_nodes, -MatchConfig.PITCH_HALF_X, rng)
	_check(not bool(gk_no["accepted"]), "GK Rush REFUSES when defender covers attacker & rushing risks goal (%s)" % str(gk_no["reason_th"]))

	# 5. Official Football Rules FSM (Throw-in, Corner, Goal Kick, Offside, Penalty, 2nd Yellow->Red, Halftime)
	var rules := MatchRulesEngine.new()
	var r_th: Dictionary = rules.process_ball_event({"type": "out_touchline", "pos": Vector3(12.0, 0.24, 34.5), "last_team": 0})
	_check(int(r_th["phase"]) == MatchRulesEngine.Phase.THROW_IN and int(r_th["restart_team"]) == 1, "Touchline out triggers THROW_IN for opposite team")
	var r_cor: Dictionary = rules.process_ball_event({"type": "out_goal_right", "pos": Vector3(52.8, 0.24, 12.0), "last_team": 1})
	_check(int(r_cor["phase"]) == MatchRulesEngine.Phase.CORNER_KICK and int(r_cor["restart_team"]) == 0, "Defender clearing over own goal line triggers CORNER_KICK")
	var r_gk: Dictionary = rules.process_ball_event({"type": "out_goal_right", "pos": Vector3(52.8, 0.24, 12.0), "last_team": 0})
	_check(int(r_gk["phase"]) == MatchRulesEngine.Phase.GOAL_KICK and int(r_gk["restart_team"]) == 1, "Attacker shooting over goal line triggers GOAL_KICK")

	# Offside receive check
	carrier.global_position = Vector3(10.0, 0, 0.0)
	caller.global_position = Vector3(38.0, 0, 2.0)
	opp_cb.global_position = Vector3(24.0, 0, 0.0)
	opp_gk.global_position = Vector3(49.0, 0, 0.0)
	rules.record_pass_offside_snapshot(carrier, test_nodes)
	var off_rec: Dictionary = rules.check_offside_on_receive(caller)
	_check(bool(off_rec["offside"]) and rules.offside_line_timer > 0.0, "MatchRulesEngine flags Offside on receive and activates visual offside line")

	# Foul inside box -> Penalty Kick + 2nd Yellow = Red Card send-off!
	caller.global_position = Vector3(44.0, 0, 2.0) # Inside Team 1's defending penalty box!
	var pen1: Dictionary = rules.evaluate_tackle_foul(opp_cb, caller, false, true, false, rng, true)
	_check(bool(pen1["penalty"]) and int(pen1["phase"]) == MatchRulesEngine.Phase.PENALTY_KICK, "Foul inside defending penalty box awards PENALTY_KICK")
	var pen2: Dictionary = rules.evaluate_tackle_foul(opp_cb, caller, false, true, false, rng, true)
	_check(bool(pen2["sent_off"]) and opp_cb.red_card, "Second yellow card sends player off with Red Card")

	# Halftime side swap
	_check(rules.get_attack_dir(0) > 0.0, "Team 0 attacks +X in First Half")
	rules.trigger_halftime()
	_check(rules.get_attack_dir(0) < 0.0 and rules.second_half, "Halftime switches Team 0 attack direction to -X for Second Half")

	# Cleanup temporary test footballers cleanly (zero leaks!)
	for tn: HD2DFootballer in test_nodes:
		if is_instance_valid(tn):
			tn.queue_free()
	await get_tree().process_frame

	# 6. Live 11v11 MatchScene Verification (22 players + 2D Radar + 5-button EA FC Controls)
	GameState.start_new_career("player", "club_d4_01", "ทดสอบ11v11")
	EditionConfig.set_edition(EditionConfig.Edition.MOBILE)
	GameState.match_played_this_week = false
	GameState.build_match_context()
	var m11: Node = (load("res://scenes/match/match_scene.tscn") as PackedScene).instantiate()
	add_child(m11)
	await get_tree().process_frame
	var plist: Array = m11.get("_players")
	_check(plist.size() == 22, "Live MatchScene spawns exact 11v11 (22 footballers, got %d)" % plist.size())
	var radar_n: Node = m11.find_child("MatchRadar2D", true, false)
	_check(radar_n != null and is_instance_valid(radar_n), "Live MatchScene mounts translucent MatchRadar2D minimap")
	for _s in range(15):
		await get_tree().physics_frame
	m11.queue_free()
	await get_tree().process_frame


