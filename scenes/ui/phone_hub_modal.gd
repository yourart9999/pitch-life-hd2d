class_name PhoneHubModal
extends Control
## Unified In-Game Smartphone & FM26-Style Management Hub.
## Adapts cleanly between Mobile Edition (streamlined cards) and PC Extended Edition
## (Individual Player Instructions, 4-Week Cashflow Forecast, Advanced Contract Clauses, Scout Compare).

signal closed

var _active_tab: int = 0
var _view_division: int = 6
var _compare_scout_ids: Array[String] = []
var _body_box: VBoxContainer
var _tab_btns: Array[Button] = []
var _feedback_lbl: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_division = int(GameState.get_current_club().get("division", 6))
	_build_shell()
	_switch_tab(0)


func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.07, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 14)
	add_child(margin)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_BG, UIFactory.COL_GOLD, 16, 14))
	margin.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	card.add_child(root_v)

	# Top Title + Close Row
	var top := HBoxContainer.new()
	root_v.add_child(top)
	var ed_tag: String = " [PC Extended — FM Depth]" if EditionConfig.is_pc_extended() else " [Mobile APK Edition]"
	var ttl := UIFactory.make_label("ศูนย์ข้อมูล & จัดการอาชีพ" + ed_tag, 20, UIFactory.COL_GOLD)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ttl)

	var close_btn := UIFactory.make_button("ปิด ✕", UIFactory.COL_RED, 42, 16)
	close_btn.custom_minimum_size = Vector2(96, 42)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		closed.emit()
		queue_free()
	)
	top.add_child(close_btn)

	# 5 Navigation Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	root_v.add_child(tab_row)
	var names: Array[String] = [
		"1. ลีก 6 ดิวิชั่น",
		"2. ความสัมพันธ์",
		"3. บิล & 10 เมือง",
		"4. โค้ช/บอร์ด/แมวมอง",
		"5. ข่าว & ตั้งค่า",
	]
	for i in range(names.size()):
		var b := UIFactory.make_button(names[i], Color(0.18, 0.28, 0.44), 44, 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx: int = i
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_switch_tab(idx)
		)
		_tab_btns.append(b)
		tab_row.add_child(b)

	_feedback_lbl = UIFactory.make_label("", 14, UIFactory.COL_GOLD)
	_feedback_lbl.visible = false
	root_v.add_child(_feedback_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_body_box)


func _set_feedback(msg: String, good: bool = true) -> void:
	_feedback_lbl.text = msg
	_feedback_lbl.add_theme_color_override("font_color", UIFactory.COL_GREEN if good else UIFactory.COL_RED)
	_feedback_lbl.visible = msg != ""


func _switch_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	for i in range(_tab_btns.size()):
		_tab_btns[i].modulate = Color(1.0, 0.94, 0.55) if i == tab_idx else Color(0.72, 0.76, 0.84)
	for c in _body_box.get_children():
		c.queue_free()

	match tab_idx:
		0:
			_render_league_tab()
		1:
			_render_social_tab()
		2:
			_render_bills_cities_tab()
		3:
			_render_management_tab()
		_:
			_render_settings_news_tab()


func _render_league_tab() -> void:
	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	_body_box.add_child(div_row)
	for d in range(1, 7):
		var b := UIFactory.make_button("D%d" % d, UIFactory.COL_BLUE if d == _view_division else Color(0.20, 0.25, 0.35), 38, 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dv: int = d
		b.pressed.connect(func() -> void:
			_view_division = dv
			_switch_tab(0)
		)
		div_row.add_child(b)

	_body_box.add_child(UIFactory.make_label("%s (ฤดูกาล %d • สัปดาห์ %d/%d) — อันดับ 1–3 เลื่อนชั้น / 18–20 ตกชั้น" % [
		WorldData.DIVISION_NAMES[_view_division - 1], GameState.season, GameState.week, LeagueSimulator.ROUNDS_PER_SEASON
	], 16, UIFactory.COL_GOLD))

	var table: Array[Dictionary] = LeagueSimulator.get_division_standings(GameState.clubs, _view_division)
	var header := UIFactory.make_label("อันดับ | สโมสร (เมือง) | แข่ง | ช-ส-พ | ได้:เสีย | แต้ม", 14, UIFactory.COL_MUTED)
	_body_box.add_child(header)

	for i in range(table.size()):
		var c: Dictionary = table[i]
		var rank: int = i + 1
		var is_mine: bool = str(c["id"]) == GameState.current_club_id
		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var col: Color = UIFactory.COL_GOLD if is_mine else (UIFactory.COL_GREEN if rank <= 3 and _view_division > 1 else (Color(1.0, 0.55, 0.55) if rank >= 18 and _view_division < 6 else UIFactory.COL_TEXT))
		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.14, 0.20, 0.30, 0.88) if is_mine else Color(0.08, 0.11, 0.18, 0.72), col if is_mine else Color(0.2, 0.24, 0.34, 0.4), 8, 8))
		var line := "%02d. %s (%s)  |  แข่ง %d  |  %d-%d-%d  |  %d:%d  |  %d แต้ม%s" % [
			rank, c["name"], city["name"], int(c["played"]), int(c["won"]), int(c["drawn"]), int(c["lost"]),
			int(c["gf"]), int(c["ga"]), int(c["pts"]), "  ★ ทีมของคุณ" if is_mine else ""
		]
		row_p.add_child(UIFactory.make_label(line, 15, col))
		_body_box.add_child(row_p)


func _render_social_tab() -> void:
	_body_box.add_child(UIFactory.make_label("ความสัมพันธ์และนิสัยเฉพาะตัว (ครอบครัว • โค้ช • เพื่อนร่วมทีม • บอร์ด — ไม่มีระบบแฟน)", 16, UIFactory.COL_GOLD))
	_body_box.add_child(UIFactory.make_label("เคล็ดลับ: ถ้าความไว้ใจ (Trust) กับเพื่อนต่ำกว่า -15 เพื่อนจะเมินไม่ส่งบอลให้คุณในสนาม! ถ้าโค้ชไม่พอใจจะจับนั่งสำรอง!", 14, UIFactory.COL_MUTED))

	for npc: Dictionary in GameState.cast:
		var p := PanelContainer.new()
		var bond: int = SocialEngine.get_overall_bond(npc)
		var b_col: Color = UIFactory.COL_GREEN if bond >= 30 else (UIFactory.COL_GOLD if bond >= 0 else UIFactory.COL_RED)
		p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, b_col, 10, 12))
		_body_box.add_child(p)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		p.add_child(v)

		var role_extra: String = ""
		if npc.get("role", "") == "TEAMMATE":
			var pw: int = int(round(SocialEngine.compute_pass_willingness(npc) * 100.0))
			role_extra = " | ตำแหน่ง %s (OVR %d) | โอกาสส่งบอลให้คุณ: %d%%" % [str(npc.get("position", "MF")), int(npc.get("overall", 60)), pw]
			if bool(npc.get("retired", false)):
				role_extra += " [เลิกเล่นแล้ว!]"
			elif bool(npc.get("want_leave", false)):
				role_extra += " [ขอย้ายไปทีมคู่แข่ง!]"

		v.add_child(UIFactory.make_label("%s — %s (%d)%s" % [npc["name"], SocialEngine.get_bond_label(npc), bond, role_extra], 16, b_col))
		v.add_child(UIFactory.make_label("นิสัย: %s | ชอบแนว: %s | เกลียดแนว: %s" % [
			", ".join(npc["traits"]), ", ".join(npc["likes"]), ", ".join(npc["dislikes"])
		], 14, UIFactory.COL_TEXT))
		v.add_child(UIFactory.make_label("สตอรี่: %s" % str(npc["backstory"]), 13, UIFactory.COL_MUTED))
		v.add_child(UIFactory.make_label("Trust: %d | Closeness: %d | Respect: %d" % [
			int(npc["trust"]), int(npc["closeness"]), int(npc["respect"])
		], 13, Color(0.78, 0.88, 1.0)))


func _render_bills_cities_tab() -> void:
	var city: Dictionary = GameState.get_current_city()
	var bills: Dictionary = EconomyEngine.compute_weekly_personal_bills(city, GameState.housing_index)

	# 1. Personal Bills Card
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_RED if GameState.unpaid_bills > 0 else UIFactory.COL_GREEN, 12, 14))
	_body_box.add_child(bp)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bp.add_child(bv)

	bv.add_child(UIFactory.make_label("บิลค่าใช้จ่ายชีวิตประจำสัปดาห์ — เมือง%s (%s)" % [city["name"], bills["housing_name"]], 18, UIFactory.COL_GOLD))
	bv.add_child(UIFactory.make_label("ค่าเช่า: %d | ค่าไฟ: %d | ค่าน้ำ: %d | ค่าชุด/ซักรีด: %d  => รวม %d บาท/สัปดาห์" % [
		bills["rent"], bills["electric"], bills["water"], bills["kit"], bills["total"]
	], 15, UIFactory.COL_TEXT))
	var status_s: String = "ยอดค้างชำระปัจจุบัน: %d บาท | เงินสดส่วนตัว: %d บาท" % [GameState.unpaid_bills, GameState.personal_cash]
	if GameState.power_outage or GameState.water_outage:
		status_s += "\n⚠️ สถานะฉุกเฉิน: โดนตัดไฟ/ตัดน้ำแล้ว! จ่ายบิลด่วนเพื่อกลับมาพักผ่อนและอาบน้ำปกติ"
	bv.add_child(UIFactory.make_label(status_s, 15, UIFactory.COL_RED if GameState.unpaid_bills > 0 else UIFactory.COL_GREEN))

	var pay_btn := UIFactory.make_button("ชำระบิลทั้งหมด (%d บาท)" % GameState.unpaid_bills, UIFactory.COL_GREEN, 46, 16)
	pay_btn.disabled = GameState.unpaid_bills <= 0
	pay_btn.pressed.connect(func() -> void:
		var r: Dictionary = GameState.pay_all_bills()
		_set_feedback(str(r["message"]), bool(r["ok"]))
		_switch_tab(2)
	)
	bv.add_child(pay_btn)

	# 2. Housing Upgrade Tiers
	_body_box.add_child(UIFactory.make_label("อัปเกรดที่พักอาศัยในเมือง%s" % city["name"], 17, UIFactory.COL_GOLD))
	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 8)
	_body_box.add_child(h_row)
	for idx in range(WorldData.HOUSING_TIERS.size()):
		var t: Dictionary = WorldData.HOUSING_TIERS[idx]
		var txt: String = "%s\nมัดจำ %d\nนอน +%d" % [t["name"], int(t["buy_cost"]), int(t["sleep_bonus"])]
		var hb := UIFactory.make_button(txt, UIFactory.COL_BLUE if idx > GameState.housing_index else Color(0.24, 0.30, 0.38), 64, 14)
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.disabled = idx <= GameState.housing_index
		var tidx: int = idx
		hb.pressed.connect(func() -> void:
			var r: Dictionary = GameState.upgrade_housing(tidx)
			_set_feedback(str(r["message"]), bool(r["ok"]))
			_switch_tab(2)
		)
		h_row.add_child(hb)

	# 3. 10 Cities Directory (with Demo Transfer / Move City button!)
	_body_box.add_child(UIFactory.make_label("แผนที่ 10 เมืองในประเทศ (ย้ายทีมเพื่อย้ายไปอยู่เมืองอื่นได้ — สภาพเมือง/แสง/ค่าเช่า/งานเสริมเปลี่ยนจริง!)", 17, UIFactory.COL_GOLD))
	for c_data: Dictionary in WorldData.get_cities():
		var cp := PanelContainer.new()
		var is_here: bool = str(c_data["id"]) == str(city["id"])
		cp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_GOLD if is_here else UIFactory.COL_BORDER, 10, 10))
		_body_box.add_child(cp)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 10)
		cp.add_child(ch)

		var info := UIFactory.make_label("เมือง%s%s — %s\nค่าเช่าฐาน %d | งานเสริม: %s (+%d)" % [
			c_data["name"], " [อยู่ที่นี่]" if is_here else "", c_data["desc"],
			int(c_data["rent_base"]), c_data["side_job_name"], int(c_data["side_job_pay"])
		], 14, UIFactory.COL_GOLD if is_here else UIFactory.COL_TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch.add_child(info)

		if not is_here:
			var target_cid: String = _find_club_in_city(str(c_data["id"]))
			var mv_btn := UIFactory.make_button("ย้ายไปสโมสรเมืองนี้", UIFactory.COL_BLUE, 44, 14)
			mv_btn.custom_minimum_size = Vector2(175, 44)
			mv_btn.pressed.connect(func() -> void:
				var r: Dictionary = GameState.transfer_to_club(target_cid)
				_set_feedback(str(r["message"]), bool(r["ok"]))
				_switch_tab(2)
			)
			ch.add_child(mv_btn)


func _find_club_in_city(city_id: String) -> String:
	for c: Dictionary in GameState.clubs:
		if str(c["city_id"]) == city_id:
			return str(c["id"])
	return GameState.current_club_id


func _render_management_tab() -> void:
	var club: Dictionary = GameState.get_current_club()
	var is_pc: bool = EditionConfig.is_pc_extended()

	# 1. Club Financial Summary (Board & Coach)
	var fp := PanelContainer.new()
	fp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_GOLD, 12, 12))
	_body_box.add_child(fp)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	fp.add_child(fv)
	var wk_fin: Dictionary = EconomyEngine.compute_weekly_club_finances(club, true, GameState.win_streak)
	fv.add_child(UIFactory.make_label("การเงิน & บอร์ดบริหาร — %s (ดิวิชั่น %d)" % [club["name"], int(club["division"])], 18, UIFactory.COL_GOLD))
	fv.add_child(UIFactory.make_label("งบสโมสร: %d บาท | หนี้: %d | รายรับนัดเหย้า: +%d | ค่าเหนื่อยรวม: -%d | สนาม Lv.%d | ศรัทธาแฟนบอล: %d%%" % [
		int(club["club_cash"]), int(club["debt"]), int(wk_fin["total_in"]), int(wk_fin["wage_cost"]), int(club["stadium_level"]), int(club["fan_loyalty"])
	], 15, UIFactory.COL_TEXT))

	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 8)
	fv.add_child(b_row)
	var st_cost: int = 3500 * int(club["stadium_level"])
	var up_st := UIFactory.make_button("อัปเกรดสนาม & ไฟสปอตไลต์ (-%d)" % st_cost, UIFactory.COL_GREEN, 44, 15)
	up_st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up_st.pressed.connect(func() -> void:
		var r: Dictionary = GameState.upgrade_stadium()
		_set_feedback(str(r["message"]), bool(r["ok"]))
		_switch_tab(3)
	)
	b_row.add_child(up_st)

	# PC Extended Only: 4-Week Cashflow Forecast Table!
	if EditionConfig.has_cashflow_forecast():
		var cf_rows: Array[Dictionary] = EconomyEngine.build_cashflow_forecast(club, 4)
		var lines: PackedStringArray = ["[PC Extended — พยากรณ์กระแสเงินสด 4 สัปดาห์ล่วงหน้า (FM Style)]"]
		for r: Dictionary in cf_rows:
			lines.append("• อีก %d สัปดาห์ (%s): รับ +%d / จ่าย -%d => สุทธิ %+d (คงเหลือ %d)" % [
				int(r["week_offset"]), "เหย้า" if bool(r["is_home"]) else "เยือน",
				int(r["income"]), int(r["expense"]), int(r["net"]), int(r["ending_cash"])
			])
		fv.add_child(UIFactory.make_label("\n".join(lines), 14, Color(0.68, 0.90, 1.0)))

	# 2. Coach Tactics Panel (Mobile Streamlined + PC Extended Individual Instructions)
	var tp := PanelContainer.new()
	tp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_BLUE, 12, 12))
	_body_box.add_child(tp)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tp.add_child(tv)
	tv.add_child(UIFactory.make_label("แท็กติกทีม (โหมดโค้ช)" + (" + คำสั่งรายบุคคล [PC Extended]" if is_pc else " [Mobile Streamlined]"), 17, UIFactory.COL_GOLD))

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 8)
	tv.add_child(t_row)

	var f_btn := UIFactory.make_button("แผน: " + TacticsEngine.FORMATIONS[int(GameState.tactics["formation"])], UIFactory.COL_BLUE, 44, 14)
	f_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_btn.pressed.connect(func() -> void:
		GameState.tactics["formation"] = (int(GameState.tactics["formation"]) + 1) % TacticsEngine.FORMATIONS.size()
		_switch_tab(3)
	)
	t_row.add_child(f_btn)

	var m_btn := UIFactory.make_button("สไตล์: " + TacticsEngine.MENTALITIES[int(GameState.tactics["mentality"])], UIFactory.COL_GREEN, 44, 14)
	m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.pressed.connect(func() -> void:
		GameState.tactics["mentality"] = (int(GameState.tactics["mentality"]) + 1) % TacticsEngine.MENTALITIES.size()
		_switch_tab(3)
	)
	t_row.add_child(m_btn)

	var p_btn := UIFactory.make_button("เพรสซิ่ง: " + TacticsEngine.PRESS_STYLES[int(GameState.tactics["pressing"])], Color(0.68, 0.34, 0.20), 44, 14)
	p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_btn.pressed.connect(func() -> void:
		GameState.tactics["pressing"] = (int(GameState.tactics["pressing"]) + 1) % TacticsEngine.PRESS_STYLES.size()
		_switch_tab(3)
	)
	t_row.add_child(p_btn)

	# 3. Squad Management: Contract Negotiation (Board/Coach) + Sell + PC Individual Instructions!
	_body_box.add_child(UIFactory.make_label("จัดการนักเตะในทีม — ต่อรองสัญญา / ขายออก" + (" / คำสั่งรายตำแหน่ง [PC]" if is_pc else ""), 17, UIFactory.COL_GOLD))
	for npc: Dictionary in GameState.cast:
		if npc.get("role", "") != "TEAMMATE" or bool(npc.get("retired", false)):
			continue
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.08, 0.12, 0.19, 0.92), UIFactory.COL_BORDER, 10, 10))
		_body_box.add_child(sp)
		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 8)
		sp.add_child(sh)

		var lbl := UIFactory.make_label("%s [%s | OVR %d | อายุ %d]\nค่าเหนื่อย %d/ส. | สัญญา %d ปี | ค่าตัว %d | ใจ %d" % [
			npc["name"], npc.get("position", "MF"), int(npc["overall"]), int(npc["age"]),
			int(npc.get("wage", 300)), int(npc.get("contract_years", 2)), int(npc.get("value", 2500)), SocialEngine.get_overall_bond(npc)
		], 14, UIFactory.COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sh.add_child(lbl)

		var nid: String = str(npc["id"])
		if EditionConfig.has_individual_instructions():
			var cur_in: String = str(npc.get("instruction", "balanced"))
			var in_btn := UIFactory.make_button("คำสั่ง: " + cur_in, Color(0.32, 0.42, 0.64), 42, 13)
			in_btn.custom_minimum_size = Vector2(150, 42)
			in_btn.pressed.connect(func() -> void:
				var ids: Array[String] = ["balanced", "stay_forward", "playmaker", "shoot_on_sight", "mark_tight"]
				var next_i: int = (ids.find(cur_in) + 1) % ids.size()
				npc["instruction"] = ids[next_i]
				_set_feedback("ตั้งคำสั่งรายบุคคล %s -> %s" % [npc["name"], ids[next_i]], true)
				_switch_tab(3)
			)
			sh.add_child(in_btn)

		var neg_btn := UIFactory.make_button("ต่อสัญญา" + ("+โบนัส" if is_pc else ""), UIFactory.COL_GREEN, 42, 14)
		neg_btn.custom_minimum_size = Vector2(125, 42)
		neg_btn.pressed.connect(func() -> void:
			var offer_w: int = int(round(float(npc.get("wage", 300)) * 1.15))
			var g_bonus: int = 120 if EditionConfig.has_advanced_contract_clauses() else 0
			var rel_clause: int = int(npc.get("value", 3000)) * 2 if EditionConfig.has_advanced_contract_clauses() else 0
			var sell_pct: int = 15 if EditionConfig.has_advanced_contract_clauses() else 0
			var res: Dictionary = EconomyEngine.negotiate_contract(npc, offer_w, 3, g_bonus, rel_clause, sell_pct)
			_set_feedback(str(res["message"]), bool(res["accepted"]))
			_switch_tab(3)
		)
		sh.add_child(neg_btn)

		var sell_btn := UIFactory.make_button("ขายทิ้ง", UIFactory.COL_RED, 42, 14)
		sell_btn.custom_minimum_size = Vector2(88, 42)
		sell_btn.pressed.connect(func() -> void:
			var r: Dictionary = GameState.sell_squad_player(nid)
			_set_feedback(str(r["message"]), bool(r["ok"]))
			_switch_tab(3)
		)
		sh.add_child(sell_btn)

	# 4. Scouting & Transfer Market (Fog of War across 6 Divisions & 10 Cities)
	_body_box.add_child(UIFactory.make_label("แมวมอง & ตลาดซื้อขายนักเตะ (6 ดิวิชั่น 10 เมือง — ส่งแมวมองเพื่อเปิดพลังจริงและนิสัย)", 17, UIFactory.COL_GOLD))

	# PC Extended Only: Side-by-side 2-Player Scout Comparison!
	if EditionConfig.has_multi_scout_compare() and _compare_scout_ids.size() == 2:
		var p1: Dictionary = _find_scout(_compare_scout_ids[0])
		var p2: Dictionary = _find_scout(_compare_scout_ids[1])
		if not p1.is_empty() and not p2.is_empty():
			var cmp := PanelContainer.new()
			cmp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.10, 0.16, 0.28, 0.96), UIFactory.COL_GOLD, 10, 10))
			cmp.add_child(UIFactory.make_label("[PC เปรียบเทียบแมวมอง 2 คน] %s (OVR %d | วิ่ง %d ยิง %d จ่าย %d | ค่าตัว %d)  VS  %s (OVR %d | วิ่ง %d ยิง %d จ่าย %d | ค่าตัว %d)" % [
				p1["name"], int(p1["overall"]), int(p1["pace"]), int(p1["shooting"]), int(p1["passing"]), int(p1["value"]),
				p2["name"], int(p2["overall"]), int(p2["pace"]), int(p2["shooting"]), int(p2["passing"]), int(p2["value"])
			], 14, Color(0.85, 0.96, 1.0)))
			_body_box.add_child(cmp)

	var shown: int = 0
	for sc: Dictionary in GameState.scout_pool:
		if shown >= 12:
			break
		shown += 1
		var scp := PanelContainer.new()
		scp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.08, 0.11, 0.18, 0.88), UIFactory.COL_BORDER, 8, 8))
		_body_box.add_child(scp)
		var sch := HBoxContainer.new()
		sch.add_theme_constant_override("separation", 8)
		scp.add_child(sch)

		var scouted: bool = bool(sc.get("scouted", false))
		var stat_str: String = "OVR จริง: %d | นิสัย: %s" % [int(sc["overall"]), ", ".join(sc["traits"])] if scouted else "ประเมินคร่าว ๆ: %d–%d (ยังไม่สเกาท์)" % [int(sc["est_min"]), int(sc["est_max"])]
		var info_l := UIFactory.make_label("%s [%s | อายุ %d] — %s (D%d เมือง%s)\n%s | ค่าตัว %d" % [
			sc["name"], sc["position"], int(sc["age"]), sc["club_name"], int(sc["division"]), sc["city_name"], stat_str, int(sc["value"])
		], 14, UIFactory.COL_TEXT)
		info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sch.add_child(info_l)

		var sid: String = str(sc["id"])
		if not scouted:
			var sb := UIFactory.make_button("ส่งแมวมอง (-250)", UIFactory.COL_BLUE, 42, 14)
			sb.custom_minimum_size = Vector2(150, 42)
			sb.pressed.connect(func() -> void:
				var r: Dictionary = GameState.scout_player(sid)
				_set_feedback(str(r["message"]), bool(r["ok"]))
				_switch_tab(3)
			)
			sch.add_child(sb)
		else:
			if EditionConfig.has_multi_scout_compare():
				var cb := UIFactory.make_button("เทียบ", Color(0.45, 0.32, 0.68), 42, 13)
				cb.custom_minimum_size = Vector2(72, 42)
				cb.pressed.connect(func() -> void:
					if not _compare_scout_ids.has(sid):
						_compare_scout_ids.append(sid)
						if _compare_scout_ids.size() > 2:
							_compare_scout_ids.pop_front()
					_switch_tab(3)
				)
				sch.add_child(cb)
			var buy_b := UIFactory.make_button("ซื้อตัว (%d)" % int(sc["value"]), UIFactory.COL_GREEN, 42, 14)
			buy_b.custom_minimum_size = Vector2(140, 42)
			buy_b.pressed.connect(func() -> void:
				var r: Dictionary = GameState.sign_scouted_player(sid)
				_set_feedback(str(r["message"]), bool(r["ok"]))
				_switch_tab(3)
			)
			sch.add_child(buy_b)


func _find_scout(sid: String) -> Dictionary:
	for s: Dictionary in GameState.scout_pool:
		if str(s["id"]) == sid:
			return s
	return {}


func _render_settings_news_tab() -> void:
	# Settings + Dual Edition Switcher + Career Transition
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_GOLD, 12, 12))
	_body_box.add_child(sp)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	sp.add_child(sv)
	sv.add_child(UIFactory.make_label("ตั้งค่าเวอร์ชัน (Mobile APK ↔ PC Extended) & กราฟิก HD-2D", 17, UIFactory.COL_GOLD))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	sv.add_child(row)

	var ed_btn := UIFactory.make_button("สลับเวอร์ชัน: " + EditionConfig.get_edition_name(), Color(0.42, 0.28, 0.68), 46, 15)
	ed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_btn.pressed.connect(func() -> void:
		var nxt: EditionConfig.Edition = EditionConfig.Edition.PC_EXTENDED if EditionConfig.is_mobile_edition() else EditionConfig.Edition.MOBILE
		EditionConfig.set_edition(nxt)
		SettingsManager.save_settings()
		_set_feedback("เปลี่ยนเป็นโหมด " + EditionConfig.get_edition_name() + " แล้ว!", true)
		_switch_tab(4)
	)
	row.add_child(ed_btn)

	var gfx_btn := UIFactory.make_button("กราฟิก: " + SettingsManager.get_graphics_name(), UIFactory.COL_BLUE, 46, 15)
	gfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gfx_btn.pressed.connect(func() -> void:
		SettingsManager.set_graphics_quality((SettingsManager.graphics_quality + 1) % 3)
		_switch_tab(4)
	)
	row.add_child(gfx_btn)

	var touch_btn := UIFactory.make_button("ปุ่มสัมผัส: " + ("เปิดตลอด" if EditionConfig.force_touch_controls else "อัตโนมัติ"), Color(0.24, 0.42, 0.44), 46, 15)
	touch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	touch_btn.pressed.connect(func() -> void:
		EditionConfig.force_touch_controls = not EditionConfig.force_touch_controls
		SettingsManager.save_settings()
		EventBus.edition_changed.emit(EditionConfig.get_edition_name())
		_switch_tab(4)
	)
	row.add_child(touch_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	sv.add_child(row2)

	var save_b := UIFactory.make_button("💾 บันทึกเกมทันที", UIFactory.COL_GREEN, 44, 15)
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_b.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_game()
		_set_feedback("บันทึกเซฟลงเครื่องเรียบร้อย!" if ok else "บันทึกไม่สำเร็จ", ok)
	)
	row2.add_child(save_b)

	if GameState.role == "player":
		var ret_b := UIFactory.make_button("อำลาสนาม → ผันตัวเป็นโค้ช", Color(0.72, 0.48, 0.16), 44, 15)
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.pressed.connect(func() -> void:
			GameState.role = "coach"
			GameState.add_news("ประกาศแขวนสตั๊ดและรับตำแหน่งหัวหน้าโค้ชต่อทันที!")
			_set_feedback("เปลี่ยนบทบาทจากนักเตะเป็นโค้ชผู้จัดการทีมแล้ว!", true)
			_switch_tab(4)
		)
		row2.add_child(ret_b)

	var title_b := UIFactory.make_button("กลับหน้าเมนูหลัก", UIFactory.COL_RED, 44, 15)
	title_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_b.pressed.connect(func() -> void:
		SaveManager.save_game()
		get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
	row2.add_child(title_b)

	# News Feed
	_body_box.add_child(UIFactory.make_label("ข่าวสารลีกและประวัติชีวิตของคุณ", 17, UIFactory.COL_GOLD))
	for item: String in GameState.news_feed:
		var np := PanelContainer.new()
		np.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.08, 0.10, 0.16, 0.85), Color(0.22, 0.26, 0.36, 0.5), 8, 8))
		np.add_child(UIFactory.make_label(item, 14, UIFactory.COL_TEXT))
		_body_box.add_child(np)
