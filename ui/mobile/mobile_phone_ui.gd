class_name MobilePhoneUI
extends Control
## Diegetic Smartphone Interface for Mobile (Android APK) Edition!
## Applies Game UI principles:
## - Diegetic UI: styled like an in-world phone with status bar (game clock, energy battery, role badge)
## - Mobile Touch UX: App-Icon Home Grid (large thumb tiles) -> clean single-column app page with Back button
## - Strictly displays ONLY apps belonging to the active Role (zero mixed-mode clutter!)

signal closed

var _current_app: String = "" # "" = App Launcher Home Grid
var _view_state: Dictionary = {}
var _phone_card: PanelContainer
var _back_btn: Button
var _title_lbl: Label
var _feedback_lbl: Label
var _content_box: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_state["view_div"] = int(GameState.get_current_club().get("division", 6))
	_build_shell()
	_show_home_grid()
	UIFactory.animate_enter(_phone_card)


func _build_shell() -> void:
	var accent: Color = UIFactory.get_role_accent(GameState.role)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 12)
	add_child(margin)

	# Centered sleek smartphone bezel
	var center := CenterContainer.new()
	margin.add_child(center)

	_phone_card = PanelContainer.new()
	_phone_card.custom_minimum_size = Vector2(760, 620)
	_phone_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.045, 0.065, 0.115, 0.98), accent, 26, 16, true))
	center.add_child(_phone_card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	_phone_card.add_child(root_v)

	# Diegetic Phone Status Bar (Time, City, Battery=Energy, Role Badge)
	var status_p := PanelContainer.new()
	status_p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.02, 0.03, 0.06, 0.95), Color(0.22, 0.28, 0.40, 0.6), 14, 8, false))
	root_v.add_child(status_p)

	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	status_p.add_child(sh)
	sh.add_child(UIFactory.make_role_badge(GameState.role))
	var clk := UIFactory.make_label("%s • %s • เมือง%s" % [GameState.get_day_label(), GameState.get_time_label(), GameState.get_current_city()["name"]], 13, UIFactory.COL_MUTED)
	clk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(clk)
	sh.add_child(UIFactory.make_label("🔋 %d%%  |  💵 %d บ." % [GameState.energy, GameState.personal_cash], 13, UIFactory.COL_GOLD))

	# App Bar (Back button + Screen Title + Close)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 10)
	root_v.add_child(nav)

	_back_btn = UIFactory.make_button("← หน้าจอแอป", Color(0.22, 0.28, 0.40), 46, 15)
	_back_btn.custom_minimum_size = Vector2(138, 46)
	_back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		_show_home_grid()
	)
	nav.add_child(_back_btn)

	_title_lbl = UIFactory.make_label("สมาร์ทโฟน (Mobile APK)", 20, UIFactory.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(_title_lbl)

	var close_b := UIFactory.make_button("เก็บมือถือ ✕", UIFactory.COL_RED, 46, 15)
	close_b.custom_minimum_size = Vector2(126, 46)
	close_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		closed.emit()
		queue_free()
	)
	nav.add_child(close_b)

	_feedback_lbl = UIFactory.make_label("", 14, UIFactory.COL_GREEN)
	_feedback_lbl.visible = false
	root_v.add_child(_feedback_lbl)

	# Scrollable App Area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_content_box)


func _set_msg(text: String, good: bool = true) -> void:
	_feedback_lbl.text = text
	_feedback_lbl.add_theme_color_override("font_color", UIFactory.COL_GREEN if good else UIFactory.COL_RED)
	_feedback_lbl.visible = text != ""


func _show_home_grid() -> void:
	_current_app = ""
	_back_btn.visible = false
	var prof: Dictionary = RoleSystem.get_role_profile(GameState.role)
	_title_lbl.text = "📱 แอปสำหรับ%s" % prof["title"]

	for c in _content_box.get_children():
		c.queue_free()

	# Role Scope Summary Card (Makes role boundaries crystal clear!)
	var club: Dictionary = GameState.get_current_club()
	var obj: Dictionary = RoleSystem.get_next_objective(GameState)
	_content_box.add_child(UIFactory.make_section_header(
		"%s — %s (ดิวิชั่น %d)" % [prof["title"], club.get("name", "-"), int(club.get("division", 6))],
		"ภารกิจแนะนำ: " + str(obj["text"]) + "\nความเชื่อมโยง: " + str(prof["links"]),
		prof["accent"]
	))

	# 2-Column Big Tappable App Tiles Grid (Ergonomic for Android Thumbs!)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content_box.add_child(grid)

	var apps: Array = prof["apps"]
	for app: Dictionary in apps:
		var aid: String = str(app["id"])
		var btn_col: Color = prof["accent"] if (aid in ["career", "tactics", "scouting", "finance", "contracts"]) else Color(0.20, 0.30, 0.46)
		var tile := UIFactory.make_button("%s  %s\n%s" % [app["icon"], app["label"], app["desc"]], btn_col, 92, 16)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tile.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			open_app(aid)
		)
		grid.add_child(tile)


func open_app(app_id: String) -> void:
	_current_app = app_id
	_back_btn.visible = true
	var prof: Dictionary = RoleSystem.get_role_profile(GameState.role)
	var app_title: String = app_id
	for app: Dictionary in prof["apps"]:
		if str(app["id"]) == app_id:
			app_title = "%s %s" % [app["icon"], app["label"]]
			break
	_title_lbl.text = app_title

	RoleViews.render_page(
		app_id,
		_content_box,
		false, # Mobile Edition layout!
		_view_state,
		_set_msg,
		func() -> void: open_app(_current_app),
		func() -> void: get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
