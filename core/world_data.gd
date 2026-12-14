class_name WorldData
extends RefCounted
## Static world database: 10 distinct fictional cities, 6 divisions x 20 clubs (120 clubs),
## housing tiers, food/equipment/home items, 12 gifts with preference tags, and 10 personality traits.
## Note: No romance/girlfriend system by design — social circle focuses on family, coach, teammates, rivals, board, locals.

const DIVISION_COUNT: int = 6
const CLUBS_PER_DIVISION: int = 20

const DIVISION_NAMES: Array[String] = [
	"ดิวิชั่น 1 — พรีเมียร์ลีกอรุณ",
	"ดิวิชั่น 2 — แชมเปี้ยนชิพ",
	"ดิวิชั่น 3 — ลีกภูมิภาคกลาง",
	"ดิวิชั่น 4 — ลีกเมืองรอง",
	"ดิวิชั่น 5 — ลีกกึ่งอาชีพ",
	"ดิวิชั่น 6 — ลีกท้องถิ่นสมัครเล่น",
]

const TIME_SLOTS: Array[String] = [
	"เช้า (07:00)",
	"บ่าย (13:00)",
	"เย็น (17:30)",
	"กลางคืน (21:00)",
]

const TRAITS: Array[String] = [
	"มุ่งมั่น",
	"เห็นแก่ตัว",
	"รักครอบครัว",
	"เจ้าระเบียบ",
	"ขี้อิจฉา",
	"ภักดี",
	"หน้าเงิน",
	"ใจร้อน",
	"อารมณ์ดี",
	"รักสันโดษ",
]

const HOUSING_TIERS: Array[Dictionary] = [
	{
		"id": "room_basic",
		"name": "ห้องเช่าเล็ก",
		"rent_mult": 1.0,
		"sleep_bonus": 0,
		"morale_bonus": 0,
		"buy_cost": 0,
	},
	{
		"id": "apartment",
		"name": "อพาร์ตเมนต์กลางเมือง",
		"rent_mult": 1.8,
		"sleep_bonus": 10,
		"morale_bonus": 4,
		"buy_cost": 2200,
	},
	{
		"id": "townhouse",
		"name": "บ้านทาวน์โฮมส่วนตัว",
		"rent_mult": 2.8,
		"sleep_bonus": 18,
		"morale_bonus": 8,
		"buy_cost": 6500,
	},
	{
		"id": "penthouse",
		"name": "คอนโดหรูวิวสนาม",
		"rent_mult": 4.2,
		"sleep_bonus": 25,
		"morale_bonus": 14,
		"buy_cost": 18000,
	},
]


static func get_cities() -> Array[Dictionary]:
	return [
		{
			"id": "tawan_port",
			"name": "ท่าเรือตะวัน",
			"desc": "เมืองท่าประมงอากาศชื้น ค่าเช่าประหยัด มีงานเสริมขนของท่าเรือ",
			"rent_base": 420,
			"utility_base": 140,
			"food_mult": 0.9,
			"side_job_name": "ช่วยคัดปลาและส่งของท่าเรือ",
			"side_job_pay": 260,
			"ground_color": Color(0.24, 0.28, 0.32),
			"building_color": Color(0.55, 0.65, 0.72),
			"accent_color": Color(0.18, 0.58, 0.78),
			"ambient_tint": Color(0.82, 0.90, 0.98),
			"specialty_tag": "food",
		},
		{
			"id": "ironforge",
			"name": "เหล็กกล้าธานี",
			"desc": "เมืองโรงงานอุตสาหกรรม แฟนบอลดุดัน บรรยากาศไฟส้มอุ่นยามค่ำ",
			"rent_base": 520,
			"utility_base": 170,
			"food_mult": 1.0,
			"side_job_name": "เช็กสต็อกโกดังโรงงาน",
			"side_job_pay": 320,
			"ground_color": Color(0.27, 0.25, 0.24),
			"building_color": Color(0.62, 0.44, 0.36),
			"accent_color": Color(0.88, 0.45, 0.18),
			"ambient_tint": Color(1.0, 0.88, 0.78),
			"specialty_tag": "gear",
		},
		{
			"id": "arun_capital",
			"name": "นครหลวงอรุณ",
			"desc": "เมืองหลวงใหญ่ ค่าครองชีพสูงสุด แสงนีออนสวยงาม ร้านของหรูครบ",
			"rent_base": 950,
			"utility_base": 280,
			"food_mult": 1.35,
			"side_job_name": "ส่งอาหารด่วนย่านธุรกิจ",
			"side_job_pay": 420,
			"ground_color": Color(0.22, 0.23, 0.29),
			"building_color": Color(0.48, 0.52, 0.68),
			"accent_color": Color(0.95, 0.72, 0.22),
			"ambient_tint": Color(0.95, 0.92, 1.0),
			"specialty_tag": "luxury",
		},
		{
			"id": "emerald_bay",
			"name": "หาดมรกต",
			"desc": "เมืองตากอากาศชายทะเล แดดสดใส คาเฟ่เยอะ ค่าครองชีพค่อนข้างสูง",
			"rent_base": 720,
			"utility_base": 210,
			"food_mult": 1.15,
			"side_job_name": "บาริสต้าคาเฟ่ริมหาด",
			"side_job_pay": 350,
			"ground_color": Color(0.45, 0.42, 0.34),
			"building_color": Color(0.86, 0.82, 0.72),
			"accent_color": Color(0.14, 0.76, 0.64),
			"ambient_tint": Color(1.0, 0.98, 0.88),
			"specialty_tag": "coffee",
		},
		{
			"id": "misty_highland",
			"name": "ดอยหมอก",
			"desc": "เมืองภูเขาอากาศเย็นสบาย เงียบสงบ เหมาะกับการฝึกซ้อมความฟิต",
			"rent_base": 480,
			"utility_base": 180,
			"food_mult": 0.95,
			"side_job_name": "ดูแลร้านชาและโฮมสเตย์",
			"side_job_pay": 280,
			"ground_color": Color(0.23, 0.31, 0.25),
			"building_color": Color(0.56, 0.46, 0.36),
			"accent_color": Color(0.32, 0.72, 0.44),
			"ambient_tint": Color(0.86, 0.95, 0.92),
			"specialty_tag": "home",
		},
		{
			"id": "scholar_town",
			"name": "วิทยาบุรี",
			"desc": "เมืองมหาวิทยาลัยคึกคัก มีหนังสือแท็กติกและศูนย์วิทยาศาสตร์การกีฬา",
			"rent_base": 560,
			"utility_base": 165,
			"food_mult": 0.95,
			"side_job_name": "ผู้ช่วยร้านหนังสือและติวบอลเด็ก",
			"side_job_pay": 310,
			"ground_color": Color(0.28, 0.29, 0.26),
			"building_color": Color(0.70, 0.56, 0.44),
			"accent_color": Color(0.32, 0.50, 0.85),
			"ambient_tint": Color(0.96, 0.95, 0.90),
			"specialty_tag": "tactics",
		},
		{
			"id": "golden_plains",
			"name": "ทุ่งทองคำ",
			"desc": "เมืองเกษตรกรรมอบอุ่น ค่าอาหารและค่าเช่าบ้านถูกที่สุดในประเทศ",
			"rent_base": 350,
			"utility_base": 120,
			"food_mult": 0.80,
			"side_job_name": "ขับรถส่งผลผลิตตลาดเช้า",
			"side_job_pay": 240,
			"ground_color": Color(0.34, 0.33, 0.22),
			"building_color": Color(0.76, 0.66, 0.46),
			"accent_color": Color(0.88, 0.72, 0.20),
			"ambient_tint": Color(1.0, 0.95, 0.80),
			"specialty_tag": "family",
		},
		{
			"id": "silverbridge",
			"name": "สะพานเงิน",
			"desc": "เมืองการค้าและตลาดซื้อขายคึกคัก เต็มไปด้วยเอเยนต์และร้านอุปกรณ์กีฬา",
			"rent_base": 680,
			"utility_base": 200,
			"food_mult": 1.10,
			"side_job_name": "พนักงานร้านอุปกรณ์กีฬา",
			"side_job_pay": 360,
			"ground_color": Color(0.26, 0.28, 0.31),
			"building_color": Color(0.64, 0.68, 0.74),
			"accent_color": Color(0.56, 0.76, 0.92),
			"ambient_tint": Color(0.90, 0.94, 1.0),
			"specialty_tag": "gear",
		},
		{
			"id": "old_citadel",
			"name": "เวียงโบราณ",
			"desc": "เมืองประวัติศาสตร์เก่าแก่ สนามขลัง แฟนบอลภักดีสูงมาก",
			"rent_base": 500,
			"utility_base": 160,
			"food_mult": 0.95,
			"side_job_name": "นำเที่ยวกำแพงเมืองเก่า",
			"side_job_pay": 290,
			"ground_color": Color(0.32, 0.28, 0.24),
			"building_color": Color(0.68, 0.50, 0.42),
			"accent_color": Color(0.76, 0.26, 0.28),
			"ambient_tint": Color(1.0, 0.91, 0.82),
			"specialty_tag": "music",
		},
		{
			"id": "neo_sky",
			"name": "นีโอสกาย",
			"desc": "เมืองเทคโนโลยียุคใหม่ ศูนย์ฝึกทันสมัย ไฟสปอตไลต์สวยที่สุด",
			"rent_base": 860,
			"utility_base": 250,
			"food_mult": 1.25,
			"side_job_name": "เจ้าหน้าที่ดูแลสนามหญ้าเทียมดิจิทัล",
			"side_job_pay": 400,
			"ground_color": Color(0.20, 0.24, 0.30),
			"building_color": Color(0.46, 0.58, 0.72),
			"accent_color": Color(0.20, 0.85, 0.92),
			"ambient_tint": Color(0.84, 0.96, 1.0),
			"specialty_tag": "tactics",
		},
	]


static func get_city_by_id(city_id: String) -> Dictionary:
	for c: Dictionary in get_cities():
		if c["id"] == city_id:
			return c
	return get_cities()[0]


static func get_gifts() -> Array[Dictionary]:
	return [
		{"id": "coffee_beans", "name": "เมล็ดกาแฟคั่วสด", "price": 180, "tag": "coffee", "icon": "coffee", "desc": "กาแฟหอมเข้ม ถูกใจสายทำงานหนักและโค้ช"},
		{"id": "tactics_book", "name": "ตำราแท็กติกฟุตบอล", "price": 320, "tag": "tactics", "icon": "book", "desc": "หนังสือวิเคราะห์แผนการเล่นระดับอาชีพ"},
		{"id": "street_snack", "name": "ชุดขนมตลาดดัง", "price": 120, "tag": "food", "icon": "food", "desc": "ขนมอร่อยแบ่งกันกินได้ในห้องแต่งตัว"},
		{"id": "family_basket", "name": "กระเช้าของฝากบำรุงสุขภาพ", "price": 380, "tag": "family", "icon": "basket", "desc": "ของฝากอย่างดีสำหรับคนในครอบครัว"},
		{"id": "grip_socks", "name": "ถุงเท้ากันลื่นโปรเกรด", "price": 250, "tag": "gear", "icon": "gear", "desc": "อุปกรณ์ซ้อมฟุตบอลที่นักเตะใช้จริงทุกวัน"},
		{"id": "luxury_watch", "name": "นาฬิกาข้อมือหรู", "price": 1400, "tag": "luxury", "icon": "watch", "desc": "ของหรูราคาสูง บางคนชอบมากแต่บางคนมองว่าฟุ่มเฟือย"},
		{"id": "vinyl_record", "name": "แผ่นเพลงคลาสสิก", "price": 260, "tag": "music", "icon": "music", "desc": "เพลงฟังสบายคลายเครียดหลังเกม"},
		{"id": "desk_lamp", "name": "โคมไฟแต่งห้องอุ่น ๆ", "price": 300, "tag": "home", "icon": "lamp", "desc": "ของแต่งบ้านเรียบง่ายแต่ใช้งานได้จริง"},
		{"id": "energy_pack", "name": "เซ็ตเกลือแร่และโปรตีน", "price": 220, "tag": "gear", "icon": "drink", "desc": "ช่วยฟื้นฟูร่างกายหลังซ้อมหนัก"},
		{"id": "seafood_box", "name": "กล่องอาหารทะเลตากแห้ง", "price": 290, "tag": "food", "icon": "food", "desc": "ของดีเมืองท่า เอาไปฝากที่บ้านหรือเพื่อนได้"},
		{"id": "vintage_scarf", "name": "ผ้าพันคอเชียร์รุ่นลิมิเต็ด", "price": 450, "tag": "family", "icon": "scarf", "desc": "ของสะสมสุดคลาสสิกสำหรับคนรักสโมสร"},
		{"id": "tea_set", "name": "ชุดน้ำชาดอยหมอก", "price": 340, "tag": "home", "icon": "coffee", "desc": "ชาหอมละมุน ช่วยผ่อนคลายความเครียด"},
	]


static func get_shop_consumables() -> Array[Dictionary]:
	return [
		{"id": "rice_box", "name": "ข้าวกล่องประหยัด", "price": 55, "hunger": 32, "energy": 6, "morale": 1, "icon": "food"},
		{"id": "noodle_bowl", "name": "ก๋วยเตี๋ยวต้มยำพิเศษ", "price": 95, "hunger": 48, "energy": 10, "morale": 5, "icon": "food"},
		{"id": "steak_meal", "name": "สเต๊กโปรตีนนักกีฬา", "price": 220, "hunger": 75, "energy": 20, "morale": 12, "icon": "food"},
		{"id": "sport_drink", "name": "เครื่องดื่มชูกำลังฟิตเนส", "price": 80, "hunger": 8, "energy": 30, "morale": 3, "icon": "drink"},
		{"id": "boots_upgrade", "name": "รองเท้าสตั๊ดรุ่นใหม่ (+2 ยิง/วิ่ง)", "price": 950, "type": "equipment", "stat_bonus": 2, "icon": "gear"},
		{"id": "kit_wash_pack", "name": "ชุดอุปกรณ์ดูแลชุดซ้อม (+สะอาด)", "price": 180, "type": "hygiene_item", "hygiene": 45, "icon": "lamp"},
	]


static func build_120_clubs() -> Array[Dictionary]:
	## Deterministically generates 6 divisions x 20 clubs = 120 unique clubs across all 10 cities.
	var clubs: Array[Dictionary] = []
	var cities: Array[Dictionary] = get_cities()
	var prefixes: Array[String] = [
		"เอฟซี", "ยูไนเต็ด", "ซิตี้", "โรเวอร์ส", "แอธเลติก",
		"สปอร์ติ้ง", "แวนเดอเรอร์ส", "ไดนาโม", "เรนเจอร์ส", "อัลเบียน",
		"โอลิมปิก", "คิงส์", "สไตรเกอร์ส", "อินเตอร์", "เอฟซี ตะวัน",
		"เอฟซี พยัคฆ์", "เอฟซี วายุ", "เอฟซี ราชันย์", "เอฟซี อัศวิน", "เอฟซี มังกร",
	]
	var suffixes: Array[String] = [
		"อรุณ", "ท่าเรือ", "เหล็กกล้า", "มรกต", "ดอยหมอก",
		"วิทยา", "ทุ่งทอง", "สะพานเงิน", "เวียงเก่า", "นีโอ",
		"ตะวันออก", "ตะวันตก", "เหนือ", "ใต้", "กลาง",
		"รุ่งเรือง", "สายฟ้า", "ศิลา", "วารี", "ปฐพี",
	]
	var palette: Array[Color] = [
		Color(0.85, 0.20, 0.22), Color(0.16, 0.44, 0.86), Color(0.14, 0.66, 0.36),
		Color(0.92, 0.68, 0.14), Color(0.56, 0.24, 0.78), Color(0.92, 0.42, 0.14),
		Color(0.14, 0.68, 0.74), Color(0.82, 0.24, 0.52), Color(0.24, 0.30, 0.56),
		Color(0.68, 0.16, 0.26),
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214

	for div_idx in range(DIVISION_COUNT):
		var div_num: int = div_idx + 1
		# Strength scales cleanly from Div 1 (74-86) down to Div 6 (42-55)
		var base_ovr: int = 80 - (div_idx * 6)
		var base_budget: int = int(round(120000.0 / pow(2.2, float(div_idx))))
		var base_wage: int = int(round(4800.0 / pow(1.85, float(div_idx))))

		for i in range(CLUBS_PER_DIVISION):
			var global_idx: int = div_idx * CLUBS_PER_DIVISION + i
			var city: Dictionary = cities[global_idx % cities.size()]
			var club_name: String = "%s %s" % [city["name"], prefixes[(i + div_idx * 3) % prefixes.size()]]
			if i >= 10:
				club_name = "%s %s" % [prefixes[(i * 2 + div_idx) % prefixes.size()], suffixes[(global_idx) % suffixes.size()]]
			var strength: int = clampi(base_ovr + rng.randi_range(-5, 5), 38, 90)
			var primary: Color = palette[(global_idx) % palette.size()]
			var secondary: Color = Color(0.96, 0.96, 0.96) if primary.get_luminance() < 0.55 else Color(0.12, 0.14, 0.18)
			var club_id: String = "club_d%d_%02d" % [div_num, i + 1]
			clubs.append({
				"id": club_id,
				"name": club_name,
				"division": div_num,
				"city_id": city["id"],
				"strength": strength,
				"attack": clampi(strength + rng.randi_range(-4, 4), 35, 92),
				"defense": clampi(strength + rng.randi_range(-4, 4), 35, 92),
				"club_cash": base_budget + rng.randi_range(-int(base_budget * 0.2), int(base_budget * 0.3)),
				"debt": int(base_budget * 0.15) if (i % 3 == 0) else 0,
				"weekly_wage_bill": base_wage * 6,
				"player_weekly_wage": maxi(240, base_wage),
				"stadium_level": maxi(1, 7 - div_num),
				"fan_loyalty": rng.randi_range(45, 85),
				"primary_color": primary.to_html(false),
				"secondary_color": secondary.to_html(false),
				"rival_id": "",
				# Season stats
				"played": 0,
				"won": 0,
				"drawn": 0,
				"lost": 0,
				"gf": 0,
				"ga": 0,
				"pts": 0,
			})

	# Link intra-division rivals
	for div_idx in range(DIVISION_COUNT):
		var start: int = div_idx * CLUBS_PER_DIVISION
		for i in range(0, CLUBS_PER_DIVISION, 2):
			clubs[start + i]["rival_id"] = clubs[start + i + 1]["id"]
			clubs[start + i + 1]["rival_id"] = clubs[start + i]["id"]

	return clubs
