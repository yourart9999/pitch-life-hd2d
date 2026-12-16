extends Control
## FC 26 x HD-2D 2-Step Career Setup Wizard with Always-Visible Sticky Bottom Footer.
## Step 1: Select Role (Player / Coach / Board) with clear role duties & inter-role links.
## Step 2: Set Character Name, Division (D1-D6), and Club (120 Clubs across 10 Cities) or Random Club.

const DEFAULT_NAMES: Dictionary = {
	"player": "ต้นกล้า อรุณ",
	"coach": "โค้ชภาคิน",
	"board": "ผอ.ปฐพี",
}

var _current_step: int = 1
var _selected_role: String = "player"
var _selected_div: int = 6
var _selected_club_id: String = ""
var _all_clubs: Array[Dictionary] = []

var _step_pill_lbl: Label
var _role_badge_holder: HBoxContainer
var _step1_box: VBoxContainer
var _step2_box: VBoxContainer

var _role_cards: Dictionary = {}
var _role_select_btns: Dictionary = {}
var _div_btns: Array[Button] = []
var _club_btns: Dictionary = {}
var _club_list: VBoxContainer
var _preview_box: VBoxContainer
var _name_input: LineEdit

var _footer_back_btn: Button
var _summary_lbl: Label
var _next_step_btn: Button
var _start_btn: Button


func _ready() -> void:
	_all_clubs = WorldData.build_120_clubs()
	_build_ui()
	_select_role("player", false)
	_select_division(6)
	_set_step(1, false)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UITokens.BG_OBSIDIAN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 14)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	# 1. Compact Top Header Bar (~52px)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var back_title_btn := UIFactory.make_button("กลับหน้าหลัก", Color(0.22, 0.28, 0.38), 48, 15, "back")
	back_title_btn.name = "HeaderBackButton"
	back_title_btn.custom_minimum_size = Vector2(156, 48)
	back_title_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_title_btn.pressed.connect(_go_to_title)
	hdr.add_child(back_title_btn)

	var step_pill := PanelContainer.new()
	step_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	step_pill.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, UITokens.BORDER_STRONG, 12, 8, false, 1))
	hdr.add_child(step_pill)

	var step_pill_h := HBoxContainer.new()
	step_pill_h.alignment = BoxContainer.ALIGNMENT_CENTER
	step_pill_h.add_theme_constant_override("separation", 8)
	step_pill.add_child(step_pill_h)

	var step_ic := UIFactory.make_icon_rect("ball", 16)
	step_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	step_pill_h.add_child(step_ic)

	_step_pill_lbl = UIFactory.make_label("ขั้นตอน 1/2: เลือกบทบาท", 15, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	_step_pill_lbl.clip_text = true
	_step_pill_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	step_pill_h.add_child(_step_pill_lbl)

	_role_badge_holder = HBoxContainer.new()
	_role_badge_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_role_badge_holder)

	# 2. Middle Content Area (SIZE_EXPAND_FILL, clip_contents = true)
	var content_area := Control.new()
	content_area.name = "WizardContentArea"
	content_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_area.clip_contents = true
	root_v.add_child(content_area)

	_build_step1(content_area)
	_build_step2(content_area)

	# 3. Sticky Bottom Footer Bar (sibling of content_area, OUTSIDE any ScrollContainer)
	var footer_panel := PanelContainer.new()
	footer_panel.name = "StickyBottomFooter"
	footer_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, UITokens.BORDER_STRONG, 12, 10, true, 1))
	root_v.add_child(footer_panel)

	var footer_h := HBoxContainer.new()
	footer_h.add_theme_constant_override("separation", 12)
	footer_panel.add_child(footer_h)

	_footer_back_btn = UIFactory.make_button("← ย้อนกลับ", Color(0.22, 0.28, 0.38), 48, 15, "back")
	_footer_back_btn.name = "FooterBackButton"
	_footer_back_btn.custom_minimum_size = Vector2(148, 48)
	_footer_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer_back_btn.pressed.connect(_on_footer_back_pressed)
	footer_h.add_child(_footer_back_btn)

	_summary_lbl = UIFactory.make_label("", 14, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false)
	_summary_lbl.name = "SelectionSummaryLabel"
	_summary_lbl.clip_text = true
	_summary_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer_h.add_child(_summary_lbl)

	_next_step_btn = UIFactory.make_button("ถัดไป: เลือกสโมสร", UITokens.COL_INFO, 52, 15, "play")
	_next_step_btn.name = "NextStepButton"
	_next_step_btn.custom_minimum_size = Vector2(196, 52)
	_next_step_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_step_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_tab")
		_set_step(2, true)
	)
	footer_h.add_child(_next_step_btn)

	_start_btn = UIFactory.make_button("เริ่มอาชีพ!", UITokens.COL_SUCCESS, 52, 16, "play")
	_start_btn.name = "StartCareerButton"
	_start_btn.custom_minimum_size = Vector2(180, 52)
	_start_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_start_btn.pressed.connect(_start_career)
	footer_h.add_child(_start_btn)


func _build_step1(parent: Control) -> void:
	_step1_box = VBoxContainer.new()
	_step1_box.name = "Step1RoleBox"
	_step1_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_step1_box.add_theme_constant_override("separation", 10)
	parent.add_child(_step1_box)

	var cards_row := HBoxContainer.new()
	cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 12)
	_step1_box.add_child(cards_row)

	for rid: String in ["player", "coach", "board"]:
		var theme: Dictionary = UITokens.role_theme(rid)
		var prof: Dictionary = RoleSystem.get_role_profile(rid)
		var accent: Color = theme["accent"] as Color

		var card := UIFactory.make_accent_card(accent, 14)
		card.name = "RoleCard_%s" % rid
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var r_key: String = rid
		var tap_down_pos: Array[Vector2] = [Vector2(-1.0, -1.0)]
		var handle_card_tap := func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					tap_down_pos[0] = ev.position
				elif tap_down_pos[0].x >= 0.0 and ev.position.distance_to(tap_down_pos[0]) < 14.0:
					tap_down_pos[0] = Vector2(-1.0, -1.0)
					AudioManager.play_sfx("sfx_click")
					_select_role(r_key, true)
			elif ev is InputEventScreenTouch:
				var st: InputEventScreenTouch = ev as InputEventScreenTouch
				if st.pressed:
					tap_down_pos[0] = st.position
				elif tap_down_pos[0].x >= 0.0 and st.position.distance_to(tap_down_pos[0]) < 18.0:
					tap_down_pos[0] = Vector2(-1.0, -1.0)
					AudioManager.play_sfx("sfx_click")
					_select_role(r_key, true)
		card.gui_input.connect(handle_card_tap)
		cards_row.add_child(card)
		_role_cards[rid] = card

		var card_v := VBoxContainer.new()
		card_v.mouse_filter = Control.MOUSE_FILTER_PASS
		card_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_v.add_theme_constant_override("separation", 10)
		card.add_child(card_v)

		# Hero Header: Portrait + Role Badge & Title
		var hero_h := HBoxContainer.new()
		hero_h.mouse_filter = Control.MOUSE_FILTER_PASS
		hero_h.add_theme_constant_override("separation", 10)
		card_v.add_child(hero_h)

		var portrait_frame := PanelContainer.new()
		portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		portrait_frame.add_theme_stylebox_override("panel", UIFactory.make_panel_style(theme["accent_dark"] as Color, accent, 10, 6, false, 2))
		hero_h.add_child(portrait_frame)

		var portrait := UIFactory.make_portrait_rect(str(theme["sprite_path"]), 56)
		portrait_frame.add_child(portrait)

		var hero_txt_v := VBoxContainer.new()
		hero_txt_v.mouse_filter = Control.MOUSE_FILTER_PASS
		hero_txt_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hero_txt_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hero_txt_v.add_theme_constant_override("separation", 4)
		hero_h.add_child(hero_txt_v)

		var pill := UIFactory.make_pill_badge(str(theme["badge"]), accent, str(theme["icon_key"]))
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		hero_txt_v.add_child(pill)

		var role_title := UIFactory.make_label(str(theme["title"]), 18, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false)
		role_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		role_title.clip_text = true
		role_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hero_txt_v.add_child(role_title)

		var role_sub := UIFactory.make_body_label(str(theme["subtitle"]), 13, accent.lightened(0.28))
		role_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero_txt_v.add_child(role_sub)

		# Scrollable concise role duties & mode links (short tap selects card, drag scrolls!)
		var info_scroll := ScrollContainer.new()
		info_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		info_scroll.gui_input.connect(handle_card_tap)
		card_v.add_child(info_scroll)

		var info_v := VBoxContainer.new()
		info_v.mouse_filter = Control.MOUSE_FILTER_PASS
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 6)
		info_scroll.add_child(info_v)

		var duties_hdr := HBoxContainer.new()
		duties_hdr.add_theme_constant_override("separation", 6)
		info_v.add_child(duties_hdr)
		duties_hdr.add_child(UIFactory.make_icon_rect(str(theme["icon_key"]), 14))
		duties_hdr.add_child(UIFactory.make_label("หน้าที่หลักในโหมดนี้", 13, UITokens.TEXT_PRIMARY))

		var owns: Array = prof["owns"]
		var owns_text: String = "• " + "\n• ".join(owns)
		info_v.add_child(UIFactory.make_body_label(owns_text, 13, UITokens.TEXT_MUTED))

		var sep := HSeparator.new()
		sep.modulate = Color(1.0, 1.0, 1.0, 0.25)
		info_v.add_child(sep)

		var link_hdr := HBoxContainer.new()
		link_hdr.add_theme_constant_override("separation", 6)
		info_v.add_child(link_hdr)
		link_hdr.add_child(UIFactory.make_icon_rect("team", 14))
		link_hdr.add_child(UIFactory.make_label("ความเชื่อมโยงกับอีก 2 โหมด", 13, UITokens.COL_GOLD))

		info_v.add_child(UIFactory.make_body_label(str(prof["links"]), 13, UITokens.TEXT_MUTED))

		# Card Select CTA (>= 48px)
		var sel_btn := UIFactory.make_button("เลือกบทบาทนี้", accent, 48, 15, str(theme["icon_key"]))
		sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_btn.pressed.connect(func() -> void:
			if _selected_role == r_key:
				AudioManager.play_sfx("sfx_tab")
				_set_step(2, true)
			else:
				AudioManager.play_sfx("sfx_click")
				_select_role(r_key, true)
		)
		card_v.add_child(sel_btn)
		_role_select_btns[rid] = sel_btn


func _build_step2(parent: Control) -> void:
	_step2_box = VBoxContainer.new()
	_step2_box.name = "Step2ClubBox"
	_step2_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_step2_box.add_theme_constant_override("separation", 8)
	parent.add_child(_step2_box)

	# Top Form Row: Single-line label + Fixed-height 48px LineEdit + Random Club button
	var form_row := HBoxContainer.new()
	form_row.add_theme_constant_override("separation", 10)
	_step2_box.add_child(form_row)

	var name_lbl := UIFactory.make_label("ชื่อตัวละคร:", 15, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false)
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	form_row.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.name = "NameInput"
	_name_input.text = str(DEFAULT_NAMES["player"])
	_name_input.placeholder_text = "กรอกชื่อตัวละคร..."
	_name_input.custom_minimum_size = Vector2(220, 48)
	_name_input.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.add_theme_font_size_override("font_size", 16)
	_name_input.add_theme_color_override("font_color", UITokens.TEXT_PRIMARY)
	_name_input.add_theme_color_override("font_placeholder_color", UITokens.TEXT_MUTED)
	_name_input.add_theme_stylebox_override("normal", UIFactory.make_panel_style(UITokens.BG_SURFACE, UITokens.BORDER_STRONG, 10, 10, false, 1))
	_name_input.add_theme_stylebox_override("focus", UIFactory.make_panel_style(UITokens.BG_ELEVATED, UITokens.COL_GOLD, 10, 10, false, 2))
	form_row.add_child(_name_input)

	var rand_btn := UIFactory.make_button("สุ่มสโมสร", Color(0.50, 0.28, 0.78), 48, 15, "dice")
	rand_btn.name = "RandomClubButton"
	rand_btn.custom_minimum_size = Vector2(168, 48)
	rand_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rand_btn.pressed.connect(_pick_random_club)
	form_row.add_child(rand_btn)

	# Compact D1-D6 Division Pill Bar (min_h = 48)
	var div_row := HBoxContainer.new()
	div_row.add_theme_constant_override("separation", 6)
	_step2_box.add_child(div_row)

	for d in range(1, 7):
		var db := UIFactory.make_button("ดิวิชั่น %d" % d, Color(0.18, 0.25, 0.38), 48, 14)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d_val: int = d
		db.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_tab")
			_select_division(d_val)
		)
		_div_btns.append(db)
		div_row.add_child(db)

	# Split Body: Left 20-club ScrollContainer + Right Club & City Preview ScrollContainer
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_step2_box.add_child(body)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 1.25
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(list_scroll)

	_club_list = VBoxContainer.new()
	_club_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_club_list.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_club_list)

	var preview_scroll := ScrollContainer.new()
	preview_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_scroll.size_flags_stretch_ratio = 1.0
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(preview_scroll)

	_preview_box = VBoxContainer.new()
	_preview_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_box.add_theme_constant_override("separation", 10)
	preview_scroll.add_child(_preview_box)


func _set_step(step_num: int, animate: bool) -> void:
	_current_step = clampi(step_num, 1, 2)
	_step1_box.visible = (_current_step == 1)
	_step2_box.visible = (_current_step == 2)
	_next_step_btn.visible = (_current_step == 1)
	_start_btn.visible = true

	if _current_step == 1:
		_step_pill_lbl.text = "ขั้นตอน 1/2: เลือกบทบาท"
		_footer_back_btn.text = "← ย้อนกลับ"
		if animate:
			UIFactory.animate_enter(_step1_box, 0.16)
	else:
		_step_pill_lbl.text = "ขั้นตอน 2/2: ตั้งชื่อและเลือกสโมสร"
		_footer_back_btn.text = "← ย้อนกลับ"
		_rebuild_club_list()
		_refresh_preview()
		if animate:
			UIFactory.animate_enter(_step2_box, 0.16)

	_refresh_footer_summary()


func _select_role(r: String, update_ui: bool) -> void:
	_selected_role = r
	var cur_text: String = _name_input.text.strip_edges()
	var is_default_name: bool = (cur_text == "")
	for v: String in DEFAULT_NAMES.values():
		if cur_text == v:
			is_default_name = true
			break
	if is_default_name:
		_name_input.text = str(DEFAULT_NAMES.get(r, DEFAULT_NAMES["player"]))

	# Update top-right role badge
	for child in _role_badge_holder.get_children():
		child.queue_free()
	_role_badge_holder.add_child(UIFactory.make_role_badge(r))

	# Highlight selected Role Hero Card clearly
	for rid: String in _role_cards.keys():
		var card: PanelContainer = _role_cards[rid]
		var sel_btn: Button = _role_select_btns[rid]
		var theme: Dictionary = UITokens.role_theme(rid)
		var accent: Color = theme["accent"] as Color
		var is_sel: bool = (rid == r)

		var sb := StyleBoxFlat.new()
		sb.bg_color = UITokens.BG_ELEVATED.lerp(accent, 0.18) if is_sel else UITokens.BG_CARD.lerp(accent, 0.04)
		sb.border_color = accent if is_sel else UITokens.BORDER_SUBTLE
		sb.border_width_left = 5 if is_sel else 3
		sb.border_width_top = 2 if is_sel else 1
		sb.border_width_right = 2 if is_sel else 1
		sb.border_width_bottom = 2 if is_sel else 1
		sb.set_corner_radius_all(UITokens.RADIUS_MD)
		sb.content_margin_left = 18
		sb.content_margin_right = 14
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.28) if is_sel else Color(0.0, 0.0, 0.0, 0.28)
		sb.shadow_size = 10 if is_sel else 4
		sb.shadow_offset = Vector2(0.0, 3.0)
		card.add_theme_stylebox_override("panel", sb)
		card.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_sel else Color(0.76, 0.80, 0.88, 0.90)

		if is_sel:
			sel_btn.text = "เลือกแล้ว • ไปเลือกสโมสร"
			sel_btn.icon = UITokens.get_icon("check")
		else:
			sel_btn.text = "เลือกบทบาทนี้"
			sel_btn.icon = UITokens.get_icon(str(theme["icon_key"]))

	if update_ui and _current_step == 2:
		_rebuild_club_list()
	_refresh_preview()
	_refresh_footer_summary()


func _select_division(div_num: int) -> void:
	_selected_div = clampi(div_num, 1, 6)
	for i in range(_div_btns.size()):
		var is_active: bool = (i + 1 == _selected_div)
		var btn: Button = _div_btns[i]
		btn.modulate = Color(1.0, 0.95, 0.65, 1.0) if is_active else Color(0.72, 0.78, 0.88, 0.90)
		var accent_col: Color = UITokens.COL_GOLD if is_active else Color(0.20, 0.27, 0.40)
		btn.add_theme_stylebox_override("normal", UIFactory.make_panel_style(accent_col.darkened(0.35), accent_col.lightened(0.25), 10, 8, false, 2 if is_active else 1))

	_rebuild_club_list()
	_refresh_preview()
	_refresh_footer_summary()


func _rebuild_club_list() -> void:
	for child in _club_list.get_children():
		child.queue_free()
	_club_btns.clear()

	var first_id: String = ""
	for c: Dictionary in _all_clubs:
		if int(c["division"]) != _selected_div:
			continue
		var cid: String = str(c["id"])
		if first_id == "":
			first_id = cid

		var city: Dictionary = WorldData.get_city_by_id(str(c["city_id"]))
		var primary_col := Color.html(str(c["primary_color"]))
		var secondary_col := Color.html(str(c.get("secondary_color", "f4f4f4")))
		var initials: String = _make_club_initials(str(c["name"]))

		var btn := UIFactory.make_button("", primary_col.darkened(0.42), 52, 14)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 52)
		var club_id_cap: String = cid
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			_selected_club_id = club_id_cap
			_update_club_row_highlights()
			_refresh_preview()
			_refresh_footer_summary()
		)

		var row_margin := MarginContainer.new()
		row_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_margin.add_theme_constant_override("margin_left", 10)
		row_margin.add_theme_constant_override("margin_right", 10)
		row_margin.add_theme_constant_override("margin_top", 4)
		row_margin.add_theme_constant_override("margin_bottom", 4)
		btn.add_child(row_margin)

		var row_h := HBoxContainer.new()
		row_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_h.add_theme_constant_override("separation", 10)
		row_margin.add_child(row_h)

		var crest := UIFactory.make_club_crest(primary_col, secondary_col, 32, initials)
		crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_h.add_child(crest)

		var name_v := VBoxContainer.new()
		name_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_v.add_theme_constant_override("separation", 1)
		row_h.add_child(name_v)

		var cname := UIFactory.make_label(str(c["name"]), 14, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false)
		cname.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cname.clip_text = true
		cname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_v.add_child(cname)

		var ccity := UIFactory.make_label("เมือง%s" % str(city["name"]), 12, UITokens.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
		ccity.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ccity.clip_text = true
		ccity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_v.add_child(ccity)

		var stat_txt: String = "OVR %d  •  งบ %d บ." % [int(c["strength"]), int(c["club_cash"])]
		if _selected_role == "player":
			stat_txt = "OVR %d  •  ค่าเหนื่อย %d/ส." % [int(c["strength"]), int(c["player_weekly_wage"])]
		var stat_lbl := UIFactory.make_label(stat_txt, 13, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_RIGHT, false)
		stat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stat_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_h.add_child(stat_lbl)

		_club_list.add_child(btn)
		_club_btns[cid] = btn

	if _selected_club_id == "" or not _is_club_in_div(_selected_club_id, _selected_div):
		_selected_club_id = first_id
	_update_club_row_highlights()


func _update_club_row_highlights() -> void:
	for cid: String in _club_btns.keys():
		var btn: Button = _club_btns[cid]
		var is_sel: bool = (cid == _selected_club_id)
		var club: Dictionary = _get_club_by_id(cid)
		var primary_col := Color.html(str(club.get("primary_color", "2a8bf2")))
		if is_sel:
			btn.add_theme_stylebox_override("normal", UIFactory.make_panel_style(primary_col.darkened(0.22), UITokens.COL_GOLD, 10, 6, true, 2))
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			btn.add_theme_stylebox_override("normal", UIFactory.make_panel_style(UITokens.BG_CARD.lerp(primary_col, 0.08), UITokens.BORDER_SUBTLE, 10, 6, false, 1))
			btn.modulate = Color(0.88, 0.90, 0.96, 0.94)


func _is_club_in_div(cid: String, div_num: int) -> bool:
	for c: Dictionary in _all_clubs:
		if str(c["id"]) == cid and int(c["division"]) == div_num:
			return true
	return false


func _get_club_by_id(cid: String) -> Dictionary:
	for c: Dictionary in _all_clubs:
		if str(c["id"]) == cid:
			return c
	return {}


func _make_club_initials(club_name: String) -> String:
	var parts: PackedStringArray = club_name.strip_edges().split(" ", false)
	if parts.size() >= 2:
		return (parts[0].left(1) + parts[1].left(1)).to_upper()
	return club_name.strip_edges().left(2).to_upper()


func _pick_random_club() -> void:
	AudioManager.play_sfx("sfx_click")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pick: Dictionary = _all_clubs[rng.randi_range(0, _all_clubs.size() - 1)]
	_selected_club_id = str(pick["id"])
	_select_division(int(pick["division"]))


func _refresh_preview() -> void:
	if _preview_box == null:
		return
	for child in _preview_box.get_children():
		child.queue_free()

	var club: Dictionary = _get_club_by_id(_selected_club_id)
	if club.is_empty():
		return

	var city: Dictionary = WorldData.get_city_by_id(str(club["city_id"]))
	var primary_col := Color.html(str(club["primary_color"]))
	var secondary_col := Color.html(str(club.get("secondary_color", "f4f4f4")))
	var role_theme: Dictionary = UITokens.role_theme(_selected_role)
	var role_accent: Color = role_theme["accent"] as Color
	var prof: Dictionary = RoleSystem.get_role_profile(_selected_role)

	# Club Header Card
	var head_card := UIFactory.make_accent_card(primary_col, 12)
	_preview_box.add_child(head_card)

	var head_h := HBoxContainer.new()
	head_h.add_theme_constant_override("separation", 12)
	head_card.add_child(head_h)

	var crest := UIFactory.make_club_crest(primary_col, secondary_col, 48, _make_club_initials(str(club["name"])))
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_h.add_child(crest)

	var head_v := VBoxContainer.new()
	head_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_v.add_theme_constant_override("separation", 3)
	head_h.add_child(head_v)

	var club_title := UIFactory.make_label(str(club["name"]), 18, UITokens.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false)
	club_title.clip_text = true
	club_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head_v.add_child(club_title)

	var div_idx: int = clampi(int(club["division"]) - 1, 0, WorldData.DIVISION_NAMES.size() - 1)
	head_v.add_child(UIFactory.make_body_label(str(WorldData.DIVISION_NAMES[div_idx]), 13, UITokens.COL_GOLD))
	head_v.add_child(UIFactory.make_body_label("เมือง%s" % str(city["name"]), 13, UITokens.TEXT_MUTED))

	# 2x2 KPI Tiles
	var kpi_grid := GridContainer.new()
	kpi_grid.columns = 2
	kpi_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kpi_grid.add_theme_constant_override("h_separation", 8)
	kpi_grid.add_theme_constant_override("v_separation", 8)
	_preview_box.add_child(kpi_grid)

	kpi_grid.add_child(UIFactory.make_kpi_tile(
		"พลังทีม (OVR)",
		str(int(club["strength"])),
		UITokens.COL_GOLD,
		"รุก %d / รับ %d" % [int(club.get("attack", club["strength"])), int(club.get("defense", club["strength"]))],
		"star"
	))

	if _selected_role == "player":
		kpi_grid.add_child(UIFactory.make_kpi_tile(
			"ค่าเหนื่อยเริ่มต้น",
			"%d บ./ส." % int(club["player_weekly_wage"]),
			UITokens.COL_SUCCESS,
			"รายได้อาชีพประจำสัปดาห์",
			"money"
		))
	else:
		kpi_grid.add_child(UIFactory.make_kpi_tile(
			"งบคลังสโมสร",
			"%d บ." % int(club["club_cash"]),
			role_accent,
			"หนี้สิน %d บ." % int(club["debt"]),
			"finance"
		))

	kpi_grid.add_child(UIFactory.make_kpi_tile(
		"สนามเหย้า",
		"Lv.%d" % int(club["stadium_level"]),
		UITokens.COL_INFO,
		"แฟนบอลภักดี %d%%" % int(club.get("fan_loyalty", 60)),
		"stadium"
	))

	if _selected_role == "player":
		kpi_grid.add_child(UIFactory.make_kpi_tile(
			"ค่าเช่าเริ่มต้น",
			"%d บ./ส." % int(city["rent_base"]),
			UITokens.COL_WARNING,
			"งานเสริม +%d บ." % int(city["side_job_pay"]),
			"home"
		))
	elif _selected_role == "coach":
		kpi_grid.add_child(UIFactory.make_kpi_tile(
			"มาตรฐานทีม",
			"โค้ช OVR %d" % int(club.get("coach_ovr", club["strength"])),
			UITokens.COL_INFO,
			str(club.get("coach_style", "สมดุล")),
			"tactics"
		))
	else:
		kpi_grid.add_child(UIFactory.make_kpi_tile(
			"เพดานค่าเหนื่อยทีม",
			"%d บ./ส." % int(club.get("weekly_wage_bill", 0)),
			UITokens.COL_WARNING,
			"ศูนย์ฝึก Lv.%d" % int(club.get("training_level", 1)),
			"contract"
		))

	# City & Role Context Card
	var city_card := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_SUBTLE, 12, 10)
	_preview_box.add_child(city_card)

	var city_v := VBoxContainer.new()
	city_v.add_theme_constant_override("separation", 6)
	city_card.add_child(city_v)

	var city_hdr := HBoxContainer.new()
	city_hdr.add_theme_constant_override("separation", 6)
	city_v.add_child(city_hdr)
	city_hdr.add_child(UIFactory.make_icon_rect("home", 15))
	city_hdr.add_child(UIFactory.make_label("ข้อมูลเมือง: %s" % str(city["name"]), 14, UITokens.TEXT_PRIMARY))

	city_v.add_child(UIFactory.make_body_label(str(city["desc"]), 13, UITokens.TEXT_MUTED))

	if _selected_role == "player":
		city_v.add_child(UIFactory.make_body_label(
			"งานเสริมประจำเมือง: %s (+%d บ./ครั้ง)" % [str(city["side_job_name"]), int(city["side_job_pay"])],
			13,
			UITokens.COL_SUCCESS
		))
	else:
		city_v.add_child(UIFactory.make_body_label(
			"บทบาท %s: %s" % [str(prof["title"]), str(prof["summary"])],
			13,
			role_accent.lightened(0.24)
		))


func _refresh_footer_summary() -> void:
	if _summary_lbl == null:
		return
	var theme: Dictionary = UITokens.role_theme(_selected_role)
	var club: Dictionary = _get_club_by_id(_selected_club_id)
	var club_txt: String = "สุ่มสโมสรอัตโนมัติ"
	if not club.is_empty():
		club_txt = "%s (D%d)" % [str(club["name"]), int(club["division"])]
	_summary_lbl.text = "บทบาท: %s  •  สโมสร: %s" % [str(theme["title"]), club_txt]


func _on_footer_back_pressed() -> void:
	if _current_step == 2:
		AudioManager.play_sfx("sfx_tab")
		_set_step(1, true)
	else:
		_go_to_title()


func _go_to_title() -> void:
	AudioManager.play_sfx("sfx_click")
	get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")


func _start_career() -> void:
	AudioManager.play_sfx("sfx_whistle")
	var chosen_name: String = _name_input.text.strip_edges() if _name_input != null else ""
	GameState.start_new_career(_selected_role, _selected_club_id, chosen_name)
	get_tree().change_scene_to_file("res://scenes/town/town_scene.tscn")
