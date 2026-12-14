class_name RoleViews
extends RefCounted
## Strictly role-separated UI view builders shared cleanly between:
## - MobilePhoneUI (compact diegetic smartphone app pages)
## - PCWorkstationUI (wide multi-column FM26-style desktop panes)
## Zero cross-role mixing: Player only sees Player powers; Coach only sees Coach powers;
## Board only sees Board powers — with explicit Inter-Role Connection cards!


static func render_page(
	page_id: String,
	container: VBoxContainer,
	is_pc: bool,
	state: Dictionary,
	on_msg: Callable,
	on_refresh: Callable,
	on_title: Callable
) -> void:
	for c in container.get_children():
		c.queue_free()

	match page_id:
		"career":
			_build_player_career(container, is_pc, on_msg, on_refresh)
		"tactics":
			_build_coach_tactics(container, is_pc, on_msg, on_refresh)
		"scouting":
			_build_coach_scouting(container, is_pc, state, on_msg, on_refresh)
		"finance":
			_build_board_finance(container, is_pc, on_msg, on_refresh)
		"contracts":
			_build_board_contracts(container, is_pc, on_msg, on_refresh)
		"social":
			_build_social_view(container, is_pc)
		"league":
			_build_league_view(container, is_pc, state, on_refresh)
		"life":
			_build_life_cities_view(container, is_pc, on_msg, on_refresh)
		_:
			_build_settings_news_view(container, is_pc, on_msg, on_refresh, on_title)


# ==============================================================================
# 1. PLAYER-ONLY VIEW (Personal Career, Coach Status, Board Wage, Transfer Offers)
# ==============================================================================

static func _build_player_career(box: VBoxContainer, is_pc: bool, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UIFactory.get_role_accent("player")
	var club: Dictionary = GameState.get_current_club()
	var coach: Dictionary = GameState.get_npc("npc_coach")
	var board: Dictionary = GameState.get_npc("npc_board")
	var sel: String = SocialEngine.compute_coach_selection(coach, GameState.fitness, GameState.morale) if not coach.is_empty() else "STARTER"
	var sel_thai: String = "ตัวจริง 11 คนแรก" if sel == "STARTER" else ("ตัวสำรอง (โค้ชยังไม่ไว้ใจ)" if sel == "BENCH_SUB" else "เสี่ยงโดนดรอป / ขึ้นบัญชีขาย!")

	box.add_child(UIFactory.make_section_header(
		"⚽ เส้นทางอาชีพนักเตะ — %s (อายุ %d ปี)" % [GameState.player_name, GameState.age],
		"บทบาทนักเตะ: คุณโฟกัสแค่ฝีเท้า ชีวิตส่วนตัว และความสัมพันธ์ (แท็กติกและงบสโมสรเป็นหน้าที่ของโค้ชและบอร์ด)",
		accent
	))

	# Split layout on PC, stacked cards on Mobile
	var grid: Container = HBoxContainer.new() if is_pc else VBoxContainer.new()
	grid.add_theme_constant_override("separation", 10)
	box.add_child(grid)

	# Card A: Personal Football Attributes
	var p1 := PanelContainer.new()
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, accent, 12, 12))
	grid.add_child(p1)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 6)
	p1.add_child(v1)
	v1.add_child(UIFactory.make_label("ค่าพลังนักเตะ & สถิติอาชีพ", 16, UIFactory.COL_GOLD))
	v1.add_child(UIFactory.make_label("• สปีด: %d  |  ยิงประตู: %d  |  จ่ายบอล: %d\n• ความอึด: %d  |  เกมรับ: %d  |  ความฟิต: %d%%\n• ลงสนาม: %d นัด | ยิง: %d | แอสซิสต์: %d | สตั๊ด Lv.%d" % [
		GameState.pace, GameState.shooting, GameState.passing,
		GameState.stamina_stat, GameState.defending, GameState.fitness,
		GameState.career_matches, GameState.career_goals, GameState.career_assists, GameState.boots_level
	], 14, UIFactory.COL_TEXT))

	# Card B: Standing with Coach & Board (Explicit Inter-Role Connection!)
	var p2 := PanelContainer.new()
	p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p2.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_BLUE, 12, 12))
	grid.add_child(p2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 6)
	p2.add_child(v2)
	v2.add_child(UIFactory.make_label("ความเชื่อมโยงกับโค้ช & บอร์ดสโมสร", 16, UIFactory.COL_GOLD))
	v2.add_child(UIFactory.make_label("• สโมสร: %s (ดิวิชั่น %d)\n• สถานะจากโค้ช: %s\n• ค่าเหนื่อยส่วนตัว: %d บาท/สัปดาห์\n• ความเชื่อใจจากบอร์ด: %d (ถ้าต่ำบอร์ดจะไม่ขึ้นเงินและอาจขายทิ้ง)" % [
		club["name"], int(club["division"]), sel_thai,
		int(club["player_weekly_wage"]), int(board.get("trust", 15))
	], 14, UIFactory.COL_TEXT))

	var raise_btn := UIFactory.make_button("💬 ยื่นขอขึ้นค่าเหนื่อยกับบอร์ดบริหาร (+22%)", accent, 46, 15)
	raise_btn.pressed.connect(func() -> void:
		var r: Dictionary = GameState.request_player_wage_raise()
		on_msg.call(str(r["message"]), bool(r["ok"]))
		on_refresh.call()
	)
	v2.add_child(raise_btn)

	# Transfer Offers from other cities!
	box.add_child(UIFactory.make_label("✈️ ข้อเสนอย้ายสโมสรข้ามเมือง (เลือกย้ายได้ — เมือง ที่พัก และเพื่อนร่วมทีมจะเปลี่ยนทั้งหมด!)", 16, UIFactory.COL_GOLD))
	var offers: Array[Dictionary] = GameState.get_player_transfer_offers()
	for c: Dictionary in offers:
		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var op := PanelContainer.new()
		op.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, UIFactory.COL_BORDER, 10, 10, false))
		box.add_child(op)
		var oh := HBoxContainer.new()
		oh.add_theme_constant_override("separation", 10)
		op.add_child(oh)
		var info := UIFactory.make_label("%s (ดิวิชั่น %d • เมือง%s)\nค่าเหนื่อยเสนอ: %d/สัปดาห์ | ค่าเช่าเมืองนี้: %d/สัปดาห์ | งานเสริม: %s" % [
			c["name"], int(c["division"]), city["name"], int(c["player_weekly_wage"]), int(city["rent_base"]), city["side_job_name"]
		], 14, UIFactory.COL_TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		oh.add_child(info)
		var cid: String = str(c["id"])
		var acc_btn := UIFactory.make_button("เซ็นย้ายทีม!", accent, 44, 14)
		acc_btn.custom_minimum_size = Vector2(130, 44)
		acc_btn.pressed.connect(func() -> void:
			var r: Dictionary = GameState.transfer_to_club(cid)
			on_msg.call(str(r["message"]), bool(r["ok"]))
			on_refresh.call()
		)
		oh.add_child(acc_btn)


# ==============================================================================
# 2. COACH-ONLY VIEWS (Tactics & Lineup + Scouting -> Propose to Board)
# ==============================================================================

static func _build_coach_tactics(box: VBoxContainer, is_pc: bool, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UIFactory.get_role_accent("coach")
	var club: Dictionary = GameState.get_current_club()
	box.add_child(UIFactory.make_section_header(
		"📋 แท็กติก & จัดทัพ — %s" % club["name"],
		"บทบาทโค้ช: วางแผนการเล่น จัดตัวจริง-สำรอง (การดรอปตัวหลักจะลดใจลูกทีม!)" + (" • โหมด PC ปลดล็อกคำสั่งรายบุคคล" if is_pc else ""),
		accent
	))

	# Tactical Controls Row
	var t_panel := PanelContainer.new()
	t_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, accent, 12, 12))
	box.add_child(t_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	t_panel.add_child(tv)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 8)
	tv.add_child(t_row)

	var f_btn := UIFactory.make_button("แผน: " + TacticsEngine.FORMATIONS[int(GameState.tactics["formation"])], accent, 46, 14)
	f_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_btn.pressed.connect(func() -> void:
		GameState.tactics["formation"] = (int(GameState.tactics["formation"]) + 1) % TacticsEngine.FORMATIONS.size()
		on_refresh.call()
	)
	t_row.add_child(f_btn)

	var m_btn := UIFactory.make_button("สไตล์: " + TacticsEngine.MENTALITIES[int(GameState.tactics["mentality"])], UIFactory.COL_GREEN, 46, 14)
	m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.pressed.connect(func() -> void:
		GameState.tactics["mentality"] = (int(GameState.tactics["mentality"]) + 1) % TacticsEngine.MENTALITIES.size()
		on_refresh.call()
	)
	t_row.add_child(m_btn)

	var p_btn := UIFactory.make_button("เพรสซิ่ง: " + TacticsEngine.PRESS_STYLES[int(GameState.tactics["pressing"])], UIFactory.COL_AMBER, 46, 14)
	p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_btn.pressed.connect(func() -> void:
		GameState.tactics["pressing"] = (int(GameState.tactics["pressing"]) + 1) % TacticsEngine.PRESS_STYLES.size()
		on_refresh.call()
	)
	t_row.add_child(p_btn)

	var bonus: Dictionary = TacticsEngine.compute_tactical_bonus(GameState.tactics, GameState.cast, is_pc)
	tv.add_child(UIFactory.make_label("ผลรวมแท็กติก: เกมรุก %+.1f | เกมรับ %+.1f | อัตราเผาแรง x%.2f | พลังทีมรวม %d" % [
		float(bonus["atk_mod"]), float(bonus["def_mod"]), float(bonus["stamina_drain"]), int(club["strength"])
	], 14, UIFactory.COL_GOLD))

	# Squad Lineup (Coach can toggle Starter/Bench + PC Extended Individual Instructions — NO selling!)
	box.add_child(UIFactory.make_label("รายชื่อลูกทีม (แตะเพื่อสลับตัวจริง/สำรอง — การขายหรือต่อสัญญาเป็นอำนาจของบอร์ด)", 15, UIFactory.COL_GOLD))
	for npc: Dictionary in GameState.cast:
		if npc.get("role", "") != "TEAMMATE" or bool(npc.get("retired", false)):
			continue
		var starter: bool = bool(npc.get("is_starter", false))
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, UIFactory.COL_GREEN if starter else UIFactory.COL_BORDER, 10, 10, false))
		box.add_child(sp)
		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 8)
		sp.add_child(sh)

		var lbl := UIFactory.make_label("%s [%s | OVR %d] — %s\nนิสัย: %s | ใจ: %d | กำลังใจ: %d%%" % [
			npc["name"], npc.get("position", "MF"), int(npc["overall"]),
			"★ ตัวจริง" if starter else "ม้านั่งสำรอง",
			", ".join(npc["traits"]), SocialEngine.get_overall_bond(npc), int(npc.get("morale", 65))
		], 14, UIFactory.COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sh.add_child(lbl)

		var nid: String = str(npc["id"])
		var tog_b := UIFactory.make_button("ดรอปสำรอง" if starter else "ส่งตัวจริง", UIFactory.COL_AMBER if starter else UIFactory.COL_GREEN, 44, 14)
		tog_b.custom_minimum_size = Vector2(116, 44)
		tog_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.toggle_squad_starter(nid)
			on_msg.call(str(r["message"]), bool(r["ok"]))
			on_refresh.call()
		)
		sh.add_child(tog_b)

		if is_pc and EditionConfig.has_individual_instructions():
			var cur_in: String = str(npc.get("instruction", "balanced"))
			var in_btn := UIFactory.make_button("คำสั่ง: " + cur_in, accent, 44, 13)
			in_btn.custom_minimum_size = Vector2(150, 44)
			in_btn.pressed.connect(func() -> void:
				var ids: Array[String] = ["balanced", "stay_forward", "playmaker", "shoot_on_sight", "mark_tight"]
				npc["instruction"] = ids[(ids.find(cur_in) + 1) % ids.size()]
				on_msg.call("ตั้งคำสั่งรายบุคคล %s → %s" % [npc["name"], npc["instruction"]], true)
				on_refresh.call()
			)
			sh.add_child(in_btn)


static func _build_coach_scouting(box: VBoxContainer, is_pc: bool, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UIFactory.get_role_accent("coach")
	var club: Dictionary = GameState.get_current_club()
	var board: Dictionary = GameState.get_npc("npc_board")
	box.add_child(UIFactory.make_section_header(
		"🔎 เครือข่ายแมวมอง & เสนอบอร์ดซื้อตัว",
		"ความเชื่อมโยง โค้ช → บอร์ด: คุณส่งแมวมองหานักเตะและยื่นเรื่องขอซื้อ แต่บอร์ดจะเป็นคนตรวจงบและอนุมัติ!",
		accent
	))

	# Coach -> Board Budget Request Card
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_GOLD, 10, 10, false))
	box.add_child(bp)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bp.add_child(bh)
	var b_lbl := UIFactory.make_label("งบซื้อตัวที่บอร์ดจัดสรร: %d บาท | ความไว้ใจจากบอร์ด: %d (ต้อง ≥ -15 บอร์ดจึงอนุมัติซื้อตัว)" % [
		int(club["club_cash"]), int(board.get("trust", 15))
	], 14, UIFactory.COL_TEXT)
	b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(b_lbl)
	var req_b := UIFactory.make_button("ขอเพิ่มงบจากบอร์ด (+2,200)", UIFactory.COL_AMBER, 44, 14)
	req_b.custom_minimum_size = Vector2(205, 44)
	req_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.request_board_extra_budget()
		on_msg.call(str(r["message"]), bool(r["ok"]))
		on_refresh.call()
	)
	bh.add_child(req_b)

	# PC Extended 2-Player Side-by-Side Comparison
	var cmp_ids: Array = state.get("compare_ids", [])
	if is_pc and EditionConfig.has_multi_scout_compare() and cmp_ids.size() == 2:
		var p1: Dictionary = _find_scout(str(cmp_ids[0]))
		var p2: Dictionary = _find_scout(str(cmp_ids[1]))
		if not p1.is_empty() and not p2.is_empty():
			var cp := PanelContainer.new()
			cp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.09, 0.16, 0.28, 0.96), UIFactory.COL_GOLD, 10, 10))
			cp.add_child(UIFactory.make_label("[PC เปรียบเทียบแมวมอง 2 คน]\n• %s: OVR %d | วิ่ง %d ยิง %d จ่าย %d รับ %d | นิสัย %s | ค่าตัว %d\n• %s: OVR %d | วิ่ง %d ยิง %d จ่าย %d รับ %d | นิสัย %s | ค่าตัว %d" % [
				p1["name"], int(p1["overall"]), int(p1["pace"]), int(p1["shooting"]), int(p1["passing"]), int(p1["defending"]), ", ".join(p1["traits"]), int(p1["value"]),
				p2["name"], int(p2["overall"]), int(p2["pace"]), int(p2["shooting"]), int(p2["passing"]), int(p2["defending"]), ", ".join(p2["traits"]), int(p2["value"]),
			], 14, Color(0.86, 0.96, 1.0)))
			box.add_child(cp)

	var shown: int = 0
	for sc: Dictionary in GameState.scout_pool:
		if shown >= 12:
			break
		shown += 1
		var scp := PanelContainer.new()
		scp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, UIFactory.COL_BORDER, 10, 10, false))
		box.add_child(scp)
		var sch := HBoxContainer.new()
		sch.add_theme_constant_override("separation", 8)
		scp.add_child(sch)

		var scouted: bool = bool(sc.get("scouted", false))
		var st_txt: String = "พลังจริง OVR %d | นิสัย: %s" % [int(sc["overall"]), ", ".join(sc["traits"])] if scouted else "Fog of War: ประเมิน %d–%d (ยังไม่สเกาท์)" % [int(sc["est_min"]), int(sc["est_max"])]
		var info := UIFactory.make_label("%s [%s | อายุ %d] — %s (D%d เมือง%s)\n%s | ค่าตัว %d" % [
			sc["name"], sc["position"], int(sc["age"]), sc["club_name"], int(sc["division"]), sc["city_name"], st_txt, int(sc["value"])
		], 14, UIFactory.COL_TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sch.add_child(info)

		var sid: String = str(sc["id"])
		if not scouted:
			var sb := UIFactory.make_button("ส่งแมวมอง (-250)", accent, 44, 14)
			sb.custom_minimum_size = Vector2(150, 44)
			sb.pressed.connect(func() -> void:
				var r: Dictionary = GameState.scout_player(sid)
				on_msg.call(str(r["message"]), bool(r["ok"]))
				on_refresh.call()
			)
			sch.add_child(sb)
		else:
			if is_pc and EditionConfig.has_multi_scout_compare():
				var cb := UIFactory.make_button("เทียบ", Color(0.46, 0.30, 0.72), 44, 13)
				cb.custom_minimum_size = Vector2(72, 44)
				cb.pressed.connect(func() -> void:
					if not cmp_ids.has(sid):
						cmp_ids.append(sid)
						if cmp_ids.size() > 2:
							cmp_ids.pop_front()
					state["compare_ids"] = cmp_ids
					on_refresh.call()
				)
				sch.add_child(cb)
			var buy_b := UIFactory.make_button("เสนอบอร์ดซื้อ (%d)" % int(sc["value"]), UIFactory.COL_GREEN, 44, 14)
			buy_b.custom_minimum_size = Vector2(165, 44)
			buy_b.pressed.connect(func() -> void:
				var r: Dictionary = GameState.sign_scouted_player(sid)
				on_msg.call(str(r["message"]), bool(r["ok"]))
				on_refresh.call()
			)
			sch.add_child(buy_b)


# ==============================================================================
# 3. BOARD-ONLY VIEWS (Club Treasury & Stadium + Contracts & Coach Oversight)
# ==============================================================================

static func _build_board_finance(box: VBoxContainer, is_pc: bool, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UIFactory.get_role_accent("board")
	var club: Dictionary = GameState.get_current_club()
	var wk_fin: Dictionary = EconomyEngine.compute_weekly_club_finances(club, true, GameState.win_streak)

	box.add_child(UIFactory.make_section_header(
		"💰 คลังการเงิน & สิ่งอำนวยความสะดวก — %s" % club["name"],
		"บทบาทบอร์ดบริหาร: คุมงบสโมสร รายรับ-รายจ่าย สนาม และโบนัส (ห้ามลงไปยุ่งแท็กติกในสนาม — คุมผ่านการจ้าง/ปลดโค้ช)",
		accent
	))

	var fp := PanelContainer.new()
	fp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, accent, 12, 14))
	box.add_child(fp)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	fp.add_child(fv)
	fv.add_child(UIFactory.make_label("งบสโมสรคงเหลือ: %d บาท | หนี้สโมสร: %d บาท\n• รายรับนัดเหย้า: ตั๋ว +%d + สปอนเซอร์ +%d = +%d\n• รายจ่ายต่อสัปดาห์: ค่าเหนื่อย -%d | สนาม -%d | ดอกเบี้ย -%d = -%d\n• ระดับสนาม: Lv.%d/6 | ศรัทธาแฟนบอล: %d%% (ถ้างบติดลบเกิน -5,000 ลีกสั่งตัด -3 แต้ม!)" % [
		int(club["club_cash"]), int(club["debt"]),
		int(wk_fin["ticket_income"]), int(wk_fin["sponsor_income"]), int(wk_fin["total_in"]),
		int(wk_fin["wage_cost"]), int(wk_fin["stadium_upkeep"]), int(wk_fin["debt_interest"]), int(wk_fin["total_out"]),
		int(club["stadium_level"]), int(club["fan_loyalty"])
	], 15, UIFactory.COL_TEXT))

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	fv.add_child(act_row)

	var st_cost: int = 3500 * int(club["stadium_level"])
	var up_st := UIFactory.make_button("🏟️ อัปเกรดสนาม & ศูนย์ฝึก (-%d)" % st_cost, UIFactory.COL_GREEN, 48, 15)
	up_st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up_st.pressed.connect(func() -> void:
		var r: Dictionary = GameState.upgrade_stadium()
		on_msg.call(str(r["message"]), bool(r["ok"]))
		on_refresh.call()
	)
	act_row.add_child(up_st)

	var bonus_b := UIFactory.make_button("🔥 อัดฉีดโบนัสปลุกใจโค้ช & ทีม (-1,000)", accent, 48, 15)
	bonus_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bonus_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.pay_team_bonus()
		on_msg.call(str(r["message"]), bool(r["ok"]))
		on_refresh.call()
	)
	act_row.add_child(bonus_b)

	# PC Extended Only: 4-Week Cashflow Forecast
	if is_pc and EditionConfig.has_cashflow_forecast():
		var cf_p := PanelContainer.new()
		cf_p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.08, 0.14, 0.24, 0.96), UIFactory.COL_BLUE, 12, 12))
		box.add_child(cf_p)
		var rows: Array[Dictionary] = EconomyEngine.build_cashflow_forecast(club, 4)
		var lines: PackedStringArray = ["[PC Extended — พยากรณ์กระแสเงินสดสโมสร 4 สัปดาห์ (FM Style)]"]
		for r: Dictionary in rows:
			lines.append("• อีก %d สัปดาห์ (%s): รับ +%d | จ่าย -%d | สุทธิ %+d => เงินคงเหลือ %d" % [
				int(r["week_offset"]), "เหย้า" if bool(r["is_home"]) else "เยือน",
				int(r["income"]), int(r["expense"]), int(r["net"]), int(r["ending_cash"])
			])
		cf_p.add_child(UIFactory.make_label("\n".join(lines), 14, Color(0.76, 0.92, 1.0)))


static func _build_board_contracts(box: VBoxContainer, is_pc: bool, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UIFactory.get_role_accent("board")
	var coach: Dictionary = GameState.get_npc("npc_coach")

	box.add_child(UIFactory.make_section_header(
		"📝 ต่อรองสัญญานักเตะ & กำกับดูแลหัวหน้าโค้ช",
		"ทุกการตัดสินใจมีผลต่อความสัมพันธ์: ขายนักเตะได้เงินแต่โค้ชจะไม่พอใจ / ไม่ต่อสัญญาอาจเสียฟรีให้คู่แข่ง",
		accent
	))

	# Head Coach Oversight Card (Inter-Role Link: Board <-> Coach)
	if not coach.is_empty():
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_BLUE, 12, 12))
		box.add_child(cp)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 10)
		cp.add_child(ch)
		var c_bond: int = SocialEngine.get_overall_bond(coach)
		var c_lbl := UIFactory.make_label("หัวหน้าโค้ชปัจจุบัน: %s\nความสัมพันธ์กับบอร์ด: %d (%s) — หากต่ำกว่า -35 โค้ชอาจประกาศลาออกกลางฤดูกาล!" % [
			coach["name"], c_bond, SocialEngine.get_bond_label(coach)
		], 14, UIFactory.COL_TEXT)
		c_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch.add_child(c_lbl)
		var fire_b := UIFactory.make_button("ปลด & จ้างโค้ชใหม่ (-1,800)", UIFactory.COL_RED, 46, 14)
		fire_b.custom_minimum_size = Vector2(210, 46)
		fire_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.replace_head_coach()
			on_msg.call(str(r["message"]), bool(r["ok"]))
			on_refresh.call()
		)
		ch.add_child(fire_b)

	# Squad Contracts & Sale
	box.add_child(UIFactory.make_label("ต่อรองสัญญา & อนุมัติขายนักเตะ" + (" [PC: เงื่อนไขโบนัส/ค่าฉีกสัญญา/ส่วนแบ่งขายต่อ]" if is_pc else " [Mobile: ต่อรองกระชับ]"), 15, UIFactory.COL_GOLD))
	for npc: Dictionary in GameState.cast:
		if npc.get("role", "") != "TEAMMATE" or bool(npc.get("retired", false)):
			continue
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, UIFactory.COL_BORDER, 10, 10, false))
		box.add_child(sp)
		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 8)
		sp.add_child(sh)

		var lbl := UIFactory.make_label("%s [%s | OVR %d | อายุ %d]\nค่าเหนื่อย %d/ส. | เหลือสัญญา %d ปี | มูลค่าตลาด %d | ใจ %d" % [
			npc["name"], npc.get("position", "MF"), int(npc["overall"]), int(npc["age"]),
			int(npc.get("wage", 300)), int(npc.get("contract_years", 2)), int(npc.get("value", 2500)), SocialEngine.get_overall_bond(npc)
		], 14, UIFactory.COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sh.add_child(lbl)

		var nid: String = str(npc["id"])
		var neg_b := UIFactory.make_button("ต่อสัญญา" + (" +เงื่อนไข" if is_pc else ""), UIFactory.COL_GREEN, 44, 14)
		neg_b.custom_minimum_size = Vector2(135, 44)
		neg_b.pressed.connect(func() -> void:
			var offer_w: int = int(round(float(npc.get("wage", 300)) * 1.15))
			var g_b: int = 120 if (is_pc and EditionConfig.has_advanced_contract_clauses()) else 0
			var rel_c: int = int(npc.get("value", 3000)) * 2 if (is_pc and EditionConfig.has_advanced_contract_clauses()) else 0
			var sell_p: int = 15 if (is_pc and EditionConfig.has_advanced_contract_clauses()) else 0
			var res: Dictionary = EconomyEngine.negotiate_contract(npc, offer_w, 3, g_b, rel_c, sell_p)
			on_msg.call(str(res["message"]), bool(res["accepted"]))
			on_refresh.call()
		)
		sh.add_child(neg_b)

		var sell_b := UIFactory.make_button("ขายออก (+%d)" % int(npc.get("value", 2500)), UIFactory.COL_RED, 44, 14)
		sell_b.custom_minimum_size = Vector2(135, 44)
		sell_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.sell_squad_player(nid)
			on_msg.call(str(r["message"]), bool(r["ok"]))
			on_refresh.call()
		)
		sh.add_child(sell_b)


# ==============================================================================
# 4. SHARED VIEWS (Tailored per Role & Platform!)
# ==============================================================================

static func _build_social_view(box: VBoxContainer, _is_pc: bool) -> void:
	var prof: Dictionary = RoleSystem.get_role_profile(GameState.role)
	box.add_child(UIFactory.make_section_header(
		"💬 ความสัมพันธ์และผลกระทบในโหมด %s" % prof["title"],
		str(prof["links"]) + " (ไม่มีระบบแฟน)",
		prof["accent"]
	))

	for npc: Dictionary in GameState.cast:
		var bond: int = SocialEngine.get_overall_bond(npc)
		var b_col: Color = UIFactory.COL_GREEN if bond >= 30 else (UIFactory.COL_GOLD if bond >= 0 else UIFactory.COL_RED)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, b_col, 10, 10, false))
		box.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		p.add_child(v)

		var impact_note: String = ""
		var nrole: String = str(npc.get("role", ""))
		if nrole == "TEAMMATE":
			if GameState.role == "player":
				impact_note = " | โอกาสส่งบอลให้คุณ: %d%%" % int(round(SocialEngine.compute_pass_willingness(npc) * 100.0))
			else:
				impact_note = " | กำลังใจ: %d%%" % int(npc.get("morale", 65))
			if bool(npc.get("retired", false)):
				impact_note += " [เลิกเล่นแล้ว]"
			elif bool(npc.get("want_leave", false)):
				impact_note += " [ขอย้ายไปทีมคู่แข่ง!]"
		elif nrole == "COACH" and GameState.role == "player":
			impact_note = " | ผล: ตัดสินใจให้คุณเป็นตัวจริงหรือสำรอง"
		elif nrole == "BOARD" and GameState.role == "coach":
			impact_note = " | ผล: อนุมัติงบซื้อตัว & ประเมินไล่ออก"

		v.add_child(UIFactory.make_label("%s — %s (%d)%s" % [npc["name"], SocialEngine.get_bond_label(npc), bond, impact_note], 15, b_col))
		v.add_child(UIFactory.make_label("นิสัย: %s | ชอบของขวัญแนว: %s | เกลียด: %s" % [
			", ".join(npc["traits"]), ", ".join(npc["likes"]), ", ".join(npc["dislikes"])
		], 13, UIFactory.COL_TEXT))
		v.add_child(UIFactory.make_label("สตอรี่: %s" % str(npc["backstory"]), 13, UIFactory.COL_MUTED))


static func _build_league_view(box: VBoxContainer, _is_pc: bool, state: Dictionary, on_refresh: Callable) -> void:
	var view_div: int = int(state.get("view_div", int(GameState.get_current_club().get("division", 6))))
	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	box.add_child(div_row)
	for d in range(1, 7):
		var b := UIFactory.make_button("D%d" % d, UIFactory.COL_GOLD if d == view_div else Color(0.18, 0.24, 0.34), 40, 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dv: int = d
		b.pressed.connect(func() -> void:
			state["view_div"] = dv
			on_refresh.call()
		)
		div_row.add_child(b)

	box.add_child(UIFactory.make_section_header(
		"🏆 %s (ฤดูกาล %d • สัปดาห์ %d/%d)" % [WorldData.DIVISION_NAMES[view_div - 1], GameState.season, GameState.week, LeagueSimulator.ROUNDS_PER_SEASON],
		"อันดับ 1–3 สีเขียว = เลื่อนชั้น | อันดับ 18–20 สีแดง = ตกชั้น (ครบ 120 สโมสร)",
		UIFactory.COL_GOLD
	))

	var table: Array[Dictionary] = LeagueSimulator.get_division_standings(GameState.clubs, view_div)
	for i in range(table.size()):
		var c: Dictionary = table[i]
		var rank: int = i + 1
		var is_mine: bool = str(c["id"]) == GameState.current_club_id
		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var col: Color = UIFactory.COL_GOLD if is_mine else (UIFactory.COL_GREEN if rank <= 3 and view_div > 1 else (Color(1.0, 0.55, 0.55) if rank >= 18 and view_div < 6 else UIFactory.COL_TEXT))
		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.14, 0.21, 0.32, 0.92) if is_mine else UIFactory.COL_SURFACE, col if is_mine else Color(0.2, 0.24, 0.34, 0.35), 8, 8, false))
		rp.add_child(UIFactory.make_label("%02d. %s (%s)  |  แข่ง %d  |  %d-%d-%d  |  %d:%d  |  %d แต้ม%s" % [
			rank, c["name"], city["name"], int(c["played"]), int(c["won"]), int(c["drawn"]), int(c["lost"]),
			int(c["gf"]), int(c["ga"]), int(c["pts"]), "  ★ สโมสรของคุณ" if is_mine else ""
		], 14, col))
		box.add_child(rp)


static func _build_life_cities_view(box: VBoxContainer, _is_pc: bool, on_msg: Callable, on_refresh: Callable) -> void:
	var city: Dictionary = GameState.get_current_city()
	var bills: Dictionary = EconomyEngine.compute_weekly_personal_bills(city, GameState.housing_index)

	box.add_child(UIFactory.make_section_header(
		"🏠 ชีวิตส่วนตัว บิล และที่พัก — เมือง%s" % city["name"],
		"กระเป๋าเงินส่วนตัวแยกขาดจากงบสโมสร (ใช้ร่วมกันทุกบทบาท) • ค้างค่าไฟห้องมืด / ค้างค่าน้ำอาบน้ำไม่ได้",
		UIFactory.COL_GREEN
	))

	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_RED if GameState.unpaid_bills > 0 else UIFactory.COL_GREEN, 12, 12))
	box.add_child(bp)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bp.add_child(bv)
	bv.add_child(UIFactory.make_label("ที่พักปัจจุบัน: %s | เงินส่วนตัว: %d บาท\nค่าเช่า %d + ค่าไฟ %d + ค่าน้ำ %d + ค่าชุด %d = %d บาท/สัปดาห์\nยอดค้างจ่าย: %d บาท" % [
		bills["housing_name"], GameState.personal_cash,
		bills["rent"], bills["electric"], bills["water"], bills["kit"], bills["total"], GameState.unpaid_bills
	], 14, UIFactory.COL_TEXT))

	var pay_b := UIFactory.make_button("ชำระบิลทั้งหมด (%d บาท)" % GameState.unpaid_bills, UIFactory.COL_GREEN, 46, 15)
	pay_b.disabled = GameState.unpaid_bills <= 0
	pay_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.pay_all_bills()
		on_msg.call(str(r["message"]), bool(r["ok"]))
		on_refresh.call()
	)
	bv.add_child(pay_b)

	# Housing upgrade row
	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 8)
	box.add_child(h_row)
	for idx in range(WorldData.HOUSING_TIERS.size()):
		var t: Dictionary = WorldData.HOUSING_TIERS[idx]
		var hb := UIFactory.make_button("%s\nมัดจำ %d\nนอน +%d" % [t["name"], int(t["buy_cost"]), int(t["sleep_bonus"])], UIFactory.COL_BLUE if idx > GameState.housing_index else Color(0.22, 0.26, 0.34), 64, 13)
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.disabled = idx <= GameState.housing_index
		var tidx: int = idx
		hb.pressed.connect(func() -> void:
			var r: Dictionary = GameState.upgrade_housing(tidx)
			on_msg.call(str(r["message"]), bool(r["ok"]))
			on_refresh.call()
		)
		h_row.add_child(hb)

	# 10 Cities Atlas
	box.add_child(UIFactory.make_label("🗺️ สารานุกรม 10 เมือง (ย้ายเมืองได้เมื่อรับข้อเสนอย้ายสโมสร หรือกดทดลองเปลี่ยนเมืองด้านล่าง)", 15, UIFactory.COL_GOLD))
	for c_data: Dictionary in WorldData.get_cities():
		var is_here: bool = str(c_data["id"]) == str(city["id"])
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, UIFactory.COL_GOLD if is_here else UIFactory.COL_BORDER, 8, 8, false))
		box.add_child(cp)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 8)
		cp.add_child(ch)
		var lb := UIFactory.make_label("เมือง%s%s — ค่าเช่าฐาน %d | งานเสริม: %s (+%d)\n%s" % [
			c_data["name"], " ★ ปัจจุบัน" if is_here else "", int(c_data["rent_base"]), c_data["side_job_name"], int(c_data["side_job_pay"]), c_data["desc"]
		], 13, UIFactory.COL_GOLD if is_here else UIFactory.COL_TEXT)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch.add_child(lb)
		if not is_here:
			var target_cid: String = _find_club_in_city(str(c_data["id"]))
			var mv := UIFactory.make_button("ย้ายไปเมืองนี้", UIFactory.COL_BLUE, 40, 13)
			mv.custom_minimum_size = Vector2(126, 40)
			mv.pressed.connect(func() -> void:
				var r: Dictionary = GameState.transfer_to_club(target_cid)
				on_msg.call(str(r["message"]), bool(r["ok"]))
				on_refresh.call()
			)
			ch.add_child(mv)


static func _build_settings_news_view(box: VBoxContainer, _is_pc: bool, on_msg: Callable, on_refresh: Callable, on_title: Callable) -> void:
	box.add_child(UIFactory.make_section_header(
		"⚙️ ตั้งค่า UI แพลตฟอร์ม (Mobile APK ↔ PC Extended) & ข่าวสาร",
		"ทดลองสลับรูปแบบ UI มือถือ (สมาร์ทโฟนกระชับ) กับ PC Extended (สถานีทำงานแบบ FM26) ได้ทันที!",
		UIFactory.COL_GOLD
	))

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	box.add_child(r1)

	var ed_b := UIFactory.make_button("โหมด UI: " + EditionConfig.get_edition_name(), Color(0.42, 0.28, 0.72), 48, 15)
	ed_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_b.pressed.connect(func() -> void:
		var nxt: EditionConfig.Edition = EditionConfig.Edition.PC_EXTENDED if EditionConfig.is_mobile_edition() else EditionConfig.Edition.MOBILE
		EditionConfig.set_edition(nxt)
		SettingsManager.save_settings()
		on_msg.call("เปลี่ยนเป็น " + EditionConfig.get_edition_name() + " แล้ว (ปิดแล้วเปิดเมนูใหม่เพื่อดูเลย์เอาต์เต็มรูปแบบ)", true)
		on_refresh.call()
	)
	r1.add_child(ed_b)

	var gfx_b := UIFactory.make_button("กราฟิก: " + SettingsManager.get_graphics_name(), UIFactory.COL_BLUE, 48, 15)
	gfx_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gfx_b.pressed.connect(func() -> void:
		SettingsManager.set_graphics_quality((SettingsManager.graphics_quality + 1) % 3)
		on_refresh.call()
	)
	r1.add_child(gfx_b)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	box.add_child(r2)

	var save_b := UIFactory.make_button("💾 บันทึกเซฟทันที", UIFactory.COL_GREEN, 46, 15)
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_b.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_game()
		on_msg.call("บันทึกเกมสำเร็จ!" if ok else "บันทึกไม่สำเร็จ", ok)
	)
	r2.add_child(save_b)

	if GameState.role == "player":
		var ret_b := UIFactory.make_button("🏆 อำลาสนาม → ผันตัวเป็นโค้ช", UIFactory.COL_AMBER, 46, 15)
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.pressed.connect(func() -> void:
			GameState.role = "coach"
			GameState.add_news("ประกาศแขวนสตั๊ดและผันตัวเป็นหัวหน้าโค้ชต่อทันที!")
			on_msg.call("เปลี่ยนบทบาทจากนักเตะเป็นโค้ชผู้จัดการทีมแล้ว!", true)
			on_refresh.call()
		)
		r2.add_child(ret_b)

	var title_b := UIFactory.make_button("กลับหน้าหลัก", UIFactory.COL_RED, 46, 15)
	title_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_b.pressed.connect(func() -> void:
		SaveManager.save_game()
		on_title.call()
	)
	r2.add_child(title_b)

	box.add_child(UIFactory.make_label("📰 ข่าวสารล่าสุดในลีกและชีวิตของคุณ", 16, UIFactory.COL_GOLD))
	for line: String in GameState.news_feed:
		var np := PanelContainer.new()
		np.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, Color(0.22, 0.26, 0.36, 0.45), 8, 8, false))
		np.add_child(UIFactory.make_label(line, 14, UIFactory.COL_TEXT))
		box.add_child(np)


static func _find_scout(sid: String) -> Dictionary:
	for s: Dictionary in GameState.scout_pool:
		if str(s["id"]) == sid:
			return s
	return {}


static func _find_club_in_city(city_id: String) -> String:
	for c: Dictionary in GameState.clubs:
		if str(c["city_id"]) == city_id:
			return str(c["id"])
	return GameState.current_club_id
