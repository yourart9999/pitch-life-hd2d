class_name TacticsEngine
extends RefCounted
## Coach tactics (streamlined Mobile + PC Extended Individual Instructions),
## Scouting Fog of War, and high-stakes Board/Club weekly dilemmas (action & inaction consequences).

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


static func compute_tactical_bonus(tactics: Dictionary, squad: Array[Dictionary], is_pc_extended: bool) -> Dictionary:
	var atk_mod: float = 0.0
	var def_mod: float = 0.0
	var stamina_drain: float = 1.0

	match int(tactics.get("mentality", 1)):
		0: # Defensive
			atk_mod -= 3.0
			def_mod += 5.0
			stamina_drain = 0.9
		2: # Attacking
			atk_mod += 5.0
			def_mod -= 3.5
			stamina_drain = 1.15

	match int(tactics.get("pressing", 1)):
		0:
			def_mod -= 1.0
			stamina_drain *= 0.88
		2:
			atk_mod += 2.0
			def_mod += 2.5
			stamina_drain *= 1.25

	# PC Extended: Individual Player Instructions add extra tactical depth
	if is_pc_extended:
		for npc: Dictionary in squad:
			if npc.get("role", "") != "TEAMMATE" or not bool(npc.get("is_starter", false)):
				continue
			match str(npc.get("instruction", "balanced")):
				"stay_forward":
					atk_mod += 1.4
					def_mod -= 0.7
				"playmaker":
					atk_mod += 1.0
				"shoot_on_sight":
					atk_mod += 1.6
				"mark_tight":
					def_mod += 1.5
					stamina_drain += 0.04

	return {
		"atk_mod": atk_mod,
		"def_mod": def_mod,
		"stamina_drain": stamina_drain,
	}


static func generate_weekly_dilemma(role: String, club: Dictionary, cast: Array[Dictionary], week: int) -> Dictionary:
	## Every week delivers a high-stakes choice (including an Ignore/Do Nothing option!)
	## where doing OR not doing something always triggers concrete consequences.
	var squad_names: Array[String] = []
	for n: Dictionary in cast:
		if n.get("role", "") == "TEAMMATE":
			squad_names.append(str(n["name"]))
	var star_name: String = squad_names[0] if not squad_names.is_empty() else "กัปตันทีม"
	var idx: int = week % 5

	if role == "board":
		match idx:
			0:
				return {
					"id": "dil_wage_demand_%d" % week,
					"title": "ดาวเด่นขู่ย้ายทีมถ้าไม่ขึ้นค่าเหนื่อย!",
					"desc": "%s ยื่นคำขาดขอขึ้นค่าเหนื่อยเพิ่ม +250/สัปดาห์ หรือจะย้ายไปทีมคู่แข่ง" % star_name,
					"options": [
						{"id": "accept", "label": "ยอมขึ้นค่าเหนื่อย (+ใจนักเตะ, -งบสโมสร)", "club_cash": -600, "wage_delta": 250, "team_bond": 14, "board_rep": -4},
						{"id": "sell", "label": "ตัดใจขึ้นบัญชีขาย (+เงินเข้าสโมสร, -แฟนบอล)", "club_cash": 3200, "wage_delta": -150, "team_bond": -14, "fan_delta": -10},
						{"id": "ignore", "label": "นิ่งเฉยไม่ตอบรับ (ผลตามมา: ห้องแต่งตัวเดือด!)", "club_cash": 0, "wage_delta": 0, "team_bond": -20, "fan_delta": -6},
					],
				}
			1:
				return {
					"id": "dil_floodlights_%d" % week,
					"title": "ไฟสปอตไลต์สนามชำรุดก่อนเกมสำคัญ",
					"desc": "ฝ่ายสถานที่แจ้งว่าต้องซ่อมไฟสนามด่วน 1,500 มิฉะนั้นจะถูกปรับและแฟนบอลไม่พอใจ",
					"options": [
						{"id": "repair", "label": "อนุมัติงบซ่อมเต็มระบบ (-1,500, +ศรัทธาแฟนบอล)", "club_cash": -1500, "fan_delta": 12, "team_bond": 6},
						{"id": "cheap", "label": "ซ่อมชั่วคราวประหยัดงบ (-450)", "club_cash": -450, "fan_delta": 1, "team_bond": 0},
						{"id": "ignore", "label": "ปล่อยผ่านไม่ซ่อม (โดนลีกปรับ & แฟนบอลด่า!)", "club_cash": -2200, "fan_delta": -15, "team_bond": -8},
					],
				}
			2:
				return {
					"id": "dil_coach_budget_%d" % week,
					"title": "โค้ชขออัดฉีดงบซ้อมพิเศษก่อนศึกดาร์บี้",
					"desc": "หัวหน้าโค้ชขอเบิกงบ 1,200 เพื่อเข้าแคมป์เก็บตัวก่อนเจอนัดสำคัญ",
					"options": [
						{"id": "approve", "label": "อนุมัติงบเก็บตัว (-1,200, +ความสัมพันธ์โค้ช/ฟอร์ม)", "club_cash": -1200, "coach_bond": 16, "strength_delta": 2},
						{"id": "deny", "label": "ปฏิเสธเพื่อคุมงบ (+ประหยัดเงิน, -ความสัมพันธ์โค้ช)", "club_cash": 0, "coach_bond": -15, "strength_delta": 0},
						{"id": "ignore", "label": "ดองเอกสารไม่ตอบ (โค้ชเสียความเชื่อใจหนัก)", "club_cash": 0, "coach_bond": -22, "team_bond": -8},
					],
				}
			_:
				return {
					"id": "dil_sponsor_%d" % week,
					"title": "สปอนเซอร์ท้องถิ่นเสนอดีลโฆษณา",
					"desc": "บริษัทในเมือง %s เสนอเงินสด 2,400 แต่ต้องให้นักเตะไปออกงานโปรโมตแทนซ้อม 1 วัน" % WorldData.get_city_by_id(club["city_id"])["name"],
					"options": [
						{"id": "sign", "label": "รับสปอนเซอร์ (+2,400 เข้าสโมสร, -ความฟิตทีม)", "club_cash": 2400, "team_bond": -6, "fan_delta": 5},
						{"id": "reject", "label": "ปฏิเสธเพื่อให้ทีมโฟกัสซ้อม (+โค้ชชื่นชม)", "club_cash": 0, "coach_bond": 10, "team_bond": 8},
						{"id": "ignore", "label": "ปล่อยเลยกำหนด (เสียเครดิตธุรกิจในเมือง)", "club_cash": 0, "fan_delta": -7, "board_rep": -8},
					],
				}

	if role == "coach":
		return {
			"id": "dil_coach_locker_%d" % week,
			"title": "ดราม่าห้องแต่งตัว: %s ไม่พอใจแท็กติก" % star_name,
			"desc": "%s บ่นกับสื่อว่าแผนการเล่นปัจจุบันทำให้เขาไม่ได้บอลเลย" % star_name,
			"options": [
				{"id": "talk", "label": "เรียกคุยปรับแผนให้ลงตัว (+ความสัมพันธ์ทีม, -เหนื่อย)", "team_bond": 12, "energy_delta": -15},
				{"id": "discipline", "label": "ลงโทษปรับวินัย จับนั่งสำรอง (+เคารพจากบอร์ด, -ใจนักเตะ)", "team_bond": -12, "board_bond": 12},
				{"id": "ignore", "label": "ทำเป็นไม่รู้ไม่ชี้ (ห้องแต่งตัวแตกคอหนักขึ้น!)", "team_bond": -18, "board_bond": -8},
			],
		}

	# Player role dilemma
	match idx:
		0, 2:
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
		_:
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
