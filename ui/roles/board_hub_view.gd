class_name BoardHubView
extends RefCounted
## FC 26 Board Executive Hub Views:
## - board_home: Executive KPI tiles, Next Objective, Weekly Dilemma, Sponsor Pitch, Team Bonus, Advance Day
## - board_finance: Weekly P&L, 4-Week Cashflow Forecast, Ticket Tiers, 3 Sponsor Deals, 4 Facility Upgrades
## - board_club: Head Coach Oversight + Replace Coach, Interactive Contract Negotiation (syncs weekly_wage_bill + saves) + Sell Player


static func render_home(box: VBoxContainer, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_BOARD_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var rank: int = LeagueSimulator.get_club_rank(GameState.clubs, GameState.current_club_id, int(club.get("division", 6)))
	var embargo: bool = EconomyEngine.is_under_transfer_embargo(club)

	box.add_child(UIFactory.make_section_header(
		"ห้องประชุมบอร์ดบริหาร — %s (ดิวิชั่น %d)" % [str(club.get("name", "-")), int(club.get("division", 6))],
		"กำกับดูแลคลังสโมสร หนี้สิน สปอนเซอร์ การต่อรองสัญญา และการสรรหาหัวหน้าโค้ช (ทุกการตัดสินใจมีผลต่อสโมสรเสมอ)",
		accent, "board"
	))

	# 1. Four Executive KPI Tiles
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 10)
	box.add_child(kpi_row)

	var cash: int = int(club.get("club_cash", 0))
	var k1 := UIFactory.make_kpi_tile("คลังสโมสร", "%d บ." % cash, UITokens.COL_DANGER if embargo else (UITokens.COL_SUCCESS if cash >= 0 else UITokens.COL_WARNING), "ติดโทษห้ามซื้อ!" if embargo else "สภาพคล่องปัจจุบัน", "money")
	k1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k1)

	var debt: int = int(club.get("debt", 0))
	var k2 := UIFactory.make_kpi_tile("หนี้สโมสร", "%d บ." % debt, UITokens.COL_DANGER if debt > 10000 else UITokens.COL_WARNING, "ดอกเบี้ย 2%/สัปดาห์", "finance")
	k2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k2)

	var fan_l: int = int(club.get("fan_loyalty", 50))
	var k3 := UIFactory.make_kpi_tile("ศรัทธาแฟนบอล", "%d%%" % fan_l, UITokens.COL_SUCCESS if fan_l >= 60 else (accent if fan_l >= 35 else UITokens.COL_DANGER), "ส่งผลต่อยอดตั๋วเหย้า", "star")
	k3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_row.add_child(k3)

	var k4 := UIFactory.make_kpi_tile("สนาม & อันดับ", "Lv.%d / #%d" % [int(club.get("stadium_level", 1)), maxi(1, rank)], UITokens.COL_GOLD, "%d แต้มในลีก" % int(club.get("pts", 0)), "stadium")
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
	ov.add_child(UIFactory.make_label("วาระสำคัญสำหรับบอร์ดบริหาร", UITokens.FONT_H3, obj_col))
	ov.add_child(UIFactory.make_body_label(str(obj.get("text", "")), UITokens.FONT_BODY, UITokens.TEXT_PRIMARY))
	var obj_tab: String = str(obj.get("hub_tab", "board_finance"))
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

	# 4. Executive Quick Actions (Sponsor Pitch, Team Bonus, VIP Match, Advance Day)
	var act_card := UIFactory.make_card(UITokens.BG_CARD, UITokens.BORDER_SUBTLE, 12)
	box.add_child(act_card)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	act_card.add_child(av)
	av.add_child(UIFactory.make_label("คำสั่งผู้บริหารประจำวัน", UITokens.FONT_H3, UITokens.COL_GOLD))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	av.add_child(row)

	var pitch_b := UIFactory.make_button("เดินสายดีลสปอนเซอร์", UITokens.COL_SUCCESS, 48, 14, "briefcase")
	pitch_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_board_sponsor_pitch()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	row.add_child(pitch_b)

	var bonus_b := UIFactory.make_button("อัดฉีดโบนัสทีม (-1,000 บ.)", accent, 48, 14, "star")
	bonus_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bonus_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.pay_team_bonus()
		on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
		on_refresh.call()
	)
	row.add_child(bonus_b)

	var adv_b := UIFactory.make_button("เลื่อนวันถัดไป", UITokens.COL_INFO, 48, 14, "calendar")
	adv_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	adv_b.pressed.connect(func() -> void:
		var r: Dictionary = GameState.do_sleep()
		var ok: bool = bool(r.get("ok", true))
		var msg: String = "เข้าสู่วันใหม่เรียบร้อย (สัปดาห์ที่ %d %s)" % [GameState.week, GameState.get_day_label()] if ok else str(r.get("message", ""))
		on_msg.call(msg, ok)
		on_refresh.call()
	)
	row.add_child(adv_b)

	if not GameState.match_played_this_week and not GameState.get_current_fixture().is_empty() and state.has("_start_match"):
		var vip_b := UIFactory.make_button("เข้าห้อง VIP ชมเกมการแข่งขันสัปดาห์นี้!", UITokens.COL_SUCCESS, 48, 15, "stadium")
		vip_b.pressed.connect(func() -> void:
			(state["_start_match"] as Callable).call()
		)
		av.add_child(vip_b)


static func render_finance(box: VBoxContainer, _state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_BOARD_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var rank: int = LeagueSimulator.get_club_rank(GameState.clubs, GameState.current_club_id, int(club.get("division", 6)))
	var wk_fin: Dictionary = EconomyEngine.compute_weekly_club_finances(club, true, GameState.win_streak, "", rank)

	box.add_child(UIFactory.make_section_header(
		"คลังการเงิน ราคาตั๋ว สปอนเซอร์ & 4 อาคาร — %s" % str(club.get("name", "-")),
		"วางแผนรายรับ-รายจ่ายล่วงหน้า ปรับราคาตั๋ว เลือกดีลสปอนเซอร์ และลงทุนโครงสร้างสโมสร",
		accent, "money"
	))

	# 1. Weekly P&L Breakdown
	var pnl_card := UIFactory.make_accent_card(accent, 12)
	box.add_child(pnl_card)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pnl_card.add_child(pv)
	pv.add_child(UIFactory.make_label("สรุปรายรับ-รายจ่ายประจำสัปดาห์ (ประมาณการนัดเหย้า)", UITokens.FONT_H3, UITokens.COL_GOLD))
	pv.add_child(UIFactory.make_body_label(
		"เงินคลังคงเหลือ: %d บ. | หนี้สโมสร: %d บ.\nรายรับ: ค่าตั๋ว +%d | สปอนเซอร์ +%d  => รวมรับ +%d บ.\nรายจ่าย: ค่าเหนื่อย -%d | สนาม -%d | อาคารเสริม -%d | ดอกเบี้ย -%d  => รวมจ่าย -%d บ.\nกระแสเงินสดสุทธิ: %+d บ./สัปดาห์ (หากคลังต่ำกว่า -5,000 บ. จะติดโทษห้ามซื้อตัวและเสี่ยงโดนตัดแต้ม!)" % [
			int(club.get("club_cash", 0)), int(club.get("debt", 0)),
			int(wk_fin["ticket_income"]), int(wk_fin["sponsor_income"]), int(wk_fin["total_in"]),
			int(wk_fin["wage_cost"]), int(wk_fin["stadium_upkeep"]), int(wk_fin.get("facility_upkeep", 0)),
			int(wk_fin["debt_interest"]), int(wk_fin["total_out"]), int(wk_fin["net"])
		],
		UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
	))

	# 2. 4-Week Cashflow Forecast
	var cf_card := UIFactory.make_accent_card(UITokens.COL_INFO, 12)
	box.add_child(cf_card)
	var cfv := VBoxContainer.new()
	cfv.add_theme_constant_override("separation", 4)
	cf_card.add_child(cfv)
	cfv.add_child(UIFactory.make_label("พยากรณ์กระแสเงินสด 4 สัปดาห์ล่วงหน้า", UITokens.FONT_H3, UITokens.COL_INFO))
	var rows: Array[Dictionary] = EconomyEngine.build_cashflow_forecast(club, 4, rank)
	var cf_lines: PackedStringArray = []
	for r: Dictionary in rows:
		var risk_txt: String = " [เสี่ยงห้ามซื้อตัว!]" if bool(r.get("embargo_risk", false)) else ""
		cf_lines.append("สัปดาห์ +%d (%s): รับ +%d | จ่าย -%d | สุทธิ %+d => คงเหลือ %d บ.%s" % [
			int(r["week_offset"]), "เหย้า" if bool(r["is_home"]) else "เยือน",
			int(r["income"]), int(r["expense"]), int(r["net"]), int(r["ending_cash"]), risk_txt
		])
	cfv.add_child(UIFactory.make_body_label("\n".join(cf_lines), 13, UITokens.TEXT_PRIMARY))

	# 3. Ticket Tier Selector
	box.add_child(UIFactory.make_label("นโยบายราคาตั๋วนัดเหย้า", UITokens.FONT_H3, UITokens.COL_GOLD))
	var cur_tier: String = str(club.get("ticket_tier", "standard"))
	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 8)
	box.add_child(t_row)
	for tier: Dictionary in WorldData.get_ticket_tiers():
		var tid: String = str(tier["id"])
		var active: bool = tid == cur_tier
		var tc := UIFactory.make_accent_card(accent if active else UITokens.BORDER_SUBTLE, 10)
		tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_row.add_child(tc)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 6)
		tc.add_child(tv)
		tv.add_child(UIFactory.make_label("%s (%d บ.)" % [str(tier["name"]), int(tier["price_baht"])], 14, UITokens.COL_GOLD if active else UITokens.TEXT_PRIMARY))
		tv.add_child(UIFactory.make_body_label(str(tier["desc"]), 12, UITokens.TEXT_MUTED))
		var tb := UIFactory.make_button("ใช้งานอยู่" if active else "เลือกเรตนี้", accent if not active else UITokens.BG_ELEVATED, 48, 13, "check")
		tb.disabled = active
		tb.pressed.connect(func() -> void:
			club["ticket_tier"] = tid
			GameState.add_news("บอร์ดปรับราคาตั๋วนัดเหย้าเป็น '%s' (%d บ.)" % [str(tier["name"]), int(tier["price_baht"])])
			EventBus.stats_updated.emit()
			SaveManager.save_game()
			AudioManager.play_sfx("sfx_click")
			on_msg.call("ปรับราคาตั๋วเป็น '%s' เรียบร้อยแล้ว!" % str(tier["name"]), true)
			on_refresh.call()
		)
		tv.add_child(tb)

	# 4. Three Sponsor Deals
	box.add_child(UIFactory.make_label("สัญญาผู้สนับสนุนหลัก (Sponsor Deals)", UITokens.FONT_H3, UITokens.COL_GOLD))
	var cur_deal: String = str(club.get("sponsor_deal_id", "local_steady"))
	for deal: Dictionary in WorldData.get_sponsor_deals():
		var did: String = str(deal["id"])
		var active: bool = did == cur_deal
		var dp := UIFactory.make_accent_card(UITokens.COL_SUCCESS if active else UITokens.BORDER_SUBTLE, 10)
		box.add_child(dp)
		var dh := HBoxContainer.new()
		dh.add_theme_constant_override("separation", 10)
		dp.add_child(dh)
		var dv := VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 2)
		dh.add_child(dv)
		dv.add_child(UIFactory.make_label(str(deal["name"]) + (" [สัญญาปัจจุบัน]" if active else ""), 15, UITokens.COL_GOLD if active else UITokens.TEXT_PRIMARY))
		dv.add_child(UIFactory.make_body_label(
			"%s\nตัวคูณรายสัปดาห์ x%.2f | โบนัสเซ็นสัญญา +%d บ." % [
				str(deal["desc"]), float(deal["base_mult"]), int(deal["signing_bonus_base"])
			],
			13, UITokens.TEXT_MUTED
		))
		var sb := UIFactory.make_button("สัญญาปัจจุบัน" if active else "เซ็นดีลนี้", UITokens.COL_SUCCESS if not active else UITokens.BG_ELEVATED, 48, 14, "briefcase")
		sb.custom_minimum_size.x = 148
		sb.disabled = active
		sb.pressed.connect(func() -> void:
			club["sponsor_deal_id"] = did
			var already_signed_this_season: bool = int(club.get("sponsor_signed_season", 0)) == GameState.season
			if not already_signed_this_season:
				club["sponsor_signed_season"] = GameState.season
				var bonus_cash: int = int(deal["signing_bonus_base"])
				club["club_cash"] = int(club.get("club_cash", 0)) + bonus_cash
				club["fan_loyalty"] = clampi(int(club.get("fan_loyalty", 50)) + int(deal.get("fan_delta_on_sign", 0)), 5, 100)
				GameState.add_news("บอร์ดเซ็นสปอนเซอร์ '%s' รับโบนัสเซ็นสัญญา +%d บ." % [str(deal["name"]), bonus_cash])
				EventBus.stats_updated.emit()
				SaveManager.save_game()
				AudioManager.play_sfx("sfx_coins")
				on_msg.call("เซ็นสัญญา '%s' สำเร็จ! รับโบนัสเข้าคลัง +%d บ." % [str(deal["name"]), bonus_cash], true)
			else:
				GameState.add_news("บอร์ดเปลี่ยนผู้สนับสนุนหลักเป็น '%s' (รับโบนัสเซ็นสัญญาประจำฤดูกาลนี้ไปแล้ว)" % str(deal["name"]))
				EventBus.stats_updated.emit()
				SaveManager.save_game()
				AudioManager.play_sfx("sfx_click")
				on_msg.call("เปลี่ยนสัญญาเป็น '%s' แล้ว (โบนัสเซ็นสัญญารับได้ครั้งเดียวต่อฤดูกาล)" % str(deal["name"]), true)
			on_refresh.call()
		)
		dh.add_child(sb)

	# 5. Four Facility Upgrade Cards
	box.add_child(UIFactory.make_label("อัปเกรดโครงสร้างสโมสร (4 อาคาร)", UITokens.FONT_H3, UITokens.COL_GOLD))
	var fac_grid := GridContainer.new()
	fac_grid.columns = 2
	fac_grid.add_theme_constant_override("h_separation", 10)
	fac_grid.add_theme_constant_override("v_separation", 10)
	box.add_child(fac_grid)

	for fac: Dictionary in WorldData.get_facilities():
		var fid: String = str(fac["id"])
		var cfield: String = str(fac["club_field"])
		var lv: int = int(club.get(cfield, 1))
		var max_lv: int = int(fac["max_level"])
		var cost: int = WorldData.get_facility_upgrade_cost(fid, lv)
		var f_icon: String = str(fac.get("icon_key", "stadium"))
		if f_icon == "heart":
			f_icon = "energy"

		var fc := UIFactory.make_accent_card(accent, 10)
		fc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fac_grid.add_child(fc)
		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 6)
		fc.add_child(fv)
		fv.add_child(UIFactory.make_label("%s (Lv.%d/%d)" % [str(fac["name"]), lv, max_lv], 15, UITokens.COL_GOLD))
		fv.add_child(UIFactory.make_body_label(str(fac["desc"]), 12, UITokens.TEXT_MUTED))

		var up_b := UIFactory.make_button("ระดับสูงสุดแล้ว" if lv >= max_lv else "อัปเกรด (-%d บ.)" % cost, UITokens.COL_SUCCESS if lv < max_lv else UITokens.BG_ELEVATED, 48, 14, f_icon)
		up_b.disabled = lv >= max_lv
		up_b.pressed.connect(func() -> void:
			if fid == "stadium":
				var r: Dictionary = GameState.upgrade_stadium()
				on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			else:
				var r: Dictionary = _upgrade_extra_facility(club, fac, lv, max_lv, cost)
				on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		fv.add_child(up_b)


static func render_club(box: VBoxContainer, state: Dictionary, on_msg: Callable, on_refresh: Callable) -> void:
	var accent: Color = UITokens.ROLE_BOARD_ACCENT
	var club: Dictionary = GameState.get_current_club()
	var coach: Dictionary = GameState.get_npc("npc_coach")

	box.add_child(UIFactory.make_section_header(
		"กำกับดูแลหัวหน้าโค้ช & เจรจาสัญญานักเตะ — %s" % str(club.get("name", "-")),
		"ปรับข้อเสนอค่าเหนื่อยและระยะสัญญาพร้อมดูโอกาสตอบรับสด หรือขายนักเตะเพื่อเสริมสภาพคล่อง",
		accent, "contract"
	))

	# 1. Head Coach Oversight Card
	if not coach.is_empty():
		var cp := UIFactory.make_accent_card(UITokens.COL_INFO, 12)
		box.add_child(cp)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 10)
		cp.add_child(ch)
		var c_bond: int = SocialEngine.get_overall_bond(coach)
		ch.add_child(UIFactory.make_body_label(
			"หัวหน้าโค้ชปัจจุบัน: %s (OVR %d • สไตล์: %s)\nความสัมพันธ์กับบอร์ด: %d (%s) — หากต่ำกว่า -35 โค้ชอาจลาออกกลางฤดูกาล!" % [
				str(coach["name"]), int(coach.get("overall", 62)), str(coach.get("style", "สมดุล")),
				c_bond, SocialEngine.get_bond_label(coach)
			],
			UITokens.FONT_SUB, UITokens.TEXT_PRIMARY
		))
		var fire_b := UIFactory.make_button("ปลด & จ้างโค้ชใหม่ (-1,800)", UITokens.COL_DANGER, 48, 14, "coach")
		fire_b.custom_minimum_size.x = 220
		fire_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.replace_head_coach()
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		ch.add_child(fire_b)

	# 2. Interactive Squad Contract Negotiation + Sell
	box.add_child(UIFactory.make_label("เจรจาสัญญานักเตะ (ปรับค่าเหนื่อยและปีสัญญาได้จริง — อัปเดตบิลค่าเหนื่อยสโมสรทันที)", UITokens.FONT_H3, UITokens.COL_GOLD))
	var offers_map: Dictionary = state.get("contract_offers", {})
	var is_pc: bool = EditionConfig.is_pc_extended()

	for npc: Dictionary in GameState.cast:
		if str(npc.get("role", "")) != "TEAMMATE" or bool(npc.get("retired", false)):
			continue
		var nid: String = str(npc["id"])
		var cur_wage: int = int(npc.get("wage", 300))
		if not offers_map.has(nid):
			offers_map[nid] = {
				"wage": maxi(150, int(round(float(cur_wage) * 1.15))),
				"years": 3,
			}
		var offer: Dictionary = offers_map[nid]
		var offer_w: int = int(offer["wage"])
		var offer_y: int = int(offer["years"])
		var g_bonus: int = 120 if (is_pc and EditionConfig.has_advanced_contract_clauses()) else 0
		var rel_clause: int = int(npc.get("value", 3000)) * 2 if (is_pc and EditionConfig.has_advanced_contract_clauses()) else 0
		var sell_pct: int = 15 if (is_pc and EditionConfig.has_advanced_contract_clauses()) else 0

		var preview: Dictionary = EconomyEngine.preview_contract_offer(npc, offer_w, offer_y, g_bonus, rel_clause, sell_pct)
		var will_acc: bool = bool(preview["will_accept"])
		var acc_pct: int = int(preview["acceptance_pct"])

		var sp := UIFactory.make_accent_card(UITokens.COL_SUCCESS if will_acc else UITokens.COL_WARNING, 10)
		box.add_child(sp)
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 6)
		sp.add_child(sv)

		sv.add_child(UIFactory.make_label("%s [%s | OVR %d | อายุ %d]" % [
			str(npc["name"]), str(npc.get("position", "MF")), int(npc.get("overall", 60)), int(npc.get("age", 22))
		], 15, UITokens.TEXT_PRIMARY))
		sv.add_child(UIFactory.make_body_label(
			"ค่าเหนื่อยเดิม %d บ./ส. | เหลือ %d ปี | มูลค่า %d บ. | ใจ %d | โอกาสตอบรับข้อเสนอนี้: %d%% (%s)" % [
				cur_wage, int(npc.get("contract_years", 2)), int(npc.get("value", 2500)),
				SocialEngine.get_overall_bond(npc), acc_pct, "คาดว่าตกลง" if will_acc else "อาจปฏิเสธ"
			],
			13, UITokens.COL_SUCCESS if will_acc else UITokens.COL_WARNING
		))

		var ctrl_row := HFlowContainer.new()
		ctrl_row.add_theme_constant_override("h_separation", 8)
		ctrl_row.add_theme_constant_override("v_separation", 8)
		sv.add_child(ctrl_row)

		var minus_w := UIFactory.make_button("-50 บ.", UITokens.BG_ELEVATED, 48, 13)
		minus_w.custom_minimum_size.x = 76
		minus_w.pressed.connect(func() -> void:
			offer["wage"] = maxi(150, int(offer["wage"]) - 50)
			state["contract_offers"] = offers_map
			on_refresh.call()
		)
		ctrl_row.add_child(minus_w)

		var offer_lbl := UIFactory.make_pill_badge("เสนอ %d บ. / %d ปี" % [offer_w, offer_y], accent)
		ctrl_row.add_child(offer_lbl)

		var plus_w := UIFactory.make_button("+50 บ.", UITokens.BG_ELEVATED, 48, 13)
		plus_w.custom_minimum_size.x = 76
		plus_w.pressed.connect(func() -> void:
			offer["wage"] = int(offer["wage"]) + 50
			state["contract_offers"] = offers_map
			on_refresh.call()
		)
		ctrl_row.add_child(plus_w)

		var yr_b := UIFactory.make_button("ปีสัญญา (%d ปี)" % offer_y, UITokens.COL_INFO, 48, 13)
		yr_b.custom_minimum_size.x = 124
		yr_b.pressed.connect(func() -> void:
			offer["years"] = (int(offer["years"]) % 5) + 1
			state["contract_offers"] = offers_map
			on_refresh.call()
		)
		ctrl_row.add_child(yr_b)

		var neg_b := UIFactory.make_button("ยื่นสัญญา", UITokens.COL_SUCCESS, 48, 14, "contract")
		neg_b.custom_minimum_size.x = 128
		neg_b.pressed.connect(func() -> void:
			var res: Dictionary = EconomyEngine.negotiate_contract(npc, offer_w, offer_y, g_bonus, rel_clause, sell_pct)
			if bool(res.get("accepted", false)):
				club["weekly_wage_bill"] = maxi(600, int(club.get("weekly_wage_bill", 1800)) + int(res.get("wage_delta", 0)))
				GameState.add_news(str(res["message"]))
				EventBus.stats_updated.emit()
				SaveManager.save_game()
				AudioManager.play_sfx("sfx_coins")
			else:
				AudioManager.play_sfx("sfx_gift_reject")
			on_msg.call(str(res.get("message", "")), bool(res.get("accepted", false)))
			on_refresh.call()
		)
		ctrl_row.add_child(neg_b)

		var sell_b := UIFactory.make_button("ขาย (+%d)" % int(npc.get("value", 2500)), UITokens.COL_DANGER, 48, 14, "money")
		sell_b.custom_minimum_size.x = 136
		sell_b.pressed.connect(func() -> void:
			var r: Dictionary = GameState.sell_squad_player(nid)
			on_msg.call(str(r.get("message", "")), bool(r.get("ok", false)))
			on_refresh.call()
		)
		ctrl_row.add_child(sell_b)

	state["contract_offers"] = offers_map


static func _upgrade_extra_facility(club: Dictionary, fac: Dictionary, lv: int, max_lv: int, cost: int) -> Dictionary:
	if lv >= max_lv:
		return {"ok": false, "message": "%s อยู่ในระดับสูงสุดแล้ว!" % str(fac["name"])}
	if int(club.get("club_cash", 0)) < cost:
		return {"ok": false, "message": "งบสโมสรไม่พออัปเกรด%s (ต้องการ %d บ.)" % [str(fac["name"]), cost]}
	club["club_cash"] = int(club.get("club_cash", 0)) - cost
	club[str(fac["club_field"])] = lv + 1
	club["fan_loyalty"] = clampi(int(club.get("fan_loyalty", 50)) + int(fac.get("fan_bonus", 2)), 5, 100)
	if str(fac["id"]) == "training":
		club["strength"] = clampi(int(club.get("strength", 60)) + 1, 35, 95)
	var coach: Dictionary = GameState.get_npc("npc_coach")
	if not coach.is_empty():
		coach["respect"] = clampi(int(coach.get("respect", 0)) + int(fac.get("coach_respect", 6)), -100, 100)
	GameState.add_news("บอร์ดอัปเกรด%s สู่ระดับ Lv.%d!" % [str(fac["name"]), lv + 1])
	EventBus.stats_updated.emit()
	SaveManager.save_game()
	AudioManager.play_sfx("sfx_gift_love")
	return {"ok": true, "message": "อัปเกรด%s เป็น Lv.%d สำเร็จ! (-%d บ.)" % [str(fac["name"]), lv + 1, cost]}


static func _append_dilemma_card(box: VBoxContainer, accent: Color, on_msg: Callable, on_refresh: Callable) -> void:
	var dil: Dictionary = GameState.pending_dilemma
	var card := UIFactory.make_accent_card(UITokens.COL_WARNING, 12)
	box.add_child(card)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	card.add_child(dv)
	dv.add_child(UIFactory.make_label("วาระด่วนรอบอร์ดตัดสินใจ: %s" % str(dil.get("title", "")), UITokens.FONT_H3, UITokens.COL_GOLD))
	dv.add_child(UIFactory.make_body_label(str(dil.get("desc", "")), UITokens.FONT_SUB, UITokens.TEXT_PRIMARY))
	for opt: Dictionary in dil.get("options", []):
		var opt_copy: Dictionary = opt
		var ob := UIFactory.make_button(str(opt_copy.get("label", "อนุมัติ")), accent, 48, 14, "check")
		ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ob.pressed.connect(func() -> void:
			var summary: String = GameState.resolve_dilemma(opt_copy)
			on_msg.call(summary, true)
			on_refresh.call()
		)
		dv.add_child(ob)
