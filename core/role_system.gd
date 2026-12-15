class_name RoleSystem
extends RefCounted
## Single source of truth defining strict boundaries, visual identity (semantic colors),
## allowed modules/tabs, next-step UX guidance, and inter-role connections for all 3 Roles:
## - "player" (นักเตะอาชีพ)
## - "coach"  (โค้ชผู้จัดการทีม)
## - "board"  (บอร์ดบริหารสโมสร)


static func get_hub_tabs(role: String) -> Array[Dictionary]:
	## Canonical FC 26 5-tab Career Hub manifests per role (ZERO shared life tab for Coach/Board).
	match role:
		"coach":
			return [
				{"id": "coach_home", "label": "หน้าหลักโค้ช", "icon_key": "home", "desc": "ภาพรวมทีม ความมั่นคงเก้าอี้ ภารกิจ และเลื่อนวัน/แข่ง", "legacy_id": "tactics"},
				{"id": "coach_tactics", "label": "แท็กติก & จัดทัพ", "icon_key": "tactics", "desc": "สนาม 2D แผนการเล่น สไตล์จ่ายบอล ตัวจริง และซ้อมทีม", "legacy_id": "tactics"},
				{"id": "coach_squad_scout", "label": "ลูกทีม & แมวมอง", "icon_key": "scout", "desc": "ห้องแต่งตัว เครือข่ายแมวมอง 36 คน และคำขอเสนอบอร์ด", "legacy_id": "scouting"},
				{"id": "league", "label": "ตารางลีก", "icon_key": "trophy", "desc": "6 ดิวิชั่น 120 สโมสร และตารางคะแนน", "legacy_id": "league"},
				{"id": "settings", "label": "ตั้งค่า & ข่าว", "icon_key": "settings", "desc": "เสียง 7 ช่อง กราฟิก บันทึกเซฟ และข่าวลีก", "legacy_id": "settings"},
			]
		"board":
			return [
				{"id": "board_home", "label": "ห้องบอร์ด", "icon_key": "home", "desc": "KPI สโมสร คิวอนุมัติคำขอโค้ช/ข้อเสนอซื้อ และเลื่อนวัน", "legacy_id": "finance"},
				{"id": "board_finance", "label": "การเงิน & อาคาร", "icon_key": "money", "desc": "คลังสโมสร หนี้ ราคาตั๋ว สปอนเซอร์ 3 ดีล และอัปเกรด 4 อาคาร", "legacy_id": "finance"},
				{"id": "board_club", "label": "สัญญา & โค้ช", "icon_key": "contract", "desc": "เจรจาสัญญา/ขายนักเตะ จ้าง-ปลดหัวหน้าโค้ช และเป้าหมายฤดูกาล", "legacy_id": "contracts"},
				{"id": "league", "label": "ตารางลีก", "icon_key": "trophy", "desc": "6 ดิวิชั่น 120 สโมสร และสถานะเลื่อนชั้น/ตกชั้น", "legacy_id": "league"},
				{"id": "settings", "label": "ตั้งค่า & ข่าว", "icon_key": "settings", "desc": "เสียง 7 ช่อง กราฟิก บันทึกเซฟ และข่าวสโมสร", "legacy_id": "settings"},
			]
		_:
			return [
				{"id": "player_home", "label": "หน้าหลัก", "icon_key": "home", "desc": "ภาพรวมอาชีพ ตารางชีวิต 24 ชม. และนัดถัดไป", "legacy_id": "career"},
				{"id": "player_career", "label": "อาชีพ & สัญญา", "icon_key": "ball", "desc": "ค่าพลัง OVR ซ้อมส่วนตัว ขอขึ้นค่าเหนื่อย และข้อเสนอย้ายทีม", "legacy_id": "career"},
				{"id": "player_life", "label": "ชีวิต & ผู้คน", "icon_key": "people", "desc": "ที่พัก บิลส่วนตัว งานเสริม 10 เมือง และความสัมพันธ์ทุกคน", "legacy_id": "life"},
				{"id": "league", "label": "ตารางลีก", "icon_key": "trophy", "desc": "6 ดิวิชั่น 120 สโมสร อันดับและโปรแกรมแข่ง", "legacy_id": "league"},
				{"id": "settings", "label": "ตั้งค่า & ข่าว", "icon_key": "settings", "desc": "เสียง 7 ช่อง กราฟิก บันทึกเซฟ อำลาสนาม และข่าวลีก", "legacy_id": "settings"},
			]


static func get_default_hub_tab(role: String) -> String:
	match role:
		"coach":
			return "coach_home"
		"board":
			return "board_home"
		_:
			return "player_home"


static func map_legacy_page_id(role: String, page_id: String) -> String:
	var pid: String = page_id.strip_edges()
	if pid == "":
		return get_default_hub_tab(role)
	# Already a valid canonical FC 26 tab for this role?
	for tab: Dictionary in get_hub_tabs(role):
		if str(tab["id"]) == pid:
			return pid
	match role:
		"coach":
			match pid:
				"tactics":
					return "coach_tactics"
				"scouting", "social":
					return "coach_squad_scout"
				"league":
					return "league"
				"settings":
					return "settings"
				_:
					return "coach_home"
		"board":
			match pid:
				"finance":
					return "board_finance"
				"contracts", "social":
					return "board_club"
				"league":
					return "league"
				"settings":
					return "settings"
				_:
					return "board_home"
		_:
			match pid:
				"career":
					return "player_career"
				"life", "social":
					return "player_life"
				"league":
					return "league"
				"settings":
					return "settings"
				_:
					return "player_home"


static func resolve_tab_id(role: String, page_id: String) -> String:
	return map_legacy_page_id(role, page_id)


static func is_tab_allowed_for_role(role: String, tab_id: String) -> bool:
	for tab: Dictionary in get_hub_tabs(role):
		if str(tab["id"]) == tab_id:
			return true
	var prof: Dictionary = get_role_profile(role)
	for app: Dictionary in prof.get("apps", []):
		if str(app["id"]) == tab_id:
			return true
	return false


static func get_role_profile(role: String) -> Dictionary:
	match role:
		"coach":
			return {
				"id": "coach",
				"title": "โค้ชผู้จัดการทีม",
				"badge": "COACH",
				"accent": Color(0.165, 0.545, 0.949),
				"accent_soft": Color(0.08, 0.20, 0.38, 0.94),
				"summary": "คุมแท็กติก จัดตัวจริง ส่งแมวมอง เสนอซื้อขายให้บอร์ดอนุมัติ และคุมใจห้องแต่งตัว",
				"owns": [
					"วางแผนการเล่น Formation / สไตล์จ่ายบอล / เกมรุก-รับ / เพรสซิ่ง",
					"จัดตัวจริง-สำรอง คุมซ้อมทีม และสั่งแก้เกม/เปลี่ยนตัวข้างสนาม 2.5D สด",
					"ส่งแมวมองส่องนักเตะ 6 ดิวิชั่น 10 เมือง และยื่นคำขอซื้อตัวให้บอร์ดอนุมัติ",
					"บริหารห้องแต่งตัว รักษาความเชื่อมั่นบอร์ด และเลื่อนปฏิทินคุมทีมรายวัน",
				],
				"links": "เชื่อมกับบอร์ด (ต้องขออนุมัติงบ/เสี่ยงโดนปลด) และเชื่อมกับลูกทีม (แตกคอ → ขอย้ายไปคู่แข่ง/เลิกเล่น)",
				"apps": [
					{"id": "tactics", "label": "แท็กติก & จัดทีม", "icon": "T", "icon_key": "tactics", "desc": "Formation, สไตล์จ่ายบอล, จัดตัวจริง-สำรอง"},
					{"id": "scouting", "label": "แมวมอง & ยื่นซื้อ", "icon": "S", "icon_key": "scout", "desc": "ส่อง 6 ดิวิชั่น 10 เมือง & เสนอบอร์ดซื้อตัว"},
					{"id": "social", "label": "ห้องแต่งตัว & บอร์ด", "icon": "C", "icon_key": "people", "desc": "ความสัมพันธ์ลูกทีม, ผู้ช่วยโค้ช และบอร์ดบริหาร"},
					{"id": "league", "label": "ตารางลีก 6 ดิวิชั่น", "icon": "L", "icon_key": "trophy", "desc": "120 สโมสร, เลื่อนชั้น/ตกชั้น"},
					{"id": "settings", "label": "ข่าว & ตั้งค่า", "icon": "G", "icon_key": "settings", "desc": "ข่าวลีก, เสียง 7 ช่อง, กราฟิก, บันทึกเซฟ"},
				],
				"hub_tabs": get_hub_tabs("coach"),
				"default_tab": get_default_hub_tab("coach"),
			}
		"board":
			return {
				"id": "board",
				"title": "บอร์ดบริหารสโมสร",
				"badge": "BOARD",
				"accent": Color(0.910, 0.608, 0.149),
				"accent_soft": Color(0.30, 0.18, 0.06, 0.94),
				"summary": "บริหารเงินสโมสร อนุมัติซื้อขาย ต่อรองสัญญา จ้าง-ปลดโค้ช อัปเกรด 4 อาคาร ทุกการเลือกมีผลใหญ่",
				"owns": [
					"บริหารคลังสโมสร หนี้สิน ราคาตั๋ว ดีลสปอนเซอร์ 3 รูปแบบ และอัปเกรด 4 อาคาร",
					"อนุมัติ/ต่อรอง/ปฏิเสธคำขอซื้อตัวของโค้ชและข้อเสนอซื้อจากทีมคู่แข่ง",
					"เจรจาสัญญานักเตะ ขายทำกำไร จ้าง-ปลดหัวหน้าโค้ช และตั้งเป้าหมายฤดูกาล",
					"ตัดสินใจวาระสำคัญรายสัปดาห์ (ทำหรือไม่ทำมีผลกระทบจริงต่อสโมสรเสมอ)",
				],
				"links": "เชื่อมกับโค้ช (ตัดงบ/กดดัน → โค้ชลาออก) และเชื่อมกับนักเตะ (ไม่ขึ้นค่าเหนื่อย → ย้ายฟรีไปคู่แข่ง)",
				"apps": [
					{"id": "finance", "label": "การเงิน & อาคาร", "icon": "F", "icon_key": "money", "desc": "คลังสโมสร, หนี้, ราคาตั๋ว, สปอนเซอร์, 4 อาคาร"},
					{"id": "contracts", "label": "สัญญา & คุมโค้ช", "icon": "K", "icon_key": "contract", "desc": "ต่อสัญญา/ขายนักเตะ, สรรหา-ปลดหัวหน้าโค้ช"},
					{"id": "social", "label": "ผู้คน & องค์กร", "icon": "C", "icon_key": "people", "desc": "หัวหน้าโค้ช, ดาวเด่น, ประธานผู้ถือหุ้น"},
					{"id": "league", "label": "ตารางลีก 6 ดิวิชั่น", "icon": "L", "icon_key": "trophy", "desc": "120 สโมสร, เป้าหมายเลื่อนชั้น"},
					{"id": "settings", "label": "ข่าว & ตั้งค่า", "icon": "G", "icon_key": "settings", "desc": "ข่าวสโมสร, เสียง 7 ช่อง, กราฟิก, บันทึกเซฟ"},
				],
				"hub_tabs": get_hub_tabs("board"),
				"default_tab": get_default_hub_tab("board"),
			}
		_:
			return {
				"id": "player",
				"title": "นักเตะอาชีพ",
				"badge": "PLAYER",
				"accent": Color(0.118, 0.784, 0.471),
				"accent_soft": Color(0.06, 0.24, 0.16, 0.94),
				"summary": "เล่นชีวิตนักเตะตั้งแต่ตื่นนอน ซ้อมบอล ลงเตะ 2.5D รักษาใจโค้ช/เพื่อน/ครอบครัว จนถึงวันอำลา",
				"owns": [
					"ลงสนามเตะ 2.5D เอง & ฝึกซ้อมพัฒนาทักษะและค่าพลัง OVR ส่วนตัว",
					"บริหารชีวิต 24 ชม. (กิน/นอน/อาบน้ำ/งานเสริม/จ่ายบิล/อัปเกรดที่พัก)",
					"จัดการสัญญาตัวเอง ขอขึ้นค่าเหนื่อย & พิจารณาข้อเสนอย้ายข้ามเมือง",
					"สร้างความสัมพันธ์กับครอบครัว โค้ช เพื่อนร่วมทีม และบอร์ดบริหาร",
				],
				"links": "เชื่อมกับโค้ช (เคารพต่ำ → นั่งสำรอง) เพื่อนร่วมทีม (ไม่ไว้ใจ → เมินไม่ส่งบอล) และบอร์ด (แตกคอ → ขายทิ้ง)",
				"apps": [
					{"id": "career", "label": "อาชีพ & ย้ายทีม", "icon": "P", "icon_key": "ball", "desc": "ค่าพลัง OVR, สัญญาตัวเอง, ข้อเสนอจากทีมอื่น"},
					{"id": "social", "label": "ความสัมพันธ์ & ของฝาก", "icon": "C", "icon_key": "people", "desc": "ครอบครัว, โค้ช, เพื่อน (เช็ก%ส่งบอล)"},
					{"id": "life", "label": "บิล & ที่พัก / 10 เมือง", "icon": "H", "icon_key": "home", "desc": "จ่ายค่าน้ำไฟค่าเช่า, อัปเกรดห้องพัก"},
					{"id": "league", "label": "ตารางลีก 6 ดิวิชั่น", "icon": "L", "icon_key": "trophy", "desc": "120 สโมสร, อันดับทีมและโปรแกรมแข่ง"},
					{"id": "settings", "label": "ข่าว & ตั้งค่า", "icon": "G", "icon_key": "settings", "desc": "ข่าวลีก, เสียง 7 ช่อง, กราฟิก, อำลาสนาม"},
				],
				"hub_tabs": get_hub_tabs("player"),
				"default_tab": get_default_hub_tab("player"),
			}


static func get_next_objective(gs: Node) -> Dictionary:
	## Strict Role-Branched Next-Step Guidance + 3D Waypoint Target + Hub Tab.
	## Coach and Board NEVER receive Player survival/bills/outage/side-job prompts!
	var r: String = str(gs.role)
	if not gs.pending_dilemma.is_empty():
		var dil_text: String = "ตัดสินใจเหตุการณ์สำคัญประจำสัปดาห์!"
		if r == "coach":
			dil_text = "มีวาระเร่งด่วนในห้องแต่งตัว/ทีม รอโค้ชตัดสินใจ!"
		elif r == "board":
			dil_text = "มีวาระสำคัญประจำสัปดาห์รอบอร์ดบริหารตัดสินใจ!"
		return {
			"text": dil_text,
			"target_zone": "",
			"urgency": "danger",
			"hub_tab": get_default_hub_tab(r),
		}

	match r:
		"coach":
			if int(gs.day_in_week) == 4 and not bool(gs.match_played_this_week):
				return {
					"text": "วันแข่งขันสัปดาห์ที่ %d! ตรวจ 11 ตัวจริงและลงคุมทีมข้างสนาม" % int(gs.week),
					"target_zone": "zone_stadium",
					"urgency": "good",
					"hub_tab": "coach_home",
				}
			var board_npc: Dictionary = gs.get_npc("npc_board") if gs.has_method("get_npc") else {}
			var board_conf: int = int(gs.get("board_confidence")) if gs.get("board_confidence") != null else 65
			if (not board_npc.is_empty() and int(board_npc.get("trust", 15)) < -15) or board_conf < 35:
				return {
					"text": "ความเชื่อมั่นจากบอร์ดต่ำมาก! เร่งเก็บชัยชนะและรายงานผลงานต่อบอร์ด",
					"target_zone": "npc_board",
					"urgency": "danger",
					"hub_tab": "coach_home",
				}
			var starter_count: int = 0
			var has_unhappy_tm: bool = false
			for npc: Dictionary in gs.cast:
				if str(npc.get("role", "")) == "TEAMMATE" and not bool(npc.get("retired", false)):
					if bool(npc.get("is_starter", false)):
						starter_count += 1
					if bool(npc.get("want_leave", false)) or int(npc.get("morale", 65)) < 40:
						has_unhappy_tm = true
			if starter_count < 5:
				return {
					"text": "จัดตัวจริงยังไม่ครบ 5 คน! เข้าหน้าแท็กติกเพื่อเลือกผู้เล่นลงสนาม",
					"target_zone": "zone_train",
					"urgency": "warn",
					"hub_tab": "coach_tactics",
				}
			if has_unhappy_tm:
				return {
					"text": "ห้องแต่งตัวเริ่มตึงเครียด! คุยกับลูกทีมหรือจัดประชุมปลุกใจ",
					"target_zone": "zone_train",
					"urgency": "warn",
					"hub_tab": "coach_squad_scout",
				}
			if not bool(gs.match_played_this_week):
				return {
					"text": "เตรียมทีมก่อนแข่ง: คุมซ้อมแท็กติก ปรับแผน หรือส่งแมวมองส่องนักเตะ",
					"target_zone": "zone_train",
					"urgency": "normal",
					"hub_tab": "coach_tactics",
				}
			return {
				"text": "วิเคราะห์ผลนัดล่าสุด ตรวจรายงานแมวมอง หรือกดเลื่อนวันสู่นัดถัดไป",
				"target_zone": "zone_home",
				"urgency": "normal",
				"hub_tab": "coach_home",
			}

		"board":
			var club: Dictionary = gs.get_current_club() if gs.has_method("get_current_club") else {}
			if int(club.get("club_cash", 0)) < 0 or bool(club.get("transfer_embargo", false)):
				return {
					"text": "คลังสโมสรติดลบ! เร่งปิดดีลสปอนเซอร์ ปรับราคาตั๋ว หรือลดค่าเหนื่อย",
					"target_zone": "zone_job",
					"urgency": "danger",
					"hub_tab": "board_finance",
				}
			var pending_n: int = 0
			var raw_props: Variant = gs.get("pending_proposals")
			if raw_props is Array:
				for p: Dictionary in raw_props:
					if str(p.get("status", "pending")) == "pending":
						pending_n += 1
			var raw_bids: Variant = gs.get("incoming_bids")
			if raw_bids is Array:
				for b: Dictionary in raw_bids:
					if str(b.get("status", "pending")) == "pending":
						pending_n += 1
			if pending_n > 0:
				return {
					"text": "มีคำขอจากโค้ช/ข้อเสนอซื้อนักเตะรอการตัดสินใจ (%d รายการ)" % pending_n,
					"target_zone": "zone_home",
					"urgency": "warn",
					"hub_tab": "board_home",
				}
			var has_contract_alert: bool = false
			for npc: Dictionary in gs.cast:
				if str(npc.get("role", "")) == "TEAMMATE" and not bool(npc.get("retired", false)):
					if int(npc.get("contract_years", 2)) <= 1 or bool(npc.get("want_leave", false)):
						has_contract_alert = true
						break
			if has_contract_alert:
				return {
					"text": "มีนักเตะใกล้หมดสัญญา/ขอย้ายทีม! พิจารณาต่อสัญญาหรือขายทำกำไร",
					"target_zone": "zone_home",
					"urgency": "warn",
					"hub_tab": "board_club",
				}
			var coach_npc: Dictionary = gs.get_npc("npc_coach") if gs.has_method("get_npc") else {}
			if not coach_npc.is_empty() and (SocialEngine.get_overall_bond(coach_npc) < -20 or bool(coach_npc.get("is_interim", false))):
				return {
					"text": "สถานการณ์หัวหน้าโค้ชตึงเครียด! ตัดสินใจหนุนหลังหรือสรรหาโค้ชใหม่",
					"target_zone": "npc_coach",
					"urgency": "warn",
					"hub_tab": "board_club",
				}
			if int(gs.day_in_week) == 4 and not bool(gs.match_played_this_week):
				return {
					"text": "วันแข่งขันสัปดาห์ที่ %d! ชมเกมจากห้อง VIP หรือจำลองผลด่วน" % int(gs.week),
					"target_zone": "zone_stadium",
					"urgency": "good",
					"hub_tab": "board_home",
				}
			return {
				"text": "บริหารคลังสโมสร อัปเกรดสิ่งอำนวยความสะดวก หรือกดเลื่อนวันสู่นัดถัดไป",
				"target_zone": "zone_stadium",
				"urgency": "normal",
				"hub_tab": "board_finance",
			}

		_:
			# Player 24-hour Life + Football Career loop
			if bool(gs.power_outage) or bool(gs.water_outage):
				return {
					"text": "โดนตัดน้ำ-ไฟ! รีบจ่ายบิลค้างชำระ (%d บ.)" % int(gs.unpaid_bills),
					"target_zone": "zone_home",
					"urgency": "danger",
					"hub_tab": "player_life",
				}
			if int(gs.energy) < 24:
				return {
					"text": "พลังงานใกล้หมด! กลับที่พักเข้านอนก่อนวูบ",
					"target_zone": "zone_home",
					"urgency": "warn",
					"hub_tab": "player_home",
				}
			if int(gs.hunger) < 25:
				return {
					"text": "หิวมาก! ไปกินข้าวที่ร้านค้าหรือทำอาหารที่ห้อง",
					"target_zone": "zone_shop",
					"urgency": "warn",
					"hub_tab": "player_life",
				}
			if int(gs.hygiene) < 25:
				return {
					"text": "ตัวเปื้อนเหงื่อ! กลับที่พักอาบน้ำก่อนไปคุยกับใคร",
					"target_zone": "zone_home",
					"urgency": "warn",
					"hub_tab": "player_home",
				}
			if int(gs.day_in_week) == 4 and not bool(gs.match_played_this_week):
				return {
					"text": "วันแข่งขันสัปดาห์ที่ %d! เดินไปประตูสนามเพื่อลงแข่ง" % int(gs.week),
					"target_zone": "zone_stadium",
					"urgency": "good",
					"hub_tab": "player_home",
				}
			if int(gs.days_since_family) >= 3:
				return {
					"text": "ไม่ได้คุยกับครอบครัวมา %d วันแล้ว แวะไปหาแม่ใกล้บ้าน" % int(gs.days_since_family),
					"target_zone": "npc_family",
					"urgency": "warn",
					"hub_tab": "player_life",
				}
			if int(gs.unpaid_bills) > 0 and int(gs.personal_cash) < int(gs.unpaid_bills):
				return {
					"text": "เงินไม่พอจ่ายบิล (%d บ.) ไปทำงานเสริมหาเงินเพิ่ม!" % int(gs.unpaid_bills),
					"target_zone": "zone_job",
					"urgency": "warn",
					"hub_tab": "player_life",
				}
			return {
				"text": "ฝึกซ้อมทักษะที่สนามซ้อม หรือคุยกับโค้ช/เพื่อนร่วมทีม",
				"target_zone": "zone_train",
				"urgency": "normal",
				"hub_tab": "player_career",
			}


static func get_building_role_meta(zone_id: String, role: String, city: Dictionary, housing_name: String) -> Dictionary:
	## Keeps each building's title & purpose strictly tailored to the active Role!
	var city_name: String = str(city.get("name", "เมือง"))
	match zone_id:
		"zone_home":
			if role == "coach":
				return {"name": "สำนักงานโค้ช (%s)" % city_name, "hint": "วางแผนสัปดาห์ / เลื่อนวัน / ตรวจรายงานทีม"}
			elif role == "board":
				return {"name": "ห้องทำงานบอร์ดบริหาร", "hint": "อนุมัติคำขอ / บริหารงบ / เลื่อนปฏิทินสโมสร"}
			return {"name": "ที่พักส่วนตัว (%s)" % housing_name, "hint": "นอน / อาบน้ำ / ทำอาหาร / จ่ายบิล"}
		"zone_shop":
			if role == "coach":
				return {"name": "ศูนย์อุปกรณ์ทีม & ของฝาก", "hint": "เลือกของฝากสร้างขวัญกำลังใจห้องแต่งตัว"}
			elif role == "board":
				return {"name": "ร้านสโมสรพาณิชย์ & ของรับรอง", "hint": "ของรับรองผู้บริหาร / ตรวจยอดขายสินค้าสโมสร"}
			return {"name": "ร้านค้าเมือง & ของฝาก", "hint": "ซื้ออาหาร อุปกรณ์ และของขวัญ 12 ชนิด"}
		"zone_job":
			if role == "board":
				return {"name": "สมาคมธุรกิจเมือง%s" % city_name, "hint": "เจรจาดีลสปอนเซอร์ / พันธมิตรสโมสร"}
			elif role == "coach":
				return {"name": "ศูนย์แมวมองเมือง%s" % city_name, "hint": "ส่งแมวมอง 6 ดิวิชั่น / เสนอซื้อตัวให้บอร์ด"}
			return {"name": "งานเสริม: %s" % str(city.get("side_job_name", "งานพาร์ทไทม์")), "hint": "ทำงานรับเงินสด +%d บาท" % int(city.get("side_job_pay", 250))}
		"zone_train":
			if role == "coach":
				return {"name": "สนามซ้อมทีม (โหมดโค้ช)", "hint": "คุมซ้อมแท็กติก ประชุมทีม & ความฟิตทั้งทีม"}
			elif role == "board":
				return {"name": "ศูนย์ฝึก & อะคาเดมี (ตรวจงาน)", "hint": "ตรวจสนามฝึก / อัปเกรดศูนย์ฝึกและอะคาเดมี"}
			return {"name": "สนามซ้อมสโมสร (ฝึกส่วนตัว)", "hint": "ฝึกสปีด ยิง จ่าย อึด & เอาใจโค้ช"}
		_:
			if role == "coach":
				return {"name": "สนามแข่ง (คุมทีมข้างสนาม)", "hint": "ลงคุมแท็กติก 2.5D วันแข่งขัน"}
			elif role == "board":
				return {"name": "สนามแข่ง & ห้องผู้บริหาร VIP", "hint": "ชมแมตช์ VIP / จำลองผลด่วน / ประเมินโค้ช"}
			return {"name": "สนามแข่งขัน (Match Day)", "hint": "ลงเตะฟุตบอล HD-2D 2.5D"}
