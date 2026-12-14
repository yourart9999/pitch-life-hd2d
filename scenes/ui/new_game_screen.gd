extends Control
## New Career Setup Screen: Choose 1 of 3 Roles (Player / Coach / Board),
## pick any of the 120 clubs across 6 Divisions & 10 Cities, or Random Club!

var _selected_role: String = "player"
var _selected_div: int = 6
var _selected_club_id: String = ""
var _all_clubs: Array[Dictionary] = []

var _role_btns: Dictionary = {}
var _div_btns: Array[Button] = []
var _club_list: VBoxContainer
var _info_lbl: Label
var _name_input: LineEdit


func _ready() -> void:
	_all_clubs = WorldData.build_120_clubs()
	_build_ui()
	_select_role("player")
	_select_division(6)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.12, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 16)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)
	var back := UIFactory.make_button("← กลับ", Color(0.24, 0.28, 0.38), 44, 16)
	back.custom_minimum_size = Vector2(100, 44)
	back.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
	hdr.add_child(back)
	var title := UIFactory.make_label("สร้างอาชีพใหม่ — เลือกบทบาท & สโมสร (6 ดิวิชั่น 120 ทีม • 10 เมือง)", 22, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	# Step 1: 3 Role Cards
	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 10)
	root_v.add_child(role_row)

	var roles: Array[Dictionary] = [
		{"id": "player", "title": "1. โหมดนักเตะ (Player)\nตื่นนอน ซ้อม แข่ง 2.5D ปั้นอาชีพ", "col": UIFactory.COL_GREEN},
		{"id": "coach", "title": "2. โหมดโค้ช (Coach)\nวางแท็กติก แมวมอง ซื้อขาย + ใช้ชีวิต", "col": UIFactory.COL_BLUE},
		{"id": "board", "title": "3. โหมดบอร์ดบริหาร (Board)\nคุมงบ ต่อรองสัญญา ทุกการเลือกมีผลใหญ่", "col": Color(0.76, 0.44, 0.16)},
	]
	for r: Dictionary in roles:
		var b := UIFactory.make_button(str(r["title"]), r["col"], 64, 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rid: String = str(r["id"])
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_select_role(rid)
		)
		_role_btns[rid] = b
		role_row.add_child(b)

	# Name + Random Club Row
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	root_v.add_child(name_row)

	name_row.add_child(UIFactory.make_label("ชื่อของคุณ:", 16, UIFactory.COL_TEXT))
	_name_input = LineEdit.new()
	_name_input.text = "ต้นกล้า อรุณ"
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(200, 44)
	_name_input.add_theme_font_size_override("font_size", 16)
	name_row.add_child(_name_input)

	var rand_btn := UIFactory.make_button("🎲 สุ่มสโมสรเข้าเล่น!", Color(0.56, 0.28, 0.78), 44, 16)
	rand_btn.custom_minimum_size = Vector2(210, 44)
	rand_btn.pressed.connect(_pick_random_club)
	name_row.add_child(rand_btn)

	# Division Selector Tabs (1..6)
	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	root_v.add_child(div_row)
	for d in range(1, 7):
		var db := UIFactory.make_button("ดิวิชั่น %d" % d, Color(0.20, 0.28, 0.42), 40, 15)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d_val: int = d
		db.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_select_division(d_val)
		)
		_div_btns.append(db)
		div_row.add_child(db)

	# Main Split: Club List (Left) + Club & City Preview (Right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.4
	body.add_child(scroll)

	_club_list = VBoxContainer.new()
	_club_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_club_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_club_list)

	var preview_card := PanelContainer.new()
	preview_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_card.size_flags_stretch_ratio = 1.0
	preview_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_GOLD, 14, 16))
	body.add_child(preview_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	preview_card.add_child(pv)

	_info_lbl = UIFactory.make_label("เลือกสโมสรทางซ้าย หรือกดปุ่มสุ่มทีม", 16, UIFactory.COL_TEXT)
	_info_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(_info_lbl)

	var start_btn := UIFactory.make_button("⚽ เริ่มต้นชีวิตลูกหนัง!", UIFactory.COL_GREEN, 56, 20)
	start_btn.pressed.connect(_start_career)
	pv.add_child(start_btn)


func _select_role(r: String) -> void:
	_selected_role = r
	match r:
		"coach":
			_name_input.text = "โค้ชภาคิน"
		"board":
			_name_input.text = "ผอ.ปฐพี"
		_:
			_name_input.text = "ต้นกล้า อรุณ"
	for k: String in _role_btns.keys():
		var b: Button = _role_btns[k]
		b.modulate = Color(1.0, 1.0, 1.0, 1.0) if k == r else Color(0.62, 0.66, 0.74, 0.85)
	_refresh_preview()


func _select_division(div_num: int) -> void:
	_selected_div = div_num
	for i in range(_div_btns.size()):
		_div_btns[i].modulate = Color(1.0, 0.92, 0.55) if (i + 1 == div_num) else Color(0.72, 0.76, 0.84)
	for child in _club_list.get_children():
		child.queue_free()

	var first_id: String = ""
	for c: Dictionary in _all_clubs:
		if int(c["division"]) != div_num:
			continue
		if first_id == "":
			first_id = str(c["id"])
		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var col := Color.html(str(c["primary_color"]))
		var txt: String = "%s  |  เมือง%s  |  พลัง %d  |  ค่าเหนื่อย %d/ส." % [
			c["name"], city["name"], int(c["strength"]), int(c["player_weekly_wage"])
		]
		var btn := UIFactory.make_button(txt, col.darkened(0.25), 46, 15)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cid: String = str(c["id"])
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_selected_club_id = cid
			_refresh_preview()
		)
		_club_list.add_child(btn)

	if _selected_club_id == "" or not _is_club_in_div(_selected_club_id, div_num):
		_selected_club_id = first_id
	_refresh_preview()


func _is_club_in_div(cid: String, div_num: int) -> bool:
	for c: Dictionary in _all_clubs:
		if str(c["id"]) == cid and int(c["division"]) == div_num:
			return true
	return false


func _pick_random_club() -> void:
	AudioManager.play_sfx("sfx_coins")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pick: Dictionary = _all_clubs[rng.randi_range(0, _all_clubs.size() - 1)]
	_selected_club_id = str(pick["id"])
	_select_division(int(pick["division"]))


func _refresh_preview() -> void:
	var club: Dictionary = {}
	for c: Dictionary in _all_clubs:
		if str(c["id"]) == _selected_club_id:
			club = c
			break
	if club.is_empty():
		return
	var city: Dictionary = WorldData.get_city_by_id(str(club["city_id"]))
	var role_desc: String = "นักเตะ (เล่นเองทั้งในและนอกสนาม)" if _selected_role == "player" else ("โค้ช (วางแท็กติก แมวมอง ซื้อขาย + ใช้ชีวิต)" if _selected_role == "coach" else "บอร์ดบริหาร (คุมงบ ต่อรองสัญญา ทุกการเลือกมีผลใหญ่)")
	_info_lbl.text = "สโมสรที่เลือก: %s\n%s\n\nเมือง: %s\n%s\n\n• พลังทีมรวม: %d | ระดับสนาม: Lv.%d\n• งบสโมสร: %d บาท (หนี้: %d)\n• ค่าเหนื่อยฐาน: %d บาท/สัปดาห์\n• ค่าเช่าเริ่มต้นของเมืองนี้: %d บาท/สัปดาห์\n• งานเสริมประจำเมือง: %s (+%d)\n\nบทบาท: %s" % [
		club["name"],
		WorldData.DIVISION_NAMES[int(club["division"]) - 1],
		city["name"],
		city["desc"],
		int(club["strength"]),
		int(club["stadium_level"]),
		int(club["club_cash"]),
		int(club["debt"]),
		int(club["player_weekly_wage"]),
		int(city["rent_base"]),
		city["side_job_name"],
		int(city["side_job_pay"]),
		role_desc,
	]


func _start_career() -> void:
	AudioManager.play_sfx("sfx_whistle")
	GameState.start_new_career(_selected_role, _selected_club_id, _name_input.text)
	get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
