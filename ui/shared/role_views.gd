class_name RoleViews
extends RefCounted
## Clean FC 26 Role View Dispatcher + Shared League & Settings Views.
## Routes canonical & legacy page IDs strictly to PlayerHubView, CoachHubView, or BoardHubView.


static func render_page(
	page_id: String,
	container: VBoxContainer,
	_is_pc: bool,
	state: Dictionary,
	on_msg: Callable,
	on_refresh: Callable,
	on_title: Callable
) -> void:
	for c in container.get_children():
		c.queue_free()

	var resolved: String = RoleSystem.resolve_tab_id(GameState.role, page_id)
	match resolved:
		"player_home":
			PlayerHubView.render_home(container, state, on_msg, on_refresh)
		"player_career":
			PlayerHubView.render_career(container, state, on_msg, on_refresh)
		"player_life":
			PlayerHubView.render_life(container, state, on_msg, on_refresh)
		"coach_home":
			CoachHubView.render_home(container, state, on_msg, on_refresh)
		"coach_tactics":
			CoachHubView.render_tactics(container, state, on_msg, on_refresh)
		"coach_squad_scout":
			CoachHubView.render_squad_scout(container, state, on_msg, on_refresh)
		"board_home":
			BoardHubView.render_home(container, state, on_msg, on_refresh)
		"board_finance":
			BoardHubView.render_finance(container, state, on_msg, on_refresh)
		"board_club":
			BoardHubView.render_club(container, state, on_msg, on_refresh)
		"league":
			_build_league_view(container, state, on_refresh)
		_:
			_build_settings_news_view(container, on_msg, on_refresh, on_title)


static func _build_league_view(box: VBoxContainer, state: Dictionary, on_refresh: Callable) -> void:
	var my_div: int = int(GameState.get_current_club().get("division", 6))
	var view_div: int = clampi(int(state.get("view_div", my_div)), 1, WorldData.DIVISION_COUNT)

	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	box.add_child(div_row)
	for d in range(1, WorldData.DIVISION_COUNT + 1):
		var dv: int = d
		var b := UIFactory.make_button("D%d" % d, UITokens.COL_GOLD if d == view_div else UITokens.BG_ELEVATED, 48, 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			state["view_div"] = dv
			state["selected_league_club"] = ""
			AudioManager.play_sfx("sfx_tab")
			on_refresh.call()
		)
		div_row.add_child(b)

	box.add_child(UIFactory.make_section_header(
		"%s (ฤดูกาล %d • สัปดาห์ %d/%d)" % [WorldData.DIVISION_NAMES[view_div - 1], GameState.season, GameState.week, LeagueSimulator.ROUNDS_PER_SEASON],
		"แตะที่ชื่อสโมสรใดก็ได้เพื่อดูข้อมูลเชิงลึก | อันดับ 1-3 เลื่อนชั้น • อันดับ 18-20 ตกชั้น",
		UITokens.COL_GOLD, "trophy"
	))

	var table: Array[Dictionary] = LeagueSimulator.get_division_standings(GameState.clubs, view_div)
	var sel_cid: String = str(state.get("selected_league_club", ""))
	if sel_cid != "" and GameState.clubs_by_id.has(sel_cid):
		var sc: Dictionary = GameState.clubs_by_id[sel_cid]
		if int(sc.get("division", 0)) == view_div:
			var scity: Dictionary = WorldData.get_city_by_id(str(sc.get("city_id", "")))
			var insp := UIFactory.make_accent_card(UITokens.COL_INFO, 12)
			box.add_child(insp)
			var ih := HBoxContainer.new()
			ih.add_theme_constant_override("separation", 12)
			insp.add_child(ih)
			ih.add_child(UIFactory.make_club_crest(sc.get("primary_color", UITokens.COL_INFO), sc.get("secondary_color", Color.WHITE), 44))
			var iv := VBoxContainer.new()
			iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iv.add_theme_constant_override("separation", 4)
			ih.add_child(iv)
			iv.add_child(UIFactory.make_label("%s — เมือง%s (ดิวิชั่น %d)" % [str(sc["name"]), str(scity["name"]), view_div], 16, UITokens.COL_GOLD))
			iv.add_child(UIFactory.make_body_label(
				"พลังรวม: %d (รุก %d | รับ %d) • สนาม Lv.%d • ศรัทธาแฟนบอล %d%%\nผลงาน: แข่ง %d | ชนะ %d เสมอ %d แพ้ %d | ได้-เสีย %d:%d | %d แต้ม" % [
					int(sc.get("strength", 55)), int(sc.get("attack", 55)), int(sc.get("defense", 55)),
					int(sc.get("stadium_level", 1)), int(sc.get("fan_loyalty", 50)),
					int(sc.get("played", 0)), int(sc.get("won", 0)), int(sc.get("drawn", 0)), int(sc.get("lost", 0)),
					int(sc.get("gf", 0)), int(sc.get("ga", 0)), int(sc.get("pts", 0))
				],
				13, UITokens.TEXT_PRIMARY
			))
			var close_insp := UIFactory.make_button("ซ่อน", UITokens.BG_ELEVATED, 48, 13)
			close_insp.custom_minimum_size.x = 76
			close_insp.pressed.connect(func() -> void:
				state["selected_league_club"] = ""
				AudioManager.play_sfx("sfx_click")
				on_refresh.call()
			)
			ih.add_child(close_insp)

	for i in range(table.size()):
		var c: Dictionary = table[i]
		var cid: String = str(c["id"])
		var rank: int = i + 1
		var is_mine: bool = cid == GameState.current_club_id
		var is_sel: bool = cid == sel_cid
		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var col: Color = UITokens.COL_GOLD if is_mine else (UITokens.COL_SUCCESS if rank <= 3 and view_div > 1 else (UITokens.COL_DANGER if rank >= 18 and view_div < 6 else UITokens.TEXT_PRIMARY))

		var row_btn := Button.new()
		row_btn.custom_minimum_size = Vector2(0, 50)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var bg_c: Color = Color(0.14, 0.21, 0.32, 0.94) if (is_mine or is_sel) else UITokens.BG_SURFACE
		var bd_c: Color = UITokens.COL_INFO if is_sel else (col if is_mine else UITokens.BORDER_SUBTLE)
		row_btn.add_theme_stylebox_override("normal", UIFactory.make_panel_style(bg_c, bd_c, 8, 8, false, 2 if is_sel else 1))
		row_btn.add_theme_stylebox_override("hover", UIFactory.make_panel_style(bg_c.lightened(0.08), UITokens.COL_GOLD, 8, 8, false, 2))
		row_btn.add_theme_stylebox_override("pressed", UIFactory.make_panel_style(bg_c.darkened(0.08), UITokens.COL_GOLD, 8, 8, false, 2))
		row_btn.add_theme_stylebox_override("focus", UIFactory.make_panel_style(bg_c, UITokens.COL_GOLD, 8, 8, false, 2))
		row_btn.pressed.connect(func() -> void:
			state["selected_league_club"] = "" if is_sel else cid
			AudioManager.play_sfx("sfx_click")
			on_refresh.call()
		)
		box.add_child(row_btn)

		var rh := HBoxContainer.new()
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rh.offset_left = 10
		rh.offset_right = -10
		rh.add_theme_constant_override("separation", 10)
		row_btn.add_child(rh)

		var rank_l := UIFactory.make_label("%02d" % rank, 15, col, HORIZONTAL_ALIGNMENT_CENTER)
		rank_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rank_l.custom_minimum_size.x = 30
		rh.add_child(rank_l)

		var crest := UIFactory.make_club_crest(c.get("primary_color", UITokens.COL_INFO), c.get("secondary_color", Color.WHITE), 28)
		crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rh.add_child(crest)

		var name_l := UIFactory.make_label(
			"%s (%s)%s" % [str(c["name"]), str(city["name"]), " [ทีมคุณ]" if is_mine else ""],
			14, col
		)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rh.add_child(name_l)

		var stat_l := UIFactory.make_label(
			"แข่ง %d | %d-%d-%d | %d:%d | %d แต้ม" % [
				int(c["played"]), int(c["won"]), int(c["drawn"]), int(c["lost"]),
				int(c["gf"]), int(c["ga"]), int(c["pts"])
			],
			13, col, HORIZONTAL_ALIGNMENT_RIGHT
		)
		stat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(stat_l)


static func _build_settings_news_view(box: VBoxContainer, on_msg: Callable, on_refresh: Callable, on_title: Callable) -> void:
	box.add_child(UIFactory.make_section_header(
		"ตั้งค่าระบบ เสียง 7 หมวด การเข้าถึง & สำรองเซฟ",
		"ปรับเสียงแยกหมวด กราฟิก เฟรมเรต ขนาดตัวอักษร สั่นกล้อง แถบวัด FPS และสำรอง/กู้คืนเซฟ",
		UITokens.COL_GOLD, "settings"
	))

	# 1. Quick System Controls (Input, Graphics, FPS)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	box.add_child(r1)

	var input_lbl: String = "โหมดควบคุม: คีย์บอร์ด & เมาส์" if EditionConfig.is_pc_extended() else "โหมดควบคุม: จอสัมผัส (มือถือ)"
	var ed_b := UIFactory.make_button(input_lbl, UITokens.COL_INFO, 48, 14, "settings")
	ed_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_b.pressed.connect(func() -> void:
		var nxt: EditionConfig.Edition = EditionConfig.Edition.PC_EXTENDED if EditionConfig.is_mobile_edition() else EditionConfig.Edition.MOBILE
		EditionConfig.set_edition(nxt)
		SettingsManager.save_settings()
		AudioManager.play_sfx("sfx_click")
		on_msg.call("เปลี่ยนโหมดควบคุมเป็น %s แล้ว" % ("คีย์บอร์ด & เมาส์" if EditionConfig.is_pc_extended() else "จอสัมผัส (มือถือ)"), true)
		on_refresh.call()
	)
	r1.add_child(ed_b)

	var gfx_b := UIFactory.make_button("กราฟิก: " + SettingsManager.get_graphics_name(), UITokens.BG_ELEVATED.lightened(0.15), 48, 14, "star")
	gfx_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gfx_b.pressed.connect(func() -> void:
		SettingsManager.set_graphics_quality((SettingsManager.graphics_quality + 1) % 3)
		AudioManager.play_sfx("sfx_click")
		on_msg.call("ปรับกราฟิกเป็น %s แล้ว" % SettingsManager.get_graphics_name(), true)
		on_refresh.call()
	)
	r1.add_child(gfx_b)

	var fps_b := UIFactory.make_button("เฟรมเรต: " + SettingsManager.get_fps_label(), UITokens.BG_ELEVATED.lightened(0.15), 48, 14, "speed")
	fps_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_b.pressed.connect(func() -> void:
		SettingsManager.toggle_target_fps()
		AudioManager.play_sfx("sfx_click")
		on_msg.call("ตั้งค่าเฟรมเรตเป็น %s แล้ว" % SettingsManager.get_fps_label(), true)
		on_refresh.call()
	)
	r1.add_child(fps_b)

	# 2. Accessibility & Profiling Row (Text Scale, Screen Shake, Perf HUD)
	var r_acc := HBoxContainer.new()
	r_acc.add_theme_constant_override("separation", 10)
	box.add_child(r_acc)

	var scale_b := UIFactory.make_button("ขนาดตัวอักษร: " + SettingsManager.get_text_scale_label(), UITokens.BG_ELEVATED.lightened(0.12), 48, 14, "settings")
	scale_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_b.pressed.connect(func() -> void:
		SettingsManager.cycle_ui_text_scale()
		AudioManager.play_sfx("sfx_click")
		on_msg.call("ปรับขนาดตัวอักษรเป็น %s แล้ว" % SettingsManager.get_text_scale_label(), true)
		on_refresh.call()
	)
	r_acc.add_child(scale_b)

	var shake_b := UIFactory.make_button("สั่นกล้อง: " + ("เปิด" if SettingsManager.screen_shake_enabled else "ปิด"), UITokens.BG_ELEVATED.lightened(0.12), 48, 14, "stadium")
	shake_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shake_b.pressed.connect(func() -> void:
		SettingsManager.toggle_screen_shake()
		AudioManager.play_sfx("sfx_click")
		on_msg.call("ตั้งค่าการสั่นกล้อง: %s" % ("เปิด" if SettingsManager.screen_shake_enabled else "ปิด (ลดอาการเวียนหัว)"), true)
		on_refresh.call()
	)
	r_acc.add_child(shake_b)

	var perf_b := UIFactory.make_button("แถบวัด FPS: " + ("เปิด" if SettingsManager.show_perf_overlay else "ปิด"), UITokens.BG_ELEVATED.lightened(0.12), 48, 14, "speed")
	perf_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	perf_b.pressed.connect(func() -> void:
		SettingsManager.toggle_perf_overlay()
		AudioManager.play_sfx("sfx_click")
		on_msg.call("แถบวัดประสิทธิภาพ (FPS/ms/RAM): %s" % ("เปิดใช้งานแล้ว" if SettingsManager.show_perf_overlay else "ปิดแล้ว"), true)
		on_refresh.call()
	)
	r_acc.add_child(perf_b)

	# 3. Save / Atomic Backup / Restore / Role Transition / Title
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	box.add_child(r2)

	var save_b := UIFactory.make_button("บันทึกเซฟ (Atomic)", UITokens.COL_SUCCESS, 48, 14, "save")
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_b.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_game()
		AudioManager.play_sfx("sfx_notify" if ok else "sfx_gift_reject")
		on_msg.call("บันทึกเกมแบบปลอดภัย (พร้อมไฟล์ .bak) สำเร็จ!" if ok else "บันทึกไม่สำเร็จ", ok)
	)
	r2.add_child(save_b)

	var exp_b := UIFactory.make_button("สำรองไฟล์เซฟ", UITokens.COL_INFO, 48, 14, "save")
	exp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_b.pressed.connect(func() -> void:
		var res: Dictionary = SaveManager.export_backup_file()
		AudioManager.play_sfx("sfx_notify" if bool(res["ok"]) else "sfx_gift_reject")
		on_msg.call(str(res["message"]), bool(res["ok"]))
		on_refresh.call()
	)
	r2.add_child(exp_b)

	var imp_b := UIFactory.make_button("กู้คืนเซฟสำรอง", UITokens.COL_WARNING if SaveManager.has_export_backup() else UITokens.BG_ELEVATED, 48, 14, "check")
	imp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_b.pressed.connect(func() -> void:
		var res: Dictionary = SaveManager.import_backup_file()
		AudioManager.play_sfx("sfx_notify" if bool(res["ok"]) else "sfx_gift_reject")
		on_msg.call(str(res["message"]), bool(res["ok"]))
		on_refresh.call()
	)
	r2.add_child(imp_b)

	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 10)
	box.add_child(r3)

	if GameState.role == "player":
		var ret_b := UIFactory.make_button("อำลาสนาม -> ผันตัวเป็นโค้ช", UITokens.COL_WARNING, 48, 14, "coach")
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.pressed.connect(func() -> void:
			GameState.role = "coach"
			CharacterGenerator.sync_cast_for_role_transition(GameState.cast, "coach", GameState.get_current_club())
			GameState.add_news("ประกาศแขวนสตั๊ดและผันตัวเป็นหัวหน้าโค้ชต่อทันที!")
			SaveManager.save_game()
			EventBus.stats_updated.emit()
			AudioManager.play_sfx("sfx_notify")
			on_msg.call("เปลี่ยนบทบาทจากนักเตะเป็นโค้ชผู้จัดการทีมแล้ว!", true)
			on_refresh.call()
		)
		r3.add_child(ret_b)

	var title_b := UIFactory.make_button("กลับหน้าหลัก", UITokens.COL_DANGER, 48, 15, "back")
	title_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_b.pressed.connect(func() -> void:
		SaveManager.save_game()
		on_title.call()
	)
	r3.add_child(title_b)

	# 4. Embedded 7-Channel Granular Audio Mixer
	box.add_child(UIFactory.make_section_header(
		"ตั้งค่าเสียงละเอียด (7 หมวด)",
		"ปรับลด/เพิ่มเสียงเพลง บรรยากาศสนาม เสียงแข่ง เสียงชีวิต และเสียงปุ่ม UI แยกอิสระพร้อมปุ่มทดสอบ",
		UITokens.COL_INFO, "audio"
	))
	AudioSettingsPanel.build_embedded(box)

	# 5. News Feed
	box.add_child(UIFactory.make_label("ข่าวสารล่าสุดในลีกและสโมสร", UITokens.FONT_H3, UITokens.COL_GOLD))
	for line: String in GameState.news_feed:
		var np := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_SUBTLE, 8, 8)
		np.add_child(UIFactory.make_body_label(line, UITokens.FONT_SUB, UITokens.TEXT_PRIMARY))
		box.add_child(np)
