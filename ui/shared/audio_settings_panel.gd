class_name AudioSettingsPanel
extends Control
## Granular 7-channel audio mixer UI (FC 26 style cards).
## Each row explains in Thai WHICH sounds it controls, with:
## mute toggle • [-] slider [+] • live % • "ทดสอบ" preview button.
## Usable embedded (Settings tab) or as a modal (Title / Town / Match pause).

signal closed

var _rows: Dictionary = {} # channel -> {"slider", "pct", "mute"}
var _syncing: bool = false
var _is_modal: bool = false
var _pause_tree: bool = false
var _was_paused: bool = false


static func build_embedded(parent: Control) -> AudioSettingsPanel:
	var p := AudioSettingsPanel.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	return p


static func open_modal(parent: Node, pause_tree: bool = false) -> AudioSettingsPanel:
	var p := AudioSettingsPanel.new()
	p._is_modal = true
	p._pause_tree = pause_tree
	parent.add_child(p)
	return p


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _is_modal:
		_build_modal_shell()
	else:
		custom_minimum_size = Vector2(0, 0)
		var v := _build_content()
		add_child(v)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# Embedded: let parent containers size us by content height.
		v.resized.connect(func() -> void: custom_minimum_size.y = v.get_combined_minimum_size().y)
		custom_minimum_size.y = v.get_combined_minimum_size().y
	if has_node("/root/SettingsManager"):
		SettingsManager.audio_settings_changed.connect(_sync_from_settings)
	_sync_from_settings()


func _exit_tree() -> void:
	if has_node("/root/SettingsManager") and SettingsManager.audio_settings_changed.is_connected(_sync_from_settings):
		SettingsManager.audio_settings_changed.disconnect(_sync_from_settings)
	if _is_modal and _pause_tree and is_inside_tree():
		get_tree().paused = _was_paused


func _build_modal_shell() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _pause_tree:
		_was_paused = get_tree().paused
		get_tree().paused = true

	var dim := ColorRect.new()
	dim.name = "ModalDim"
	dim.color = Color(0.01, 0.02, 0.05, 0.84)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.name = "ModalMargin"
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFactory.apply_safe_area_margin(margin, 16)

	var card := UIFactory.make_card(UITokens.BG_SURFACE, UITokens.BORDER_STRONG, 14, UITokens.RADIUS_LG)
	card.name = "AudioModalCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)
	hdr.add_child(UIFactory.make_icon_rect("audio", 28))
	var t := UIFactory.make_label("ตั้งค่าเสียง (7 หมวดแยกอิสระ)", UITokens.FONT_H1, UITokens.COL_GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	var close_b := UIFactory.make_button("ปิด", UITokens.COL_DANGER, 48, 16, "back")
	close_b.custom_minimum_size.x = 110
	close_b.pressed.connect(close)
	hdr.add_child(close_b)

	var scroll := ScrollContainer.new()
	scroll.name = "AudioScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)
	var content := _build_content()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	UIFactory.animate_enter(card)


func close() -> void:
	_play_ui("sfx_click")
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _is_modal and event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()


func _build_content() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)

	v.add_child(UIFactory.make_body_label(
		"ปรับเสียงแยกได้ 7 หมวด: เลื่อนแถบหรือกด − / + เพื่อลด-เพิ่ม กดปุ่มลำโพงเพื่อปิดเสียงหมวดนั้น และกด \"ทดสอบ\" เพื่อฟังตัวอย่าง",
		UITokens.FONT_SUB, UITokens.TEXT_MUTED
	))

	# Quick presets
	var pre_row := HFlowContainer.new()
	pre_row.add_theme_constant_override("h_separation", 8)
	pre_row.add_theme_constant_override("v_separation", 8)
	v.add_child(pre_row)
	for preset: Dictionary in SettingsManager.AUDIO_PRESETS:
		var pid: String = str(preset["id"])
		var b := UIFactory.make_button(str(preset["title"]), UITokens.BG_ELEVATED.lightened(0.15), 48, 14)
		b.custom_minimum_size.x = 170
		b.pressed.connect(func() -> void:
			SettingsManager.apply_audio_preset(pid)
			_play_ui("sfx_notify")
		)
		pre_row.add_child(b)

	for ch: Dictionary in SettingsManager.AUDIO_CHANNELS:
		v.add_child(_build_channel_row(ch))
	return v


func _build_channel_row(ch: Dictionary) -> PanelContainer:
	var key: String = str(ch["key"])
	var accent: Color = UITokens.COL_GOLD if key == "master" else UITokens.COL_INFO
	var card := UIFactory.make_accent_card(accent, 10)
	card.name = "Row_" + key

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var ic := UIFactory.make_icon_rect(str(ch["icon_key"]), 28)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 200
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(UIFactory.make_label(str(ch["title"]), UITokens.FONT_H3, UITokens.TEXT_PRIMARY))
	info.add_child(UIFactory.make_body_label(str(ch["desc"]), UITokens.FONT_CAPTION, UITokens.TEXT_MUTED))

	var ctr := HBoxContainer.new()
	ctr.add_theme_constant_override("separation", 6)
	ctr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctr)

	var mute_b := UIFactory.make_button("", UITokens.BG_ELEVATED, 48, 14, "audio")
	mute_b.custom_minimum_size.x = 52
	mute_b.tooltip_text = "ปิด/เปิดเสียงหมวดนี้"
	mute_b.pressed.connect(func() -> void:
		SettingsManager.set_channel_muted(key, not SettingsManager.is_channel_muted(key))
		_play_ui("sfx_click")
	)
	ctr.add_child(mute_b)

	var minus := UIFactory.make_button("−", UITokens.BG_ELEVATED, 48, 20)
	minus.custom_minimum_size.x = 48
	minus.pressed.connect(func() -> void: _nudge(key, -0.1))
	ctr.add_child(minus)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size = Vector2(170, 48)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(val: float) -> void:
		if _syncing:
			return
		SettingsManager.set_channel_volume(key, val / 100.0, false)
	)
	slider.drag_ended.connect(func(_changed: bool) -> void: SettingsManager.save_settings())
	ctr.add_child(slider)

	var plus := UIFactory.make_button("+", UITokens.BG_ELEVATED, 48, 20)
	plus.custom_minimum_size.x = 48
	plus.pressed.connect(func() -> void: _nudge(key, 0.1))
	ctr.add_child(plus)

	var pct := UIFactory.make_label("100%", UITokens.FONT_BODY, UITokens.COL_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	pct.custom_minimum_size.x = 56
	ctr.add_child(pct)

	var test_b := UIFactory.make_button("ทดสอบ", accent.darkened(0.1), 48, 14, "play")
	test_b.custom_minimum_size.x = 104
	test_b.pressed.connect(func() -> void: AudioManager.play_channel_preview(key))
	ctr.add_child(test_b)

	_rows[key] = {"slider": slider, "pct": pct, "mute": mute_b}
	return card


func _nudge(key: String, delta: float) -> void:
	var v: float = SettingsManager.get_channel_volume(key)
	SettingsManager.set_channel_volume(key, snappedf(clampf(v + delta, 0.0, 1.0), 0.05))
	_play_ui("sfx_tab")


func _sync_from_settings() -> void:
	_syncing = true
	for key: String in _rows.keys():
		var r: Dictionary = _rows[key]
		var vol: float = SettingsManager.get_channel_volume(key)
		var muted: bool = SettingsManager.is_channel_muted(key)
		(r["slider"] as HSlider).value = round(vol * 100.0)
		(r["pct"] as Label).text = "ปิด" if muted else "%d%%" % int(round(vol * 100.0))
		var mb: Button = r["mute"]
		mb.icon = UITokens.get_icon("mute" if muted else "audio")
		mb.modulate = Color(1.0, 0.55, 0.55) if muted else Color.WHITE
	_syncing = false


func get_channel_slider(key: String) -> HSlider:
	return _rows[key]["slider"] if _rows.has(key) else null


func _play_ui(key: String) -> void:
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx(key, 0.02)
