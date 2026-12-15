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
			AudioManager.play_sfx("sfx_tab")
			on_refresh.call()
		)
		div_row.add_child(b)

	box.add_child(UIFactory.make_section_header(
		"%s (ฤดูกาล %d • สัปดาห์ %d/%d)" % [WorldData.DIVISION_NAMES[view_div - 1], GameState.season, GameState.week, LeagueSimulator.ROUNDS_PER_SEASON],
		"อันดับ 1-3 สีเขียว = เลื่อนชั้น | อันดับ 18-20 สีแดง = ตกชั้น (ครบ 6 ดิวิชั่น 120 สโมสร)",
		UITokens.COL_GOLD, "trophy"
	))

	var table: Array[Dictionary] = LeagueSimulator.get_division_standings(GameState.clubs, view_div)
	for i in range(table.size()):
		var c: Dictionary = table[i]
		var rank: int = i + 1
		var is_mine: bool = str(c["id"]) == GameState.current_club_id
		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var col: Color = UITokens.COL_GOLD if is_mine else (UITokens.COL_SUCCESS if rank <= 3 and view_div > 1 else (UITokens.COL_DANGER if rank >= 18 and view_div < 6 else UITokens.TEXT_PRIMARY))

		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(
			Color(0.14, 0.21, 0.32, 0.92) if is_mine else UITokens.BG_SURFACE,
			col if is_mine else UITokens.BORDER_SUBTLE, 8, 8, false
		))
		box.add_child(rp)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		rp.add_child(rh)

		var rank_l := UIFactory.make_label("%02d" % rank, 15, col, HORIZONTAL_ALIGNMENT_CENTER)
		rank_l.custom_minimum_size.x = 30
		rh.add_child(rank_l)

		rh.add_child(UIFactory.make_club_crest(c.get("primary_color", UITokens.COL_INFO), c.get("secondary_color", Color.WHITE), 28))

		var name_l := UIFactory.make_body_label(
			"%s (%s)%s" % [str(c["name"]), str(city["name"]), " [สโมสรของคุณ]" if is_mine else ""],
			14, col
		)
		rh.add_child(name_l)

		var stat_l := UIFactory.make_label(
			"แข่ง %d | %d-%d-%d | %d:%d | %d แต้ม" % [
				int(c["played"]), int(c["won"]), int(c["drawn"]), int(c["lost"]),
				int(c["gf"]), int(c["ga"]), int(c["pts"])
			],
			13, col, HORIZONTAL_ALIGNMENT_RIGHT
		)
		rh.add_child(stat_l)


static func _build_settings_news_view(box: VBoxContainer, on_msg: Callable, on_refresh: Callable, on_title: Callable) -> void:
	box.add_child(UIFactory.make_section_header(
		"ตั้งค่าระบบ เสียง 7 หมวด & ข่าวสารลีก",
		"ปรับระดับเสียงแยกหมวดอย่างละเอียด คุณภาพกราฟิก รูปแบบการควบคุม บันทึกเซฟ และติดตามข่าวล่าสุด",
		UITokens.COL_GOLD, "settings"
	))

	# 1. Quick System Controls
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

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	box.add_child(r2)

	var save_b := UIFactory.make_button("บันทึกเซฟทันที", UITokens.COL_SUCCESS, 48, 15, "save")
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_b.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_game()
		AudioManager.play_sfx("sfx_notify" if ok else "sfx_gift_reject")
		on_msg.call("บันทึกเกมสำเร็จ!" if ok else "บันทึกไม่สำเร็จ", ok)
	)
	r2.add_child(save_b)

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
		r2.add_child(ret_b)

	var title_b := UIFactory.make_button("กลับหน้าหลัก", UITokens.COL_DANGER, 48, 15, "back")
	title_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_b.pressed.connect(func() -> void:
		SaveManager.save_game()
		on_title.call()
	)
	r2.add_child(title_b)

	# 2. Embedded 7-Channel Granular Audio Mixer
	box.add_child(UIFactory.make_section_header(
		"ตั้งค่าเสียงละเอียด (7 หมวด)",
		"ปรับลด/เพิ่มเสียงเพลง บรรยากาศสนาม เสียงแข่ง เสียงชีวิต และเสียงปุ่ม UI แยกอิสระพร้อมปุ่มทดสอบ",
		UITokens.COL_INFO, "audio"
	))
	AudioSettingsPanel.build_embedded(box)

	# 3. News Feed
	box.add_child(UIFactory.make_label("ข่าวสารล่าสุดในลีกและสโมสร", UITokens.FONT_H3, UITokens.COL_GOLD))
	for line: String in GameState.news_feed:
		var np := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_SUBTLE, 8, 8)
		np.add_child(UIFactory.make_body_label(line, UITokens.FONT_SUB, UITokens.TEXT_PRIMARY))
		box.add_child(np)
