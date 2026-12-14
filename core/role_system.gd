class_name RoleSystem
extends RefCounted
## Single source of truth defining strict boundaries, visual identity (semantic colors),
## allowed modules, next-step UX guidance, and inter-role connections for all 3 Roles:
## - "player" (นักเตะอาชีพ)
## - "coach"  (โค้ชผู้จัดการทีม)
## - "board"  (บอร์ดบริหารสโมสร)


static func get_role_profile(role: String) -> Dictionary:
	match role:
		"coach":
			return {
				"id": "coach",
				"title": "โค้ชผู้จัดการทีม",
				"badge": "COACH",
				"accent": Color(0.20, 0.62, 0.96),
				"accent_soft": Color(0.10, 0.24, 0.42, 0.94),
				"summary": "คุมแท็กติก จัดตัวจริง ส่งแมวมอง เสนอซื้อขายให้บอร์ดอนุมัติ และคุมใจห้องแต่งตัว",
				"owns": [
					"วางแผนการเล่น Formation / สไตล์บุก-รับ / เพรสซิ่ง",
					"คุมซ้อมทีม & คุมสั่งการข้างสนามแบบ 2.5D สด",
					"ส่งแมวมองส่องนักเตะ 6 ดิวิชั่น + เสนอซื้อขายให้บอร์ดอนุมัติ",
					"ใช้ชีวิตนอกสนาม (บ้าน/บิลส่วนตัว/ครอบครัว/ของฝาก)",
				],
				"links": "เชื่อมกับบอร์ด (ต้องขออนุมัติงบ/เสี่ยงโดนปลด) และเชื่อมกับลูกทีม (แตกคอ → ขอย้ายไปคู่แข่ง/เลิกเล่น)",
				"apps": [
					{"id": "tactics", "label": "แท็กติก & จัดทีม", "icon": "📋", "desc": "Formation, สไตล์, จัดตัวจริง-สำรอง"},
					{"id": "scouting", "label": "แมวมอง & ยื่นซื้อ", "icon": "🔎", "desc": "ส่อง 6 ดิวิชั่น & เสนอบอร์ดซื้อตัว"},
					{"id": "social", "label": "ห้องแต่งตัว & ครอบครัว", "icon": "💬", "desc": "ความสัมพันธ์ลูกทีม, บอร์ด, ครอบครัว"},
					{"id": "league", "label": "ตารางลีก 6 ดิวิชั่น", "icon": "🏆", "desc": "120 สโมสร, เลื่อนชั้น/ตกชั้น"},
					{"id": "life", "label": "ชีวิต & บิล / 10 เมือง", "icon": "🏠", "desc": "บิลส่วนตัว, ที่พัก, ข้อมูล 10 เมือง"},
					{"id": "settings", "label": "ข่าว & ตั้งค่า", "icon": "⚙️", "desc": "ข่าวลีก, กราฟิก, สลับ Mobile/PC"},
				],
			}
		"board":
			return {
				"id": "board",
				"title": "บอร์ดบริหารสโมสร",
				"badge": "BOARD",
				"accent": Color(0.92, 0.56, 0.16),
				"accent_soft": Color(0.32, 0.18, 0.08, 0.94),
				"summary": "บริหารเงินสโมสร อนุมัติซื้อขาย ต่อรองสัญญา จ้าง-ปลดโค้ช อัปเกรดสนาม ทุกการเลือกมีผลใหญ่",
				"owns": [
					"บริหารงบสโมสร รายรับ-รายจ่าย หนี้ สปอนเซอร์ และอัปเกรดสนาม",
					"ต่อรองสัญญา (ให้อยู่ต่อ/ขายออก) และจ้าง-ปลดหัวหน้าโค้ช",
					"ตัดสินใจเรื่องใหญ่รายสัปดาห์ (ทำหรือไม่ทำมีผลตามมาเสมอ)",
					"ใช้ชีวิตนอกสนาม (กระเป๋าส่วนตัวแยกจากงบสโมสร/บิล/ครอบครัว)",
				],
				"links": "เชื่อมกับโค้ช (ตัดงบ/กดดัน → โค้ชลาออก) และเชื่อมกับนักเตะ (ไม่ขึ้นค่าเหนื่อย → ย้ายฟรีไปคู่แข่ง)",
				"apps": [
					{"id": "finance", "label": "การเงิน & สนาม", "icon": "💰", "desc": "งบสโมสร, หนี้, อัปเกรดสนาม, Cashflow"},
					{"id": "contracts", "label": "สัญญา & คุมโค้ช", "icon": "📝", "desc": "ต่อสัญญา/ขายนักเตะ, จ้าง-ปลดโค้ช"},
					{"id": "social", "label": "ผู้คน & ครอบครัว", "icon": "💬", "desc": "โค้ช, ดาวเด่น, ประธาน, ครอบครัว"},
					{"id": "league", "label": "ตารางลีก 6 ดิวิชั่น", "icon": "🏆", "desc": "120 สโมสร, เป้าหมายเลื่อนชั้น"},
					{"id": "life", "label": "ชีวิตส่วนตัว & 10 เมือง", "icon": "🏠", "desc": "บิลส่วนตัว, ที่พัก, ข้อมูล 10 เมือง"},
					{"id": "settings", "label": "ข่าว & ตั้งค่า", "icon": "⚙️", "desc": "ข่าวสโมสร, กราฟิก, สลับ Mobile/PC"},
				],
			}
		_:
			return {
				"id": "player",
				"title": "นักเตะอาชีพ",
				"badge": "PLAYER",
				"accent": Color(0.18, 0.78, 0.46),
				"accent_soft": Color(0.08, 0.28, 0.18, 0.94),
				"summary": "เล่นชีวิตนักเตะตั้งแต่ตื่นนอน ซ้อมบอล ลงเตะ 2.5D รักษาใจโค้ช/เพื่อน/ครอบครัว จนถึงวันอำลา",
				"owns": [
					"ลงสนามเตะ 2.5D เอง & ฝึกซ้อมพัฒนาทักษะส่วนตัว",
					"บริหารชีวิต 24 ชม. (กิน/นอน/อาบน้ำ/งานเสริม/จ่ายบิล)",
					"จัดการสัญญาตัวเอง & พิจารณาข้อเสนอย้ายข้ามเมืองจากทีมอื่น",
					"สร้างความสัมพันธ์กับครอบครัว โค้ช เพื่อนร่วมทีม และบอร์ด",
				],
				"links": "เชื่อมกับโค้ช (เคารพต่ำ → นั่งสำรอง) เพื่อนร่วมทีม (ไม่ไว้ใจ → เมินไม่ส่งบอล) และบอร์ด (แตกคอ → ขายทิ้ง)",
				"apps": [
					{"id": "career", "label": "อาชีพ & ย้ายทีม", "icon": "⚽", "desc": "ค่าพลัง, สัญญาตัวเอง, ข้อเสนอจากทีมอื่น"},
					{"id": "social", "label": "ความสัมพันธ์ & ของฝาก", "icon": "💬", "desc": "ครอบครัว, โค้ช, เพื่อน (เช็ก%ส่งบอล)"},
					{"id": "life", "label": "บิล & ที่พัก / 10 เมือง", "icon": "🏠", "desc": "จ่ายค่าน้ำไฟค่าเช่า, อัปเกรดห้องพัก"},
					{"id": "league", "label": "ตารางลีก 6 ดิวิชั่น", "icon": "🏆", "desc": "120 สโมสร, อันดับทีมและโปรแกรมแข่ง"},
					{"id": "settings", "label": "ข่าว & ตั้งค่า", "icon": "⚙️", "desc": "ข่าวลีก, กราฟิก, อำลาสนาม, โหมด PC/APK"},
				],
			}


static func get_next_objective(gs: Node) -> Dictionary:
	## Persona-5-inspired UX Next-Step Cue: tells the player the clearest next action
	## AND gives a 3D Spatial Waypoint target zone in Town!
	if not gs.pending_dilemma.is_empty():
		return {"text": "ตัดสินใจเหตุการณ์สำคัญประจำสัปดาห์!", "target_zone": "", "urgency": "danger"}
	if gs.power_outage or gs.water_outage:
		return {"text": "โดนตัดน้ำ-ไฟ! รีบจ่ายบิลค้างชำระ (%d บ.)" % gs.unpaid_bills, "target_zone": "zone_home", "urgency": "danger"}
	if gs.energy < 24:
		return {"text": "พลังงานใกล้หมด! กลับที่พักเข้านอนก่อนวูบ", "target_zone": "zone_home", "urgency": "warn"}
	if gs.hunger < 25:
		return {"text": "หิวมาก! ไปกินข้าวที่ร้านค้าหรือทำอาหารที่ห้อง", "target_zone": "zone_shop", "urgency": "warn"}
	if gs.hygiene < 25:
		return {"text": "ตัวเปื้อนเหงื่อ! กลับที่พักอาบน้ำก่อนไปคุยกับใคร", "target_zone": "zone_home", "urgency": "warn"}
	if gs.day_in_week == 4 and not gs.match_played_this_week:
		return {"text": "วันแข่งขันสัปดาห์ที่ %d! เดินไปประตูสนามเพื่อลงแข่ง" % gs.week, "target_zone": "zone_stadium", "urgency": "good"}
	if gs.days_since_family >= 3:
		return {"text": "ไม่ได้คุยกับครอบครัวมา %d วันแล้ว แวะไปหาแม่ใกล้บ้าน" % gs.days_since_family, "target_zone": "npc_family", "urgency": "warn"}
	if gs.unpaid_bills > 0 and gs.personal_cash < gs.unpaid_bills:
		return {"text": "เงินไม่พอจ่ายบิล (%d บ.) ไปทำงานเสริมหาเงินเพิ่ม!" % gs.unpaid_bills, "target_zone": "zone_job", "urgency": "warn"}

	match gs.role:
		"coach":
			return {"text": "เตรียมทีมก่อนแข่ง: ซ้อมแท็กติก หรือเช็กแมวมองในมือถือ", "target_zone": "zone_train", "urgency": "normal"}
		"board":
			return {"text": "บริหารสโมสร: ตรวจงบ/สัญญา หรือเดินไปตรวจงานที่สนาม", "target_zone": "zone_stadium", "urgency": "normal"}
		_:
			return {"text": "ฝึกซ้อมทักษะที่สนามซ้อม หรือคุยกับโค้ช/เพื่อนร่วมทีม", "target_zone": "zone_train", "urgency": "normal"}


static func get_building_role_meta(zone_id: String, role: String, city: Dictionary, housing_name: String) -> Dictionary:
	## Keeps each building's title & purpose explicitly tailored to the active Role!
	match zone_id:
		"zone_home":
			return {"name": "ที่พักส่วนตัว (%s)" % housing_name, "hint": "นอน / อาบน้ำ / ทำอาหาร / จ่ายบิล"}
		"zone_shop":
			return {"name": "ร้านค้าเมือง & ของฝาก", "hint": "ซื้ออาหาร อุปกรณ์ และของขวัญ 12 ชนิด"}
		"zone_job":
			if role == "board":
				return {"name": "สมาคมธุรกิจเมือง%s" % city["name"], "hint": "หาดีลสปอนเซอร์ / รายได้เสริมส่วนตัว"}
			return {"name": "งานเสริม: %s" % city["side_job_name"], "hint": "ทำงานรับเงินสด +%d บาท" % int(city["side_job_pay"])}
		"zone_train":
			if role == "coach":
				return {"name": "สนามซ้อมทีม (โหมดโค้ช)", "hint": "คุมซ้อมแท็กติก & ความฟิตทั้งทีม"}
			elif role == "board":
				return {"name": "ศูนย์ฝึกสโมสร (ตรวจงาน)", "hint": "ตรวจสนามฝึก / อนุมัติงบพัฒนา"}
			return {"name": "สนามซ้อมสโมสร (ฝึกส่วนตัว)", "hint": "ฝึกสปีด ยิง จ่าย อึด & เอาใจโค้ช"}
		_:
			if role == "coach":
				return {"name": "สนามแข่ง (คุมทีมข้างสนาม)", "hint": "ลงคุมแท็กติก 2.5D วันแข่งขัน"}
			elif role == "board":
				return {"name": "สนามแข่ง & ห้องผู้บริหาร VIP", "hint": "ชมแมตช์ VIP / ตรวจผลงานโค้ช"}
			return {"name": "สนามแข่งขัน (Match Day)", "hint": "ลงเตะฟุตบอล HD-2D 2.5D"}
