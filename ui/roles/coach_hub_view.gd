class_name CoachHubView
extends RefCounted
## FC 26 Coach Career Hub Views:
## - coach_home: Club KPI tiles, Next Objective, Next Match + Advance Day, Team Training Drills, Weekly Dilemma
## - coach_tactics: Visual 2D Pitch Formation Board, 4 tactical selectors, live tactical bonus, Squad Starter/Bench toggle
## - coach_squad_scout: Locker-room Talk, Board Extra Budget Request, Scouting Network (div filter + scout + sign)


class PitchBoardControl extends Control:
	signal token_clicked(slot_idx: int, player_data: Dictionary)

	var formation_id: int = 0
	var side_size: int = 5
	var starters: Array[Dictionary] = []
	var accent_color: Color = UITokens.ROLE_COACH_ACCENT
	var selected_slot: int = -1
	var _token_centers: Array[Vector2] = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, 230)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		var tap_pos := Vector2(-999.0, -999.0)
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tap_pos = event.position
		elif event is InputEventScreenTouch and event.pressed:
			tap_pos = event.position
		else:
			return
		for i in range(_token_centers.size()):
			if tap_pos.distance_to(_token_centers[i]) <= 28.0:
				selected_slot = i
				queue_redraw()
				var pdata: Dictionary = starters[i] if i < starters.size() else {}
				token_clicked.emit(i, pdata)
				accept_event()
				return

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x < 10.0 or r.size.y < 10.0:
			return

		# Pitch grass stripes
		var stripes: int = 8
		var sw: float = r.size.x / float(stripes)
		for i in range(stripes):
			var c: Color = Color(0.09, 0.34, 0.17) if i % 2 == 0 else Color(0.11, 0.39, 0.20)
			draw_rect(Rect2(i * sw, 0.0, sw + 1.0, r.size.y), c, true)

		# Pitch markings
		var line_col := Color(0.88, 0.96, 0.90, 0.65)
		var pad: float = 10.0
		var inner := Rect2(pad, pad, r.size.x - pad * 2.0, r.size.y - pad * 2.0)
		draw_rect(inner, line_col, false, 2.0)
		var mid_x: float = r.size.x * 0.5
		var mid_y: float = r.size.y * 0.5
		draw_line(Vector2(mid_x, pad), Vector2(mid_x, r.size.y - pad), line_col, 2.0)
		draw_arc(Vector2(mid_x, mid_y), minf(inner.size.x, inner.size.y) * 0.18, 0.0, TAU, 32, line_col, 2.0)

		# Penalty areas
		var box_w: float = inner.size.x * 0.14
		var box_h: float = inner.size.y * 0.46
		draw_rect(Rect2(pad, mid_y - box_h * 0.5, box_w, box_h), line_col, false, 2.0)
		draw_rect(Rect2(r.size.x - pad - box_w, mid_y - box_h * 0.5, box_w, box_h), line_col, false, 2.0)

		# Formation tokens using TacticsEngine.get_formation_pitch_normalized
		var norm_pts: Array[Vector2] = TacticsEngine.get_formation_pitch_normalized(formation_id, side_size)
		var slot_pos: Array[String] = TacticsEngine.get_formation_slot_positions(formation_id, side_size)
		var font: Font = ThemeDB.fallback_font
		_token_centers.clear()
		for i in range(norm_pts.size()):
			var np: Vector2 = norm_pts[i]
			var px: float = inner.position.x + np.x * inner.size.x
			var py: float = inner.position.y + np.y * inner.size.y
			var center := Vector2(px, py)
			_token_centers.append(center)
			var is_gk: bool = i == 0
			var is_sel: bool = i == selected_slot
			var fill: Color = UITokens.COL_GOLD if is_gk else accent_color
			draw_circle(center, 21.0 if is_sel else 18.0, UITokens.COL_GOLD if is_sel else Color(0.03, 0.05, 0.09, 0.85))
			draw_circle(center, 15.0, fill)
			draw_arc(center, 16.0, 0.0, TAU, 24, Color.WHITE, 2.5 if is_sel else 2.0)

			var pos_txt: String = slot_pos[i] if i < slot_pos.size() else "MF"
			var label_txt: String = pos_txt
			if i < starters.size():
				var sp: Dictionary = starters[i]
				var ovr: int = int(sp.get("overall", 60))
				label_txt = "%s %d" % [str(sp.get("position", pos_txt)), ovr]
			if font != null:
				draw_string(font, center + Vector2(-24.0, 30.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 12, Color.WHITE)


static func render_home(box: VBoxContainer, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_COACH_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var board: Dictionary = GameState.get_npc("npc_board")
	var rank: int = LeagueSimulator.get_club_rank(GameState.clubs, GameState.current_club_id, int(club.get("division", 6)))

	box.add_child(UIFactory.make_section_header(
		"ศูนย์บัญชาการโค้ช — %s (ดิวิชั่น %d)" % [str(club.get("name", "-")), int(club.get("division", 6))],
		"คุมซ้อมทั้งทีม ปรับแท็กติก ตรวจความเชื่อมั่นบอร์ด และเตรียมความพร้อมก่อนลงคุมข้างสนาม 2.5D",
		accent, "coach"
	))

	# 1. Four Club KPI Tiles
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 10)
	box.add_child(kpi_row)

	var k1 := UIFactory.make_kpi_tile("อันดับลีก", "#%d / 20" % maxi(1, rank), UITokens.COL_GOLD, "%d แต้ม" % int(club.get("pts", 0)), "trophy")
	k1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k1)

	var b_trust: int = int(board.get("trust", 15))
	var k2 := UIFactory.make_kpi_tile("ความเชื่อมั่นบอร์ด", "%d" % b_trust, UITokens.COL_SUCCESS if b_trust >= 15 else (UITokens.COL_WARNING if b_trust >= -10 else UITokens.COL_DANGER), "ต้อง >= -15 เพื่อขอซื้อตัว", "board")
	k2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k2)

	var k3 := UIFactory.make_kpi_tile("พลังทีมรวม", "%d" % int(club.get("strength", 60)), accent, "รุก %d | รับ %d" % [int(club.get("attack", 60)), int(club.get("defense", 60))], "tactics")
	k3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k3)

	var k4 := UIFactory.make_kpi_tile("งบซื้อตัวสโมสร", "%d บ." % int(club.get("club_cash", 0)), UITokens.COL_SUCCESS if int(club.get("club_cash", 0)) >= 0 else UITokens.COL_DANGER, "คลังที่บอร์ดจัดสรร", "money")
	k4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k4)

	# 2. Next Objective Banner (interactive!)
	var obj: Dictionary = RoleSystem.get_next_objective(GameState)
	var obj_col: Color = UITokens.COL_DANGER if str(obj.get("urgency", "")) == "danger" else (UITokens.COL_WARNING if str(obj.get("urgency", "")) == "warn" else accent)
	var obj_card := UIFactory.make_accent_card(obj_col, 12)
	box.add_child(obj_card)
	var oh := HBoxContainer.new()
	oh.add_theme_constant_override("separation", 10)
	obj_card.add_child(oh)
	var ov := VBoxContainer.new()
	ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ov.add_theme_constant_override("separation", 4)
	oh.add_child(ov)
	ov.add_child(UIFactory.make_label("ภารกิจโค้ชถัดไป", UITokens.FONT_H3, obj_col))
	ov.add_child(UIFactory.make_body_label(str(obj.get("text", "")), UITokens.FONT_BODY, UITokens.TEXT_PRIMARY))
	var obj_tab: String = str(obj.get("hub_tab", "coach_tactics"))
	var obj_zone: String = str(obj.get("target_zone", ""))
	var go_obj_b := UIFactory.make_button("ไปทำเลย →", obj_col, 48, 14, "play")
	go_obj_b.custom_minimum_size.x = 148
	go_obj_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_tab")
		if obj_zone == "zone_stadium" and state.has("_start_match"):
			(state["_start_match"] as Callable).call()
		elif state.has("_open_tab"):
			(state["_open_tab"] as Callable).call(obj_tab)
	)
	oh.add_child(go_obj_b)

	# 3. Weekly Dilemma Card (if active)
	if not GameState.pending_dilemma.is_empty():
		_append_dilemma_card(box, accent, on_msg, on_refresh)

	# 4. Team Training Drills
	var tr_card := UIFactory.make_card(UITokens.BG_CARD, UITokens.BORDER_SUBTLE, 12)
	box.add_child(tr_card)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tr_card.add_child(tv)
	tv.add_child(UIFactory.make_label("คุมซ้อมทั้งทีม (เพิ่มพลังทีมและขวัญกำลังใจห้องแต่งตัว)", UITokens.FONT_H3, UITokens.COL_GOLD))

	var drill_row := HBoxContainer.new()
	drill_row.add_theme_constant_override("separation", 10)
	tv.add_child(drill_row)
	var drills: Array[Dictionary] = [
		{"id": "attack", "label": "ซ้อมเกมรุก (+2 Attack)", "col": UITokens.COL_WARNING},
		{"id": "defense", "label": "ซ้อมเกมรับ (+2 Defense)", "col": accent},
		{"id": "teamwork", "label": "ซ้อมทีมเวิร์ก (+กำลังใจทีม)", "col": UITokens.COL_SUCCESS},
	]
	for d: Dictionary in drills:
		var did: String = str(d["id"])
		var b := UIFactory.make_button(str(d["label"]), d["col"], 48, 14, "whistle")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.do_team_training(did)
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		drill_row.add_child(b)

	# 5. Next Match + Play Match + Advance Day Card
	var fix: Dictionary = GameState.get_current_fixture()
	var m_card := UIFactory.make_accent_card(UITokens.COL_GOLD, 12)
	box.add_child(m_card)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 10)
	m_card.add_child(mh)
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 4)
	mh.add_child(mv)
	mv.add_child(UIFactory.make_label("นัดถัดไป • สัปดาห์ที่ %d (%s)" % [GameState.week, GameState.get_day_label()], UITokens.FONT_H3, UITokens.COL_GOLD))
	if not fix.is_empty():
		var hc: Dictionary = GameState.clubs_by_id.get(str(fix.get("home_id", "")), {})
		var ac: Dictionary = GameState.clubs_by_id.get(str(fix.get("away_id", "")), {})
		mv.add_child(UIFactory.make_body_label("%s  VS  %s" % [str(hc.get("name", "-")), str(ac.get("name", "-"))], UITokens.FONT_BODY, UITokens.TEXT_PRIMARY))
	else:
		mv.add_child(UIFactory.make_body_label("ไม่มีตารางแข่งขันสัปดาห์นี้", UITokens.FONT_SUB, UITokens.TEXT_MUTED))

	if not fix.is_empty() and not GameState.match_played_this_week and state.has("_start_match"):
		var play_b := UIFactory.make_button("คุมข้างสนามเลย!", UITokens.COL_SUCCESS, 48, 14, "stadium")
		play_b.custom_minimum_size.x = 165
		play_b.pressed.connect(func() -> void:
			(state["_start_match"] as Callable).call()
		)
		mh.add_child(play_b)

	var adv_b := UIFactory.make_button("เลื่อนวันถัดไป", accent, 48, 15, "calendar")
	adv_b.custom_minimum_size.x = 160
	adv_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_sleep()
		var ok: bool = bool(r.get("ok", true))
		var msg: String = "เข้าสู่วันใหม่เรียบร้อย (สัปดาห์ที่ %d %s)" % [GameState.week, GameState.get_day_label()] if ok else str(r.get("message", ""))
		on_msg.call(msg, ok)
		on_refresh.call()
	)
	mh.add_child(adv_b)


static func render_tactics(box: VBoxContainer, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_COACH_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var is_pc: bool = EditionConfig.is_pc_extended()

	box.add_child(UIFactory.make_section_header(
		"แท็กติก & จัดทัพ 2D — %s" % str(club.get("name", "-")),
		"แตะตัวนักเตะบนกระดาน 2D เพื่อตรวจสถานะ หรือปรับแผน Formation, สไตล์จ่ายบอล, เกมรุก-รับ และเพรสซิ่ง",
		accent, "tactics"
	))

	# 1. Visual 2D Pitch Formation Board (clickable tokens!)
	var pitch_card := UIFactory.make_accent_card(accent, 12)
	box.add_child(pitch_card)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pitch_card.add_child(pv)

	var f_id: int = int(GameState.tactics.get("formation", 0))
	var m_id: int = int(GameState.tactics.get("mentality", 1))
	var ps_id: int = int(GameState.tactics.get("pass_style", 1))
	var pr_id: int = int(GameState.tactics.get("pressing", 1))

	var starters: Array[Dictionary] = _collect_starters_ordered()
	var board_ctrl := PitchBoardControl.new()
	board_ctrl.formation_id = f_id
	board_ctrl.side_size = EditionConfig.get_default_match_side_size()
	board_ctrl.starters = starters
	board_ctrl.accent_color = accent
	board_ctrl.selected_slot = int(state.get("selected_pitch_slot", -1))
	board_ctrl.token_clicked.connect(func(slot_idx: int, pdata: Dictionary) -> void:
		state["selected_pitch_slot"] = slot_idx
		AudioManager.play_sfx("sfx_click")
		if pdata.is_empty():
			on_msg.call("ตำแหน่งที่ %d ยังว่าง — กดเลือกตัวจริงด้านล่างเพื่อจัดลงตำแหน่งนี้" % (slot_idx + 1), true)
		else:
			on_msg.call("ตำแหน่ง %s: %s (OVR %d | กำลังใจ %d%% | สไตล์: %s)" % [
				str(pdata.get("position", "MF")), str(pdata.get("name", "-")),
				int(pdata.get("overall", 60)), int(pdata.get("morale", 65)),
				str(pdata.get("instruction", "balanced"))
			], true)
	)
	pv.add_child(board_ctrl)

	# 2. Four Tactical Selectors (2x2 Grid, all >= 48px, with feedback + save!)
	var sel_grid := GridContainer.new()
	sel_grid.columns = 2
	sel_grid.add_theme_constant_override("h_separation", 10)
	sel_grid.add_theme_constant_override("v_separation", 8)
	pv.add_child(sel_grid)

	var f_btn := UIFactory.make_button("แผนการเล่น: %s" % TacticsEngine.FORMATIONS[f_id], accent, 48, 14, "tactics")
	f_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_btn.pressed.connect(func() -> void:
		var nf: int = (f_id + 1) % TacticsEngine.FORMATIONS.size()
		GameState.tactics["formation"] = nf
		SaveManager.save_game()
		EventBus.stats_updated.emit()
		AudioManager.play_sfx("sfx_tab")
		on_msg.call("เปลี่ยนแผนการเล่นเป็น %s แล้ว" % TacticsEngine.FORMATIONS[nf], true)
		on_refresh.call()
	)
	sel_grid.add_child(f_btn)

	var m_btn := UIFactory.make_button("สไตล์เกม: %s" % TacticsEngine.MENTALITIES[m_id], UITokens.COL_SUCCESS, 48, 14, "speed")
	m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.pressed.connect(func() -> void:
		var nm: int = (m_id + 1) % TacticsEngine.MENTALITIES.size()
		GameState.tactics["mentality"] = nm
		SaveManager.save_game()
		EventBus.stats_updated.emit()
		AudioManager.play_sfx("sfx_tab")
		on_msg.call("ปรับสไตล์เกมเป็น '%s' แล้ว" % TacticsEngine.MENTALITIES[nm], true)
		on_refresh.call()
	)
	sel_grid.add_child(m_btn)

	var ps_btn := UIFactory.make_button("สไตล์จ่ายบอล: %s" % TacticsEngine.PASS_STYLES[ps_id], UITokens.COL_INFO, 48, 14, "ball")
	ps_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ps_btn.pressed.connect(func() -> void:
		var nps: int = (ps_id + 1) % TacticsEngine.PASS_STYLES.size()
		GameState.tactics["pass_style"] = nps
		SaveManager.save_game()
		EventBus.stats_updated.emit()
		AudioManager.play_sfx("sfx_tab")
		on_msg.call("ปรับสไตล์จ่ายบอลเป็น '%s' แล้ว" % TacticsEngine.PASS_STYLES[nps], true)
		on_refresh.call()
	)
	sel_grid.add_child(ps_btn)

	var pr_btn := UIFactory.make_button("เพรสซิ่ง: %s" % TacticsEngine.PRESS_STYLES[pr_id], UITokens.COL_WARNING, 48, 14, "whistle")
	pr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_btn.pressed.connect(func() -> void:
		var npr: int = (pr_id + 1) % TacticsEngine.PRESS_STYLES.size()
		GameState.tactics["pressing"] = npr
		SaveManager.save_game()
		EventBus.stats_updated.emit()
		AudioManager.play_sfx("sfx_tab")
		on_msg.call("ปรับระดับเพรสซิ่งเป็น '%s' แล้ว" % TacticsEngine.PRESS_STYLES[npr], true)
		on_refresh.call()
	)
	sel_grid.add_child(pr_btn)

	# 3. Live Tactical Bonus Readout
	var bonus: Dictionary = TacticsEngine.compute_tactical_bonus(GameState.tactics, GameState.cast, is_pc)
	pv.add_child(UIFactory.make_body_label(
		"ผลรวมแท็กติก: เกมรุก %+.1f | เกมรับ %+.1f | ครองบอล %+.0f%% | อัตราเผาแรง x%.2f | ตัวจริงที่เลือก: %d คน" % [
			float(bonus["atk_mod"]), float(bonus["def_mod"]), float(bonus.get("possession_mod", 0.0)) * 100.0,
			float(bonus["stamina_drain"]), starters.size()
		],
		UITokens.FONT_SUB, UITokens.COL_GOLD
	))

	# 4. Squad Starter / Bench List
	box.add_child(UIFactory.make_label("รายชื่อนักเตะในทีม (สลับตัวจริง / ม้านั่งสำรอง)", UITokens.FONT_H3, UITokens.COL_GOLD))
	for npc: Dictionary in GameState.cast:
		if str(npc.get("role", "")) != "TEAMMATE" or bool(npc.get("retired", false)):
			continue
		var is_starter: bool = bool(npc.get("is_starter", false))
		var sp := UIFactory.make_accent_card(UITokens.COL_SUCCESS if is_starter else UITokens.BORDER_SUBTLE, 10)
		box.add_child(sp)
		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 10)
		sp.add_child(sh)

		var lbl := UIFactory.make_body_label(
			"%s [%s | OVR %d] — %s\nนิสัย: %s | ความสัมพันธ์: %d | กำลังใจ: %d%%" % [
				str(npc["name"]), str(npc.get("position", "MF")), int(npc.get("overall", 60)),
				"ตัวจริง" if is_starter else "ม้านั่งสำรอง",
				", ".join(npc.get("traits", [])), SocialEngine.get_overall_bond(npc), int(npc.get("morale", 65))
			],
			UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
		)
		sh.add_child(lbl)

		var nid: String = str(npc["id"])
		var tog_b := UIFactory.make_button("ดรอปสำรอง" if is_starter else "ส่งตัวจริง", UITokens.COL_WARNING if is_starter else UITokens.COL_SUCCESS, 48, 14, "check")
		tog_b.custom_minimum_size.x = 132
		tog_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.toggle_squad_starter(nid)
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		sh.add_child(tog_b)

		if is_pc and EditionConfig.has_individual_instructions():
			var cur_in: String = str(npc.get("instruction", "balanced"))
			var in_b := UIFactory.make_button("คำสั่ง: " + cur_in, accent, 48, 13)
			in_b.custom_minimum_size.x = 152
			in_b.pressed.connect(func() -> void:
				var ids: Array[String] = ["balanced", "stay_forward", "playmaker", "shoot_on_sight", "mark_tight"]
				npc["instruction"] = ids[(ids.find(cur_in) + 1) % ids.size()]
				on_msg.call("ตั้งคำสั่งรายบุคคล %s -> %s" % [str(npc["name"]), str(npc["instruction"])], true)
				on_refresh.call()
			)
			sh.add_child(in_b)


static func render_squad_scout(box: VBoxContainer, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_COACH_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var board: Dictionary = GameState.get_npc("npc_board")

	box.add_child(UIFactory.make_section_header(
		"ห้องแต่งตัว & เครือข่ายแมวมอง",
		"พูดคุยปลุกใจลูกทีม ขอเพิ่มงบเสริมทัพจากบอร์ด และส่งแมวมองส่องนักเตะ 6 ดิวิชั่น",
		accent, "scout"
	))

	# 1. Board Budget Request Card
	var bp := UIFactory.make_accent_card(UITokens.COL_GOLD, 12)
	box.add_child(bp)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bp.add_child(bh)
	bh.add_child(UIFactory.make_body_label(
		"งบซื้อตัวคงเหลือ: %d บ. | ความไว้ใจจากบอร์ด: %d (ต้อง >= 20 เพื่อขออัดฉีดงบเสริมทัพ)" % [
			int(club.get("club_cash", 0)), int(board.get("trust", 15))
		],
		UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
	))
	var req_b := UIFactory.make_button("ขอเพิ่มงบ (+2,200 บ.)", UITokens.COL_WARNING, 48, 14, "money")
	req_b.custom_minimum_size.x = 195
	req_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.request_board_extra_budget()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	bh.add_child(req_b)

	# 2. Squad Locker-Room Talk (Coach topics via SocialEngine)
	box.add_child(UIFactory.make_label("คุยห้องแต่งตัว & ผู้บริหาร (เลือกหัวข้อเพื่อปลุกใจหรือรายงานผลงาน)", UITokens.FONT_H3, UITokens.COL_GOLD))
	for npc: Dictionary in GameState.cast:
		var nrole: String = str(npc.get("role", ""))
		if nrole != "TEAMMATE" and nrole != "BOARD" and nrole != "ASSISTANT":
			continue
		if bool(npc.get("retired", false)):
			continue
		var nid: String = str(npc["id"])
		var bond: int = SocialEngine.get_overall_bond(npc)
		var b_col: Color = UITokens.COL_SUCCESS if bond >= 25 else (UITokens.COL_GOLD if bond >= 0 else UITokens.COL_DANGER)
		var np := UIFactory.make_accent_card(b_col, 10)
		box.add_child(np)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 6)
		np.add_child(nv)
		var sub_txt: String = "กำลังใจ %d%% | ใจ %d (%s)" % [int(npc.get("morale", 65)), bond, SocialEngine.get_bond_label(npc)] if nrole == "TEAMMATE" else "ความไว้วางใจ %d (%s)" % [bond, SocialEngine.get_bond_label(npc)]
		nv.add_child(UIFactory.make_label("%s — %s" % [str(npc["name"]), sub_txt], 15, b_col))

		var t_flow := HFlowContainer.new()
		t_flow.add_theme_constant_override("h_separation", 8)
		t_flow.add_theme_constant_override("v_separation", 8)
		nv.add_child(t_flow)
		var topics: Array[Dictionary] = SocialEngine.get_available_topics("coach", npc)
		for t_item: Dictionary in topics:
			var tid: String = str(t_item["id"])
			var t_icon: String = str(t_item.get("icon_key", "team"))
			if t_icon in ["chat", "alert", "chart"]:
				t_icon = "warn" if t_icon == "alert" else "team"
			var tb := UIFactory.make_button(str(t_item["label"]), UITokens.BG_ELEVATED.lightened(0.1), 48, 13, t_icon)
			tb.custom_minimum_size.x = 185
			tb.pressed.connect(func() -> void:
				var r: Dictionary = GameState.talk_npc(nid, tid)
				on_msg.call("%s: \"%s\" (%+d)" % [str(npc["name"]), str(r.get("reply", "")), int(r.get("delta", 0))], int(r.get("delta", 0)) >= 0)
				on_refresh.call()
			)
			t_flow.add_child(tb)

	# 3. Scouting Network with Division Filter (0 = All, 1..6 = D1..D6)
	box.add_child(UIFactory.make_section_header(
		"เครือข่ายแมวมอง (Fog of War)",
		"ส่งแมวมองเปิดค่าพลังจริง (-250 บ.) แล้วเสนอบอร์ดอนุมัติซื้อตัวเข้าทีม",
		accent, "scout"
	))
	var scout_div: int = int(state.get("scout_div", 0))
	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	box.add_child(div_row)
	for d in range(0, 7):
		var d_val: int = d
		var lbl_txt: String = "ทั้งหมด" if d == 0 else "D%d" % d
		var db := UIFactory.make_button(lbl_txt, accent if scout_div == d else UITokens.BG_ELEVATED, 48, 14)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.pressed.connect(func() -> void:
			state["scout_div"] = d_val
			AudioManager.play_sfx("sfx_tab")
			on_refresh.call()
		)
		div_row.add_child(db)

	var shown: int = 0
	for sc: Dictionary in GameState.scout_pool:
		if scout_div > 0 and int(sc.get("division", 6)) != scout_div:
			continue
		if shown >= 15:
			break
		shown += 1
		var scp := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_SUBTLE, 10)
		box.add_child(scp)
		var sch := HBoxContainer.new()
		sch.add_theme_constant_override("separation", 10)
		scp.add_child(sch)

		var scouted: bool = bool(sc.get("scouted", false))
		var st_txt: String = "พลังจริง OVR %d | นิสัย: %s" % [int(sc["overall"]), ", ".join(sc["traits"])] if scouted else "Fog of War: ประเมิน %d-%d (ยังไม่สเกาท์)" % [int(sc["est_min"]), int(sc["est_max"])]
		sch.add_child(UIFactory.make_body_label(
			"%s [%s | อายุ %d] — %s (D%d เมือง%s)\n%s | ค่าตัว %d บ." % [
				str(sc["name"]), str(sc["position"]), int(sc["age"]),
				str(sc["club_name"]), int(sc["division"]), str(sc["city_name"]),
				st_txt, int(sc["value"])
			],
			UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
		))

		var sid: String = str(sc["id"])
		if not scouted:
			var sb := UIFactory.make_button("ส่งแมวมอง (-250)", accent, 48, 14, "scout")
			sb.custom_minimum_size.x = 165
			sb.pressed.connect(func() -> void:
				var r: Dictionary = GameState.scout_player(sid)
				on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
				on_refresh.call()
			)
			sch.add_child(sb)
		else:
			var buy_b := UIFactory.make_button("เสนอบอร์ดซื้อ (%d)" % int(sc["value"]), UITokens.COL_SUCCESS, 48, 14, "check")
			buy_b.custom_minimum_size.x = 185
			buy_b.pressed.connect(func() -> void:
				var r: Dictionary = GameState.sign_scouted_player(sid)
				on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
				on_refresh.call()
			)
			sch.add_child(buy_b)

	if shown == 0:
		box.add_child(UIFactory.make_body_label("ไม่พบนักเตะในดิวิชั่นที่เลือก ลองกด 'ทั้งหมด' เพื่อดูเป้าหมายอื่น", UITokens.FONT_SUB, UITokens.TEXT_MUTED))


static func _collect_starters_ordered() -> Array[Dictionary]:
	var gks: Array[Dictionary] = []
	var outfield: Array[Dictionary] = []
	for npc: Dictionary in GameState.cast:
		if str(npc.get("role", "")) != "TEAMMATE" or bool(npc.get("retired", false)):
			continue
		if not bool(npc.get("is_starter", false)):
			continue
		if str(npc.get("position", "")) == "GK":
			gks.append(npc)
		else:
			outfield.append(npc)
	var result: Array[Dictionary] = []
	result.append_array(gks)
	result.append_array(outfield)
	return result


static func _append_dilemma_card(box: VBoxContainer, accent: Color, on_msg: Callable, on_refresh: Callable) -> void:
	var dil: Dictionary = GameState.pending_dilemma
	var card := UIFactory.make_accent_card(UITokens.COL_WARNING, 12)
	box.add_child(card)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	card.add_child(dv)
	dv.add_child(UIFactory.make_label("วาระเร่งด่วนในทีม: %s" % str(dil.get("title", "")), UITokens.FONT_H3, UITokens.COL_GOLD))
	dv.add_child(UIFactory.make_body_label(str(dil.get("desc", "")), UITokens.FONT_SUB, UITokens.TEXT_PRIMARY))
	for opt: Dictionary in dil.get("options", []):
		var opt_copy: Dictionary = opt
		var ob := UIFactory.make_button(str(opt_copy.get("label", "ตัดสินใจ")), accent, 48, 14, "check")
		ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ob.pressed.connect(func() -> void:
			var summary: String = GameState.resolve_dilemma(opt_copy)
			on_msg.call(summary, true)
			on_refresh.call()
		)
		dv.add_child(ob)
