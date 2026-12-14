class_name SocialEngine
extends RefCounted
## Pure logic for relationship evaluation, 4-tier gift reactions, conversations,
## in-match pass willingness, coach squad selection, and world consequences.
## Strictly NO romance/girlfriend system.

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
			# Close enough to accept politely out of goodwill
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


static func talk_to_npc(npc: Dictionary, topic: String, player_hygiene: int) -> Dictionary:
	## Handles conversation topics: "football", "life", "apologize", "money"
	if player_hygiene < 20 and npc.get("role", "") != "FAMILY":
		npc["respect"] = clampi(int(npc["respect"]) - 4, -100, 100)
		return {
			"delta": -4,
			"morale_delta": -3,
			"reply": "เอ่อ... ไปอาบน้ำเปลี่ยนชุดก่อนดีไหม เหงื่อท่วมตัวเลย ไว้ค่อยคุยกันนะ",
		}

	var traits: Array = npc.get("traits", [])
	var delta: int = 5
	var morale_delta: int = 4
	var reply: String = ""

	match topic:
		"football":
			if traits.has("มุ่งมั่น") or traits.has("เจ้าระเบียบ") or npc.get("role", "") == "COACH":
				delta = 10
				reply = "ชอบทัศนคติแบบนี้มาก! ซ้อมให้หนักแล้วนัดหน้าเราต้องเก็บ 3 แต้มให้ได้"
			elif traits.has("ขี้อิจฉา"):
				delta = -3
				reply = "พูดเก่งจังนะ เดี๋ยวลงสนามก็รู้เองแหละว่าใครตัวจริง"
			else:
				delta = 6
				reply = "คุยเรื่องแผนการเล่นด้วยกันแบบนี้ ในสนามน่าจะจ่ายบอลรู้ใจขึ้นเยอะ!"
		"life":
			if npc.get("role", "") == "FAMILY":
				delta = 14
				morale_delta = 12
				reply = "ดีใจจังที่แวะมาคุยด้วย อย่าหักโหมซ้อมจนลืมกินข้าวพักผ่อนนะลูก"
			elif traits.has("รักสันโดษ"):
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
			delta = 4
			reply = "ไว้เจอกันที่สนามซ้อมนะ!"

	npc["trust"] = clampi(int(npc["trust"]) + delta, -100, 100)
	npc["closeness"] = clampi(int(npc["closeness"]) + int(delta * 0.8), -100, 100)
	npc["respect"] = clampi(int(npc["respect"]) + int(delta * 0.6), -100, 100)
	npc["talked_today"] = true
	return {
		"delta": delta,
		"morale_delta": morale_delta,
		"reply": reply,
	}


static func compute_pass_willingness(teammate: Dictionary) -> float:
	## Used directly by 2.5D Match AI!
	## Returns 0.0 (refuses to pass!) to 1.0 (always looks for player).
	var trust: int = int(teammate.get("trust", 0))
	var traits: Array = teammate.get("traits", [])
	var base: float = clampf((float(trust) + 30.0) / 100.0, 0.0, 1.0)
	if traits.has("เห็นแก่ตัว") or traits.has("ขี้อิจฉา"):
		base -= 0.18
	if trust < -15:
		return 0.05 # Virtually refuses to pass!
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
	## Scans all relationships weekly and generates real consequences:
	## family neglect -> morale drop, teammate unhappy -> transfer request to rival / veteran retirement,
	## coach/board clash -> resignation or transfer listing.
	var events: Array[Dictionary] = []

	# Family neglect consequence
	if days_since_family >= 4:
		for npc: Dictionary in cast:
			if npc.get("role", "") == "FAMILY":
				npc["closeness"] = clampi(int(npc["closeness"]) - 10, -100, 100)
				events.append({
					"type": "family_neglect",
					"title": "ครอบครัวเป็นห่วงและเริ่มน้อยใจ",
					"desc": "คุณทุ่มเวลากับฟุตบอลจนไม่ได้คุยกับครอบครัวมาหลายวัน กำลังใจลดลง (-12 Morale)",
					"morale_delta": -12,
				})
				break

	# Teammates / Coach / Board consequences
	for npc: Dictionary in cast:
		var role: String = str(npc.get("role", ""))
		var bond: int = get_overall_bond(npc)
		if role == "TEAMMATE" and not bool(npc.get("retired", false)):
			if bond < -25 and int(npc.get("age", 22)) >= 32:
				npc["retired"] = true
				events.append({
					"type": "teammate_retired",
					"title": "%s ประกาศเลิกเล่นกะทันหัน!" % npc["name"],
					"desc": "ความสัมพันธ์ในห้องแต่งตัวที่ย่ำแย่ทำให้แข้งเก๋าหมดไฟและตัดสินใจแขวนสตั๊ดทันที",
					"npc_id": npc["id"],
					"morale_delta": -8,
				})
			elif bond < -20 and not bool(npc.get("want_leave", false)):
				npc["want_leave"] = true
				events.append({
					"type": "transfer_rival",
					"title": "%s ขอย้ายไปทีมคู่แข่ง!" % npc["name"],
					"desc": "ความสัมพันธ์ตกต่ำหนัก เจ้าตัวแจ้งสื่อว่าพร้อมย้ายซบสโมสรคู่ปรับทันทีที่ตลาดเปิด",
					"npc_id": npc["id"],
					"morale_delta": -6,
				})
		elif role == "COACH" and bond < -35 and player_role == "board":
			events.append({
				"type": "coach_quit",
				"title": "โค้ชประกาศลาออกกลางฤดูกาล!",
				"desc": "ความขัดแย้งระหว่างบอร์ดกับโค้ชถึงจุดแตกหัก สโมสรต้องเร่งตั้งโค้ชรักษาการและฟอร์มทีมดิ่งลง",
				"npc_id": npc["id"],
				"morale_delta": -15,
			})
		elif role == "BOARD" and bond < -35 and player_role == "player":
			events.append({
				"type": "forced_sale",
				"title": "บอร์ดขึ้นบัญชีขายคุณทิ้งแม้ฟอร์มดี!",
				"desc": "บอร์ดบริหารไม่พอใจความสัมพันธ์ของคุณและพร้อมรับข้อเสนอขายคุณออกทันที",
				"npc_id": npc["id"],
				"morale_delta": -14,
			})

	return events
