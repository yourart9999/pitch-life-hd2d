class_name CharacterGenerator
extends RefCounted
## Generates unique NPCs/players/coaches/directors with distinct personalities,
## backstories, gift preferences, and stats. Social cast covers family, coach, board, shopkeeper, and squad teammates.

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

const COACH_CANDIDATE_NAMES: Array[String] = [
	"โค้ชกิตติศักดิ์", "โค้ชสุรชัย", "โค้ชมาร์ติน", "โค้ชเรืองฤทธิ์", "โค้ชไพศาล",
	"โค้ชวรวุฒิ", "โค้ชธวัชชัย", "โค้ชอภิรักษ์", "โค้ชปกรณ์", "โค้ชพิเชษฐ์",
	"โค้ชสมเกียรติ", "โค้ชณัฐพล",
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


static func compute_player_ovr(stats: Dictionary, position: String) -> int:
	var meta: Dictionary = WorldData.get_position_meta(position)
	var weights: Dictionary = meta.get("ovr_weights", {})
	var p_pace: float = float(stats.get("pace", 55))
	var p_shoot: float = float(stats.get("shooting", 55))
	var p_pass: float = float(stats.get("passing", 55))
	var p_stam: float = float(stats.get("stamina", stats.get("stamina_stat", 55)))
	var p_def: float = float(stats.get("defending", 55))
	var raw: float = (
		p_pace * float(weights.get("pace", 0.20))
		+ p_shoot * float(weights.get("shooting", 0.20))
		+ p_pass * float(weights.get("passing", 0.20))
		+ p_stam * float(weights.get("stamina", 0.20))
		+ p_def * float(weights.get("defending", 0.20))
	)
	return clampi(int(round(raw)), 35, 99)


static func build_position_stats(base_skill: int, position: String, rng: RandomNumberGenerator = null, jitter: int = 0) -> Dictionary:
	var meta: Dictionary = WorldData.get_position_meta(position)
	var offsets: Dictionary = meta.get("stat_offsets", {})
	var pos_id: String = str(meta.get("id", "FW"))
	var stats: Dictionary = {"position": pos_id}
	for stat_key: String in ["pace", "shooting", "passing", "stamina", "defending"]:
		var off: int = int(offsets.get(stat_key, 0))
		var rnd: int = rng.randi_range(-jitter, jitter) if (rng != null and jitter > 0) else 0
		stats[stat_key] = clampi(base_skill + off + rnd, 35, 95)
	stats["overall"] = compute_player_ovr(stats, pos_id)
	return stats


static func build_starting_player_stats(division: int, position: String) -> Dictionary:
	var div_clamped: int = clampi(division, 1, WorldData.DIVISION_COUNT)
	var base_skill: int = clampi(76 - (div_clamped - 1) * 5, 48, 82)
	return build_position_stats(base_skill, position, null, 0)


static func generate_club_cast(club: Dictionary, seed_offset: int, player_role: String) -> Array[Dictionary]:
	## Creates the key living cast for the current club & town:
	## Family member, Coach (or Assistant Coach in Coach mode), Board Director (or Chairman in Board mode),
	## Shopkeeper, and 7 squad players (Captain, Best Friend, Rival in Position, Goalkeeper, etc.).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(club["id"]) + "_" + str(seed_offset))
	var city: Dictionary = WorldData.get_city_by_id(club["city_id"])
	var cast: Array[Dictionary] = []

	# 1. Family Member
	cast.append(_make_npc(rng, "npc_family", "แม่สายฝน (ครอบครัว)", "FAMILY", city["name"], 48, 0,
		["รักครอบครัว", "อารมณ์ดี"], ["family", "food", "home"], ["luxury"],
		"คอยเป็นกำลังใจและดูแลเรื่องบ้านมาตลอด แค่ลูกกลับมากินข้าวหรือโทรหาก็ดีใจแล้ว",
		65, 75, 70, "family"))

	# 2. Club Coach (or Assistant Coach when user is Coach)
	var coach_role: String = "ASSISTANT" if player_role == "coach" else "COACH"
	var coach_title: String = "ผู้ช่วยโค้ชสมชาย" if player_role == "coach" else "โค้ชวิทยา (หัวหน้าโค้ช)"
	var coach_npc: Dictionary = _make_npc(rng, "npc_coach", coach_title, coach_role, city["name"], 46, int(club.get("coach_ovr", int(club["strength"]) + 2)),
		["เจ้าระเบียบ", "มุ่งมั่น"], ["tactics", "coffee"], ["luxury", "music"],
		"อดีตกองหลังจอมแกร่ง เน้นวินัยการซ้อม ใครมาสายหรือขี้เกียจโดนจับนั่งสำรองทันที",
		25, 15, 30, "coach")
	coach_npc["style"] = str(club.get("coach_style", "สมดุล & วินัยเกมรับ"))
	coach_npc["weekly_wage"] = int(club.get("coach_weekly_wage", 400))
	coach_npc["is_interim"] = false
	cast.append(coach_npc)

	# 3. Board Director (or Chairman when user is Board)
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
		var target_ovr: int = clampi(base_ovr + rng.randi_range(-6, 6), 36, 92)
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
			target_ovr,
			spec["traits"],
			spec["likes"],
			spec["dislikes"],
			bs,
			int(spec["trust"]),
			15,
			int(spec["respect"]),
			spec["sprite"]
		)
		var pos_str: String = str(spec["pos"])
		var pos_stats: Dictionary = build_position_stats(target_ovr, pos_str, rng, 3)
		npc["position"] = pos_str
		npc["pace"] = int(pos_stats["pace"])
		npc["shooting"] = int(pos_stats["shooting"])
		npc["passing"] = int(pos_stats["passing"])
		npc["stamina"] = int(pos_stats["stamina"])
		npc["defending"] = int(pos_stats["defending"])
		npc["overall"] = clampi(compute_player_ovr(npc, pos_str), 36, 92)
		npc["is_starter"] = idx < 5
		npc["wage"] = maxi(200, int(club["player_weekly_wage"]) + (int(npc["overall"]) - base_ovr) * 35)
		npc["value"] = maxi(1500, int(npc["overall"]) * int(npc["overall"]) * 3)
		npc["contract_years"] = rng.randi_range(1, 3)
		npc["goals_season"] = 0
		npc["assists_season"] = 0
		npc["instruction"] = "balanced"
		npc["want_leave"] = false
		npc["want_leave_weeks"] = 0
		npc["retired"] = false
		cast.append(npc)

	return cast


static func sync_cast_for_role_transition(cast: Array[Dictionary], new_role: String, club: Dictionary = {}) -> void:
	## Synchronizes npc_coach and npc_board roles & titles cleanly when transitioning roles
	## (e.g., Player retiring into Coach or Board mode) while preserving squad bonds.
	var city_id: String = str(club.get("city_id", "tawan_port"))
	var city: Dictionary = WorldData.get_city_by_id(city_id)
	var has_coach: bool = false
	var has_board: bool = false

	for npc: Dictionary in cast:
		var nid: String = str(npc.get("id", ""))
		if nid == "npc_coach":
			has_coach = true
			if new_role == "coach":
				npc["role"] = "ASSISTANT"
				npc["name"] = "ผู้ช่วยโค้ชสมชาย (มือขวา)"
				npc["trust"] = maxi(int(npc.get("trust", 0)), 30)
				npc["respect"] = maxi(int(npc.get("respect", 0)), 30)
				npc["angry_days"] = 0
				npc["is_interim"] = false
			else:
				npc["role"] = "COACH"
				if str(npc.get("name", "")).begins_with("ผู้ช่วย"):
					npc["name"] = "โค้ชวิทยา (หัวหน้าโค้ช)"
		elif nid == "npc_board":
			has_board = true
			if new_role == "board":
				npc["role"] = "CHAIRMAN"
				npc["name"] = "ประธานธนกร (ผู้ถือหุ้นใหญ่)"
				npc["trust"] = maxi(int(npc.get("trust", 0)), 25)
				npc["respect"] = maxi(int(npc.get("respect", 0)), 25)
				npc["angry_days"] = 0
			else:
				npc["role"] = "BOARD"
				npc["name"] = "ผอ.ธนกร (บอร์ดบริหาร)"

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("sync_" + city_id + "_" + new_role)
	if not has_coach:
		var c_role: String = "ASSISTANT" if new_role == "coach" else "COACH"
		var c_name: String = "ผู้ช่วยโค้ชสมชาย (มือขวา)" if new_role == "coach" else "โค้ชวิทยา (หัวหน้าโค้ช)"
		var c_npc: Dictionary = _make_npc(rng, "npc_coach", c_name, c_role, city["name"], 46, int(club.get("coach_ovr", 62)),
			["เจ้าระเบียบ", "มุ่งมั่น"], ["tactics", "coffee"], ["luxury", "music"],
			"อดีตกองหลังจอมแกร่ง เน้นวินัยการซ้อมและระบบทีมเวิร์ก",
			30, 20, 30, "coach")
		c_npc["style"] = str(club.get("coach_style", "สมดุล & วินัยเกมรับ"))
		c_npc["weekly_wage"] = int(club.get("coach_weekly_wage", 400))
		c_npc["is_interim"] = false
		cast.append(c_npc)

	if not has_board:
		var b_role: String = "CHAIRMAN" if new_role == "board" else "BOARD"
		var b_name: String = "ประธานธนกร (ผู้ถือหุ้นใหญ่)" if new_role == "board" else "ผอ.ธนกร (บอร์ดบริหาร)"
		cast.append(_make_npc(rng, "npc_board", b_name, b_role, city["name"], 52, 0,
			["หน้าเงิน", "เจ้าระเบียบ"], ["luxury", "coffee", "tactics"], ["food"],
			"คุมตัวเลขงบสโมสรอย่างเข้มงวด มองฟุตบอลเป็นทั้งความฝันและธุรกิจ",
			25, 15, 25, "board"))


static func generate_coach_candidates(division: int, club_cash: int, rng_seed: int) -> Array[Dictionary]:
	## Generates 3 distinct Head Coach candidates (Budget/Youth, Balanced, High-Profile/Attacking).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("coach_cand_%d_%d" % [division, rng_seed])
	var div_idx: int = clampi(division, 1, WorldData.DIVISION_COUNT) - 1
	var base_ovr: int = clampi(82 - div_idx * 6, 46, 86)
	var div_scale: float = 1.0 / pow(1.85, float(div_idx))

	var archetypes: Array[Dictionary] = [
		{
			"tier": "budget",
			"style": "ปั้นดาวรุ่ง & ต่อบอลสั้น",
			"formation_pref": 1,
			"ovr_min": -3,
			"ovr_max": 1,
			"fee_base": 2400.0,
			"fee_min": 600,
			"wage_mult": 0.85,
			"strength_boost": 1,
			"traits": ["มุ่งมั่น", "อารมณ์ดี"],
			"bio": "โค้ชรุ่นใหม่สายอะคาเดมี คุ้มค่างบประมาณ ชอบให้โอกาสดาวรุ่งและต่อบอลสั้น",
		},
		{
			"tier": "balanced",
			"style": "สมดุล & วินัยเกมรับ",
			"formation_pref": 0 if (rng.randi() % 2 == 0) else 3,
			"ovr_min": 0,
			"ovr_max": 4,
			"fee_base": 4800.0,
			"fee_min": 1100,
			"wage_mult": 1.10,
			"strength_boost": 2,
			"traits": ["เจ้าระเบียบ", "ภักดี"],
			"bio": "กุนซือประสบการณ์สูง เน้นสมดุลรุก-รับ เก็บแต้มสม่ำเสมอและคุมห้องแต่งตัวอยู่หมัด",
		},
		{
			"tier": "attacking",
			"style": "บุกเพรสซิ่งสูง",
			"formation_pref": 2,
			"ovr_min": 4,
			"ovr_max": 8,
			"fee_base": 8500.0,
			"fee_min": 1800,
			"wage_mult": 1.45,
			"strength_boost": 3,
			"traits": ["มุ่งมั่น", "ใจร้อน"],
			"bio": "โค้ชระดับแถวหน้าสายเกมรุกเร้าใจ ยกระดับทีมและปลุกศรัทธาแฟนบอลได้ทันที",
		},
	]

	var used_names: Dictionary = {}
	var candidates: Array[Dictionary] = []
	for idx in range(archetypes.size()):
		var arch: Dictionary = archetypes[idx]
		var picked_name: String = ""
		for _try in range(20):
			var c_name: String = COACH_CANDIDATE_NAMES[rng.randi_range(0, COACH_CANDIDATE_NAMES.size() - 1)]
			var last_n: String = LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)]
			var full: String = "%s %s" % [c_name, last_n]
			if not used_names.has(full):
				picked_name = full
				used_names[full] = true
				break
		if picked_name == "":
			picked_name = "%s #%d" % [COACH_CANDIDATE_NAMES[idx % COACH_CANDIDATE_NAMES.size()], idx + 1]

		var ovr: int = clampi(base_ovr + rng.randi_range(int(arch["ovr_min"]), int(arch["ovr_max"])), 42, 94)
		var fee: int = maxi(int(arch["fee_min"]), int(round(float(arch["fee_base"]) * div_scale)))
		if idx == 0 and club_cash > 0:
			fee = maxi(400, mini(fee, int(float(club_cash) * 0.55)))
		var weekly_wage: int = maxi(260, int(round(3600.0 * div_scale * float(arch["wage_mult"]))))
		var f_pref: int = clampi(int(arch["formation_pref"]), 0, TacticsEngine.FORMATIONS.size() - 1)
		candidates.append({
			"id": "coach_cand_%s_%d" % [str(arch["tier"]), idx + 1],
			"name": picked_name,
			"style": str(arch["style"]),
			"formation_pref": f_pref,
			"formation_name": TacticsEngine.FORMATIONS[f_pref],
			"ovr": ovr,
			"weekly_wage": weekly_wage,
			"hire_fee": fee,
			"bio": str(arch["bio"]),
			"age": rng.randi_range(34, 58),
			"traits": (arch["traits"] as Array).duplicate(),
			"strength_boost": int(arch["strength_boost"]),
		})

	return candidates


static func generate_youth_player(
	division: int,
	youth_level: int,
	existing_ids: Array,
	rng_seed: int,
	preferred_position: String = ""
) -> Dictionary:
	## Generates a collision-free youth academy graduate scaling cleanly with youth_level (1..5).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("youth_%d_%d_%d" % [division, youth_level, rng_seed])

	var id_set: Dictionary = {}
	for eid in existing_ids:
		id_set[str(eid)] = true
	var youth_idx: int = 1
	var new_id: String = "tm_youth_001"
	while true:
		new_id = "tm_youth_%03d" % youth_idx
		if not id_set.has(new_id):
			break
		youth_idx += 1

	var valid_pos: Array[String] = ["GK", "DF", "MF", "FW"]
	var pos: String = preferred_position.strip_edges().to_upper()
	if not valid_pos.has(pos):
		pos = ["DF", "MF", "FW", "GK"][rng.randi_range(0, 3)]

	var div_clamped: int = clampi(division, 1, WorldData.DIVISION_COUNT)
	var div_base: int = clampi(76 - (div_clamped - 1) * 6, 40, 82)
	var y_lv: int = clampi(youth_level, 1, 5)
	var youth_bonus: int = (y_lv - 1) * 3
	var target_base: int = clampi(div_base - 4 + youth_bonus + rng.randi_range(-2, 3), 38, 88)

	var pos_stats: Dictionary = build_position_stats(target_base, pos, rng, 2)
	var ovr: int = clampi(compute_player_ovr(pos_stats, pos), 36, 92)
	var t1: String = WorldData.TRAITS[rng.randi_range(0, WorldData.TRAITS.size() - 1)]
	var t2: String = "มุ่งมั่น" if t1 != "มุ่งมั่น" else "อารมณ์ดี"
	var like1: String = GIFT_TAGS[rng.randi_range(0, GIFT_TAGS.size() - 1)]
	var dislike1: String = GIFT_TAGS[(GIFT_TAGS.find(like1) + 3) % GIFT_TAGS.size()]
	var full_name: String = _pick_name(rng)
	var age: int = rng.randi_range(17, 19)
	var div_wage_base: int = maxi(180, int(round(2200.0 / pow(1.85, float(div_clamped - 1)))))

	return {
		"id": new_id,
		"name": "%s (ดาวรุ่งอะคาเดมี)" % full_name,
		"role": "TEAMMATE",
		"city_name": "อะคาเดมีสโมสร",
		"position": pos,
		"age": age,
		"overall": ovr,
		"pace": int(pos_stats["pace"]),
		"shooting": int(pos_stats["shooting"]),
		"passing": int(pos_stats["passing"]),
		"stamina": int(pos_stats["stamina"]),
		"defending": int(pos_stats["defending"]),
		"traits": [t1, t2],
		"likes": [like1, "gear"],
		"dislikes": [dislike1],
		"backstory": "ผลผลิตจากอะคาเดมีสโมสร Lv.%d ก้าวขึ้นสู่ชุดใหญ่ด้วยความกระหายชัยชนะ" % y_lv,
		"trust": 30,
		"closeness": 20,
		"respect": 28,
		"morale": 78,
		"angry_days": 0,
		"talked_today": false,
		"gifted_today": false,
		"is_starter": false,
		"wage": maxi(160, div_wage_base),
		"value": maxi(1400, ovr * ovr * 3),
		"contract_years": 3,
		"goals_season": 0,
		"assists_season": 0,
		"instruction": "balanced",
		"want_leave": false,
		"want_leave_weeks": 0,
		"retired": false,
		"is_youth_regen": true,
		"sprite_key": "gk" if pos == "GK" else "teammate_b",
	}


static func generate_scout_pool(clubs: Array[Dictionary], seed_val: int, count: int = 36) -> Array[Dictionary]:
	## Generates stratified scoutable players covering ALL 6 divisions, ALL 10 cities, and ALL 4 positions.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cities: Array[Dictionary] = WorldData.get_cities()
	var pool: Array[Dictionary] = []
	if clubs.is_empty():
		return pool

	# Index clubs by (division, city_id) and by division for guaranteed stratified coverage
	var by_div_city: Dictionary = {}
	var by_div: Dictionary = {}
	for c: Dictionary in clubs:
		var d: int = int(c["division"])
		var cid: String = str(c["city_id"])
		var key: String = "%d_%s" % [d, cid]
		if not by_div_city.has(key):
			by_div_city[key] = []
		by_div_city[key].append(c)
		if not by_div.has(d):
			by_div[d] = []
		by_div[d].append(c)

	for i in range(count):
		var target_div: int = (i % WorldData.DIVISION_COUNT) + 1
		var target_city_id: String = str(cities[i % cities.size()]["id"])
		var key: String = "%d_%s" % [target_div, target_city_id]
		var bucket: Array = by_div_city.get(key, by_div.get(target_div, clubs))
		var club: Dictionary = bucket[rng.randi_range(0, bucket.size() - 1)]
		var city: Dictionary = WorldData.get_city_by_id(str(club["city_id"]))
		var pos: String = POSITIONS[i % POSITIONS.size()]
		var base_target: int = clampi(int(club["strength"]) + rng.randi_range(-7, 8), 38, 92)
		var pos_stats: Dictionary = build_position_stats(base_target, pos, rng, 4)
		var ovr: int = clampi(compute_player_ovr(pos_stats, pos), 38, 93)
		var t1: String = WorldData.TRAITS[rng.randi_range(0, WorldData.TRAITS.size() - 1)]
		var t2: String = WorldData.TRAITS[(rng.randi_range(1, WorldData.TRAITS.size() - 1) + i) % WorldData.TRAITS.size()]
		if t2 == t1:
			t2 = WorldData.TRAITS[(WorldData.TRAITS.find(t1) + 1) % WorldData.TRAITS.size()]
		var like1: String = GIFT_TAGS[rng.randi_range(0, GIFT_TAGS.size() - 1)]
		var dislike1: String = GIFT_TAGS[(GIFT_TAGS.find(like1) + 3) % GIFT_TAGS.size()]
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
			"division": int(club["division"]),
			"city_id": str(city["id"]),
			"city_name": str(city["name"]),
			"position": pos,
			"age": age,
			"overall": ovr,
			"pace": int(pos_stats["pace"]),
			"shooting": int(pos_stats["shooting"]),
			"passing": int(pos_stats["passing"]),
			"stamina": int(pos_stats["stamina"]),
			"defending": int(pos_stats["defending"]),
			"traits": [t1, t2],
			"likes": [like1],
			"dislikes": [dislike1],
			"backstory": bs,
			"value": maxi(1800, ovr * ovr * 3 + (30 - age) * 180),
			"wage": maxi(240, int(club["player_weekly_wage"]) + rng.randi_range(-60, 200)),
			"scouted": false,
			"scout_status": "unknown",
			"scout_days_left": 0,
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
