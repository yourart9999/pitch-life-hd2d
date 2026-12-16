class_name TacticsEngine
extends RefCounted
## Coach tactics (formation, pass style, mentality, pressing, PC Extended Individual Instructions),
## 5v5/7v7 pitch formation anchors, and high-stakes role-specific weekly dilemmas.

const FORMATIONS: Array[String] = ["2-1-1 (สมดุล)", "1-2-1 (เพชร)", "2-2 (บุกริมเส้น)", "3-1 (รับสวนกลับ)"]
const MENTALITIES: Array[String] = ["ตั้งรับแน่น", "สมดุล", "บุกเต็มตัว"]
const PASS_STYLES: Array[String] = ["ต่อบอลสั้น", "ผสมผสาน", "โยนยาวเร็ว"]
const PRESS_STYLES: Array[String] = ["คุมโซนประหยัดแรง", "เพรสซิ่งกลางสนาม", "บีบสูงทั้งเกม"]

const PC_INSTRUCTIONS: Array[Dictionary] = [
	{"id": "balanced", "name": "มาตรฐานตามตำแหน่ง"},
	{"id": "stay_forward", "name": "ยืนค้ำแดนหน้า (รอสวนกลับ)"},
	{"id": "playmaker", "name": "จอมทัพปั้นเกม (ดึงบอลเข้าหาตัว)"},
	{"id": "shoot_on_sight", "name": "มีช่องให้ยิงทันที"},
	{"id": "mark_tight", "name": "ประกบติดไม่ให้พลิกตัว"},
]


static func compute_tactical_bonus(tactics: Dictionary, squad: Array[Dictionary], is_pc_extended: bool = false) -> Dictionary:
	var f_id: int = clampi(int(tactics.get("formation", 0)), 0, FORMATIONS.size() - 1)
	var m_id: int = clampi(int(tactics.get("mentality", 1)), 0, MENTALITIES.size() - 1)
	var ps_id: int = clampi(int(tactics.get("pass_style", 1)), 0, PASS_STYLES.size() - 1)
	var pr_id: int = clampi(int(tactics.get("pressing", 1)), 0, PRESS_STYLES.size() - 1)

	var atk_mod: float = 0.0
	var def_mod: float = 0.0
	var stamina_drain: float = 1.0
	var possession_mod: float = 0.0

	# 1. Formation modifiers (distinct per formation 0..3)
	match f_id:
		0: # 2-1-1 Balanced
			atk_mod += 0.5
			def_mod += 0.5
			stamina_drain *= 1.00
			possession_mod += 0.02
		1: # 1-2-1 Diamond
			atk_mod += 1.5
			def_mod -= 0.5
			stamina_drain *= 1.02
			possession_mod += 0.08
		2: # 2-2 Wide Attack
			atk_mod += 3.0
			def_mod -= 2.0
			stamina_drain *= 1.08
			possession_mod -= 0.02
		3: # 3-1 Deep Counter
			atk_mod -= 1.5
			def_mod += 3.5
			stamina_drain *= 0.94
			possession_mod -= 0.06

	# 2. Passing style modifiers (distinct per pass_style 0..2 + 2.5D Match AI hints)
	var ai_pass_max_dist: float = 15.5
	var ai_pass_prob: float = 0.45
	var ai_loft_mult: float = 1.00
	match ps_id:
		0: # Short passing
			atk_mod += 0.5
			def_mod += 1.0
			stamina_drain *= 0.97
			possession_mod += 0.10
			ai_pass_max_dist = 9.5
			ai_pass_prob = 0.62
			ai_loft_mult = 0.75
		1: # Mixed
			atk_mod += 0.8
			def_mod += 0.5
			stamina_drain *= 1.00
			possession_mod += 0.00
			ai_pass_max_dist = 15.5
			ai_pass_prob = 0.45
			ai_loft_mult = 1.00
		2: # Direct / Long ball
			atk_mod += 2.2
			def_mod -= 1.0
			stamina_drain *= 1.05
			possession_mod -= 0.08
			ai_pass_max_dist = 24.0
			ai_pass_prob = 0.38
			ai_loft_mult = 1.45

	# 3. Mentality modifiers
	match m_id:
		0: # Defensive
			atk_mod -= 3.0
			def_mod += 5.0
			stamina_drain *= 0.90
		2: # Attacking
			atk_mod += 5.0
			def_mod -= 3.5
			stamina_drain *= 1.15

	# 4. Pressing modifiers
	match pr_id:
		0:
			def_mod -= 1.0
			stamina_drain *= 0.88
		2:
			atk_mod += 2.0
			def_mod += 2.5
			stamina_drain *= 1.25

	# 5. PC Extended Individual Player Instructions
	if is_pc_extended:
		for npc: Dictionary in squad:
			if str(npc.get("role", "")) != "TEAMMATE" or not bool(npc.get("is_starter", false)) or bool(npc.get("retired", false)):
				continue
			match str(npc.get("instruction", "balanced")):
				"stay_forward":
					atk_mod += 1.4
					def_mod -= 0.7
				"playmaker":
					atk_mod += 1.0
					possession_mod += 0.02
				"shoot_on_sight":
					atk_mod += 1.6
				"mark_tight":
					def_mod += 1.5
					stamina_drain += 0.04

	return {
		"atk_mod": snappedf(atk_mod, 0.01),
		"def_mod": snappedf(def_mod, 0.01),
		"stamina_drain": snappedf(stamina_drain, 0.01),
		"possession_mod": snappedf(possession_mod, 0.01),
		"ai_pass_max_dist": ai_pass_max_dist,
		"ai_pass_prob": ai_pass_prob,
		"ai_loft_mult": ai_loft_mult,
		"formation_id": f_id,
		"formation_name": FORMATIONS[f_id],
		"pass_style_id": ps_id,
		"pass_style_name": PASS_STYLES[ps_id],
	}


static func get_formation_anchors(formation_id: int, side_size: int = 11) -> Array[Vector2]:
	## Canonical Team-0 pitch coordinates (x, z).
	## For 11v11 uses official 105m x 68m MatchConfig coordinates; keeps 5v5/7v7 fallback.
	var f_id: int = clampi(formation_id, 0, MatchConfig.FORMATION_NAMES_11.size() - 1)
	if side_size >= 11:
		var slots: Array[Dictionary] = MatchConfig.get_11v11_slots(f_id, false)
		var out11: Array[Vector2] = []
		for s: Dictionary in slots:
			var p: Vector3 = s["pos"]
			out11.append(Vector2(p.x, p.z))
		return out11
	f_id = clampi(formation_id, 0, FORMATIONS.size() - 1)
	if side_size >= 7:
		match f_id:
			1: # 1-2-1 Diamond -> 2-1-2-1
				return [
					Vector2(-13.8, 0.0),
					Vector2(-9.8, -3.4), Vector2(-9.8, 3.4),
					Vector2(-7.0, 0.0),
					Vector2(-4.2, -4.6), Vector2(-4.2, 4.6),
					Vector2(-1.6, 0.0),
				]
			2: # 2-2 Wide -> 2-2-2
				return [
					Vector2(-13.8, 0.0),
					Vector2(-9.4, -4.4), Vector2(-9.4, 4.4),
					Vector2(-5.0, -5.6), Vector2(-5.0, 5.6),
					Vector2(-2.0, -2.8), Vector2(-2.0, 2.8),
				]
			3: # 3-1 Deep Counter -> 3-2-1
				return [
					Vector2(-13.8, 0.0),
					Vector2(-10.2, -5.0), Vector2(-10.6, 0.0), Vector2(-10.2, 5.0),
					Vector2(-6.2, -2.8), Vector2(-6.2, 2.8),
					Vector2(-2.0, 0.0),
				]
			_: # 2-1-1 Balanced -> 2-3-1
				return [
					Vector2(-13.8, 0.0),
					Vector2(-9.6, -4.2), Vector2(-9.6, 4.2),
					Vector2(-5.6, -4.8), Vector2(-5.8, 0.0), Vector2(-5.6, 4.8),
					Vector2(-1.8, 0.0),
				]

	# 5v5 presets (GK + 4 outfield)
	match f_id:
		1: # 1-2-1 Diamond
			return [
				Vector2(-13.8, 0.0),
				Vector2(-9.6, 0.0),
				Vector2(-5.6, -4.2), Vector2(-5.6, 4.2),
				Vector2(-1.8, 0.0),
			]
		2: # 2-2 Wide Attack
			return [
				Vector2(-13.8, 0.0),
				Vector2(-8.8, -4.6), Vector2(-8.8, 4.6),
				Vector2(-2.6, -4.4), Vector2(-2.6, 4.4),
			]
		3: # 3-1 Deep Counter
			return [
				Vector2(-13.8, 0.0),
				Vector2(-9.8, -4.8), Vector2(-10.4, 0.0), Vector2(-9.8, 4.8),
				Vector2(-2.2, 0.0),
			]
		_: # 2-1-1 Balanced
			return [
				Vector2(-13.8, 0.0),
				Vector2(-9.0, -3.8), Vector2(-9.0, 3.8),
				Vector2(-5.2, 0.0),
				Vector2(-2.0, 0.0),
			]


static func get_formation_slot_positions(formation_id: int, side_size: int = 11) -> Array[String]:
	if side_size >= 11:
		var slots: Array[Dictionary] = MatchConfig.get_11v11_slots(formation_id, false)
		var out_roles: Array[String] = []
		for s: Dictionary in slots:
			out_roles.append(str(s["role"]))
		return out_roles
	var f_id: int = clampi(formation_id, 0, FORMATIONS.size() - 1)
	if side_size >= 7:
		match f_id:
			2:
				return ["GK", "DF", "DF", "MF", "MF", "FW", "FW"]
			3:
				return ["GK", "DF", "DF", "DF", "MF", "MF", "FW"]
			_:
				return ["GK", "DF", "DF", "MF", "MF", "MF", "FW"]
	match f_id:
		1:
			return ["GK", "DF", "MF", "MF", "FW"]
		2:
			return ["GK", "DF", "DF", "FW", "FW"]
		3:
			return ["GK", "DF", "DF", "DF", "FW"]
		_:
			return ["GK", "DF", "DF", "MF", "FW"]


static func get_formation_pitch_normalized(formation_id: int, side_size: int = 11) -> Array[Vector2]:
	## Normalizes pitch anchors to [0.0..1.0] for 2D Visual Formation Pitch Board UI.
	var anchors: Array[Vector2] = get_formation_anchors(formation_id, side_size)
	var half_x: float = MatchConfig.PITCH_HALF_X if side_size >= 11 else 15.2
	var half_z: float = MatchConfig.PITCH_HALF_Z if side_size >= 11 else 8.4
	var norm: Array[Vector2] = []
	for a: Vector2 in anchors:
		var nx: float = clampf((a.x + half_x) / (half_x * 2.0), 0.05, 0.95)
		var ny: float = clampf((a.y + half_z) / (half_z * 2.0), 0.08, 0.92)
		norm.append(Vector2(nx, ny))
	return norm


static func generate_weekly_dilemma(role: String, club: Dictionary, cast: Array[Dictionary], week: int) -> Dictionary:
	## Every week delivers a high-stakes role-authentic choice (including an Ignore option!)
	## where doing OR not doing something always triggers concrete consequences.
	## ZERO Coach or Board options emit Player survival keys (energy/hunger/hygiene/family_bond).
	var squad_names: Array[String] = []
	for n: Dictionary in cast:
		if str(n.get("role", "")) == "TEAMMATE" and not bool(n.get("retired", false)):
			squad_names.append(str(n["name"]))
	var star_name: String = squad_names[0] if not squad_names.is_empty() else "กัปตันทีม"
	var city_name: String = str(WorldData.get_city_by_id(str(club.get("city_id", "tawan_port")))["name"])

	if role == "board":
		match week % 5:
			0:
				return {
					"id": "dil_wage_demand_%d" % week,
					"title": "ดาวเด่นขู่ย้ายทีมถ้าไม่ขึ้นค่าเหนื่อย!",
					"desc": "%s ยื่นคำขาดขอขึ้นค่าเหนื่อยเพิ่ม +250/สัปดาห์ หรือจะย้ายไปทีมคู่แข่ง" % star_name,
					"options": [
						{"id": "accept", "label": "ยอมขึ้นค่าเหนื่อย (+ใจนักเตะ, -งบสโมสร)", "club_cash": -600, "wage_delta": 250, "team_bond": 14, "board_rep": -4},
						{"id": "sell", "label": "ตัดใจขึ้นบัญชีขาย (+เงินเข้าสโมสร, -แฟนบอล)", "club_cash": 3200, "wage_delta": -150, "team_bond": -14, "fan_delta": -10, "board_rep": 2},
						{"id": "ignore", "label": "นิ่งเฉยไม่ตอบรับ (ผลตามมา: ห้องแต่งตัวเดือด!)", "club_cash": 0, "wage_delta": 0, "team_bond": -20, "fan_delta": -6, "board_rep": -8},
					],
				}
			1:
				return {
					"id": "dil_floodlights_%d" % week,
					"title": "ไฟสปอตไลต์สนามชำรุดก่อนเกมสำคัญ",
					"desc": "ฝ่ายสถานที่แจ้งว่าต้องซ่อมไฟสนามด่วน 1,500 มิฉะนั้นจะถูกปรับและแฟนบอลไม่พอใจ",
					"options": [
						{"id": "repair", "label": "อนุมัติงบซ่อมเต็มระบบ (-1,500, +ศรัทธาแฟนบอล)", "club_cash": -1500, "fan_delta": 12, "team_bond": 6, "board_rep": 4},
						{"id": "cheap", "label": "ซ่อมชั่วคราวประหยัดงบ (-450)", "club_cash": -450, "fan_delta": 1, "team_bond": 0, "board_rep": -2},
						{"id": "ignore", "label": "ปล่อยผ่านไม่ซ่อม (โดนลีกปรับ & แฟนบอลด่า!)", "club_cash": -2200, "fan_delta": -15, "team_bond": -8, "board_rep": -10},
					],
				}
			2:
				return {
					"id": "dil_coach_budget_%d" % week,
					"title": "โค้ชขออัดฉีดงบซ้อมพิเศษก่อนศึกดาร์บี้",
					"desc": "หัวหน้าโค้ชขอเบิกงบ 1,200 เพื่อเข้าแคมป์เก็บตัวก่อนเจอนัดสำคัญ",
					"options": [
						{"id": "approve", "label": "อนุมัติงบเก็บตัว (-1,200, +ความสัมพันธ์โค้ช/ฟอร์ม)", "club_cash": -1200, "coach_bond": 16, "strength_delta": 2, "board_rep": 3},
						{"id": "deny", "label": "ปฏิเสธเพื่อคุมงบ (+ประหยัดเงิน, -ความสัมพันธ์โค้ช)", "club_cash": 0, "coach_bond": -15, "strength_delta": 0, "board_rep": 2},
						{"id": "ignore", "label": "ดองเอกสารไม่ตอบ (โค้ชเสียความเชื่อใจหนัก)", "club_cash": 0, "coach_bond": -22, "team_bond": -8, "board_rep": -6},
					],
				}
			3:
				return {
					"id": "dil_sponsor_%d" % week,
					"title": "สปอนเซอร์ท้องถิ่นเสนอดีลโฆษณา",
					"desc": "บริษัทในเมือง%s เสนอเงินสด 2,400 แต่ต้องให้นักเตะไปออกงานโปรโมตแทนซ้อม 1 วัน" % city_name,
					"options": [
						{"id": "sign", "label": "รับสปอนเซอร์ (+2,400 เข้าสโมสร, -ความฟิตทีม)", "club_cash": 2400, "team_bond": -6, "fan_delta": 5, "squad_fitness": -8, "board_rep": 4},
						{"id": "reject", "label": "ปฏิเสธเพื่อให้ทีมโฟกัสซ้อม (+โค้ชชื่นชม)", "club_cash": 0, "coach_bond": 10, "team_bond": 8, "board_rep": 2},
						{"id": "ignore", "label": "ปล่อยเลยกำหนด (เสียเครดิตธุรกิจในเมือง)", "club_cash": 0, "fan_delta": -7, "board_rep": -8},
					],
				}
			_:
				return {
					"id": "dil_youth_grant_%d" % week,
					"title": "ลีกเสนอทุนร่วมพัฒนาอะคาเดมีในเมือง%s" % city_name,
					"desc": "สมาคมลีกพร้อมสมทบงบพัฒนาเยาวชนหากสโมสรลงขันร่วม 1,000 บาท เพื่อสร้างฐานแฟนบอลระยะยาว",
					"options": [
						{"id": "cofund", "label": "ร่วมลงทุนเต็มโครงการ (-1,000, +ความเชื่อมั่นผู้ถือหุ้น & แฟนบอล)", "club_cash": -1000, "board_rep": 10, "fan_delta": 8, "team_bond": 6},
						{"id": "minimal", "label": "ร่วมจัดกิจกรรมเล็ก ๆ (-350)", "club_cash": -350, "board_rep": 2, "fan_delta": 2},
						{"id": "ignore", "label": "ไม่ส่งเอกสารตอบรับ (เสียโอกาสและภาพลักษณ์สโมสร)", "club_cash": 0, "board_rep": -8, "fan_delta": -6, "coach_bond": -6},
					],
				}

	if role == "coach":
		match week % 6:
			0:
				return {
					"id": "dil_coach_locker_%d" % week,
					"title": "ดราม่าห้องแต่งตัว: %s ไม่พอใจแท็กติก" % star_name,
					"desc": "%s บ่นกับสื่อว่าแผนการเล่นปัจจุบันทำให้เขาไม่ได้มีส่วนร่วมกับเกม" % star_name,
					"options": [
						{"id": "talk", "label": "เรียกคุยปรับบทบาทให้ลงตัว (+ความสัมพันธ์ทีม & กำลังใจ)", "team_bond": 12, "squad_morale": 8, "board_confidence": 2},
						{"id": "discipline", "label": "ลงโทษปรับวินัยเน้นระบบทีม (+บอร์ดเชื่อมั่น, -ใจนักเตะ)", "team_bond": -10, "board_bond": 12, "board_confidence": 6, "strength_delta": -1},
						{"id": "ignore", "label": "ทำเป็นไม่รู้ไม่ชี้ (ห้องแต่งตัวแตกคอหนักขึ้น!)", "team_bond": -18, "board_bond": -8, "board_confidence": -8, "squad_morale": -12},
					],
				}
			1:
				return {
					"id": "dil_coach_injury_risk_%d" % week,
					"title": "ทีมแพทย์เตือนตัวหลักกรอบก่อนเกมสำคัญ",
					"desc": "นักกายภาพแจ้งว่า %s มีอาการตึงกล้ามเนื้อ หากฝืนส่งซ้อมหนักอาจเสี่ยงล้าสะสม" % star_name,
					"options": [
						{"id": "rest", "label": "ลดโหลดซ้อมพักฟื้นร่างกาย (+ความฟิตทีม & ใจลูกทีม)", "squad_fitness": 12, "team_bond": 8, "strength_delta": -1, "board_confidence": -2},
						{"id": "push", "label": "เข็นลงซ้อมเต็มรูปแบบหวัง 3 แต้ม (+พลังทีม, -ความฟิต)", "strength_delta": 2, "squad_fitness": -14, "team_bond": -10, "board_confidence": 4},
						{"id": "ignore", "label": "ไม่ปรับโปรแกรมซ้อมเลย (ทีมล้าและไม่พอใจ)", "squad_fitness": -8, "team_bond": -12, "board_confidence": -6},
					],
				}
			2:
				return {
					"id": "dil_coach_youth_debut_%d" % week,
					"title": "ดาวรุ่งขอโอกาสลงตัวจริงปะทะแข้งเก๋า",
					"desc": "ดาวรุ่งในทีมโชว์ฟอร์มเด่นตอนซ้อมและขอสลับลงแทนตัวเก๋าในสัปดาห์นี้",
					"options": [
						{"id": "promote", "label": "ให้โอกาสดาวรุ่งโชว์ฝีเท้า (+กำลังใจทีม & บอร์ดพอใจ)", "squad_morale": 10, "fan_delta": 6, "board_bond": 8, "board_confidence": 5, "team_bond": -4},
						{"id": "veteran", "label": "ยึดตัวเก๋าประสบการณ์สูง (+ความนิ่งทีม & ใจตัวหลัก)", "strength_delta": 1, "team_bond": 6, "squad_morale": -4},
						{"id": "ignore", "label": "ปล่อยให้ทั้งสองฝ่ายเดาใจกันเอง (บรรยากาศในทีมตึงเครียด)", "team_bond": -12, "squad_morale": -10, "fan_delta": -5},
					],
				}
			3:
				return {
					"id": "dil_coach_tactical_leak_%d" % week,
					"title": "แผน 11 ตัวจริงหลุดถึงสื่อก่อนแข่ง!",
					"desc": "ข่าวแผนการเล่นของทีมรั่วออกไปถึงคู่แข่งก่อนวันแข่งขันเพียงไม่กี่วัน",
					"options": [
						{"id": "switch", "label": "ติวแผนสำรองแก้เกมด่วน (+ความได้เปรียบแท็กติก & บอร์ดชม)", "strength_delta": 1, "squad_fitness": -8, "board_confidence": 6},
						{"id": "investigate", "label": "สอบสวนคนปล่อยข่าวในห้องแต่งตัว (+บอร์ดเห็นความเด็ดขาด, -ใจทีม)", "team_bond": -8, "board_bond": 6, "squad_morale": -6},
						{"id": "ignore", "label": "ยึดแผนเดิมไม่ปรับอะไร (โดนคู่แข่งอ่านทางออก!)", "strength_delta": -2, "board_confidence": -10, "fan_delta": -4},
					],
				}
			4:
				return {
					"id": "dil_coach_media_pressure_%d" % week,
					"title": "สื่อท้องถิ่นตั้งคำถามถึงแท็กติกและเก้าอี้โค้ช",
					"desc": "นักข่าวในเมือง%s จี้ถามเรื่องแท็กติกและผลงานของลูกทีมกลางงานแถลงข่าว" % city_name,
					"options": [
						{"id": "defend_squad", "label": "ออกโรงปกป้องลูกทีมเต็มที่ (+ใจห้องแต่งตัวพุ่ง, -บอร์ดกังวล)", "team_bond": 14, "squad_morale": 12, "board_confidence": -4},
						{"id": "promise_results", "label": "ประกาศกร้าวพร้อมรับผิดชอบและเก็บแต้ม (+ความเชื่อมั่นบอร์ด & แฟนบอล)", "board_bond": 10, "board_confidence": 8, "fan_delta": 6, "team_bond": -4},
						{"id": "ignore", "label": "เดินหนีไม่ให้สัมภาษณ์ (แฟนบอลและบอร์ดไม่พอใจ!)", "fan_delta": -8, "board_confidence": -8, "squad_morale": -5},
					],
				}
			_:
				return {
					"id": "dil_coach_rival_poach_%d" % week,
					"title": "สโมสรคู่แข่งส่งข่าวปั่นหัว %s!" % star_name,
					"desc": "มีข่าวลือว่าคู่แข่งในลีกพยายามติดต่อ %s จนสมาธิซ้อมเริ่มแกว่ง" % star_name,
					"options": [
						{"id": "one_on_one", "label": "เรียกคุยตัวต่อตัวให้ความสำคัญ (+ใจนักเตะ & ขวัญทีม)", "team_bond": 10, "squad_morale": 10, "board_confidence": 4},
						{"id": "report_board", "label": "ประสานบอร์ดออกแถลงการณ์ปกป้องนักเตะ (+บอร์ด & ลูกทีมอุ่นใจ)", "board_bond": 6, "team_bond": 4, "board_confidence": 3},
						{"id": "ignore", "label": "ปล่อยข่าวลือลามต่อ (ลูกทีมเสียสมาธิหนัก!)", "team_bond": -16, "squad_morale": -12, "board_confidence": -6},
					],
				}

	# Player role dilemma (4 templates)
	match week % 4:
		0:
			return {
				"id": "dil_player_family_%d" % week,
				"title": "ที่บ้านชวนกลับไปกินข้าวเย็นวันอาทิตย์",
				"desc": "แม่โทรมาชวนกลับบ้าน แต่โค้ชเพิ่งประกาศซ้อมพิเศษช่วงเย็นพอดี",
				"options": [
					{"id": "family", "label": "กลับบ้านไปหาครอบครัว (+ครอบครัว & กำลังใจ, -โค้ช)", "family_bond": 18, "morale_delta": 14, "coach_bond": -8},
					{"id": "train", "label": "อยู่ซ้อมพิเศษกับโค้ช (+โค้ช & ฟิต, -ครอบครัว)", "coach_bond": 14, "fitness_delta": 10, "family_bond": -12, "morale_delta": -6},
					{"id": "ignore", "label": "ไม่รับสายและหนีกลับห้องนอน (เสียทั้งสองทาง!)", "family_bond": -16, "coach_bond": -14, "morale_delta": -10},
				],
			}
		1:
			return {
				"id": "dil_player_teammate_%d" % week,
				"title": "เพื่อนร่วมทีมชวนซ้อมยิงลูกนิ่งหลังเลิกงาน",
				"desc": "เพื่อนในทีมชวนอยู่ซ้อมต่ออีก 2 ชั่วโมงเพื่อจูนจังหวะจ่ายบอล",
				"options": [
					{"id": "join", "label": "อยู่ซ้อมด้วยกัน (+เพื่อนร่วมทีม & ทักษะ, -แรง/หิว)", "team_bond": 14, "energy_delta": -18, "hunger_delta": -14, "skill_bonus": 1},
					{"id": "decline", "label": "ขอตัวกลับไปพักผ่อนก่อน (+ประหยัดแรง, เพื่อนเฉย ๆ)", "team_bond": -4, "energy_delta": 8},
					{"id": "ignore", "label": "เดินหนีไม่พูดด้วย (เพื่อนเริ่มหมั่นไส้!)", "team_bond": -16, "morale_delta": -5},
				],
			}
		2:
			return {
				"id": "dil_player_local_ad_%d" % week,
				"title": "ร้านค้าในเมือง%s ชวนถ่ายโฆษณาอุปกรณ์กีฬา" % city_name,
				"desc": "ร้านท้องถิ่นเสนอค่าตัว +350 บาท แต่ต้องใช้เวลาหลังซ้อมอาจทำให้โค้ชมองว่าเสียสมาธิ",
				"options": [
					{"id": "shoot_ad", "label": "รับงานถ่ายโฆษณา (+350 บาท, -แรง, -โค้ชเล็กน้อย)", "personal_cash": 350, "energy_delta": -12, "coach_bond": -6, "morale_delta": 6},
					{"id": "focus_train", "label": "ปฏิเสธเพื่อโฟกัสซ้อมกับสโมสร (+โค้ชประทับใจ & ความฟิต)", "coach_bond": 10, "fitness_delta": 8},
					{"id": "ignore", "label": "ไม่ตอบกลับร้านค้า (เสียเครดิตในเมือง)", "morale_delta": -4, "fan_delta": -2},
				],
			}
		_:
			return {
				"id": "dil_player_night_out_%d" % week,
				"title": "เพื่อนร่วมทีมชวนเลี้ยงฉลองดึกก่อนวันซ้อม",
				"desc": "กลุ่มเพื่อนร่วมทีมชวนไปนั่งกินข้าวฉลองกันดึก แต่วันพรุ่งนี้มีซ้อมเช้ากับโค้ช",
				"options": [
					{"id": "join_briefly", "label": "แวะไปร่วมโต๊ะสักพัก (+เพื่อนร่วมทีม & กำลังใจ, -แรง)", "team_bond": 10, "energy_delta": -14, "morale_delta": 8, "coach_bond": -4},
					{"id": "sleep_early", "label": "ขอกลับไปนอนพักเตรียมซ้อมเช้า (+โค้ชชื่นชม & พลังงาน)", "energy_delta": 12, "fitness_delta": 6, "coach_bond": 8, "team_bond": -4},
					{"id": "ignore", "label": "เมินข้อความกลุ่มเงียบ ๆ (เพื่อนร่วมทีมไม่พอใจ)", "team_bond": -12, "morale_delta": -6},
				],
			}
