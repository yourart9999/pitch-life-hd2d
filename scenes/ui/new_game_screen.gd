extends Control
## Redesigned New Career Setup Screen:
## Clearly separates the 3 Roles (color-coded cards + exact Role Scope & Inter-Role Links)
## before selecting from 6 Divisions x 20 Clubs (120 Clubs across 10 Cities) or Random Club.

var _selected_role: String = "player"
var _selected_div: int = 6
var _selected_club_id: String = ""
var _all_clubs: Array[Dictionary] = []

var _role_btns: Dictionary = {}
var _div_btns: Array[Button] = []
var _club_list: VBoxContainer
var _role_scope_lbl: Label
var _role_scope_card: PanelContainer
var _info_lbl: Label
var _name_input: LineEdit
var _start_btn: Button


func _ready() -> void:
	_all_clubs = WorldData.build_120_clubs()
	_build_ui()
	_select_role("player")
	_select_division(6)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.045, 0.065, 0.115, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 14)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)
	var back := UIFactory.make_button("← กลับ", Color(0.22, 0.28, 0.38), 44, 15)
	back.custom_minimum_size = Vector2(96, 44)
	back.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
	hdr.add_child(back)
	var title := UIFactory.make_label("เลือกบทบาท & สโมสรเริ่มต้น (3 โหมดแยกหน้าที่ชัดเจน • 6 ดิวิชั่น 120 ทีม • 10 เมือง)", 20, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	# 3 Distinct Color-Coded Role Selector Cards
	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 10)
	root_v.add_child(role_row)

	for rid: String in ["player", "coach", "board"]:
		var prof: Dictionary = RoleSystem.get_role_profile(rid)
		var b := UIFactory.make_button("[%s] %s\n%s" % [prof["badge"], prof["title"], prof["summary"]], prof["accent"], 68, 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var r_key: String = rid
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_select_role(r_key)
		)
		_role_btns[rid] = b
		role_row.add_child(b)

	# Name + Random Club Row
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	root_v.add_child(name_row)

	name_row.add_child(UIFactory.make_label("ชื่อตัวละคร:", 15, UIFactory.COL_TEXT))
	_name_input = LineEdit.new()
	_name_input.text = "ต้นกล้า อรุณ"
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(180, 44)
	_name_input.add_theme_font_size_override("font_size", 16)
	name_row.add_child(_name_input)

	var rand_btn := UIFactory.make_button("🎲 สุ่มสโมสรเข้าเล่น!", Color(0.52, 0.28, 0.78), 44, 15)
	rand_btn.custom_minimum_size = Vector2(195, 44)
	rand_btn.pressed.connect(_pick_random_club)
	name_row.add_child(rand_btn)

	# Division Selector Tabs (1..6)
	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	root_v.add_child(div_row)
	for d in range(1, 7):
		var db := UIFactory.make_button("ดิวิชั่น %d" % d, Color(0.18, 0.26, 0.40), 38, 14)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d_val: int = d
		db.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_select_division(d_val)
		)
		_div_btns.append(db)
		div_row.add_child(db)

	# Main Split: Club List (Left) + Role Boundaries & Club Preview (Right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.25
	body.add_child(scroll)

	_club_list = VBoxContainer.new()
	_club_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_club_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_club_list)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_stretch_ratio = 1.15
	right_v.add_theme_constant_override("separation", 10)
	body.add_child(right_v)

	# Explicit Role Scope & Inter-Role Connection Card!
	_role_scope_card = PanelContainer.new()
	_role_scope_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_CARD, UIFactory.COL_GREEN, 12, 12))
	right_v.add_child(_role_scope_card)
	_role_scope_lbl = UIFactory.make_label("", 13, UIFactory.COL_TEXT)
	_role_scope_card.add_child(_role_scope_lbl)

	# Club & City Preview Card
	var preview_card := PanelContainer.new()
	preview_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, UIFactory.COL_GOLD, 12, 12))
	right_v.add_child(preview_card)
	_info_lbl = UIFactory.make_label("", 14, UIFactory.COL_TEXT)
	preview_card.add_child(_info_lbl)

	_start_btn = UIFactory.make_button("⚽ เริ่มต้นอาชีพ!", UIFactory.COL_GREEN, 54, 19)
	_start_btn.pressed.connect(_start_career)
	right_v.add_child(_start_btn)


func _select_role(r: String) -> void:
	_selected_role = r
	var prof: Dictionary = RoleSystem.get_role_profile(r)
	match r:
		"coach":
			_name_input.text = "โค้ชภาคิน"
		"board":
			_name_input.text = "ผอ.ปฐพี"
		_:
			_name_input.text = "ต้นกล้า อรุณ"

	for k: String in _role_btns.keys():
		var b: Button = _role_btns[k]
		b.modulate = Color(1.0, 1.0, 1.0, 1.0) if k == r else Color(0.56, 0.60, 0.70, 0.80)

	_role_scope_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(prof["accent_soft"], prof["accent"], 12, 12))
	var owns: Array = prof["owns"]
	var owns_txt: String = "• " + "\n• ".join(owns)
	_role_scope_lbl.text = "ขอบเขตอำนาจในโหมด [%s — %s]:\n%s\n\n🔗 ความเชื่อมโยงกับอีก 2 โหมด:\n%s" % [
		prof["badge"], prof["title"], owns_txt, prof["links"]
	]
	_start_btn.text = "⚽ เริ่มเล่นโหมด %s!" % prof["title"]
	_refresh_preview()


func _select_division(div_num: int) -> void:
	_selected_div = div_num
	for i in range(_div_btns.size()):
		_div_btns[i].modulate = Color(1.0, 0.94, 0.55) if (i + 1 == div_num) else Color(0.70, 0.74, 0.82)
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
		var btn := UIFactory.make_button(txt, col.darkened(0.25), 44, 14)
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
	var club_line: String = "• งบสโมสร: %d บ. (หนี้: %d) | สนาม Lv.%d" % [int(club["club_cash"]), int(club["debt"]), int(club["stadium_level"])]
	if _selected_role == "player":
		club_line = "• ค่าเหนื่อยเริ่มต้นของคุณ: %d บ./สัปดาห์ | สนาม Lv.%d" % [int(club["player_weekly_wage"]), int(club["stadium_level"])]
	_info_lbl.text = "สโมสร: %s (%s)\nเมือง: %s — %s\n• พลังทีม: %d | %s\n• ค่าเช่าเริ่มต้นเมืองนี้: %d บ./ส. | งานเสริม: %s (+%d)" % [
		club["name"], WorldData.DIVISION_NAMES[int(club["division"]) - 1],
		city["name"], city["desc"],
		int(club["strength"]), club_line,
		int(city["rent_base"]), city["side_job_name"], int(city["side_job_pay"])
	]


func _start_career() -> void:
	AudioManager.play_sfx("sfx_whistle")
	GameState.start_new_career(_selected_role, _selected_club_id, _name_input.text)
	get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
