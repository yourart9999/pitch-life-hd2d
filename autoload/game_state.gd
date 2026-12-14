extends Node
## Central campaign state tying together WorldData, LeagueSimulator, SocialEngine,
## EconomyEngine, TacticsEngine, and CharacterGenerator for all 3 Roles.

var is_active: bool = false
var role: String = "player" # "player" | "coach" | "board"
var player_name: String = "ต้นกล้า อรุณ"
var age: int = 18

# Calendar: 4 playable days per week (Day 4 = Match Day), 19 weeks per season
var season: int = 1
var week: int = 1
var day_in_week: int = 1 # 1=จันทร์, 2=พุธ, 3=ศุกร์, 4=วันแข่ง (อาทิตย์)
var time_slot: int = 0   # 0=เช้า, 1=บ่าย, 2=เย็น, 3=กลางคืน
var match_played_this_week: bool = false

# Player football attributes (used in Player role & live 2.5D match)
var pace: int = 62
var shooting: int = 60
var passing: int = 60
var stamina_stat: int = 62
var defending: int = 54
var boots_level: int = 0
var career_matches: int = 0
var career_goals: int = 0
var career_assists: int = 0
var win_streak: int = 0

# Personal Life Sim Stats (Shared across ALL 3 roles!)
var hunger: int = 82
var energy: int = 88
var hygiene: int = 85
var morale: int = 72
var fitness: int = 75
var personal_cash: int = 1200
var housing_index: int = 0
var days_since_family: int = 0

# Bills & Outages
var unpaid_bills: int = 0
var bill_breakdown: Dictionary = {}
var power_outage: bool = false
var water_outage: bool = false
var rent_overdue_weeks: int = 0

# Personal Gift Inventory: Array of gift_id Strings
var gift_inventory: Array[String] = []

# World State (6 Divisions x 20 Clubs = 120 Clubs, 10 Cities)
var clubs: Array[Dictionary] = []
var clubs_by_id: Dictionary = {}
var current_club_id: String = ""
var fixtures: Dictionary = {}
var cast: Array[Dictionary] = []
var scout_pool: Array[Dictionary] = []

# Tactics (Mobile + PC Extended)
var tactics: Dictionary = {
	"formation": 0,
	"mentality": 1,
	"pass_style": 1,
	"pressing": 1,
}

# Active weekly dilemma & news feed
var pending_dilemma: Dictionary = {}
var news_feed: Array[String] = []
var pending_match: Dictionary = {}
var last_match_analytics: Dictionary = {}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func start_new_career(selected_role: String, club_id: String, custom_name: String = "") -> void:
	_rng.randomize()
	role = selected_role
	if custom_name.strip_edges() != "":
		player_name = custom_name.strip_edges()
	else:
		match role:
			"coach":
				player_name = "โค้ชภาคิน"
			"board":
				player_name = "ผอ.ปฐพี"
			_:
				player_name = "ต้นกล้า อรุณ"

	age = 18 if role == "player" else (35 if role == "coach" else 42)
	season = 1
	week = 1
	day_in_week = 1
	time_slot = 0
	match_played_this_week = false

	clubs = WorldData.build_120_clubs()
	clubs_by_id.clear()
	for c: Dictionary in clubs:
		clubs_by_id[str(c["id"])] = c

	if club_id == "" or not clubs_by_id.has(club_id):
		# Random club (weighted toward Div 4-6 for exciting climb in Player role)
		var start_idx: int = 60 if role == "player" else 0
		current_club_id = str(clubs[_rng.randi_range(start_idx, clubs.size() - 1)]["id"])
	else:
		current_club_id = club_id

	var club: Dictionary = get_current_club()
	var div_num: int = int(club["division"])

	# Starting skills & cash reflect role + division
	var base_skill: int = clampi(76 - (div_num - 1) * 5, 48, 82)
	pace = base_skill
	shooting = base_skill
	passing = base_skill
	stamina_stat = base_skill + 2
	defending = base_skill - 4
	boots_level = 0
	career_matches = 0
	career_goals = 0
	career_assists = 0
	win_streak = 0

	hunger = 85
	energy = 90
	hygiene = 88
	morale = 75
	fitness = 78
	housing_index = 0 if role == "player" else (1 if role == "coach" else 2)
	personal_cash = 900 if role == "player" else (2800 if role == "coach" else 6500)
	days_since_family = 0
	unpaid_bills = 0
	power_outage = false
	water_outage = false
	rent_overdue_weeks = 0
	gift_inventory = ["street_snack", "coffee_beans"]

	fixtures = LeagueSimulator.generate_season_fixtures(clubs)
	cast = CharacterGenerator.generate_club_cast(club, _rng.randi(), role)
	scout_pool = CharacterGenerator.generate_scout_pool(clubs, _rng.randi(), 36)
	bill_breakdown = EconomyEngine.compute_weekly_personal_bills(get_current_city(), housing_index)
	pending_dilemma = {}
	last_match_analytics = {}
	news_feed = [
		"ยินดีต้อนรับสู่ %s (%s) ในเมือง %s!" % [club["name"], WorldData.DIVISION_NAMES[div_num - 1], get_current_city()["name"]],
		"บทบาทของคุณ: %s — บริหารชีวิตในเมือง ความสัมพันธ์ และผลงานในสนามให้สมดุล!" % get_role_label(),
	]

	is_active = true
	if has_node("/root/SaveManager"):
		get_node("/root/SaveManager").save_game()
	EventBus.club_changed.emit(current_club_id, str(club["city_id"]))
	EventBus.day_changed.emit(season, week, day_in_week)
	EventBus.stats_updated.emit()


func get_role_label() -> String:
	match role:
		"coach":
			return "โค้ชผู้จัดการทีม"
		"board":
			return "บอร์ดบริหารสโมสร"
		_:
			return "นักเตะอาชีพ"


func get_current_club() -> Dictionary:
	if clubs_by_id.has(current_club_id):
		return clubs_by_id[current_club_id]
	if not clubs.is_empty():
		return clubs[0]
	return {}


func get_current_city() -> Dictionary:
	var club: Dictionary = get_current_club()
	return WorldData.get_city_by_id(str(club.get("city_id", "tawan_port")))


func get_npc(npc_id: String) -> Dictionary:
	for n: Dictionary in cast:
		if str(n["id"]) == npc_id:
			return n
	return {}


func get_day_label() -> String:
	match day_in_week:
		1:
			return "จันทร์"
		2:
			return "พุธ"
		3:
			return "ศุกร์"
		_:
			return "วันแข่ง (อาทิตย์)"


func get_time_label() -> String:
	return WorldData.TIME_SLOTS[clampi(time_slot, 0, WorldData.TIME_SLOTS.size() - 1)]


func add_news(text: String) -> void:
	news_feed.push_front("[ส.%d] %s" % [week, text])
	if news_feed.size() > 30:
		news_feed.resize(30)


func advance_time_slot(steps: int = 1) -> void:
	for _i in range(steps):
		time_slot += 1
		hunger = clampi(hunger - 9, 0, 100)
		energy = clampi(energy - 7, 0, 100)
		hygiene = clampi(hygiene - 4, 0, 100)
		if time_slot >= 4:
			# Staying awake past night causes forced sleep/fatigue
			EventBus.toast_message.emit("ดึกมากแล้ว! คุณเพลียจนเผลอหลับไปและตื่นสายเล็กน้อย", "warn")
			morale = clampi(morale - 6, 0, 100)
			energy = clampi(energy - 10, 0, 100)
			_complete_day_rollover(true)
			return
	EventBus.time_slot_changed.emit(time_slot, get_time_label())
	EventBus.stats_updated.emit()


func do_sleep() -> Dictionary:
	var tier: Dictionary = WorldData.HOUSING_TIERS[clampi(housing_index, 0, WorldData.HOUSING_TIERS.size() - 1)]
	var recover: int = 58 + int(tier["sleep_bonus"])
	var msg: String = "นอนหลับเต็มอิ่มที่ %s (+%d พลังงาน)" % [tier["name"], recover]
	if power_outage:
		recover = int(round(float(recover) * 0.55))
		morale = clampi(morale - 7, 0, 100)
		msg = "ห้องมืดและร้อนเพราะโดนตัดไฟ! พักผ่อนได้ไม่เต็มที่ (+%d พลังงาน, -7 กำลังใจ)" % recover
	else:
		morale = clampi(morale + int(tier["morale_bonus"]), 0, 100)

	energy = clampi(energy + recover, 0, 100)
	hunger = clampi(hunger - 12, 0, 100)
	_complete_day_rollover(false)
	AudioManager.play_sfx("sfx_sleep")
	return {"ok": true, "message": msg}


func _complete_day_rollover(slept_late: bool) -> void:
	# If it was Match Day and player didn't play yet, simulate match automatically
	if day_in_week == 4 and not match_played_this_week:
		var fix: Dictionary = get_current_fixture()
		if not fix.is_empty():
			var home: Dictionary = clubs_by_id[fix["home_id"]]
			var away: Dictionary = clubs_by_id[fix["away_id"]]
			var sim: Dictionary = LeagueSimulator.simulate_single_match(home, away, _rng, 0)
			complete_match(int(sim["home_goals"]), int(sim["away_goals"]), 0, 0, 6.2, {}, true)

	# Reset daily flags
	var talked_family: bool = false
	for npc: Dictionary in cast:
		if npc.get("role", "") == "FAMILY" and bool(npc.get("talked_today", false)):
			talked_family = true
		npc["talked_today"] = false
		npc["gifted_today"] = false
		if int(npc.get("angry_days", 0)) > 0:
			npc["angry_days"] = int(npc["angry_days"]) - 1

	days_since_family = 0 if talked_family else (days_since_family + 1)

	if slept_late:
		var coach: Dictionary = get_npc("npc_coach")
		if not coach.is_empty():
			coach["respect"] = clampi(int(coach["respect"]) - 5, -100, 100)

	time_slot = 0
	day_in_week += 1

	if day_in_week > 4:
		day_in_week = 1
		week += 1
		match_played_this_week = false
		_process_weekly_cycle()

	EventBus.day_changed.emit(season, week, day_in_week)
	EventBus.time_slot_changed.emit(time_slot, get_time_label())
	EventBus.stats_updated.emit()
	if has_node("/root/SaveManager"):
		get_node("/root/SaveManager").save_game()


func _process_weekly_cycle() -> void:
	var club: Dictionary = get_current_club()
	var city: Dictionary = get_current_city()

	# 1. End of Season Rollover (after 19 rounds)
	if week > LeagueSimulator.ROUNDS_PER_SEASON:
		_process_end_of_season()
		return

	# 2. Personal Weekly Wage Payday
	var wage: int = int(club.get("player_weekly_wage", 300))
	if role == "coach":
		wage = int(wage * 1.45)
	elif role == "board":
		wage = int(wage * 2.1)
	personal_cash += wage
	add_news("รับค่าเหนื่อยประจำสัปดาห์ +%d บาท" % wage)

	# 3. Weekly Personal Bills (Rent + Electric + Water + Kit)
	bill_breakdown = EconomyEngine.compute_weekly_personal_bills(city, housing_index)
	if unpaid_bills > 0:
		# Still owed last week's bills -> outages kick in!
		rent_overdue_weeks += 1
		power_outage = true
		water_outage = true
		morale = clampi(morale - 12, 0, 100)
		add_news("ค้างจ่ายบิล! โดนตัดน้ำ-ตัดไฟที่ห้องพักแล้ว รีบชำระด่วน!")
		if rent_overdue_weeks >= 2 and housing_index > 0:
			housing_index -= 1
			add_news("ค้างค่าเช่าเกินกำหนด! ถูกย้ายลงไปอยู่ %s" % WorldData.HOUSING_TIERS[housing_index]["name"])
		AudioManager.play_sfx("sfx_bill")
	unpaid_bills += int(bill_breakdown["total"])
	add_news("บิลรายสัปดาห์ออกแล้ว: %d บาท (ค่าเช่า %d, ไฟ %d, น้ำ %d, ชุด %d)" % [
		bill_breakdown["total"], bill_breakdown["rent"], bill_breakdown["electric"], bill_breakdown["water"], bill_breakdown["kit"]
	])

	# 4. Club Weekly Finances (Important in Board & Coach roles)
	var fix: Dictionary = get_current_fixture()
	var fin: Dictionary = EconomyEngine.compute_weekly_club_finances(club, bool(fix.get("is_home", true)), win_streak)
	club["club_cash"] = int(club["club_cash"]) + int(fin["net"])
	if int(club["club_cash"]) < -5000 and role == "board":
		club["pts"] = maxi(0, int(club["pts"]) - 3)
		add_news("วิกฤตการเงินสโมสร! ติดลบหนัก ลีกสั่งตัด -3 แต้ม!")

	# 5. Social Consequences (Family neglect, teammate transfer/retirement, coach quit, board sell)
	var cons: Array[Dictionary] = SocialEngine.evaluate_weekly_consequences(cast, role, days_since_family)
	for ev: Dictionary in cons:
		morale = clampi(morale + int(ev.get("morale_delta", 0)), 0, 100)
		add_news("%s — %s" % [ev["title"], ev["desc"]])
		EventBus.toast_message.emit(str(ev["title"]), "danger")

	# 6. Weekly Dilemma (Action vs Inaction has consequences)
	pending_dilemma = TacticsEngine.generate_weekly_dilemma(role, club, cast, week)
	EventBus.dilemma_triggered.emit(pending_dilemma)
	EventBus.money_changed.emit(personal_cash, int(club["club_cash"]))


func _process_end_of_season() -> void:
	var club: Dictionary = get_current_club()
	var old_div: int = int(club["division"])
	var standings: Array[Dictionary] = LeagueSimulator.get_division_standings(clubs, old_div)
	var final_rank: int = 1
	for i in range(standings.size()):
		if str(standings[i]["id"]) == current_club_id:
			final_rank = i + 1
			break

	var summary: Dictionary = LeagueSimulator.process_season_promotion_relegation(clubs)
	var new_div: int = int(club["division"])

	season += 1
	week = 1
	age += 1
	fixtures = LeagueSimulator.generate_season_fixtures(clubs)

	# Age squad & handle veteran retirement
	for npc: Dictionary in cast:
		npc["age"] = int(npc["age"]) + 1
		if npc.get("role", "") == "TEAMMATE" and int(npc["age"]) >= 36:
			npc["retired"] = true

	var status_txt: String = "จบอันดับ %d ในดิวิชั่น %d" % [final_rank, old_div]
	if new_div < old_div:
		status_txt += " — เลื่อนชั้นสู่ดิวิชั่น %d สำเร็จ!" % new_div
		morale = clampi(morale + 20, 0, 100)
	elif new_div > old_div:
		status_txt += " — ตกชั้นลงไปดิวิชั่น %d!" % new_div
		morale = clampi(morale - 18, 0, 100)

	add_news("จบฤดูกาลที่ %d: %s (แชมป์ดิวิชั่น 1: %s)" % [season - 1, status_txt, summary["champions"].get(1, "-")])
	EventBus.toast_message.emit("จบฤดูกาล! " + status_txt, "good" if new_div <= old_div else "danger")

	# Retirement milestone for Player role at age 35+ (can transition to Coach or Board!)
	if role == "player" and age >= 35:
		EventBus.career_ended.emit({
			"age": age,
			"matches": career_matches,
			"goals": career_goals,
			"assists": career_assists,
			"can_transition_role": true,
		})


func do_shower() -> Dictionary:
	if water_outage:
		return {"ok": false, "message": "น้ำประปาโดนตัด! ต้องจ่ายบิลค้างชำระก่อนจึงจะอาบน้ำที่ห้องได้"}
	hygiene = clampi(hygiene + 55, 0, 100)
	morale = clampi(morale + 5, 0, 100)
	AudioManager.play_sfx("sfx_shower")
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "อาบน้ำสดชื่นแล้ว! (+55 ความสะอาด, +5 กำลังใจ)"}


func do_cook_home() -> Dictionary:
	var cost: int = 35
	if personal_cash < cost:
		return {"ok": false, "message": "เงินไม่พอซื้อวัตถุดิบทำอาหาร (ต้องการ %d บาท)" % cost}
	personal_cash -= cost
	hunger = clampi(hunger + 42, 0, 100)
	morale = clampi(morale + 3, 0, 100)
	AudioManager.play_sfx("sfx_coins")
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "ทำกับข้าวกินเองประหยัดสุด ๆ! (+42 อิ่ม, -%d บาท)" % cost}


func do_side_job() -> Dictionary:
	if energy < 22:
		return {"ok": false, "message": "เหนื่อยเกินไปที่จะทำงานเสริม! กลับไปนอนพักก่อน"}
	var city: Dictionary = get_current_city()
	var pay: int = int(city["side_job_pay"])
	personal_cash += pay
	energy = clampi(energy - 22, 0, 100)
	hunger = clampi(hunger - 14, 0, 100)
	hygiene = clampi(hygiene - 15, 0, 100)
	fitness = clampi(fitness - 4, 0, 100)
	AudioManager.play_sfx("sfx_coins")
	add_news("ทำงานเสริม: %s ได้เงิน +%d บาท" % [city["side_job_name"], pay])
	advance_time_slot(1)
	return {"ok": true, "message": "ทำงานเสริม '%s' เสร็จสิ้น! รับเงินสด +%d บาท" % [city["side_job_name"], pay]}


func do_train(focus: String) -> Dictionary:
	if energy < 20:
		return {"ok": false, "message": "ร่างกายล้าเกินไป! พักผ่อนก่อนเดี๋ยวบาดเจ็บ"}
	if hunger < 15:
		return {"ok": false, "message": "หิวจัดจนไม่มีแรงซ้อม! หาอะไรกินก่อน"}

	energy = clampi(energy - 20, 0, 100)
	hunger = clampi(hunger - 16, 0, 100)
	hygiene = clampi(hygiene - 22, 0, 100)
	fitness = clampi(fitness + 12, 0, 100)

	var label: String = ""
	match focus:
		"pace":
			pace = clampi(pace + 1, 35, 99)
			label = "สปีดวิ่ง +1"
		"shooting":
			shooting = clampi(shooting + 1, 35, 99)
			label = "การยิงประตู +1"
		"passing":
			passing = clampi(passing + 1, 35, 99)
			label = "การจ่ายบอล +1"
		_:
			stamina_stat = clampi(stamina_stat + 1, 35, 99)
			defending = clampi(defending + 1, 35, 99)
			label = "ความอึด & เกมรับ +1"

	var coach: Dictionary = get_npc("npc_coach")
	if not coach.is_empty():
		coach["respect"] = clampi(int(coach["respect"]) + 5, -100, 100)
		coach["trust"] = clampi(int(coach["trust"]) + 3, -100, 100)

	var club: Dictionary = get_current_club()
	if role == "coach":
		club["strength"] = clampi(int(club["strength"]) + 1, 38, 95)
		label = "ความเข้าใจแท็กติกทีม +1"

	AudioManager.play_sfx("sfx_kick")
	advance_time_slot(1)
	return {"ok": true, "message": "ซ้อมหนักสำเร็จ! %s, ความฟิต +12, โค้ชประทับใจ" % label}


func pay_all_bills() -> Dictionary:
	if unpaid_bills <= 0:
		return {"ok": true, "message": "ไม่มีบิลค้างชำระแล้ว!"}
	if personal_cash < unpaid_bills:
		return {"ok": false, "message": "เงินสดไม่พอจ่ายบิลทั้งหมด (ค้าง %d บาท, มี %d บาท)" % [unpaid_bills, personal_cash]}
	var paid: int = unpaid_bills
	personal_cash -= paid
	unpaid_bills = 0
	power_outage = false
	water_outage = false
	rent_overdue_weeks = 0
	morale = clampi(morale + 6, 0, 100)
	AudioManager.play_sfx("sfx_coins")
	add_news("ชำระบิลรายสัปดาห์ครบแล้ว %d บาท (น้ำ-ไฟใช้งานปกติ)" % paid)
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "จ่ายบิลครบ %d บาทเรียบร้อย! น้ำ-ไฟกลับมาปกติแล้ว" % paid}


func buy_consumable(item: Dictionary) -> Dictionary:
	var city: Dictionary = get_current_city()
	var price: int = int(round(float(item["price"]) * float(city["food_mult"])))
	if personal_cash < price:
		return {"ok": false, "message": "เงินไม่พอ! ต้องการ %d บาท" % price}
	personal_cash -= price
	var itype: String = str(item.get("type", "food"))
	if itype == "equipment":
		boots_level += 1
		shooting = clampi(shooting + int(item.get("stat_bonus", 2)), 35, 99)
		pace = clampi(pace + int(item.get("stat_bonus", 2)), 35, 99)
		AudioManager.play_sfx("sfx_gift_love")
		EventBus.stats_updated.emit()
		return {"ok": true, "message": "ซื้อ %s สำเร็จ! ยิงและสปีดเพิ่มขึ้นถาวร!" % item["name"]}
	elif itype == "hygiene_item":
		hygiene = clampi(hygiene + int(item.get("hygiene", 45)), 0, 100)
		AudioManager.play_sfx("sfx_shower")
		EventBus.stats_updated.emit()
		return {"ok": true, "message": "ดูแลชุดซ้อมสะอาดเอี่ยม! (+%d ความสะอาด)" % int(item.get("hygiene", 45))}
	else:
		hunger = clampi(hunger + int(item.get("hunger", 30)), 0, 100)
		energy = clampi(energy + int(item.get("energy", 5)), 0, 100)
		morale = clampi(morale + int(item.get("morale", 2)), 0, 100)
		AudioManager.play_sfx("sfx_coins")
		EventBus.stats_updated.emit()
		return {"ok": true, "message": "กิน %s อร่อยมาก! (+%d อิ่ม)" % [item["name"], int(item.get("hunger", 30))]}


func buy_gift(gift: Dictionary) -> Dictionary:
	var price: int = int(gift["price"])
	if personal_cash < price:
		return {"ok": false, "message": "เงินไม่พอซื้อ '%s' (ราคา %d บาท)" % [gift["name"], price]}
	personal_cash -= price
	gift_inventory.append(str(gift["id"]))
	AudioManager.play_sfx("sfx_coins")
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "ซื้อ '%s' เก็บใส่กระเป๋าแล้ว! นำไปมอบให้คนในเมืองได้เลย" % gift["name"]}


func upgrade_housing(target_idx: int) -> Dictionary:
	if target_idx <= housing_index or target_idx >= WorldData.HOUSING_TIERS.size():
		return {"ok": false, "message": "ไม่สามารถอัปเกรดที่พักระดับนี้ได้"}
	var tier: Dictionary = WorldData.HOUSING_TIERS[target_idx]
	var cost: int = int(tier["buy_cost"])
	if personal_cash < cost:
		return {"ok": false, "message": "เงินไม่พอวางมัดจำ (ต้องการ %d บาท)" % cost}
	personal_cash -= cost
	housing_index = target_idx
	bill_breakdown = EconomyEngine.compute_weekly_personal_bills(get_current_city(), housing_index)
	morale = clampi(morale + 15, 0, 100)
	AudioManager.play_sfx("sfx_gift_love")
	add_news("ย้ายเข้าอยู่ %s เรียบร้อย!" % tier["name"])
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "ย้ายเข้า %s สำเร็จ! พักผ่อนฟื้นแรงเร็วขึ้น!" % tier["name"]}


func talk_npc(npc_id: String, topic: String) -> Dictionary:
	var npc: Dictionary = get_npc(npc_id)
	if npc.is_empty():
		return {"ok": false, "reply": "ไม่พบตัวละคร"}
	var res: Dictionary = SocialEngine.talk_to_npc(npc, topic, hygiene)
	morale = clampi(morale + int(res.get("morale_delta", 0)), 0, 100)
	if npc.get("role", "") == "FAMILY":
		days_since_family = 0
	AudioManager.play_sfx("sfx_click")
	EventBus.relation_changed.emit(npc_id, int(res["delta"]))
	EventBus.stats_updated.emit()
	return res


func give_gift_to_npc(npc_id: String, gift_id: String) -> Dictionary:
	var npc: Dictionary = get_npc(npc_id)
	var inv_idx: int = gift_inventory.find(gift_id)
	if npc.is_empty() or inv_idx == -1:
		return {"ok": false, "reply": "ไม่มีของขวัญชิ้นนี้ในกระเป๋า"}
	var gift_data: Dictionary = {}
	for g: Dictionary in WorldData.get_gifts():
		if str(g["id"]) == gift_id:
			gift_data = g
			break
	if gift_data.is_empty():
		return {"ok": false, "reply": "ไม่พบข้อมูลของขวัญ"}

	var res: Dictionary = SocialEngine.evaluate_gift(npc, gift_data)
	if bool(res.get("consumed", false)):
		gift_inventory.remove_at(inv_idx)
	if npc.get("role", "") == "FAMILY" and int(res.get("delta", 0)) > 0:
		days_since_family = 0
		morale = clampi(morale + 8, 0, 100)
	AudioManager.play_sfx(str(res.get("sfx", "sfx_click")))
	EventBus.relation_changed.emit(npc_id, int(res["delta"]))
	EventBus.stats_updated.emit()
	return res


func resolve_dilemma(option: Dictionary) -> String:
	var club: Dictionary = get_current_club()
	club["club_cash"] = int(club["club_cash"]) + int(option.get("club_cash", 0))
	club["weekly_wage_bill"] = maxi(600, int(club["weekly_wage_bill"]) + int(option.get("wage_delta", 0)))
	club["fan_loyalty"] = clampi(int(club["fan_loyalty"]) + int(option.get("fan_delta", 0)), 5, 100)
	club["strength"] = clampi(int(club["strength"]) + int(option.get("strength_delta", 0)), 35, 95)

	energy = clampi(energy + int(option.get("energy_delta", 0)), 0, 100)
	hunger = clampi(hunger + int(option.get("hunger_delta", 0)), 0, 100)
	morale = clampi(morale + int(option.get("morale_delta", 0)), 0, 100)
	fitness = clampi(fitness + int(option.get("fitness_delta", 0)), 0, 100)
	if int(option.get("skill_bonus", 0)) > 0:
		shooting = clampi(shooting + 1, 35, 99)
		passing = clampi(passing + 1, 35, 99)

	for npc: Dictionary in cast:
		var r: String = str(npc.get("role", ""))
		if r == "TEAMMATE" and int(option.get("team_bond", 0)) != 0:
			npc["trust"] = clampi(int(npc["trust"]) + int(option["team_bond"]), -100, 100)
			npc["morale"] = clampi(int(npc["morale"]) + int(option["team_bond"]), 0, 100)
		elif (r == "COACH" or r == "ASSISTANT") and int(option.get("coach_bond", 0)) != 0:
			npc["respect"] = clampi(int(npc["respect"]) + int(option["coach_bond"]), -100, 100)
			npc["trust"] = clampi(int(npc["trust"]) + int(option["coach_bond"]), -100, 100)
		elif (r == "BOARD" or r == "CHAIRMAN") and int(option.get("board_bond", 0)) != 0:
			npc["trust"] = clampi(int(npc["trust"]) + int(option["board_bond"]), -100, 100)
		elif r == "FAMILY" and int(option.get("family_bond", 0)) != 0:
			npc["closeness"] = clampi(int(npc["closeness"]) + int(option["family_bond"]), -100, 100)
			if int(option["family_bond"]) > 0:
				days_since_family = 0

	var summary: String = "ตัดสินใจแล้ว: %s" % str(option.get("label", ""))
	add_news(summary)
	pending_dilemma = {}
	EventBus.stats_updated.emit()
	return summary


func get_current_fixture() -> Dictionary:
	var club: Dictionary = get_current_club()
	if club.is_empty():
		return {}
	return LeagueSimulator.get_club_fixture_for_week(fixtures, int(club["division"]), week, current_club_id)


func build_match_context() -> Dictionary:
	var club: Dictionary = get_current_club()
	var fix: Dictionary = get_current_fixture()
	if fix.is_empty():
		return {}
	var home: Dictionary = clubs_by_id[fix["home_id"]]
	var away: Dictionary = clubs_by_id[fix["away_id"]]
	var coach: Dictionary = get_npc("npc_coach")
	var selection: String = "STARTER"
	if role == "player" and not coach.is_empty():
		selection = SocialEngine.compute_coach_selection(coach, fitness, morale)

	# Build teammate pass willingness map for 2.5D Match AI!
	var teammates: Array[Dictionary] = []
	for n: Dictionary in cast:
		if n.get("role", "") == "TEAMMATE" and not bool(n.get("retired", false)):
			var copy: Dictionary = n.duplicate(true)
			copy["pass_willingness"] = SocialEngine.compute_pass_willingness(n)
			teammates.append(copy)

	var tac_bonus: Dictionary = TacticsEngine.compute_tactical_bonus(tactics, cast, EditionConfig.is_pc_extended())
	pending_match = {
		"home": home.duplicate(true),
		"away": away.duplicate(true),
		"is_home": bool(fix["is_home"]),
		"role": role,
		"selection": selection,
		"teammates": teammates,
		"tactics": tactics.duplicate(true),
		"tactical_bonus": tac_bonus,
		"player_stats": {
			"pace": pace,
			"shooting": shooting,
			"passing": passing,
			"stamina": stamina_stat,
			"hunger": hunger,
			"energy": energy,
			"morale": morale,
		},
		"night_match": (week % 2 == 0) or (int(club["division"]) <= 2),
	}
	return pending_match


func complete_match(home_goals: int, away_goals: int, p_goals: int, p_assists: int, rating: float, analytics: Dictionary = {}, silent: bool = false) -> Dictionary:
	var fix: Dictionary = get_current_fixture()
	if fix.is_empty():
		return {}
	var home: Dictionary = clubs_by_id[fix["home_id"]]
	var away: Dictionary = clubs_by_id[fix["away_id"]]
	LeagueSimulator.apply_match_result(home, away, home_goals, away_goals)
	LeagueSimulator.simulate_week_all_divisions(clubs_by_id, fixtures, week, current_club_id, _rng)

	match_played_this_week = true
	last_match_analytics = analytics
	var is_home: bool = bool(fix["is_home"])
	var my_g: int = home_goals if is_home else away_goals
	var opp_g: int = away_goals if is_home else home_goals
	var won: bool = my_g > opp_g
	var drew: bool = my_g == opp_g

	career_matches += 1
	career_goals += p_goals
	career_assists += p_assists
	win_streak = (win_streak + 1) if won else 0

	# Match physical & social effects
	energy = clampi(energy - 26, 0, 100)
	hunger = clampi(hunger - 22, 0, 100)
	hygiene = clampi(hygiene - 30, 0, 100)
	fitness = clampi(fitness + 6, 0, 100)

	var bonus_cash: int = 0
	if won:
		morale = clampi(morale + 10, 0, 100)
		bonus_cash = 180 + p_goals * 120
	elif drew:
		morale = clampi(morale + 2, 0, 100)
		bonus_cash = 60 + p_goals * 80
	else:
		morale = clampi(morale - 9, 0, 100)

	personal_cash += bonus_cash
	var coach: Dictionary = get_npc("npc_coach")
	if not coach.is_empty():
		var delta_c: int = 7 if (won or rating >= 7.5) else (-5 if rating < 5.5 else 1)
		coach["respect"] = clampi(int(coach["respect"]) + delta_c, -100, 100)

	var board: Dictionary = get_npc("npc_board")
	if not board.is_empty():
		var delta_b: int = 6 if won else (-6 if not drew else 0)
		board["trust"] = clampi(int(board["trust"]) + delta_b, -100, 100)

	var headline: String = "%s %d - %d %s" % [home["name"], home_goals, away_goals, away["name"]]
	if p_goals > 0:
		headline += " (คุณยิง %d ประตู!)" % p_goals
	add_news(headline)

	var res: Dictionary = {
		"home_name": home["name"],
		"away_name": away["name"],
		"home_goals": home_goals,
		"away_goals": away_goals,
		"won": won,
		"drew": drew,
		"player_goals": p_goals,
		"player_assists": p_assists,
		"rating": rating,
		"bonus_cash": bonus_cash,
	}
	if not silent:
		EventBus.match_completed.emit(res)
		EventBus.stats_updated.emit()
		if has_node("/root/SaveManager"):
			get_node("/root/SaveManager").save_game()
	return res


# ==============================================================================
# STRICTLY SEPARATED ROLE ACTIONS & INTER-ROLE CONNECTIONS
# ==============================================================================

# --- 1. PLAYER ROLE ACTIONS (Cannot touch club treasury, tactics, or sell teammates) ---

func request_player_wage_raise() -> Dictionary:
	if role != "player":
		return {"ok": false, "message": "เฉพาะโหมดนักเตะเท่านั้นที่ขอขึ้นค่าเหนื่อยส่วนตัวจากบอร์ดได้"}
	var club: Dictionary = get_current_club()
	var board: Dictionary = get_npc("npc_board")
	var b_trust: int = int(board.get("trust", 10))
	var current_w: int = int(club.get("player_weekly_wage", 300))
	if b_trust < -10 or int(club["club_cash"]) < current_w * 4:
		if not board.is_empty():
			board["trust"] = clampi(b_trust - 6, -100, 100)
		AudioManager.play_sfx("sfx_gift_reject")
		return {"ok": false, "message": "บอร์ดปฏิเสธคำขอขึ้นค่าเหนื่อย! (ความเชื่อใจบอร์ดต่ำหรืองบสโมสรตึงตัว)"}
	var raise: int = maxi(80, int(round(float(current_w) * 0.22)))
	club["player_weekly_wage"] = current_w + raise
	if not board.is_empty():
		board["respect"] = clampi(int(board["respect"]) + 4, -100, 100)
	AudioManager.play_sfx("sfx_coins")
	add_news("บอร์ดอนุมัติขึ้นค่าเหนื่อยส่วนตัวให้คุณ +%d บาท/สัปดาห์!" % raise)
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "บอร์ดอนุมัติ! ค่าเหนื่อยใหม่ของคุณคือ %d บาท/สัปดาห์ (+%d)" % [int(club["player_weekly_wage"]), raise]}


func get_player_transfer_offers() -> Array[Dictionary]:
	## Generates 4 realistic club offers from other cities for Player (or Coach job offers).
	var offers: Array[Dictionary] = []
	var my_club: Dictionary = get_current_club()
	var my_div: int = int(my_club.get("division", 6))
	var my_city: String = str(my_club.get("city_id", ""))
	var seen_cities: Dictionary = {my_city: true}
	for c: Dictionary in clubs:
		if str(c["id"]) == current_club_id:
			continue
		var c_div: int = int(c["division"])
		var cid: String = str(c["city_id"])
		if abs(c_div - my_div) <= 1 and not seen_cities.has(cid):
			seen_cities[cid] = true
			offers.append(c)
			if offers.size() >= 4:
				break
	return offers


# --- 2. COACH ROLE ACTIONS (Tactics, Team Training, Scouting -> Propose to Board) ---

func do_team_training(drill: String) -> Dictionary:
	if role != "coach":
		return {"ok": false, "message": "เฉพาะโหมดโค้ชเท่านั้นที่คุมซ้อมทั้งทีมได้"}
	if energy < 18:
		return {"ok": false, "message": "คุณล้าเกินไป! พักผ่อนก่อนลงสนามคุมซ้อม"}
	var club: Dictionary = get_current_club()
	energy = clampi(energy - 18, 0, 100)
	hunger = clampi(hunger - 12, 0, 100)
	hygiene = clampi(hygiene - 12, 0, 100)
	var msg: String = ""
	match drill:
		"attack":
			club["attack"] = clampi(int(club["attack"]) + 2, 35, 95)
			club["strength"] = clampi(int(club["strength"]) + 1, 35, 95)
			msg = "คุมซ้อมเกมรุกทั้งทีมสำเร็จ! (Attack +2, พลังทีม +1)"
		"defense":
			club["defense"] = clampi(int(club["defense"]) + 2, 35, 95)
			club["strength"] = clampi(int(club["strength"]) + 1, 35, 95)
			msg = "คุมซ้อมเกมรับและยืนโซนสำเร็จ! (Defense +2, พลังทีม +1)"
		_:
			for npc: Dictionary in cast:
				if npc.get("role", "") == "TEAMMATE":
					npc["morale"] = clampi(int(npc.get("morale", 60)) + 10, 0, 100)
					npc["trust"] = clampi(int(npc["trust"]) + 5, -100, 100)
			msg = "ซ้อมจูนทีมเวิร์กในห้องแต่งตัวสำเร็จ! (ขวัญกำลังใจและ Trust ลูกทีมทุกคนเพิ่มขึ้น)"
	AudioManager.play_sfx("sfx_whistle")
	advance_time_slot(1)
	return {"ok": true, "message": msg}


func toggle_squad_starter(npc_id: String) -> Dictionary:
	if role != "coach":
		return {"ok": false, "message": "เฉพาะโหมดโค้ชเท่านั้นที่จัดตัวจริง-สำรองได้"}
	var npc: Dictionary = get_npc(npc_id)
	if npc.is_empty() or npc.get("role", "") != "TEAMMATE":
		return {"ok": false, "message": "ไม่พบนักเตะในทีม"}
	var now_starter: bool = not bool(npc.get("is_starter", false))
	npc["is_starter"] = now_starter
	if now_starter:
		npc["trust"] = clampi(int(npc["trust"]) + 6, -100, 100)
		npc["morale"] = clampi(int(npc.get("morale", 60)) + 6, 0, 100)
	else:
		npc["trust"] = clampi(int(npc["trust"]) - 8, -100, 100)
		npc["morale"] = clampi(int(npc.get("morale", 60)) - 10, 0, 100)
	AudioManager.play_sfx("sfx_click")
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "%s ถูกจัดเป็น %s (%s)" % [npc["name"], "ตัวจริง" if now_starter else "ตัวสำรอง", "+ใจลูกทีม" if now_starter else "เจ้าตัวไม่พอใจที่โดนดรอป!"]}


func scout_player(scout_id: String) -> Dictionary:
	if role != "coach":
		return {"ok": false, "message": "เฉพาะโหมดโค้ชเท่านั้นที่สั่งส่งแมวมองได้"}
	var cost: int = 250
	var club: Dictionary = get_current_club()
	if int(club["club_cash"]) < cost:
		return {"ok": false, "message": "งบแมวมองของสโมสรไม่พอ (ต้องการ %d)" % cost}
	for p: Dictionary in scout_pool:
		if str(p["id"]) == scout_id:
			club["club_cash"] = int(club["club_cash"]) - cost
			p["scouted"] = true
			AudioManager.play_sfx("sfx_click")
			EventBus.stats_updated.emit()
			return {"ok": true, "message": "แมวมองรายงานผล %s แล้ว! พลังจริง %d นิสัย: %s" % [p["name"], p["overall"], ", ".join(p["traits"])]}
	return {"ok": false, "message": "ไม่พบนักเตะ"}


func sign_scouted_player(scout_id: String) -> Dictionary:
	## Inter-Role Link (Coach -> Board): Coach proposes transfer; Board checks trust & budget!
	if role != "coach":
		return {"ok": false, "message": "เฉพาะโหมดโค้ชเท่านั้นที่เสนอซื้อตัวนักเตะจากแมวมองได้"}
	var club: Dictionary = get_current_club()
	var board: Dictionary = get_npc("npc_board")
	if not board.is_empty() and int(board.get("trust", 15)) < -15:
		AudioManager.play_sfx("sfx_gift_reject")
		return {"ok": false, "message": "บอร์ดบริหารปฏิเสธคำขอซื้อตัว! ความสัมพันธ์ของคุณกับบอร์ดต่ำเกินไป"}

	for i in range(scout_pool.size()):
		var p: Dictionary = scout_pool[i]
		if str(p["id"]) == scout_id:
			var fee: int = int(p["value"])
			if int(club["club_cash"]) < fee:
				return {"ok": false, "message": "บอร์ดไม่อนุมัติเพราะงบสโมสรไม่พอ! (ค่าตัว %d, งบ %d)" % [fee, int(club["club_cash"])]}
			club["club_cash"] = int(club["club_cash"]) - fee
			club["weekly_wage_bill"] = int(club["weekly_wage_bill"]) + int(p["wage"])
			club["strength"] = clampi(int(club["strength"]) + 2, 38, 95)
			var new_tm: Dictionary = p.duplicate(true)
			new_tm["id"] = "tm_signed_%d" % _rng.randi_range(100, 999)
			new_tm["role"] = "TEAMMATE"
			new_tm["trust"] = 28
			new_tm["closeness"] = 16
			new_tm["respect"] = 28
			new_tm["morale"] = 80
			new_tm["is_starter"] = true
			new_tm["contract_years"] = 3
			new_tm["instruction"] = "balanced"
			new_tm["sprite_key"] = "teammate_a"
			cast.append(new_tm)
			scout_pool.remove_at(i)
			AudioManager.play_sfx("sfx_gift_love")
			add_news("บอร์ดอนุมัติคำขอโค้ช! เซ็นสัญญาคว้าตัว %s (OVR %d) ค่าตัว %d!" % [new_tm["name"], new_tm["overall"], fee])
			EventBus.stats_updated.emit()
			return {"ok": true, "message": "บอร์ดอนุมัติงบ! เซ็นสัญญา %s เข้าทีมสำเร็จ!" % new_tm["name"]}
	return {"ok": false, "message": "ไม่พบนักเตะในตลาด"}


func request_board_extra_budget() -> Dictionary:
	## Inter-Role Link (Coach -> Board)
	if role != "coach":
		return {"ok": false, "message": "เฉพาะโหมดโค้ชเท่านั้นที่ของบเสริมทัพจากบอร์ดได้"}
	var board: Dictionary = get_npc("npc_board")
	var club: Dictionary = get_current_club()
	if not board.is_empty() and int(board.get("trust", 0)) >= 20:
		club["club_cash"] = int(club["club_cash"]) + 2200
		board["trust"] = clampi(int(board["trust"]) - 10, -100, 100)
		AudioManager.play_sfx("sfx_coins")
		add_news("บอร์ดเชื่อใจโค้ช! อัดฉีดงบเสริมทัพเพิ่ม +2,200 บาท")
		EventBus.stats_updated.emit()
		return {"ok": true, "message": "บอร์ดอนุมัติอัดฉีดงบเสริมทัพ +2,200 บาท!"}
	AudioManager.play_sfx("sfx_gift_reject")
	return {"ok": false, "message": "บอร์ดปฏิเสธ! ต้องสร้างความไว้ใจ (Trust ≥ 20) กับบอร์ดก่อนขอเพิ่มงบ"}


# --- 3. BOARD ROLE ACTIONS (Club Finances, Stadium, Contracts, Sell, Hire/Fire Coach) ---

func sell_squad_player(npc_id: String) -> Dictionary:
	if role != "board":
		return {"ok": false, "message": "เฉพาะโหมดบอร์ดบริหารเท่านั้นที่มีอำนาจขายนักเตะออกจากสโมสร"}
	var club: Dictionary = get_current_club()
	for i in range(cast.size()):
		var n: Dictionary = cast[i]
		if str(n["id"]) == npc_id and n.get("role", "") == "TEAMMATE":
			var fee: int = int(n.get("value", 2500))
			club["club_cash"] = int(club["club_cash"]) + fee
			club["weekly_wage_bill"] = maxi(600, int(club["weekly_wage_bill"]) - int(n.get("wage", 250)))
			var sold_name: String = str(n["name"])
			cast.remove_at(i)
			# Inter-Role Consequence: Selling a player upsets Coach & remaining squad!
			var coach: Dictionary = get_npc("npc_coach")
			if not coach.is_empty():
				coach["respect"] = clampi(int(coach["respect"]) - 10, -100, 100)
				coach["trust"] = clampi(int(coach["trust"]) - 8, -100, 100)
			for other: Dictionary in cast:
				if other.get("role", "") == "TEAMMATE":
					other["trust"] = clampi(int(other["trust"]) - 5, -100, 100)
			AudioManager.play_sfx("sfx_coins")
			add_news("บอร์ดขาย %s ออกจากทีม รับเงิน +%d (โค้ชและห้องแต่งตัวไม่พอใจ!)" % [sold_name, fee])
			EventBus.stats_updated.emit()
			return {"ok": true, "message": "ขาย %s รับเงินเข้าสโมสร +%d (ผลตามมา: โค้ช -10 ความเคารพ)" % [sold_name, fee]}
	return {"ok": false, "message": "ไม่สามารถขายตัวละครนี้ได้"}


func upgrade_stadium() -> Dictionary:
	if role != "board":
		return {"ok": false, "message": "เฉพาะโหมดบอร์ดบริหารเท่านั้นที่อนุมัติงบอัปเกรดสนามได้"}
	var club: Dictionary = get_current_club()
	var lv: int = int(club.get("stadium_level", 1))
	if lv >= 6:
		return {"ok": false, "message": "สนามอยู่ในระดับสูงสุดแล้ว!"}
	var cost: int = 3500 * lv
	if int(club["club_cash"]) < cost:
		return {"ok": false, "message": "งบสโมสรไม่พออัปเกรดสนาม (ต้องการ %d)" % cost}
	club["club_cash"] = int(club["club_cash"]) - cost
	club["stadium_level"] = lv + 1
	club["fan_loyalty"] = clampi(int(club["fan_loyalty"]) + 10, 0, 100)
	var coach: Dictionary = get_npc("npc_coach")
	if not coach.is_empty():
		coach["respect"] = clampi(int(coach["respect"]) + 10, -100, 100)
	AudioManager.play_sfx("sfx_gift_love")
	add_news("บอร์ดอัปเกรดสนามและศูนย์ฝึกเป็น Lv.%d! รายได้ตั๋วและกำลังใจโค้ชพุ่งสูง" % (lv + 1))
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "อัปเกรดสนามเป็นระดับ %d สำเร็จ! (+10 แฟนบอล, +10 ความเคารพจากโค้ช)" % (lv + 1)}


func replace_head_coach() -> Dictionary:
	if role != "board":
		return {"ok": false, "message": "เฉพาะโหมดบอร์ดบริหารเท่านั้นที่ปลด/จ้างหัวหน้าโค้ชได้"}
	var club: Dictionary = get_current_club()
	var severance: int = 1800
	if int(club["club_cash"]) < severance:
		return {"ok": false, "message": "งบสโมสรไม่พอจ่ายค่าชดเชยปลดโค้ช (ต้องการ %d)" % severance}
	club["club_cash"] = int(club["club_cash"]) - severance
	var coach: Dictionary = get_npc("npc_coach")
	var new_names: Array[String] = ["โค้ชกิตติศักดิ์", "โค้ชสุรชัย", "โค้ชมาร์ติน", "โค้ชเรืองฤทธิ์", "โค้ชไพศาล"]
	var picked: String = new_names[_rng.randi_range(0, new_names.size() - 1)]
	if not coach.is_empty():
		coach["name"] = "%s (หัวหน้าโค้ชคนใหม่)" % picked
		coach["trust"] = 35
		coach["respect"] = 35
		coach["closeness"] = 20
		coach["angry_days"] = 0
	club["strength"] = clampi(int(club["strength"]) + 2, 38, 95)
	AudioManager.play_sfx("sfx_whistle")
	add_news("บอร์ดสั่งปลดโค้ชเก่า (จ่ายชดเชย %d) และแต่งตั้ง %s เข้าคุมทัพ!" % [severance, picked])
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "แต่งตั้ง %s เข้าคุมทีมแทนเรียบร้อย! (จ่ายค่าชดเชย %d, พลังทีม +2)" % [picked, severance]}


func pay_team_bonus() -> Dictionary:
	if role != "board":
		return {"ok": false, "message": "เฉพาะโหมดบอร์ดบริหารเท่านั้นที่อัดฉีดโบนัสทั้งทีมได้"}
	var club: Dictionary = get_current_club()
	var cost: int = 1000
	if int(club["club_cash"]) < cost:
		return {"ok": false, "message": "งบสโมสรไม่พออัดฉีดโบนัส (ต้องการ %d)" % cost}
	club["club_cash"] = int(club["club_cash"]) - cost
	for npc: Dictionary in cast:
		if npc.get("role", "") == "TEAMMATE" or npc.get("role", "") == "COACH":
			npc["trust"] = clampi(int(npc["trust"]) + 10, -100, 100)
			npc["morale"] = clampi(int(npc.get("morale", 60)) + 14, 0, 100)
	AudioManager.play_sfx("sfx_gift_love")
	add_news("บอร์ดอัดฉีดโบนัสพิเศษ 1,000 บาท! โค้ชและนักเตะทั้งทีมฮึกเหิมสุดขีด")
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "อัดฉีดโบนัสทีม 1,000 บาทสำเร็จ! (+10 Trust และ +14 Morale ทั้งทีมและโค้ช)"}


func do_board_sponsor_pitch() -> Dictionary:
	if role != "board":
		return {"ok": false, "message": "เฉพาะโหมดบอร์ดบริหารเท่านั้น"}
	if energy < 20:
		return {"ok": false, "message": "คุณเหนื่อยเกินไป! พักผ่อนก่อนออกไปเจรจาธุรกิจ"}
	var club: Dictionary = get_current_club()
	var deal: int = 900 + int(club.get("stadium_level", 1)) * 320
	club["club_cash"] = int(club["club_cash"]) + deal
	personal_cash += 260
	energy = clampi(energy - 20, 0, 100)
	hunger = clampi(hunger - 12, 0, 100)
	AudioManager.play_sfx("sfx_coins")
	add_news("บอร์ดปิดดีลสปอนเซอร์ในเมืองสำเร็จ! (+%d เข้าสโมสร, +260 เบี้ยเลี้ยงส่วนตัว)" % deal)
	advance_time_slot(1)
	return {"ok": true, "message": "ปิดดีลสปอนเซอร์สำเร็จ! งบสโมสร +%d และเบี้ยเลี้ยงส่วนตัว +260 บาท" % deal}


func transfer_to_club(new_club_id: String) -> Dictionary:
	## Moves the player/coach/board to another club (and switches city theme, housing cost, and cast!)
	if not clubs_by_id.has(new_club_id):
		return {"ok": false, "message": "ไม่พบสโมสรเป้าหมาย"}
	current_club_id = new_club_id
	var club: Dictionary = get_current_club()
	cast = CharacterGenerator.generate_club_cast(club, _rng.randi(), role)
	bill_breakdown = EconomyEngine.compute_weekly_personal_bills(get_current_city(), housing_index)
	add_news("ย้ายสโมสรสู่ %s เมือง %s (ดิวิชั่น %d)!" % [club["name"], get_current_city()["name"], int(club["division"])])
	EventBus.club_changed.emit(current_club_id, str(club["city_id"]))
	EventBus.stats_updated.emit()
	return {"ok": true, "message": "ย้ายสู่ %s เมือง %s สำเร็จ!" % [club["name"], get_current_city()["name"]]}


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"role": role,
		"player_name": player_name,
		"age": age,
		"season": season,
		"week": week,
		"day_in_week": day_in_week,
		"time_slot": time_slot,
		"match_played_this_week": match_played_this_week,
		"pace": pace,
		"shooting": shooting,
		"passing": passing,
		"stamina_stat": stamina_stat,
		"defending": defending,
		"boots_level": boots_level,
		"career_matches": career_matches,
		"career_goals": career_goals,
		"career_assists": career_assists,
		"win_streak": win_streak,
		"hunger": hunger,
		"energy": energy,
		"hygiene": hygiene,
		"morale": morale,
		"fitness": fitness,
		"personal_cash": personal_cash,
		"housing_index": housing_index,
		"days_since_family": days_since_family,
		"unpaid_bills": unpaid_bills,
		"bill_breakdown": bill_breakdown,
		"power_outage": power_outage,
		"water_outage": water_outage,
		"rent_overdue_weeks": rent_overdue_weeks,
		"gift_inventory": gift_inventory,
		"clubs": clubs,
		"current_club_id": current_club_id,
		"fixtures": fixtures,
		"cast": cast,
		"scout_pool": scout_pool,
		"tactics": tactics,
		"pending_dilemma": pending_dilemma,
		"news_feed": news_feed,
	}


func from_dict(data: Dictionary) -> bool:
	if data.is_empty() or not data.has("current_club_id"):
		return false
	role = str(data.get("role", "player"))
	player_name = str(data.get("player_name", "ต้นกล้า อรุณ"))
	age = int(data.get("age", 18))
	season = int(data.get("season", 1))
	week = int(data.get("week", 1))
	day_in_week = int(data.get("day_in_week", 1))
	time_slot = int(data.get("time_slot", 0))
	match_played_this_week = bool(data.get("match_played_this_week", false))
	pace = int(data.get("pace", 60))
	shooting = int(data.get("shooting", 60))
	passing = int(data.get("passing", 60))
	stamina_stat = int(data.get("stamina_stat", 60))
	defending = int(data.get("defending", 55))
	boots_level = int(data.get("boots_level", 0))
	career_matches = int(data.get("career_matches", 0))
	career_goals = int(data.get("career_goals", 0))
	career_assists = int(data.get("career_assists", 0))
	win_streak = int(data.get("win_streak", 0))
	hunger = int(data.get("hunger", 80))
	energy = int(data.get("energy", 80))
	hygiene = int(data.get("hygiene", 80))
	morale = int(data.get("morale", 70))
	fitness = int(data.get("fitness", 75))
	personal_cash = int(data.get("personal_cash", 1000))
	housing_index = int(data.get("housing_index", 0))
	days_since_family = int(data.get("days_since_family", 0))
	unpaid_bills = int(data.get("unpaid_bills", 0))
	bill_breakdown = data.get("bill_breakdown", {})
	power_outage = bool(data.get("power_outage", false))
	water_outage = bool(data.get("water_outage", false))
	rent_overdue_weeks = int(data.get("rent_overdue_weeks", 0))

	gift_inventory.clear()
	for g in data.get("gift_inventory", []):
		gift_inventory.append(str(g))

	clubs.clear()
	clubs_by_id.clear()
	for c in data.get("clubs", []):
		var cd: Dictionary = c
		clubs.append(cd)
		clubs_by_id[str(cd["id"])] = cd

	current_club_id = str(data.get("current_club_id", ""))

	# Restore integer keys for fixtures (JSON serializes int keys as strings)
	fixtures.clear()
	var raw_fix: Dictionary = data.get("fixtures", {})
	for k in raw_fix.keys():
		fixtures[int(k)] = raw_fix[k]

	cast.clear()
	for n in data.get("cast", []):
		cast.append(n)

	scout_pool.clear()
	for s in data.get("scout_pool", []):
		scout_pool.append(s)

	tactics = data.get("tactics", tactics)
	pending_dilemma = data.get("pending_dilemma", {})
	news_feed.clear()
	for line in data.get("news_feed", []):
		news_feed.append(str(line))

	is_active = true
	EventBus.stats_updated.emit()
	return true
