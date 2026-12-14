class_name CharacterGenerator
extends RefCounted
## Generates unique NPCs/players/coaches/directors with distinct personalities,
## backstories, gift preferences, and stats. Strictly no romance/girlfriend roles.

const FIRST_NAMES: Array[String] = [
	"ต้นกล้า", "ภีม", "กันต์", "เจตน์", "นที", "ภาคิน", "ติณณ์", "นนท์", "คิน", "ปั้น",
	"ศิลา", "วายุ", "เตชินท์", "ภูมิ", "อาร์ม", "บอส", "ก้อง", "มาร์ค", "เรย์", "วิน",
	"ธันวา", "สิงห์", "ปอนด์", "ไทเกอร์", "เอก", "โจ", "ตั้ม", "อั๋น", "แบงค์", "พีท",
]

const LAST_NAMES: Array[String] = [
	"สุริยะ", "วารีรัตน์", "กล้าหาญ", "พิทักษ์", "ศิริชัย", "ทองคำ", "เมฆา", "อรุณรุ่ง",
	"เหล็กกล้า", "มรกต", "จันทรา", "สายลม", "อัศวิน", "พยัคฆ์", "ศรีเมือง", "ธนากูล",
	"รุ่งโรจน์", "นาวา", "ภูผา", "แสงทอง",
]

const GIFT_TAGS: Array[String] = ["coffee", "tactics", "food", "family", "gear", "luxury", "music", "home"]

const POSITIONS: Array[String] = ["GK", "DF", "DF", "MF", "MF", "FW", "FW"]

const BACKSTORY_TEMPLATES: Array[String] = [
	"โตมากับสนามดินใน%s ฝันอยากพาทีมขึ้นดิวิชั่น 1 ให้ได้ก่อนแขวนสตั๊ด",
	"เคยเกือบเลิกเล่นเพราะอาการบาดเจ็บ แต่กลับมาสู้ต่อเพื่อครอบครัว",
	"ย้ายมาจากทีมคู่ปรับเก่า ทำให้เกลียดความพ่ายแพ้ยิ่งกว่าอะไรทั้งหมด",
	"ทำงานเสริมส่งตัวเองซ้อมบอลตั้งแต่เด็ก จึงให้คุณค่ากับความมีวินัยมาก",
	"เป็นที่รักของคนใน%s เพราะมักซื้อของไปช่วยชุมชนหลังวันแข่ง",
	"ตั้งเป้าเก็บเงินซื้อบ้านดี ๆ ให้พ่อแม่ เลยจริงจังเรื่องสัญญาและค่าเหนื่อย",
	"เป็นสายวิเคราะห์เกม ชอบอ่านตำราแท็กติกตอนดึกมากกว่าออกเที่ยว",
	"เคยเป็นดาวรุ่งพุ่งแรงแต่โดนดองสำรอง จึงไม่ไว้ใจใครง่าย ๆ",
]


static func generate_club_cast(club: Dictionary, seed_offset: int, player_role: String) -> Array[Dictionary]:
	## Creates the key living cast for the player's current club & town:
	## Family member, Coach (unless player is Coach), Board Director (unless player is Board),
	## Shopkeeper, and 7 squad players (Captain, Best Friend, Rival in Position, Goalkeeper, etc.).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(club["id"]) + "_" + str(seed_offset))
	var city: Dictionary = WorldData.get_city_by_id(club["city_id"])
	var cast: Array[Dictionary] = []

	# 1. Family Member (Always present in every role — anchor of personal life!)
	cast.append(_make_npc(rng, "npc_family", "แม่สายฝน (ครอบครัว)", "FAMILY", city["name"], 48, 0,
		["รักครอบครัว", "อารมณ์ดี"], ["family", "food", "home"], ["luxury"],
		"คอยเป็นกำลังใจและดูแลเรื่องบ้านมาตลอด แค่ลูกกลับมากินข้าวหรือโทรหาก็ดีใจแล้ว",
		65, 75, 70, "family"))

	# 2. Club Coach (unless player IS Coach, then create Assistant Coach)
	var coach_role: String = "ASSISTANT" if player_role == "coach" else "COACH"
	var coach_title: String = "ผู้ช่วยโค้ชสมชาย" if player_role == "coach" else "โค้ชวิทยา (หัวหน้าโค้ช)"
	cast.append(_make_npc(rng, "npc_coach", coach_title, coach_role, city["name"], 46, 0,
		["เจ้าระเบียบ", "มุ่งมั่น"], ["tactics", "coffee"], ["luxury", "music"],
		"อดีตกองหลังจอมแกร่ง เน้นวินัยการซ้อม ใครมาสายหรือขี้เกียจโดนจับนั่งสำรองทันที",
		25, 15, 30, "coach"))

	# 3. Board Director (unless player IS Board, then create Finance Advisor / Chairman)
	var board_role: String = "CHAIRMAN" if player_role == "board" else "BOARD"
	var board_title: String = "ประธานธนกร (ผู้ถือหุ้นใหญ่)" if player_role == "board" else "ผอ.ธนกร (บอร์ดบริหาร)"
	cast.append(_make_npc(rng, "npc_board", board_title, board_role, city["name"], 52, 0,
		["หน้าเงิน", "เจ้าระเบียบ"], ["luxury", "coffee", "tactics"], ["food"],
		"คุมตัวเลขงบสโมสรอย่างเข้มงวด มองฟุตบอลเป็นทั้งความฝันและธุรกิจ ถ้าไม่คุ้มทุนพร้อมขายทันที",
		15, 10, 20, "board"))

	# 4. Town Shopkeeper
	cast.append(_make_npc(rng, "npc_shop", "ลุงหมาย (เจ้าของร้านเมือง)", "SHOPKEEPER", city["name"], 54, 0,
		["อารมณ์ดี", "ภักดี"], ["food", "music", "home"], ["tactics"],
		"เปิดร้านขายของชำและอุปกรณ์กีฬาใน%sมานาน 20 ปี รู้เรื่องข่าวลือในลีกทุกซอกทุกมุม" % city["name"],
		30, 35, 30, "shop"))

	# 5. Squad Teammates (7 unique players with distinct roles & personalities)
	var squad_specs: Array[Dictionary] = [
		{"id": "tm_captain", "label": "กัปตันทีม", "pos": "DF", "age": 29, "traits": ["ภักดี", "มุ่งมั่น"], "likes": ["gear", "coffee"], "dislikes": ["luxury"], "trust": 25, "respect": 25, "sprite": "teammate_a"},
		{"id": "tm_friend", "label": "เพื่อนร่วมทีมสายชิล", "pos": "MF", "age": 21, "traits": ["อารมณ์ดี", "รักครอบครัว"], "likes": ["food", "music"], "dislikes": ["tactics"], "trust": 40, "respect": 30, "sprite": "teammate_b"},
		{"id": "tm_rival", "label": "คู่แข่งแย่งตำแหน่ง", "pos": "FW", "age": 23, "traits": ["ขี้อิจฉา", "เห็นแก่ตัว"], "likes": ["luxury", "gear"], "dislikes": ["food", "family"], "trust": -10, "respect": 5, "sprite": "rival"},
		{"id": "tm_gk", "label": "ผู้รักษาประตูมือหนึ่ง", "pos": "GK", "age": 27, "traits": ["รักสันโดษ", "เจ้าระเบียบ"], "likes": ["home", "coffee"], "dislikes": ["music"], "trust": 20, "respect": 20, "sprite": "gk"},
		{"id": "tm_mid", "label": "จอมทัพแดนกลาง", "pos": "MF", "age": 25, "traits": ["มุ่งมั่น", "ใจร้อน"], "likes": ["tactics", "gear"], "dislikes": ["home"], "trust": 15, "respect": 18, "sprite": "teammate_a"},
		{"id": "tm_def", "label": "เซ็นเตอร์จอมเก๋า", "pos": "DF", "age": 34, "traits": ["ภักดี", "รักครอบครัว"], "likes": ["family", "home"], "dislikes": ["luxury"], "trust": 22, "respect": 28, "sprite": "teammate_b"},
		{"id": "tm_sub", "label": "ดาวรุ่งตัวสำรอง", "pos": "FW", "age": 18, "traits": ["อารมณ์ดี", "หน้าเงิน"], "likes": ["gear", "luxury"], "dislikes": ["tactics"], "trust": 18, "respect": 15, "sprite": "teammate_b"},
	]

	var base_ovr: int = int(club["strength"])
	for idx in range(squad_specs.size()):
		var spec: Dictionary = squad_specs[idx]
		var full_name: String = _pick_name(rng)
		var ovr: int = clampi(base_ovr + rng.randi_range(-6, 6), 36, 92)
		var bs: String = BACKSTORY_TEMPLATES[(idx + int(club["division"])) % BACKSTORY_TEMPLATES.size()]
		if bs.contains("%s"):
			bs = bs % city["name"]
		var npc: Dictionary = _make_npc(
			rng,
			spec["id"],
			"%s (%s)" % [full_name, spec["label"]],
			"TEAMMATE",
			city["name"],
			int(spec["age"]),
			ovr,
			spec["traits"],
			spec["likes"],
			spec["dislikes"],
			bs,
			int(spec["trust"]),
			15,
			int(spec["respect"]),
			spec["sprite"]
		)
		npc["position"] = spec["pos"]
		npc["is_starter"] = idx < 5
		npc["wage"] = maxi(200, int(club["player_weekly_wage"]) + (ovr - base_ovr) * 35)
		npc["value"] = maxi(1500, ovr * ovr * 3)
		npc["contract_years"] = rng.randi_range(1, 3)
		npc["goals_season"] = 0
		npc["assists_season"] = 0
		npc["instruction"] = "balanced" # Used in PC Extended Mode
		npc["want_leave"] = false
		npc["retired"] = false
		cast.append(npc)

	return cast


static func generate_scout_pool(clubs: Array[Dictionary], seed_val: int, count: int = 36) -> Array[Dictionary]:
	## Generates scoutable players across all 6 divisions and 10 cities (with Fog of War).
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pool: Array[Dictionary] = []
	for i in range(count):
		var club: Dictionary = clubs[rng.randi_range(0, clubs.size() - 1)]
		var city: Dictionary = WorldData.get_city_by_id(club["city_id"])
		var ovr: int = clampi(int(club["strength"]) + rng.randi_range(-7, 8), 38, 93)
		var t1: String = WorldData.TRAITS[rng.randi_range(0, WorldData.TRAITS.size() - 1)]
		var t2: String = WorldData.TRAITS[(rng.randi_range(1, WorldData.TRAITS.size() - 1) + i) % WorldData.TRAITS.size()]
		if t2 == t1:
			t2 = WorldData.TRAITS[(WorldData.TRAITS.find(t1) + 1) % WorldData.TRAITS.size()]
		var like1: String = GIFT_TAGS[rng.randi_range(0, GIFT_TAGS.size() - 1)]
		var dislike1: String = GIFT_TAGS[(GIFT_TAGS.find(like1) + 3) % GIFT_TAGS.size()]
		var pos: String = POSITIONS[i % POSITIONS.size()]
		var age: int = rng.randi_range(17, 34)
		var bs: String = BACKSTORY_TEMPLATES[i % BACKSTORY_TEMPLATES.size()]
		if bs.contains("%s"):
			bs = bs % city["name"]
		pool.append({
			"id": "scout_%03d" % i,
			"name": _pick_name(rng),
			"role": "TEAMMATE",
			"club_id": club["id"],
			"club_name": club["name"],
			"division": club["division"],
			"city_id": city["id"],
			"city_name": city["name"],
			"position": pos,
			"age": age,
			"overall": ovr,
			"pace": clampi(ovr + rng.randi_range(-8, 8), 35, 95),
			"shooting": clampi(ovr + rng.randi_range(-8, 8), 35, 95),
			"passing": clampi(ovr + rng.randi_range(-8, 8), 35, 95),
			"stamina": clampi(ovr + rng.randi_range(-8, 8), 35, 95),
			"defending": clampi(ovr + rng.randi_range(-8, 8), 35, 95),
			"traits": [t1, t2],
			"likes": [like1],
			"dislikes": [dislike1],
			"backstory": bs,
			"value": maxi(1800, ovr * ovr * 3 + (30 - age) * 180),
			"wage": maxi(240, int(club["player_weekly_wage"]) + rng.randi_range(-60, 200)),
			"scouted": false, # Fog of War until scouted!
			"est_min": maxi(35, ovr - rng.randi_range(4, 9)),
			"est_max": mini(95, ovr + rng.randi_range(4, 9)),
		})
	return pool


static func _make_npc(
	rng: RandomNumberGenerator,
	id: String,
	npc_name: String,
	role: String,
	city_name: String,
	age: int,
	ovr: int,
	traits: Array,
	likes: Array,
	dislikes: Array,
	backstory: String,
	trust: int,
	closeness: int,
	respect: int,
	sprite_key: String
) -> Dictionary:
	var base_stat: int = ovr if ovr > 0 else 50
	return {
		"id": id,
		"name": npc_name,
		"role": role,
		"city_name": city_name,
		"age": age,
		"overall": base_stat,
		"pace": clampi(base_stat + rng.randi_range(-6, 6), 35, 95),
		"shooting": clampi(base_stat + rng.randi_range(-6, 6), 35, 95),
		"passing": clampi(base_stat + rng.randi_range(-6, 6), 35, 95),
		"stamina": clampi(base_stat + rng.randi_range(-6, 6), 35, 95),
		"defending": clampi(base_stat + rng.randi_range(-6, 6), 35, 95),
		"traits": traits.duplicate(),
		"likes": likes.duplicate(),
		"dislikes": dislikes.duplicate(),
		"backstory": backstory,
		"trust": trust,
		"closeness": closeness,
		"respect": respect,
		"morale": 65,
		"angry_days": 0,
		"talked_today": false,
		"gifted_today": false,
		"sprite_key": sprite_key,
	}


static func _pick_name(rng: RandomNumberGenerator) -> String:
	return "%s %s" % [
		FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)],
		LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)],
	]
