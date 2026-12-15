class_name SocialEngine
extends RefCounted
## Pure logic for relationship evaluation, 4-tier gift reactions, role-aware conversations,
## in-match pass willingness, coach squad selection, and actionable world consequences.
## Social circle covers family, coach, assistant, teammates, rivals, board, chairman, and town locals.

enum GiftOutcome {
	LOVED,          # เต็มใจรับและชอบมาก
	POLITE_ACCEPT,  # รับไว้เพราะเป็นน้ำใจ
	REJECTED,       # ไม่เอาเลย ปฏิเสธตรง ๆ
	BAD_TIMING,     # กำลังโกรธอยู่ ให้ของผิดจังหวะ
}


static func get_overall_bond(npc: Dictionary) -> int:
	return int(round((float(npc.get("trust", 0)) + float(npc.get("closeness", 0)) + float(npc.get("respect", 0))) / 3.0))


static func get_bond_label(npc: Dictionary) -> String:
	var bond: int = get_overall_bond(npc)
	if bond >= 65:
		return "สนิทและไว้ใจมาก"
	if bond >= 30:
		return "เข้าขากันดี"
	if bond >= 0:
		return "ปกติ"
	if bond >= -25:
		return "เริ่มหมางใจ"
	return "แตกหัก / เกลียดขี้หน้า"


static func evaluate_gift(npc: Dictionary, gift: Dictionary) -> Dictionary:
	## Returns outcome, consumed (bool), deltas, and authentic Thai character reply.
	var tag: String = str(gift.get("tag", ""))
	var likes: Array = npc.get("likes", [])
	var dislikes: Array = npc.get("dislikes", [])
	var traits: Array = npc.get("traits", [])
	var bond: int = get_overall_bond(npc)
	var angry_days: int = int(npc.get("angry_days", 0))

	# 1. Bad timing when character is currently furious
	if angry_days > 0 and not likes.has(tag):
		npc["trust"] = clampi(int(npc["trust"]) - 8, -100, 100)
		npc["respect"] = clampi(int(npc["respect"]) - 6, -100, 100)
		return {
			"outcome": GiftOutcome.BAD_TIMING,
			"consumed": false,
			"sfx": "sfx_gift_reject",
			"delta": -10,
			"reply": "ตอนนี้ผมไม่มีอารมณ์รับของอะไรทั้งนั้น เอาคืนไปก่อนเถอะ!",
		}

	# 2. Disliked gift -> either blunt REJECTED or POLITE_ACCEPT if close enough
	if dislikes.has(tag):
		var strict: bool = traits.has("เจ้าระเบียบ") or traits.has("ขี้อิจฉา") or traits.has("ใจร้อน")
		if strict or bond < 25:
			npc["trust"] = clampi(int(npc["trust"]) - 7, -100, 100)
			npc["closeness"] = clampi(int(npc["closeness"]) - 8, -100, 100)
			return {
				"outcome": GiftOutcome.REJECTED,
				"consumed": false,
				"sfx": "sfx_gift_reject",
				"delta": -8,
				"reply": "ขอโทษนะ แต่ผมไม่ชอบ '%s' เลยจริง ๆ ไม่รับดีกว่าครับ" % gift["name"],
			}
		else:
			npc["closeness"] = clampi(int(npc["closeness"]) + 3, -100, 100)
			return {
				"outcome": GiftOutcome.POLITE_ACCEPT,
				"consumed": true,
				"sfx": "sfx_gift_polite",
				"delta": 3,
				"reply": "จริง ๆ ผมไม่ค่อยใช้ '%s' หรอกนะ แต่เห็นแก่ความตั้งใจจะรับไว้ด้วยน้ำใจแล้วกัน" % gift["name"],
			}

	# 3. Loved gift -> enthusiastic acceptance!
	if likes.has(tag):
		var bonus: int = 18
		if traits.has("หน้าเงิน") and tag == "luxury":
			bonus = 25
		elif traits.has("รักครอบครัว") and tag == "family":
			bonus = 24
		npc["trust"] = clampi(int(npc["trust"]) + bonus, -100, 100)
		npc["closeness"] = clampi(int(npc["closeness"]) + bonus, -100, 100)
		npc["respect"] = clampi(int(npc["respect"]) + int(bonus * 0.6), -100, 100)
		npc["morale"] = clampi(int(npc.get("morale", 60)) + 12, 0, 100)
		npc["angry_days"] = maxi(0, angry_days - 2)
		if get_overall_bond(npc) >= 10:
			npc["want_leave"] = false
			npc["want_leave_weeks"] = 0
		return {
			"outcome": GiftOutcome.LOVED,
			"consumed": true,
			"sfx": "sfx_gift_love",
			"delta": bonus,
			"reply": "โอ้โห! '%s' นี่ของโปรดผมเลย รู้ใจจริง ๆ ขอบคุณมากครับ!" % gift["name"],
		}

	# 4. Neutral gift -> Polite acceptance (or rejected if deeply hostile)
	if bond < -30:
		npc["closeness"] = clampi(int(npc["closeness"]) - 4, -100, 100)
		return {
			"outcome": GiftOutcome.REJECTED,
			"consumed": false,
			"sfx": "sfx_gift_reject",
			"delta": -4,
			"reply": "เราไม่ได้สนิทกันขนาดนั้น เก็บของของคุณไว้เองเถอะ",
		}

	npc["trust"] = clampi(int(npc["trust"]) + 4, -100, 100)
	npc["closeness"] = clampi(int(npc["closeness"]) + 5, -100, 100)
	return {
		"outcome": GiftOutcome.POLITE_ACCEPT,
		"consumed": true,
		"sfx": "sfx_gift_polite",
		"delta": 4,
		"reply": "ขอบคุณสำหรับ '%s' นะครับ รับไว้ด้วยน้ำใจเลย!" % gift["name"],
	}


static func get_available_topics(player_role: String, npc: Dictionary) -> Array[Dictionary]:
	## Returns strictly role-authentic conversation topics tailored to (player_role, npc["role"]).
	var p_role: String = player_role if player_role in ["player", "coach", "board"] else "player"
	var n_role: String = str(npc.get("role", "TEAMMATE"))

	match p_role:
		"coach":
			match n_role:
				"TEAMMATE":
					return [
						{"id": "praise_form", "label": "ชมเชยผลงานและปลุกใจ", "desc": "เพิ่มขวัญกำลังใจและความเชื่อใจในห้องแต่งตัว", "icon_key": "star"},
						{"id": "tactics_role", "label": "อธิบายบทบาทในแท็กติก", "desc": "จูนความเข้าใจแผนการเล่นและตำแหน่งยืน", "icon_key": "tactics"},
						{"id": "promise_minutes", "label": "ให้คำมั่นเรื่องโอกาสลงเล่น", "desc": "ลดความตึงเครียดของลูกทีมที่อยากลงสนาม", "icon_key": "ball"},
						{"id": "discipline", "label": "ตักเตือนเรื่องวินัยการซ้อม", "desc": "เพิ่มความเคารพในฐานะโค้ช แต่ลูกทีมบางคนอาจตึงเครียด", "icon_key": "alert"},
					]
				"ASSISTANT":
					return [
						{"id": "match_prep", "label": "หารือแผนรับมือนัดหน้า", "desc": "วิเคราะห์จุดอ่อนคู่แข่งร่วมกับผู้ช่วยโค้ช", "icon_key": "tactics"},
						{"id": "squad_report", "label": "เช็กความฟิตและห้องแต่งตัว", "desc": "อัปเดตสภาพร่างกายและบรรยากาศนักเตะ", "icon_key": "people"},
						{"id": "apologize", "label": "ปรับความเข้าใจทีมงาน", "desc": "คลายความตึงเครียดในการทำงานร่วมกัน", "icon_key": "chat"},
					]
				"BOARD", "CHAIRMAN":
					return [
						{"id": "board_report", "label": "รายงานผลงานและแผนทีม", "desc": "สร้างความเชื่อมั่นให้บอร์ดบริหารต่อแนวทางคุมทีม", "icon_key": "chart"},
						{"id": "pitch_signing", "label": "เกริ่นแผนเสริมทัพกับบอร์ด", "desc": "ปูทางก่อนยื่นข้อเสนอซื้อนักเตะให้บอร์ดพิจารณา", "icon_key": "scout"},
						{"id": "apologize", "label": "ชี้แจงลดแรงกดดัน", "desc": "ขอเวลาจูนทีมและลดแรงเสียดทานจากบอร์ด", "icon_key": "chat"},
					]
				"FAMILY":
					return [
						{"id": "life", "label": "แวะทักทายครอบครัว", "desc": "พูดคุยผ่อนคลายความเครียดจากงานคุมทีม", "icon_key": "home"},
						{"id": "apologize", "label": "ขอโทษที่งานโค้ชยุ่งมาก", "desc": "อธิบายตารางงานคุมทีมที่แน่นตลอดสัปดาห์", "icon_key": "chat"},
					]
				_:
					return [
						{"id": "town_rumors", "label": "สืบข่าวลือคู่แข่งและนักเตะ", "desc": "เก็บข้อมูลบรรยากาศลีกและคู่แข่งจากคนท้องถิ่น", "icon_key": "scout"},
						{"id": "life", "label": "ทักทายคนท้องถิ่น", "desc": "สร้างภาพลักษณ์ที่ดีให้สโมสรในชุมชนเมือง", "icon_key": "people"},
					]

		"board":
			match n_role:
				"COACH", "ASSISTANT":
					return [
						{"id": "back_coach", "label": "ให้ความเชื่อมั่นหนุนหลังโค้ช", "desc": "เพิ่มความไว้วางใจและลดความเสี่ยงโค้ชลาออก", "icon_key": "star"},
						{"id": "review_targets", "label": "ประเมินผลงานและเป้าหมายลีก", "desc": "ย้ำเป้าหมายฤดูกาลและความคาดหวังของสโมสร", "icon_key": "trophy"},
						{"id": "warn_coach", "label": "เตือนเรื่องผลงานและอันดับ", "desc": "กดดันให้เร่งผลงาน (ลดความไว้วางใจโค้ช)", "icon_key": "alert"},
					]
				"TEAMMATE":
					return [
						{"id": "club_project", "label": "ขายวิสัยทัศน์ระยะยาวของสโมสร", "desc": "โน้มน้าวนักเตะให้อยู่ร่วมโปรเจกต์สโมสรต่อ", "icon_key": "trophy"},
						{"id": "praise_loyalty", "label": "ชื่นชมความทุ่มเทต่อสโมสร", "desc": "เพิ่มกำลังใจและความภักดีก่อนเจรจาสัญญา", "icon_key": "star"},
						{"id": "apologize", "label": "เคลียร์ใจเรื่องสัญญา/นโยบาย", "desc": "ลดความไม่พอใจของนักเตะต่อฝ่ายบริหาร", "icon_key": "chat"},
					]
				"CHAIRMAN", "BOARD":
					return [
						{"id": "board_strategy", "label": "ประชุมแผนการเงินและสนาม", "desc": "วางแผนลงทุนโครงสร้างและงบประมาณสโมสร", "icon_key": "money"},
						{"id": "shareholder_update", "label": "รายงานสถานะคลังสโมสร", "desc": "อัปเดตตัวเลขรายรับ-รายจ่ายให้ผู้ถือหุ้นมั่นใจ", "icon_key": "chart"},
						{"id": "apologize", "label": "ชี้แจงข้อผิดพลาดการบริหาร", "desc": "แสดงความรับผิดชอบและปรับแผนแก้ไข", "icon_key": "chat"},
					]
				"FAMILY":
					return [
						{"id": "life", "label": "แวะเยี่ยมและคุยเรื่องบ้าน", "desc": "พักจากงานบริหารสโมสรมาพูดคุยกับครอบครัว", "icon_key": "home"},
						{"id": "apologize", "label": "ขอโทษที่ติดประชุมบอร์ด", "desc": "ชี้แจงภารกิจบริหารสโมสรที่รัดตัว", "icon_key": "chat"},
					]
				_:
					return [
						{"id": "fan_pulse", "label": "เช็กกระแสแฟนบอลและเศรษฐกิจเมือง", "desc": "สำรวจมุมมองแฟนบอลเรื่องราคาตั๋วและผลงานทีม", "icon_key": "people"},
						{"id": "life", "label": "สร้างสัมพันธ์ชุมชนเมือง", "desc": "เสริมภาพลักษณ์สโมสรกับพ่อค้าและคนในเมือง", "icon_key": "chat"},
					]

		_:
			# Player mode topics
			match n_role:
				"FAMILY":
					return [
						{"id": "life", "label": "ถามสารทุกข์สุกดิบ", "desc": "พูดคุยดูแลครอบครัว เพิ่มกำลังใจและลดระยะห่าง", "icon_key": "home"},
						{"id": "career_share", "label": "เล่าเรื่องซ้อมและแข่ง", "desc": "แบ่งปันความก้าวหน้าบนเส้นทางนักเตะอาชีพ", "icon_key": "ball"},
						{"id": "apologize", "label": "ขอโทษที่หายไปนาน", "desc": "ปรับความเข้าใจเมื่อยุ่งกับการซ้อมจนห่างบ้าน", "icon_key": "chat"},
					]
				"COACH", "ASSISTANT":
					return [
						{"id": "football", "label": "ปรึกษาแท็กติกและการซ้อม", "desc": "แสดงความมุ่งมั่นเพื่อเพิ่มความเคารพจากโค้ช", "icon_key": "tactics"},
						{"id": "ask_minutes", "label": "ขอโอกาสลงตัวจริง", "desc": "แสดงความพร้อมในการลงสนาม 11 คนแรก", "icon_key": "ball"},
						{"id": "apologize", "label": "ขอโทษและปรับทัศนคติ", "desc": "เคลียร์ใจกับโค้ชเมื่อฟอร์มตกหรือผิดวินัย", "icon_key": "chat"},
					]
				"BOARD", "CHAIRMAN":
					return [
						{"id": "club_vision", "label": "คุยเป้าหมายสโมสร", "desc": "สร้างความประทับใจให้ผู้บริหารเห็นความเป็นมืออาชีพ", "icon_key": "trophy"},
						{"id": "contract_chat", "label": "หยั่งเชิงเรื่องสัญญา", "desc": "พูดคุยเรื่องอนาคตและค่าตอบแทนในสโมสร", "icon_key": "contract"},
						{"id": "apologize", "label": "ขอโทษและเคลียร์ใจ", "desc": "ลดความตึงเครียดกับผู้บริหารสโมสร", "icon_key": "chat"},
					]
				"SHOPKEEPER":
					return [
						{"id": "town_rumors", "label": "ถามข่าวลือในลีกและเมือง", "desc": "ฟังข่าวคู่แข่งและบรรยากาศฟุตบอลท้องถิ่น", "icon_key": "chat"},
						{"id": "life", "label": "คุยเรื่องชีวิตในเมือง", "desc": "สนทนาเป็นกันเองกับเจ้าของร้านประจำเมือง", "icon_key": "people"},
						{"id": "apologize", "label": "ปรับความเข้าใจ", "desc": "รักษาความสัมพันธ์ที่ดีกับคนในชุมชน", "icon_key": "chat"},
					]
				_:
					return [
						{"id": "football", "label": "จูนจังหวะจ่ายบอลในสนาม", "desc": "เพิ่มความเข้าใจและโอกาสส่งบอลให้กันในสนาม", "icon_key": "ball"},
						{"id": "life", "label": "ชวนคุยนอกสนาม", "desc": "สร้างความสนิทสนมกับเพื่อนร่วมทีมหลังซ้อม", "icon_key": "people"},
						{"id": "apologize", "label": "เคลียร์ใจในห้องแต่งตัว", "desc": "ลดแรงเสียดทานและคลายความโกรธของเพื่อนร่วมทีม", "icon_key": "chat"},
					]


static func talk_to_npc(
	npc: Dictionary,
	topic: String,
	role_or_hygiene: Variant = "player",
	context: Dictionary = {}
) -> Dictionary:
	## Role-aware conversation handler.
	## Supports BOTH Contract #3: talk_to_npc(npc, topic, player_role, context)
	## AND legacy positional int call: talk_to_npc(npc, topic, player_hygiene_int).
	var player_role: String = "player"
	var player_hygiene: int = int(context.get("hygiene", 80))
	if typeof(role_or_hygiene) == TYPE_INT or typeof(role_or_hygiene) == TYPE_FLOAT:
		player_role = "player"
		player_hygiene = int(role_or_hygiene)
	else:
		player_role = str(role_or_hygiene).strip_edges().to_lower()
		if player_role == "":
			player_role = "player"

	var npc_role: String = str(npc.get("role", "TEAMMATE"))

	# Hygiene rejection applies STRICTLY to Player mode (never Coach or Board!)
	if player_role == "player" and player_hygiene < 20 and npc_role != "FAMILY":
		npc["respect"] = clampi(int(npc.get("respect", 0)) - 4, -100, 100)
		return {
			"ok": true,
			"delta": -4,
			"morale_delta": -3,
			"topic": topic,
			"reply": "เอ่อ... ไปอาบน้ำเปลี่ยนชุดก่อนดีไหม เหงื่อท่วมตัวเลย ไว้ค่อยคุยกันนะ",
		}

	var traits: Array = npc.get("traits", [])
	var delta: int = 6
	var trust_delta: int = 6
	var close_delta: int = 5
	var respect_delta: int = 4
	var morale_delta: int = 4
	var npc_morale_delta: int = 0
	var coach_pressure_delta: int = 0
	var reply: String = ""
	var use_custom_deltas: bool = false

	match player_role:
		"coach":
			match npc_role:
				"TEAMMATE":
					match topic:
						"praise_form":
							delta = 14 if traits.has("อารมณ์ดี") else 11
							morale_delta = 5
							npc_morale_delta = 12
							reply = "ขอบคุณครับโค้ช! ได้ยินแบบนี้ผมมีกำลังใจซ้อมหนักขึ้นอีกเยอะเลย"
						"promise_minutes":
							delta = 12
							morale_delta = 4
							npc_morale_delta = 14
							npc["promised_minutes"] = true
							reply = "จริงนะครับโค้ช! ผมจะไม่ทำให้ผิดหวังแน่นอน พร้อมลุยเต็มที่ครับ"
						"discipline":
							use_custom_deltas = true
							if traits.has("เจ้าระเบียบ") or traits.has("มุ่งมั่น"):
								delta = 8
								trust_delta = 4
								close_delta = 2
								respect_delta = 10
								npc_morale_delta = 4
								reply = "เข้าใจครับโค้ช วินัยต้องมาก่อน ผมจะเข้มงวดในการซ้อมให้มากขึ้น"
							else:
								delta = 0
								trust_delta = -2
								close_delta = -6
								respect_delta = 6
								npc_morale_delta = -6
								reply = "โค้ชเข้มไปหรือเปล่าครับ แต่ก็ได้ ผมจะปรับปรุงตัวตามที่โค้ชสั่ง"
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							npc_morale_delta = 8
							reply = "ไม่เป็นไรครับโค้ช เข้าใจว่าความกดดันมันสูง เรากลับมาโฟกัสเกมหน้าด้วยกันครับ"
						_:
							# "tactics_role" or legacy "football"
							if traits.has("ใจร้อน"):
								delta = 5
								npc_morale_delta = 6
								reply = "ผมขอมีส่วนร่วมกับเกมมากกว่านี้หน่อยนะโค้ช แต่จะลองปรับตามแผนที่โค้ชวางไว้ดู"
							else:
								delta = 9
								npc_morale_delta = 8
								reply = "รับทราบครับโค้ช! ผมเข้าใจบทบาทในแผนใหม่แล้ว นัดหน้าจะเล่นตามแท็กติกเต็มที่"

				"ASSISTANT":
					match topic:
						"squad_report":
							delta = 10
							morale_delta = 5
							reply = "ลูกทีมส่วนใหญ่พร้อมลุยครับโค้ช ผมเช็กสภาพความฟิตและรายงานตัวจริงให้ครบแล้ว"
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "ไม่มีปัญหาครับโค้ช ทีมสตาฟฟ์พร้อมหนุนหลังแผนการทำทีมเต็มที่เสมอ"
						_:
							delta = 11
							morale_delta = 6
							reply = "ผมวิเคราะห์เทปคู่แข่งเรียบร้อยครับโค้ช ถ้าคุมโซนแดนกลางอยู่เรามีโอกาสเก็บ 3 แต้มสูงมาก"

				"BOARD", "CHAIRMAN":
					var ws_bonus: int = 3 if int(context.get("win_streak", 0)) >= 2 else 0
					match topic:
						"pitch_signing":
							delta = 8 + ws_bonus
							reply = "ส่งรายชื่อและเหตุผลทางแท็กติกเข้ามาในระบบได้เลยโค้ช บอร์ดจะพิจารณาตามงบและผลงาน"
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "บอร์ดรับฟังคำชี้แจงครับโค้ช แต่ผลงานในสนามนัดหน้าต้องเห็นความเปลี่ยนแปลงชัดเจน"
						_:
							# "board_report" or legacy "football"
							delta = 9 + ws_bonus
							reply = "รับทราบรายงานผลงานครับโค้ช แนวทางทำทีมดูเป็นระบบดี ขอให้รักษามาตรฐานต่อเนื่อง"

				"FAMILY":
					match topic:
						"apologize":
							delta = 11
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "แม่เข้าใจนะว่างานคุมทีมมันเครียด แต่อย่าเก็บความกดดันไว้คนเดียวนะลูก"
						_:
							delta = 12
							morale_delta = 10
							reply = "พักจากเรื่องแผนการเล่นบ้างนะลูก กลับมากินข้าวที่บ้านให้สบายใจก่อนค่อยลุยต่อ"

				_:
					# SHOPKEEPER / locals
					match topic:
						"town_rumors", "football":
							delta = 8
							morale_delta = 4
							reply = "ได้ยินมาว่าทีมคู่แข่งกำลังมีปัญหาแนวรับครับโค้ช นัดหน้าลองเปิดเกมบุกดูน่าจะได้ผล!"
						_:
							delta = 7
							morale_delta = 5
							reply = "คนในเมืองเอาใจช่วยโค้ชเต็มที่เลยครับ เห็นทีมเล่นมีทรงขึ้นเยอะมาก!"

		"board":
			match npc_role:
				"COACH", "ASSISTANT":
					match topic:
						"warn_coach":
							use_custom_deltas = true
							delta = -5
							trust_delta = -10
							close_delta = -8
							respect_delta = 4
							npc_morale_delta = -10
							coach_pressure_delta = 10
							reply = "ผมเข้าใจแรงกดดันของบอร์ดครับ แต่อย่าเพิ่งด่วนตัดสินผมก่อนจบเดือนนี้เลย"
						"review_targets":
							use_custom_deltas = true
							delta = 6
							trust_delta = 4
							close_delta = 3
							respect_delta = 7
							reply = "ผมรับทราบเป้าหมายของบอร์ดแล้วครับ จะเร่งจูนแท็กติกเก็บแต้มให้ได้ตามเป้า"
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "ขอบคุณที่ผู้บริหารเปิดใจคุยกันตรง ๆ ครับ ผมจะตั้งใจคุมทีมต่อไปเต็มที่"
						_:
							# "back_coach" or legacy "football"
							use_custom_deltas = true
							delta = 11
							trust_delta = 12
							close_delta = 8
							respect_delta = 10
							npc_morale_delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "ขอบคุณที่บอร์ดให้ความเชื่อมั่นครับ ผมจะพาทีมตอบแทนความไว้วางใจในสนามให้ได้"

				"TEAMMATE":
					match topic:
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							npc_morale_delta = 8
							reply = "ดีใจครับที่บอร์ดลงมาเคลียร์ใจด้วยตัวเอง ผมพร้อมคุยเรื่องอนาคตกับสโมสรต่อครับ"
						"praise_loyalty":
							use_custom_deltas = true
							delta = 10
							trust_delta = 10
							close_delta = 8
							respect_delta = 9
							npc_morale_delta = 10
							reply = "ขอบคุณท่านผู้บริหารครับ ผมภูมิใจที่ได้สวมเสื้อสโมสรนี้และจะทุ่มเทเต็มร้อย"
						_:
							# "club_project" or legacy "football"
							use_custom_deltas = true
							delta = 10
							trust_delta = 10
							close_delta = 7
							respect_delta = 9
							npc_morale_delta = 8
							reply = "ได้ยินแผนระยะยาวจากผู้บริหารแบบนี้ ผมก็อุ่นใจและพร้อมสู้เพื่อสโมสรต่อครับ"

				"CHAIRMAN", "BOARD":
					match topic:
						"shareholder_update":
							use_custom_deltas = true
							delta = 9
							trust_delta = 9
							close_delta = 6
							respect_delta = 9
							reply = "รายงานคลังสโมสรชัดเจนมากครับ คุมค่าเหนื่อยและหนี้ให้อยู่ในกรอบไว้ให้ดี"
						"apologize":
							delta = 9
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "รับทราบครับ ฝ่ายบริหารต้องกล้าปรับแผนให้ทันก่อนงบสโมสรจะเสียสมดุล"
						_:
							use_custom_deltas = true
							delta = 9
							trust_delta = 9
							close_delta = 6
							respect_delta = 9
							reply = "ตัวเลขและแผนการพัฒนาสโมสรดูมีทิศทางชัดเจน ดูแลคลังอย่าให้ติดลบก็พอ"

				"FAMILY":
					match topic:
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "งานบริหารสโมสรคงรับผิดชอบหนักมากเลยสินะ พักกินน้ำชากับแม่สักครู่ก่อนนะ"
						_:
							delta = 12
							morale_delta = 10
							reply = "ดีใจที่แวะมาเยี่ยมบ้านนะ อย่าเครียดกับตัวเลขงบสโมสรจนลืมดูแลสุขภาพล่ะ"

				_:
					# SHOPKEEPER / locals
					match topic:
						"fan_pulse", "football":
							delta = 8
							morale_delta = 4
							reply = "แฟนบอลในเมืองกำลังพูดถึงทิศทางสโมสรกันใหญ่เลยครับ ถ้าผลงานดีและตั๋วไม่แพงเกินไปสนามแตกแน่!"
						_:
							delta = 7
							morale_delta = 4
							reply = "ธุรกิจร้านค้าในเมืองก็คึกคักขึ้นทุกวันแข่งเลยครับ ขอให้สโมสรเติบโตไปเรื่อย ๆ นะท่านผู้บริหาร!"

		_:
			# Player mode dialogues (strictly per npc_role — NO pitch-passing bleed to Family/Board/Shop!)
			match npc_role:
				"FAMILY":
					match topic:
						"football", "career_share":
							delta = 10
							morale_delta = 10
							reply = "แม่ดีใจที่เห็นลูกตั้งใจซ้อมนะ แข่งนัดหน้าแม่จะตามเชียร์ข้างสนามเลย"
						"apologize":
							delta = 12
							morale_delta = 8
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "แม่ไม่โกรธหรอกลูก แค่เป็นห่วง อยากให้แวะมาคุยกันบ่อย ๆ นะ"
						_:
							delta = 14
							morale_delta = 12
							reply = "ดีใจจังที่แวะมาคุยด้วย อย่าหักโหมซ้อมจนลืมกินข้าวพักผ่อนนะลูก"

				"SHOPKEEPER":
					match topic:
						"football", "town_rumors":
							delta = 8
							morale_delta = 5
							reply = "ได้ยินมาว่าทีมคู่แข่งนัดหน้ากองหลังล้ากันอยู่นะ ลองใช้ความเร็วเจาะดูสิไอ้หนู!"
						"apologize":
							delta = 10
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "ไม่เป็นไรหรอกไอ้หนู คนกันเองทั้งนั้น แวะมาอุดหนุนที่ร้านได้เสมอ!"
						_:
							delta = 8
							morale_delta = 6
							reply = "ชีวิตในเมืองเป็นไงบ้างล่ะ? ถ้าขาดของใช้หรือของฝากแวะมาคุยกับลุงได้ตลอดเลย"

				"BOARD", "CHAIRMAN":
					match topic:
						"contract_chat":
							delta = 9 if int(npc.get("respect", 0)) >= 20 else 5
							reply = "ถ้าคุณรักษาวินัยและทำผลงานดีต่อเนื่อง ยื่นเรื่องขอปรับค่าเหนื่อยเข้ามาได้เลย"
						"apologize":
							delta = 11
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "ดีแล้วที่เข้ามาชี้แจงด้วยตัวเอง สโมสรให้คุณค่ากับความเป็นมืออาชีพเสมอ"
						"life":
							delta = 5
							reply = "ปรับตัวกับเมืองนี้ให้ดีนะ สโมสรอยากเห็นนักเตะทุกคนพร้อมเต็มที่ทั้งในและนอกสนาม"
						_:
							# "club_vision" or legacy "football"
							delta = 11 if int(npc.get("respect", 0)) >= 25 else 8
							reply = "สโมสรลงทุนกับทีมชุดนี้มาก ถ้าคุณทำผลงานสม่ำเสมอ เรื่องสัญญาใหม่เราคุยกันได้แน่นอน"

				"COACH", "ASSISTANT":
					match topic:
						"ask_minutes":
							delta = 9 if int(npc.get("respect", 0)) >= 10 else 4
							reply = "พิสูจน์ให้เห็นในสนามซ้อมแล้วโอกาสตัวจริงจะเป็นของคุณแน่นอน!"
						"apologize":
							delta = 11
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "เข้าใจแล้ว ครั้งหน้าอย่าให้เกิดเรื่องแบบนี้อีกนะ ผมจะให้โอกาส"
						"life":
							delta = 6
							morale_delta = 5
							reply = "พักผ่อนให้พอและคุมอาหารให้ดี นักเตะอาชีพต้องดูแลตัวเองนอกสนามด้วย"
						_:
							# "football"
							delta = 10
							reply = "ชอบทัศนคติแบบนี้มาก! ซ้อมให้หนักแล้วนัดหน้าเราต้องเก็บ 3 แต้มให้ได้"

				_:
					# TEAMMATE in Player mode
					match topic:
						"football":
							if traits.has("มุ่งมั่น") or traits.has("เจ้าระเบียบ"):
								delta = 10
								reply = "ชอบทัศนคติแบบนี้มาก! ซ้อมให้หนักแล้วนัดหน้าเราต้องเก็บ 3 แต้มให้ได้"
							elif traits.has("ขี้อิจฉา"):
								delta = -3
								reply = "พูดเก่งจังนะ เดี๋ยวลงสนามก็รู้เองแหละว่าใครตัวจริง"
							else:
								delta = 6
								reply = "คุยเรื่องแผนการเล่นด้วยกันแบบนี้ ในสนามน่าจะจ่ายบอลรู้ใจขึ้นเยอะ!"
						"life":
							if traits.has("รักสันโดษ"):
								delta = 2
								reply = "อืม ก็เรื่อย ๆ แหละ ผมไม่ค่อยชอบคุยเรื่องส่วนตัวเท่าไหร่"
							else:
								delta = 8
								morale_delta = 6
								reply = "ได้พักคุยเรื่องนอกสนามบ้างก็ดีเหมือนกัน ช่วงนี้ซ้อมตึงเครียดไปหน่อย"
						"apologize":
							delta = 11
							npc["angry_days"] = maxi(0, int(npc.get("angry_days", 0)) - 1)
							reply = "เข้าใจแล้ว ครั้งหน้าอย่าให้เกิดเรื่องแบบนี้อีกนะ ผมจะให้โอกาส"
						_:
							delta = 5
							reply = "ไว้เจอกันที่สนามซ้อมนะ!"

	if use_custom_deltas:
		npc["trust"] = clampi(int(npc.get("trust", 0)) + trust_delta, -100, 100)
		npc["closeness"] = clampi(int(npc.get("closeness", 0)) + close_delta, -100, 100)
		npc["respect"] = clampi(int(npc.get("respect", 0)) + respect_delta, -100, 100)
	else:
		npc["trust"] = clampi(int(npc.get("trust", 0)) + delta, -100, 100)
		npc["closeness"] = clampi(int(npc.get("closeness", 0)) + int(delta * 0.8), -100, 100)
		npc["respect"] = clampi(int(npc.get("respect", 0)) + int(delta * 0.6), -100, 100)

	if npc_morale_delta != 0:
		npc["morale"] = clampi(int(npc.get("morale", 65)) + npc_morale_delta, 0, 100)

	if get_overall_bond(npc) >= 10:
		npc["want_leave"] = false
		npc["want_leave_weeks"] = 0

	npc["talked_today"] = true

	var out: Dictionary = {
		"ok": true,
		"delta": delta,
		"morale_delta": morale_delta,
		"reply": reply,
		"topic": topic,
	}
	if coach_pressure_delta != 0:
		out["coach_pressure_delta"] = coach_pressure_delta
	return out


static func compute_pass_willingness(teammate: Dictionary) -> float:
	## Used directly by 2.5D Match AI!
	## Returns 0.05 (refuses to pass!) to 1.0 (always looks for player).
	var trust: int = int(teammate.get("trust", 0))
	var traits: Array = teammate.get("traits", [])
	var base: float = clampf((float(trust) + 30.0) / 100.0, 0.0, 1.0)
	if traits.has("เห็นแก่ตัว") or traits.has("ขี้อิจฉา"):
		base -= 0.18
	if trust < -15:
		return 0.05
	return clampf(base, 0.05, 1.0)


static func compute_coach_selection(coach: Dictionary, player_fitness: int, player_form: int) -> String:
	## Returns STARTER, BENCH_SUB, DROPPED, or TRANSFER_LISTED.
	var respect: int = int(coach.get("respect", 20))
	var trust: int = int(coach.get("trust", 20))
	if respect < -35 or trust < -35:
		return "TRANSFER_LISTED"
	if respect < -12 or player_fitness < 25:
		return "BENCH_SUB"
	if respect + int(player_form / 3) < 10:
		return "DROPPED"
	return "STARTER"


static func evaluate_weekly_consequences(cast: Array[Dictionary], player_role: String, days_since_family: int) -> Array[Dictionary]:
	## Scans all relationships weekly and returns structured, actionable consequences:
	## - family_neglect (Player ONLY!)
	## - teammate_retired, transfer_rival, teammate_departed_rival
	## - coach_quit (Board), forced_sale (Player), coach_board_ultimatum (Coach)
	var events: Array[Dictionary] = []

	# Family neglect consequence — strictly Player role only!
	if player_role == "player" and days_since_family >= 4:
		for npc: Dictionary in cast:
			if str(npc.get("role", "")) == "FAMILY":
				npc["closeness"] = clampi(int(npc["closeness"]) - 10, -100, 100)
				events.append({
					"type": "family_neglect",
					"action": "apply_morale",
					"title": "ครอบครัวเป็นห่วงและเริ่มน้อยใจ",
					"desc": "คุณทุ่มเวลากับฟุตบอลจนไม่ได้คุยกับครอบครัวมาหลายวัน กำลังใจลดลง (-12 Morale)",
					"npc_id": str(npc["id"]),
					"morale_delta": -12,
					"effects": {"morale_delta": -12},
				})
				break

	# Teammates / Coach / Board consequences
	for npc: Dictionary in cast:
		var n_role: String = str(npc.get("role", ""))
		var bond: int = get_overall_bond(npc)

		if n_role == "TEAMMATE" and not bool(npc.get("retired", false)):
			var w_wage: int = int(npc.get("wage", 250))
			if bond >= 10 and bool(npc.get("want_leave", false)):
				npc["want_leave"] = false
				npc["want_leave_weeks"] = 0
				continue

			if bond < -25 and int(npc.get("age", 22)) >= 32:
				npc["retired"] = true
				npc["is_starter"] = false
				events.append({
					"type": "teammate_retired",
					"action": "retire_teammate",
					"title": "%s ประกาศเลิกเล่นกะทันหัน!" % str(npc["name"]),
					"desc": "ความสัมพันธ์ในห้องแต่งตัวที่ย่ำแย่ทำให้แข้งเก๋าหมดไฟและตัดสินใจแขวนสตั๊ดทันที",
					"npc_id": str(npc["id"]),
					"morale_delta": -8,
					"effects": {"strength_delta": -1, "wage_delta": -w_wage, "morale_delta": -8},
				})
			elif bool(npc.get("want_leave", false)) and bond < -25 and player_role in ["coach", "board"]:
				var wl_weeks: int = int(npc.get("want_leave_weeks", 1)) + 1
				npc["want_leave_weeks"] = wl_weeks
				if wl_weeks >= 2:
					events.append({
						"type": "teammate_departed_rival",
						"action": "remove_teammate_free",
						"title": "%s ฉีกสัญญาย้ายซบทีมคู่ปรับแบบไร้ค่าตัว!" % str(npc["name"]),
						"desc": "สโมสรปล่อยปละละเลยคำร้องขอย้ายทีมจนนักเตะแตกหักและย้ายออกฟรีทันที",
						"npc_id": str(npc["id"]),
						"morale_delta": -10,
						"effects": {"strength_delta": -2, "fan_delta": -6, "wage_delta": -w_wage, "morale_delta": -10},
					})
			elif bond < -20 and not bool(npc.get("want_leave", false)):
				npc["want_leave"] = true
				npc["want_leave_weeks"] = 1
				events.append({
					"type": "transfer_rival",
					"action": "mark_want_leave",
					"title": "%s ขอย้ายไปทีมคู่แข่ง!" % str(npc["name"]),
					"desc": "ความสัมพันธ์ตกต่ำหนัก เจ้าตัวแจ้งสื่อว่าพร้อมย้ายซบสโมสรคู่ปรับทันทีที่ตลาดเปิด",
					"npc_id": str(npc["id"]),
					"morale_delta": -6,
					"effects": {"morale_delta": -6, "trigger_incoming_bid": (player_role == "board")},
				})
			elif bool(npc.get("want_leave", false)) and bond < -20:
				npc["want_leave_weeks"] = int(npc.get("want_leave_weeks", 1)) + 1

		elif n_role == "COACH" and bond < -35 and player_role == "board" and not bool(npc.get("is_interim", false)):
			events.append({
				"type": "coach_quit",
				"action": "activate_interim_coach",
				"title": "โค้ชประกาศลาออกกลางฤดูกาล!",
				"desc": "ความขัดแย้งระหว่างบอร์ดกับโค้ชถึงจุดแตกหัก สโมสรต้องตั้งโค้ชรักษาการชั่วคราวและพลังทีมลดลง (-4)",
				"npc_id": str(npc["id"]),
				"morale_delta": -15,
				"effects": {"strength_delta": -4, "fan_delta": -8, "team_bond_delta": -6, "interim_coach": true, "morale_delta": -15},
			})

		elif n_role == "BOARD" and bond < -35 and player_role == "player":
			events.append({
				"type": "forced_sale",
				"action": "transfer_list_player",
				"title": "บอร์ดขึ้นบัญชีขายคุณทิ้งแม้ฟอร์มดี!",
				"desc": "บอร์ดบริหารไม่พอใจความสัมพันธ์ของคุณและขึ้นบัญชีขายคุณสู่ตลาดซื้อขายทันที",
				"npc_id": str(npc["id"]),
				"morale_delta": -14,
				"effects": {"transfer_listed": true, "morale_delta": -14},
			})

		elif n_role == "BOARD" and bond < -30 and player_role == "coach":
			events.append({
				"type": "coach_board_ultimatum",
				"action": "board_ultimatum",
				"title": "บอร์ดยื่นคำขาดเตือนเก้าอี้โค้ช!",
				"desc": "ความไว้วางใจจากบอร์ดดิ่งลงหนัก ความมั่นคงเก้าอี้โค้ชลดลง (-15) ต้องเร่งเก็บชัยชนะ!",
				"npc_id": str(npc["id"]),
				"morale_delta": -10,
				"effects": {"board_confidence_delta": -15, "morale_delta": -10},
			})

	return events
