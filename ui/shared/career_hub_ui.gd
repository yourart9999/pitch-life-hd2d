class_name CareerHubUI
extends Control
## Unified Responsive FC 26 Bento Career Hub for both Android Mobile and PC.
## Features:
## - Full-viewport safe-area responsive layout (1280x720, 1600x720, 1920x1080, 2400x1080)
## - Top Role-Branded Header with Club Crest, Role KPI Pill, Audio Settings Modal, and Close
## - Top Horizontal Pill Nav Bar with 5 canonical tabs per role + [1-5], [F5], [Esc] shortcuts
## - Inline Feedback Banner + Scrollable Main Content resolving both canonical & legacy tab IDs

signal closed

var _active_tab: String = ""
var _built_role: String = ""
var _view_state: Dictionary = {}

var _frame_card: PanelContainer
var _header_bar: HBoxContainer
var _nav_bar: HBoxContainer
var _nav_btns: Dictionary = {}
var _kpi_pill_lbl: Label
var _club_meta_lbl: Label
var _feedback_panel: PanelContainer
var _feedback_lbl: Label
var _scroll: ScrollContainer
var _content_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view_state["view_div"] = int(GameState.get_current_club().get("division", 6))
	_view_state["_open_tab"] = Callable(self, "open_tab")
	_view_state["_start_match"] = Callable(self, "_launch_match_from_hub")
	_build_shell()
	_rebuild_role_chrome()
	open_tab(RoleSystem.get_default_hub_tab(GameState.role))
	UIFactory.animate_enter(_frame_card)


func _has_open_audio_modal() -> bool:
	for c in get_children():
		if c is AudioSettingsPanel and not c.is_queued_for_deletion():
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event as InputEventKey
		if k.keycode == KEY_ESCAPE:
			if _has_open_audio_modal():
				return
			_close_hub()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F5:
			var ok: bool = SaveManager.save_game()
			_set_feedback("Quick Save (F5) บันทึกเรียบร้อย!" if ok else "บันทึกไม่สำเร็จ", ok)
			AudioManager.play_sfx("sfx_notify" if ok else "sfx_gift_reject")
			get_viewport().set_input_as_handled()
		elif k.keycode >= KEY_1 and k.keycode <= KEY_5:
			var idx: int = int(k.keycode - KEY_1)
			var tabs: Array[Dictionary] = RoleSystem.get_hub_tabs(GameState.role)
			if idx < tabs.size():
				AudioManager.play_sfx("sfx_tab")
				open_tab(str(tabs[idx]["id"]))
				get_viewport().set_input_as_handled()


func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.name = "HubDim"
	dim.color = Color(0.015, 0.025, 0.055, 0.88)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.name = "HubMargin"
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 12)

	_frame_card = PanelContainer.new()
	_frame_card.name = "HubFrameCard"
	_frame_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(
		UITokens.BG_OBSIDIAN, UIFactory.get_role_accent(GameState.role), UITokens.RADIUS_LG, 12, true, 2
	))
	margin.add_child(_frame_card)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	_frame_card.add_child(root_v)

	# 1. Top Role-Branded Header Bar
	_header_bar = HBoxContainer.new()
	_header_bar.add_theme_constant_override("separation", 10)
	root_v.add_child(_header_bar)

	# 2. Top Horizontal Pill Nav Bar (5 canonical tabs)
	_nav_bar = HBoxContainer.new()
	_nav_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(_nav_bar)

	# 3. Inline Feedback Banner (auto-hidden when empty)
	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	_feedback_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, UITokens.COL_SUCCESS, 10, 8, false))
	root_v.add_child(_feedback_panel)
	_feedback_lbl = UIFactory.make_body_label("", 14, UITokens.COL_SUCCESS)
	_feedback_panel.add_child(_feedback_lbl)

	# 4. Scrollable Main Bento Content Area
	_scroll = ScrollContainer.new()
	_scroll.name = "HubScroll"
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content_box)


func _rebuild_role_chrome() -> void:
	_built_role = GameState.role
	var accent: Color = UIFactory.get_role_accent(GameState.role)
	var club: Dictionary = GameState.get_current_club()

	_frame_card.add_theme_stylebox_override("panel", UIFactory.make_panel_style(
		UITokens.BG_OBSIDIAN, accent, UITokens.RADIUS_LG, 12, true, 2
	))

	# Rebuild Header
	for c in _header_bar.get_children():
		c.queue_free()

	_header_bar.add_child(UIFactory.make_role_badge(GameState.role))
	_header_bar.add_child(UIFactory.make_club_crest(
		club.get("primary_color", accent), club.get("secondary_color", Color.WHITE), 36
	))

	_club_meta_lbl = UIFactory.make_label("", UITokens.FONT_H3, UITokens.TEXT_PRIMARY)
	_club_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_club_meta_lbl.clip_text = true
	_club_meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_bar.add_child(_club_meta_lbl)

	var kpi_wrap := PanelContainer.new()
	kpi_wrap.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_CARD, accent.darkened(0.2), 10, 8, false))
	_header_bar.add_child(kpi_wrap)
	_kpi_pill_lbl = UIFactory.make_label("", 14, UITokens.COL_GOLD)
	kpi_wrap.add_child(_kpi_pill_lbl)

	var audio_b := UIFactory.make_button("เสียง", UITokens.BG_ELEVATED.lightened(0.12), 48, 14, "audio")
	audio_b.custom_minimum_size.x = 104
	audio_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		AudioSettingsPanel.open_modal(self)
	)
	_header_bar.add_child(audio_b)

	var close_b := UIFactory.make_button("ปิด", UITokens.COL_DANGER, 48, 14, "back")
	close_b.custom_minimum_size.x = 96
	close_b.pressed.connect(_close_hub)
	_header_bar.add_child(close_b)

	# Rebuild Nav Bar (5 canonical tabs)
	for c in _nav_bar.get_children():
		c.queue_free()
	_nav_btns.clear()

	var tabs: Array[Dictionary] = RoleSystem.get_hub_tabs(GameState.role)
	for i in range(tabs.size()):
		var tab: Dictionary = tabs[i]
		var tid: String = str(tab["id"])
		var nb := UIFactory.make_button(str(tab["label"]), accent, 48, 14, str(tab.get("icon_key", "home")))
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_tab")
			open_tab(tid)
		)
		_nav_btns[tid] = nb
		_nav_bar.add_child(nb)

	_refresh_header_kpis()


func _refresh_header_kpis() -> void:
	var club: Dictionary = GameState.get_current_club()
	if is_instance_valid(_club_meta_lbl):
		_club_meta_lbl.text = "%s (D%d) • ส.%d %s" % [
			str(club.get("name", "-")), int(club.get("division", 6)),
			GameState.week, GameState.get_day_label()
		]
	if is_instance_valid(_kpi_pill_lbl):
		match GameState.role:
			"coach":
				var board: Dictionary = GameState.get_npc("npc_board")
				_kpi_pill_lbl.text = "งบสโมสร %d บ. | บอร์ด %d" % [int(club.get("club_cash", 0)), int(board.get("trust", 15))]
			"board":
				_kpi_pill_lbl.text = "คลัง %d บ. | หนี้ %d บ." % [int(club.get("club_cash", 0)), int(club.get("debt", 0))]
			_:
				_kpi_pill_lbl.text = "เงิน %d บ. | พลังงาน %d%%" % [GameState.personal_cash, GameState.energy]


func _set_feedback(text: String, good: bool = true) -> void:
	if not is_instance_valid(_feedback_lbl) or not is_instance_valid(_feedback_panel):
		return
	var col: Color = UITokens.COL_SUCCESS if good else UITokens.COL_DANGER
	_feedback_lbl.text = text
	_feedback_lbl.add_theme_color_override("font_color", col)
	_feedback_panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style(UITokens.BG_SURFACE, col, 10, 8, false))
	_feedback_panel.visible = text.strip_edges() != ""


func _update_nav_highlight() -> void:
	var accent: Color = UIFactory.get_role_accent(GameState.role)
	for tid: String in _nav_btns.keys():
		var b: Button = _nav_btns[tid]
		if not is_instance_valid(b):
			continue
		var is_active: bool = tid == _active_tab
		b.add_theme_stylebox_override("normal", UIFactory.make_panel_style(
			accent if is_active else UITokens.BG_ELEVATED,
			Color.WHITE if is_active else UITokens.BORDER_SUBTLE, 10, 10, is_active, 2 if is_active else 1
		))
		b.modulate = Color.WHITE if is_active else Color(0.84, 0.88, 0.94, 0.92)


func open_tab(page_id: String = "") -> void:
	if _built_role != GameState.role:
		_rebuild_role_chrome()
	var resolved: String = RoleSystem.resolve_tab_id(GameState.role, page_id)
	var same_tab: bool = (resolved == _active_tab)
	var saved_scroll: int = _scroll.scroll_vertical if (same_tab and is_instance_valid(_scroll)) else 0
	_active_tab = resolved
	_refresh_header_kpis()
	_update_nav_highlight()
	RoleViews.render_page(
		resolved,
		_content_box,
		EditionConfig.is_pc_extended(),
		_view_state,
		_set_feedback,
		func() -> void: open_tab(_active_tab),
		func() -> void:
			if is_inside_tree():
				get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	)
	if is_instance_valid(_scroll):
		call_deferred("_restore_scroll", saved_scroll)


func _restore_scroll(target_y: int) -> void:
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = maxi(0, target_y)


func get_scroll_container() -> ScrollContainer:
	return _scroll


func _launch_match_from_hub() -> void:
	AudioManager.play_sfx("sfx_whistle")
	GameState.day_in_week = 4
	SaveManager.save_game()
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/match/match_scene.tscn")


func _close_hub() -> void:
	AudioManager.play_sfx("sfx_click")
	closed.emit()
	queue_free()
