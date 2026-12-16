class_name PlayerHubView
extends RefCounted
## FC 26 Player Career Hub Views:
## - player_home: OVR Shield, 4 vital KPI tiles, Next Objective, Quick Life actions, Dilemma, Next Match
## - player_career: 5 skill bars + personal training, Coach/Board standing, Wage Raise, Transfer Offers
## - player_life: Bills + Pay All, 4 Housing Upgrades, Side Job, Interactive All-Cast Relationships (Talk & Gift)


static func render_home(box: VBoxContainer, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_PLAYER_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var city: Dictionary = GameState.get_current_city()
	var pos_id: String = "FW"
	var ovr: int = CharacterGenerator.compute_player_ovr({
		"pace": GameState.pace,
		"shooting": GameState.shooting,
		"passing": GameState.passing,
		"stamina": GameState.stamina_stat,
		"defending": GameState.defending,
	}, pos_id)

	# 1. FC 26 Player OVR Shield Hero Card
	var hero := UIFactory.make_accent_card(accent, 14)
	box.add_child(hero)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	var shield := PanelContainer.new()
	shield.custom_minimum_size = Vector2(96, 96)
	shield.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.ROLE_PLAYER_DARK, UITokens.COL_GOLD, 14, 8, true, 2))
	hh.add_child(shield)
	var sv := VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 2)
	shield.add_child(sv)
	sv.add_child(UIFactory.make_label("OVR", 12, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	sv.add_child(UIFactory.make_label(str(ovr), 34, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER))
	sv.add_child(UIFactory.make_label(pos_id, 12, accent, HORIZONTAL_ALIGNMENT_CENTER))

	var portrait := UIFactory.make_portrait_rect("player", 72)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(portrait)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 4)
	hh.add_child(info_v)
	info_v.add_child(UIFactory.make_label("%s (อายุ %d ปี)" % [GameState.player_name, GameState.age], UITokens.FONT_H1, UITokens.TEXT_PRIMARY))
	info_v.add_child(UIFactory.make_body_label(
		"%s • ดิวิชั่น %d • เมือง%s\nลงสนาม %d นัด | ยิง %d | แอสซิสต์ %d | ความฟิต %d%% | สตั๊ด Lv.%d" % [
			str(club.get("name", "-")), int(club.get("division", 6)), str(city.get("name", "-")),
			GameState.career_matches, GameState.career_goals, GameState.career_assists,
			GameState.fitness, GameState.boots_level
		],
		UITokens.FONT_SUB, UITokens.TEXT_MUTED
	))

	# 2. Four Vital KPI Tiles
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 10)
	box.add_child(kpi_row)

	var k1 := UIFactory.make_kpi_tile("พลังงาน", "%d%%" % GameState.energy, accent if GameState.energy >= 35 else UITokens.COL_DANGER, "พักผ่อนเพื่อฟื้นแรง", "energy")
	k1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k1)

	var k2 := UIFactory.make_kpi_tile("ความอิ่ม", "%d%%" % GameState.hunger, UITokens.COL_SUCCESS if GameState.hunger >= 35 else UITokens.COL_WARNING, "กินก่อนซ้อม/แข่ง", "food")
	k2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k2)

	var k3 := UIFactory.make_kpi_tile("ความสะอาด", "%d%%" % GameState.hygiene, UITokens.COL_INFO if GameState.hygiene >= 35 else UITokens.COL_WARNING, "มีผลต่อบทสนทนา", "shower")
	k3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k3)

	var k4 := UIFactory.make_kpi_tile("เงินส่วนตัว", "%d บ." % GameState.personal_cash, UITokens.COL_GOLD, "ค้างบิล %d บ." % GameState.unpaid_bills, "money")
	k4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k4)

	# 3. Next Objective Banner (interactive!)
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
	ov.add_child(UIFactory.make_label("เป้าหมายถัดไป (นักเตะ)", UITokens.FONT_H3, obj_col))
	ov.add_child(UIFactory.make_body_label(str(obj.get("text", "")), UITokens.FONT_BODY, UITokens.TEXT_PRIMARY))
	var obj_tab: String = str(obj.get("hub_tab", "player_career"))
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

	# 4. Weekly Dilemma (if active)
	if not GameState.pending_dilemma.is_empty():
		_append_dilemma_card(box, accent, on_msg, on_refresh)

	# 5. Quick Daily Life Actions
	var act_card := UIFactory.make_card(UITokens.BG_CARD, UITokens.BORDER_SUBTLE, 12)
	box.add_child(act_card)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	act_card.add_child(av)
	av.add_child(UIFactory.make_label("กิจวัตรประจำวัน (จัดการจากที่พัก)", UITokens.FONT_H3, UITokens.COL_GOLD))

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	av.add_child(btn_row)

	var cook_b := UIFactory.make_button("กินที่ห้อง (-35 บ.)", UITokens.COL_SUCCESS, 48, 15, "food")
	cook_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cook_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_cook_home()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	btn_row.add_child(cook_b)

	var shower_b := UIFactory.make_button("อาบน้ำ (+55 สะอาด)", UITokens.COL_INFO, 48, 15, "shower")
	shower_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shower_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_shower()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	btn_row.add_child(shower_b)

	var sleep_b := UIFactory.make_button("นอนขึ้นวันใหม่", accent, 48, 15, "sleep")
	sleep_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sleep_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_sleep()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", true)))
		on_refresh.call()
	)
	btn_row.add_child(sleep_b)

	# 6. Next Match Preview Card (with Play Match CTA!)
	_append_next_match_card(box, accent, state)


static func render_career(box: VBoxContainer, _state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_PLAYER_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var coach: Dictionary = GameState.get_npc("npc_coach")
	var board: Dictionary = GameState.get_npc("npc_board")
	var sel: String = SocialEngine.compute_coach_selection(coach, GameState.fitness, GameState.morale) if not coach.is_empty() else "STARTER"
	var sel_thai: String = "ตัวจริง 11 คนแรก" if sel == "STARTER" else ("ตัวสำรอง (เร่งซ้อม/คุยกับโค้ช)" if sel == "BENCH_SUB" else "เสี่ยงโดนดรอป / ขึ้นบัญชีขาย")

	box.add_child(UIFactory.make_section_header(
		"อาชีพนักเตะ & สัญญา — %s" % GameState.player_name,
		"พัฒนาค่าพลังส่วนตัว รักษาตำแหน่งตัวจริงกับโค้ช ขอขึ้นค่าเหนื่อยกับบอร์ด หรือรับข้อเสนอย้ายข้ามเมือง",
		accent, "ball"
	))

	# 1. Five Skill Bars + Personal Training
	var skill_card := UIFactory.make_accent_card(accent, 12)
	box.add_child(skill_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	skill_card.add_child(sv)
	sv.add_child(UIFactory.make_label("ค่าพลังนักเตะ & ซ้อมส่วนตัว (-20 พลังงาน / -16 อิ่ม / +12 ความฟิต)", UITokens.FONT_H3, UITokens.COL_GOLD))

	var skills: Array[Dictionary] = [
		{"label": "สปีดวิ่ง (Pace)", "val": GameState.pace, "col": accent},
		{"label": "การยิงประตู (Shooting)", "val": GameState.shooting, "col": UITokens.COL_GOLD},
		{"label": "การจ่ายบอล (Passing)", "val": GameState.passing, "col": UITokens.COL_INFO},
		{"label": "ความอึด (Stamina)", "val": GameState.stamina_stat, "col": UITokens.COL_SUCCESS},
		{"label": "เกมรับ (Defending)", "val": GameState.defending, "col": UITokens.COL_WARNING},
	]
	for sk: Dictionary in skills:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		sv.add_child(row)
		var name_l := UIFactory.make_label(str(sk["label"]), 14, UITokens.TEXT_PRIMARY)
		name_l.custom_minimum_size.x = 185
		row.add_child(name_l)
		var bar := UIFactory.make_progress_bar(float(sk["val"]), 99.0, sk["col"], 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var val_l := UIFactory.make_label("%d/99" % int(sk["val"]), 14, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		val_l.custom_minimum_size.x = 58
		row.add_child(val_l)

	var train_row := HBoxContainer.new()
	train_row.add_theme_constant_override("separation", 8)
	sv.add_child(train_row)
	var drills: Array[Dictionary] = [
		{"id": "pace", "label": "ซ้อมสปีด"},
		{"id": "shooting", "label": "ซ้อมยิงประตู"},
		{"id": "passing", "label": "ซ้อมจ่ายบอล"},
		{"id": "stamina", "label": "ซ้อมฟิต & รับ"},
	]
	for d: Dictionary in drills:
		var did: String = str(d["id"])
		var tb := UIFactory.make_button(str(d["label"]), accent, 48, 14, "train")
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func() -> void:
			var r: Dictionary = GameState.do_train(did)
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		train_row.add_child(tb)

	# 2. Coach Selection & Board Wage Card
	var stand_card := UIFactory.make_accent_card(UITokens.COL_INFO, 12)
	box.add_child(stand_card)
	var stv := VBoxContainer.new()
	stv.add_theme_constant_override("separation", 8)
	stand_card.add_child(stv)
	stv.add_child(UIFactory.make_label("สถานะในสโมสร & สัญญาส่วนตัว", UITokens.FONT_H3, UITokens.COL_GOLD))
	stv.add_child(UIFactory.make_body_label(
		"สโมสรปัจจุบัน: %s (ดิวิชั่น %d)\nสถานะจากโค้ช: %s\nค่าเหนื่อยปัจจุบัน: %d บาท/สัปดาห์ | ความเชื่อใจจากบอร์ด: %d" % [
			str(club.get("name", "-")), int(club.get("division", 6)),
			sel_thai, int(club.get("player_weekly_wage", 300)), int(board.get("trust", 15))
		],
		UITokens.FONT_BODY, UITokens.TEXT_PRIMARY
	))

	var raise_b := UIFactory.make_button("ยื่นขอขึ้นค่าเหนื่อยกับบอร์ดบริหาร (+22%)", UITokens.COL_GOLD, 48, 15, "contract")
	raise_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.request_player_wage_raise()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	stv.add_child(raise_b)

	# 3. Cross-City Transfer Offers
	box.add_child(UIFactory.make_section_header(
		"ข้อเสนอย้ายสโมสรข้ามเมือง",
		"เลือกย้ายทีมได้เมื่อต้องการความท้าทายใหม่ เมือง ที่พัก และเพื่อนร่วมทีมจะเปลี่ยนตามสโมสรใหม่",
		UITokens.COL_GOLD, "briefcase"
	))
	var offers: Array[Dictionary] = GameState.get_player_transfer_offers()
	for c: Dictionary in offers:
		var o_city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var op := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_SUBTLE, 10)
		box.add_child(op)
		var oh := HBoxContainer.new()
		oh.add_theme_constant_override("separation", 10)
		op.add_child(oh)
		oh.add_child(UIFactory.make_club_crest(c.get("primary_color", accent), c.get("secondary_color", Color.WHITE), 36))
		var info := UIFactory.make_body_label(
			"%s (ดิวิชั่น %d • เมือง%s)\nค่าเหนื่อยเสนอ: %d บ./สัปดาห์ | ค่าเช่าฐาน: %d | งานเสริม: %s" % [
				str(c["name"]), int(c["division"]), str(o_city["name"]),
				int(c["player_weekly_wage"]), int(o_city["rent_base"]), str(o_city["side_job_name"])
			],
			UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
		)
		oh.add_child(info)
		var cid: String = str(c["id"])
		var acc_b := UIFactory.make_button("เซ็นย้ายทีม", accent, 48, 14, "check")
		acc_b.custom_minimum_size.x = 136
		acc_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.transfer_to_club(cid)
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		oh.add_child(acc_b)


static func render_life(box: VBoxContainer, _state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_PLAYER_ACCENT
	var city: Dictionary = GameState.get_current_city()
	var bills: Dictionary = EconomyEngine.compute_weekly_personal_bills(city, GameState.housing_index, "player")

	box.add_child(UIFactory.make_section_header(
		"ชีวิตส่วนตัว บิล ที่พัก & ความสัมพันธ์ — เมือง%s" % str(city["name"]),
		"ดูแลค่าใช้จ่ายส่วนตัว อัปเกรดที่พัก ทำงานเสริม และพูดคุยหรือมอบของฝากให้ครอบครัว โค้ช เพื่อนร่วมทีม และบอร์ด",
		accent, "home"
	))

	# 1. Bills Breakdown + Pay All
	var bill_col: Color = UITokens.COL_DANGER if GameState.unpaid_bills > 0 else accent
	var bp := UIFactory.make_accent_card(bill_col, 12)
	box.add_child(bp)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bp.add_child(bv)
	bv.add_child(UIFactory.make_label("บิลส่วนตัวประจำสัปดาห์ & ที่พักปัจจุบัน", UITokens.FONT_H3, UITokens.COL_GOLD))
	var outage_note: String = ""
	if GameState.power_outage:
		outage_note += " [ไฟถูกตัด]"
	if GameState.water_outage:
		outage_note += " [น้ำถูกตัด]"
	bv.add_child(UIFactory.make_body_label(
		"ที่พัก: %s | เงินส่วนตัว: %d บ.\nค่าเช่า %d + ค่าไฟ %d + ค่าน้ำ %d + ค่าชุด %d = %d บ./สัปดาห์\nยอดค้างจ่ายปัจจุบัน: %d บ.%s" % [
			str(bills.get("housing_name", "-")), GameState.personal_cash,
			int(bills.get("rent", 0)), int(bills.get("electric", 0)),
			int(bills.get("water", 0)), int(bills.get("kit", 0)),
			int(bills.get("total", 0)), GameState.unpaid_bills, outage_note
		],
		UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
	))

	var pay_row := HBoxContainer.new()
	pay_row.add_theme_constant_override("separation", 10)
	bv.add_child(pay_row)
	var pay_b := UIFactory.make_button("ชำระบิลทั้งหมด (%d บ.)" % GameState.unpaid_bills, UITokens.COL_SUCCESS, 48, 15, "money")
	pay_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay_b.disabled = GameState.unpaid_bills <= 0
	pay_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.pay_all_bills()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	pay_row.add_child(pay_b)

	var job_b := UIFactory.make_button("งานเสริม: %s (+%d บ.)" % [str(city["side_job_name"]), int(city["side_job_pay"])], UITokens.COL_WARNING, 48, 14, "briefcase")
	job_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	job_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_side_job()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	pay_row.add_child(job_b)

	# 2. Four Housing Upgrade Cards
	var h_title := UIFactory.make_label("อัปเกรดที่พัก (พักผ่อนฟื้นพลังงานดีขึ้น)", UITokens.FONT_H3, UITokens.COL_GOLD)
	box.add_child(h_title)
	var h_grid := GridContainer.new()
	h_grid.columns = 2
	h_grid.add_theme_constant_override("h_separation", 10)
	h_grid.add_theme_constant_override("v_separation", 10)
	box.add_child(h_grid)

	for idx in range(WorldData.HOUSING_TIERS.size()):
		var t: Dictionary = WorldData.HOUSING_TIERS[idx]
		var is_cur: bool = idx == GameState.housing_index
		var is_owned: bool = idx <= GameState.housing_index
		var hc := UIFactory.make_accent_card(UITokens.COL_GOLD if is_cur else (UITokens.COL_INFO if not is_owned else UITokens.BORDER_SUBTLE), 10)
		hc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_grid.add_child(hc)
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 6)
		hc.add_child(hv)
		hv.add_child(UIFactory.make_label(str(t["name"]) + (" (ปัจจุบัน)" if is_cur else ""), 15, UITokens.COL_GOLD if is_cur else UITokens.TEXT_PRIMARY))
		hv.add_child(UIFactory.make_body_label("มัดจำ %d บ. | ค่าเช่า x%.1f | นอน +%d พลังงาน" % [
			int(t["buy_cost"]), float(t["rent_mult"]), int(t["sleep_bonus"])
		], 13, UITokens.TEXT_MUTED))
		var tidx: int = idx
		var ub := UIFactory.make_button("ใช้งานอยู่" if is_cur else ("ผ่านมาแล้ว" if is_owned else "ย้ายเข้า (-%d บ.)" % int(t["buy_cost"])), UITokens.COL_INFO if not is_owned else UITokens.BG_ELEVATED, 48, 14, "home")
		ub.disabled = is_owned
		ub.pressed.connect(func() -> void:
			var r: Dictionary = GameState.upgrade_housing(tidx)
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		hv.add_child(ub)

	# 3. Interactive All-Cast Relationships (Family, Coach, Board, Shopkeeper, Teammates)
	box.add_child(UIFactory.make_section_header(
		"ความสัมพันธ์ทุกคนรอบตัว (%d คน)" % GameState.cast.size(),
		"คุยตรงจากหน้านี้หรือมอบของฝากในกระเป๋า (%d ชิ้น) เพื่อเพิ่มความไว้วางใจและโอกาสส่งบอลในสนาม" % GameState.gift_inventory.size(),
		accent, "team"
	))

	for npc: Dictionary in GameState.cast:
		var nid: String = str(npc["id"])
		var nrole: String = str(npc.get("role", ""))
		var bond: int = SocialEngine.get_overall_bond(npc)
		var b_col: Color = UITokens.COL_SUCCESS if bond >= 30 else (UITokens.COL_GOLD if bond >= 0 else UITokens.COL_DANGER)

		var np := UIFactory.make_accent_card(b_col, 10)
		box.add_child(np)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 6)
		np.add_child(nv)

		var top_h := HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 10)
		nv.add_child(top_h)
		var port := UIFactory.make_portrait_rect(str(npc.get("sprite_key", "teammate_a")), 44)
		port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_h.add_child(port)

		var meta_v := VBoxContainer.new()
		meta_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_v.add_theme_constant_override("separation", 2)
		top_h.add_child(meta_v)

		var extra_note: String = ""
		if nrole == "TEAMMATE":
			extra_note = " | โอกาสส่งบอลให้คุณ: %d%%" % int(round(SocialEngine.compute_pass_willingness(npc) * 100.0))
			if bool(npc.get("retired", false)):
				extra_note += " [เลิกเล่นแล้ว]"
			elif bool(npc.get("want_leave", false)):
				extra_note += " [อยากย้ายทีม]"
		elif nrole == "COACH":
			extra_note = " | ผู้จัดตัวจริง-สำรอง"
		elif nrole == "BOARD":
			extra_note = " | ผู้พิจารณาค่าเหนื่อยและสัญญา"
		elif nrole == "FAMILY":
			extra_note = " | ห่างบ้าน %d วัน" % GameState.days_since_family

		meta_v.add_child(UIFactory.make_label("%s — %s (%d)" % [str(npc["name"]), SocialEngine.get_bond_label(npc), bond], 15, b_col))
		meta_v.add_child(UIFactory.make_body_label(
			"นิสัย: %s | ชอบ: %s%s" % [", ".join(npc.get("traits", [])), ", ".join(npc.get("likes", [])), extra_note],
			13, UITokens.TEXT_MUTED
		))

		# Direct Talk topics + Gift button
		var act_flow := HFlowContainer.new()
		act_flow.add_theme_constant_override("h_separation", 8)
		act_flow.add_theme_constant_override("v_separation", 8)
		nv.add_child(act_flow)

		var topics: Array[Dictionary] = SocialEngine.get_available_topics("player", npc)
		for t_item: Dictionary in topics:
			var tid: String = str(t_item["id"])
			var t_icon: String = str(t_item.get("icon_key", "team"))
			if t_icon == "chat":
				t_icon = "team"
			var tb := UIFactory.make_button(str(t_item["label"]), UITokens.BG_ELEVATED.lightened(0.1), 48, 13, t_icon)
			tb.custom_minimum_size.x = 175
			tb.pressed.connect(func() -> void:
				var r: Dictionary = GameState.talk_npc(nid, tid)
				on_msg.call("%s: \"%s\" (%+d)" % [str(npc["name"]), str(r.get("reply", "")), int(r.get("delta", 0))], int(r.get("delta", 0)) >= 0)
				on_refresh.call()
			)
			act_flow.add_child(tb)

		if not GameState.gift_inventory.is_empty():
			var first_gift_id: String = str(GameState.gift_inventory[0])
			var gb := UIFactory.make_button("ให้ของฝาก (%s)" % _gift_name(first_gift_id), UITokens.COL_GOLD, 48, 13, "star")
			gb.custom_minimum_size.x = 185
			gb.pressed.connect(func() -> void:
				var r: Dictionary = GameState.give_gift_to_npc(nid, first_gift_id)
				on_msg.call("%s: \"%s\" (%+d)" % [str(npc["name"]), str(r.get("reply", "")), int(r.get("delta", 0))], int(r.get("delta", 0)) >= 0)
				on_refresh.call()
			)
			act_flow.add_child(gb)


static func _append_dilemma_card(box: VBoxContainer, accent: Color, on_msg: Callable, on_refresh: Callable) -> void:
	var dil: Dictionary = GameState.pending_dilemma
	var card := UIFactory.make_accent_card(UITokens.COL_WARNING, 12)
	box.add_child(card)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	card.add_child(dv)
	dv.add_child(UIFactory.make_label("เหตุการณ์สำคัญประจำสัปดาห์: %s" % str(dil.get("title", "")), UITokens.FONT_H3, UITokens.COL_GOLD))
	dv.add_child(UIFactory.make_body_label(str(dil.get("desc", "")), UITokens.FONT_SUB, UITokens.TEXT_PRIMARY))
	for opt: Dictionary in dil.get("options", []):
		var opt_copy: Dictionary = opt
		var ob := UIFactory.make_button(str(opt_copy.get("label", "เลือก")), accent, 48, 14, "check")
		ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ob.pressed.connect(func() -> void:
			var summary: String = GameState.resolve_dilemma(opt_copy)
			on_msg.call(summary, true)
			on_refresh.call()
		)
		dv.add_child(ob)


static func _append_next_match_card(box: VBoxContainer, accent: Color, state: Dictionary = {}) -> void:
	var fix: Dictionary = GameState.get_current_fixture()
	var card := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_SUBTLE, 12)
	box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	v.add_child(UIFactory.make_label("โปรแกรมแข่งขันสัปดาห์ที่ %d" % GameState.week, UITokens.FONT_H3, UITokens.COL_GOLD))
	if fix.is_empty():
		v.add_child(UIFactory.make_body_label("ไม่มีตารางแข่งขันในสัปดาห์นี้", UITokens.FONT_SUB, UITokens.TEXT_MUTED))
		return
	var hc: Dictionary = GameState.clubs_by_id.get(str(fix.get("home_id", "")), {})
	var ac: Dictionary = GameState.clubs_by_id.get(str(fix.get("away_id", "")), {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(UIFactory.make_club_crest(hc.get("primary_color", accent), hc.get("secondary_color", Color.WHITE), 32))
	var match_txt: String = "%s  VS  %s (%s)" % [
		str(hc.get("name", "-")), str(ac.get("name", "-")),
		"แข่งแล้ว" if GameState.match_played_this_week else ("วันแข่งวันนี้!" if GameState.day_in_week == 4 else "รอวันแข่ง (วันอาทิตย์)")
	]
	row.add_child(UIFactory.make_body_label(match_txt, UITokens.FONT_BODY, UITokens.TEXT_PRIMARY))
	row.add_child(UIFactory.make_club_crest(ac.get("primary_color", UITokens.COL_INFO), ac.get("secondary_color", Color.WHITE), 32))
	if not GameState.match_played_this_week and state.has("_start_match"):
		var play_b := UIFactory.make_button("ไปสนามลงแข่งเลย!", UITokens.COL_SUCCESS, 48, 15, "stadium")
		play_b.pressed.connect(func() -> void:
			(state["_start_match"] as Callable).call()
		)
		v.add_child(play_b)


static func _gift_name(gift_id: String) -> String:
	for g: Dictionary in WorldData.get_gifts():
		if str(g["id"]) == gift_id:
			return str(g["name"])
	return gift_id
