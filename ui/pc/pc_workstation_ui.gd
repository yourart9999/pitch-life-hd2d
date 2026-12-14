class_name PCWorkstationUI
extends Control
## FM26-Style Full-Screen Multi-Panel Desktop Workstation for PC Extended Edition!
## Features:
## - Left Role Sidebar with Club Summary, Role Boundary Box, and Keyboard Shortcuts [1]-[6]
## - Wide Right Multi-Column Workspace unlocking PC-only FM depth (Individual Instructions,
##   4-Week Cashflow Forecast, Advanced Contract Clauses, 2-Player Scout Compare)
## - Bottom Status Bar with Next Objective Cue and Quick Save [F5]

signal closed

var _active_page: String = ""
var _view_state: Dictionary = {}
var _frame_card: PanelContainer
var _nav_btns: Dictionary = {}
var _body_box: VBoxContainer
var _feedback_lbl: Label
var _status_lbl: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_state["view_div"] = int(GameState.get_current_club().get("division", 6))
	var prof: Dictionary = RoleSystem.get_role_profile(GameState.role)
	_active_page = str(prof["apps"][0]["id"])
	_build_shell()
	open_page(_active_page)
	UIFactory.animate_enter(_frame_card)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event as InputEventKey
		if k.keycode == KEY_ESCAPE:
			closed.emit()
			queue_free()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F5:
			var ok: bool = SaveManager.save_game()
			_set_msg("Quick Save (F5) บันทึกเรียบร้อย!" if ok else "บันทึกไม่สำเร็จ", ok)
			get_viewport().set_input_as_handled()
		elif k.keycode >= KEY_1 and k.keycode <= KEY_6:
			var idx: int = int(k.keycode - KEY_1)
			var apps: Array = RoleSystem.get_role_profile(GameState.role)["apps"]
			if idx < apps.size():
				open_page(str(apps[idx]["id"]))
				get_viewport().set_input_as_handled()


func _build_shell() -> void:
	var prof: Dictionary = RoleSystem.get_role_profile(GameState.role)
	var accent: Color = prof["accent"]
	var club: Dictionary = GameState.get_current_club()

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 14)
	add_child(margin)

	_frame_card = PanelContainer.new()
	_frame_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_BG, accent, 16, 12, true))
	margin.add_child(_frame_card)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 10)
	_frame_card.add_child(main_v)

	# Top Desktop Ribbon
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	main_v.add_child(top_bar)
	top_bar.add_child(UIFactory.make_role_badge(GameState.role))

	var head := UIFactory.make_label("PC EXTENDED WORKSTATION  •  %s (ดิวิชั่น %d • เมือง%s)  •  ส.%d %s" % [
		club.get("name", "-"), int(club.get("division", 6)), GameState.get_current_city()["name"],
		GameState.week, GameState.get_day_label()
	], 17, UIFactory.COL_GOLD)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(head)

	var close_b := UIFactory.make_button("กลับสู่เมือง [Esc]", UIFactory.COL_RED, 40, 14)
	close_b.custom_minimum_size = Vector2(148, 40)
	close_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		closed.emit()
		queue_free()
	)
	top_bar.add_child(close_b)

	# Split Pane: Left Sidebar (260px) + Right Wide Workspace
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	main_v.add_child(split)

	# Left Sidebar Panel
	var side_p := PanelContainer.new()
	side_p.custom_minimum_size = Vector2(262, 0)
	side_p.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UIFactory.COL_SURFACE, Color(0.24, 0.30, 0.44, 0.7), 12, 10, false))
	split.add_child(side_p)

	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 8)
	side_p.add_child(side_v)

	# Role-Specific Wallet Display (Player hides club treasury; Board highlights both!)
	var wallet_txt: String = "เงินส่วนตัว: %d บ." % GameState.personal_cash
	if GameState.role != "player":
		wallet_txt += "\nงบสโมสร: %d บ." % int(club.get("club_cash", 0))
	if GameState.unpaid_bills > 0:
		wallet_txt += "\nค้างบิลส่วนตัว: %d บ." % GameState.unpaid_bills
	side_v.add_child(UIFactory.make_label(wallet_txt, 14, UIFactory.COL_GOLD))

	# Sidebar Role Navigation Buttons with [1]-[6] Shortcuts
	var apps: Array = prof["apps"]
	for i in range(apps.size()):
		var app: Dictionary = apps[i]
		var aid: String = str(app["id"])
		var nb := UIFactory.make_button("[%d] %s %s" % [i + 1, app["icon"], app["label"]], accent, 44, 14)
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nb.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			open_page(aid)
		)
		_nav_btns[aid] = nb
		side_v.add_child(nb)

	# Sidebar Role Scope Reminder Box
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_v.add_child(spacer)

	var scope_box := PanelContainer.new()
	scope_box.add_theme_stylebox_override("panel", UIFactory.make_panel_style(prof["accent_soft"], accent, 10, 8, false))
	scope_box.add_child(UIFactory.make_label("ขอบเขตโหมดนี้:\n" + str(prof["links"]), 12, Color(0.92, 0.96, 1.0)))
	side_v.add_child(scope_box)

	# Right Workspace Area
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	split.add_child(right_v)

	_feedback_lbl = UIFactory.make_label("", 14, UIFactory.COL_GREEN)
	_feedback_lbl.visible = false
	right_v.add_child(_feedback_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(scroll)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_body_box)

	# Bottom Status Bar
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", UIFactory.make_panel_style(Color(0.03, 0.05, 0.09, 0.95), Color(0.22, 0.28, 0.40, 0.6), 8, 6, false))
	main_v.add_child(foot)
	var obj: Dictionary = RoleSystem.get_next_objective(GameState)
	_status_lbl = UIFactory.make_label("คีย์ลัด PC: [1-6] สลับหน้า  |  [F5] Quick Save  |  [Esc] ปิด   •   ภารกิจแนะนำ: %s" % str(obj["text"]), 13, UIFactory.COL_MUTED)
	foot.add_child(_status_lbl)


func _set_msg(text: String, good: bool = true) -> void:
	_feedback_lbl.text = text
	_feedback_lbl.add_theme_color_override("font_color", UIFactory.COL_GREEN if good else UIFactory.COL_RED)
	_feedback_lbl.visible = text != ""


func open_page(page_id: String) -> void:
	_active_page = page_id
	for k: String in _nav_btns.keys():
		var b: Button = _nav_btns[k]
		b.modulate = Color(1.0, 1.0, 1.0, 1.0) if k == page_id else Color(0.66, 0.72, 0.82, 0.85)

	RoleViews.render_page(
		page_id,
		_body_box,
		true, # PC Extended FM-style layout!
		_view_state,
		_set_msg,
		func() -> void: open_page(_active_page),
		func() -> void: get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
