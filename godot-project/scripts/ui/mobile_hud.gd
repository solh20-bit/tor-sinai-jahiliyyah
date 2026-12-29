extends CanvasLayer
## Complete Arabic RTL Mobile HUD — Multi-touch Joystick, Camera Orbit, Full Interactive Map, Settings & Shop

var player: CharacterBody3D
var world_ref: Node

var hp_bar: ProgressBar
var st_bar: ProgressBar
var stats_lbl: Label
var wanted_lbl: Label
var zone_lbl: Label
var toast_lbl: Label
var toast_timer: float = 0.0

var joy_bg: Control
var joy_knob: Control
var joy_finger: int = -1
var cam_finger: int = -1
var last_cam_pos: Vector2 = Vector2.ZERO

var map_panel: PanelContainer
var settings_panel: PanelContainer
var shop_panel: PanelContainer

func _ready() -> void:
	_build_hud()
	_build_map_panel()
	_build_settings_panel()
	_build_shop_panel()
	GameManager.toast_requested.connect(_show_toast)

func _make_btn(txt: String, min_sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.pressed.connect(cb)
	return b

func _build_hud() -> void:
	# Top-left stats panel
	var top_bar := PanelContainer.new()
	top_bar.position = Vector2(18, 16)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hp_bar = ProgressBar.new(); hp_bar.custom_minimum_size = Vector2(110, 14); hp_bar.max_value = 100; hp_bar.value = 100; hp_bar.show_percentage = false
	st_bar = ProgressBar.new(); st_bar.custom_minimum_size = Vector2(76, 12); st_bar.max_value = 100; st_bar.value = 100; st_bar.show_percentage = false
	stats_lbl = Label.new(); stats_lbl.text = "200 دينار | ★ 0"
	wanted_lbl = Label.new(); wanted_lbl.text = "الثأر: 0/5"
	zone_lbl = Label.new(); zone_lbl.text = "ميناء الطور"
	hb.add_child(hp_bar); hb.add_child(st_bar); hb.add_child(stats_lbl); hb.add_child(wanted_lbl); hb.add_child(zone_lbl)
	top_bar.add_child(hb)
	add_child(top_bar)

	# Top-right utility buttons (Map, Camera, Time, Settings, Shop)
	var utils := HBoxContainer.new()
	utils.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	utils.position = Vector2(-380, 16)
	utils.add_theme_constant_override("separation", 8)
	utils.add_child(_make_btn("🗺️ خريطة", Vector2(78, 44), func(): map_panel.visible = not map_panel.visible))
	utils.add_child(_make_btn("📷 كاميرا", Vector2(74, 44), func(): if player: player.cycle_camera_mode()))
	utils.add_child(_make_btn("🛒 متجر", Vector2(70, 44), func(): shop_panel.visible = not shop_panel.visible))
	utils.add_child(_make_btn("⚙️", Vector2(46, 44), func(): settings_panel.visible = not settings_panel.visible))
	add_child(utils)

	# Toast banner
	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.position = Vector2(-180, 68)
	toast_lbl.custom_minimum_size = Vector2(360, 32)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.visible = false
	add_child(toast_lbl)

	# Virtual Joystick (bottom-left)
	joy_bg = Panel.new()
	joy_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_bg.position = Vector2(28, -162)
	joy_bg.size = Vector2(132, 132)
	joy_knob = Panel.new()
	joy_knob.size = Vector2(54, 54)
	joy_knob.position = Vector2(39, 39)
	joy_bg.add_child(joy_knob)
	add_child(joy_bg)

	# Full right-side Action Cluster
	var acts := VBoxContainer.new()
	acts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	acts.position = Vector2(-286, -150)
	acts.add_theme_constant_override("separation", 10)

	var r1 := HBoxContainer.new(); r1.add_theme_constant_override("separation", 10)
	r1.add_child(_make_btn("ركوب", Vector2(64, 52), func(): if player: player.toggle_mount()))
	r1.add_child(_make_btn("تفادي", Vector2(64, 52), func(): if player: player.do_roll()))
	r1.add_child(_make_btn("قفز", Vector2(64, 52), func(): if player: player.do_jump()))
	var sp := _make_btn("عدو", Vector2(64, 52), func(): pass)
	sp.button_down.connect(func(): if player: player.sprint_held = true)
	sp.button_up.connect(func(): if player: player.sprint_held = false)
	r1.add_child(sp)

	var r2 := HBoxContainer.new(); r2.alignment = BoxContainer.ALIGNMENT_END; r2.add_theme_constant_override("separation", 10)
	r2.add_child(_make_btn("🏹 قوس", Vector2(88, 60), func(): if player: player.do_bow()))
	r2.add_child(_make_btn("⚔️ سيف", Vector2(110, 64), func(): if player: player.do_sword()))

	acts.add_child(r1); acts.add_child(r2)
	add_child(acts)

func _build_map_panel() -> void:
	map_panel = PanelContainer.new()
	map_panel.visible = false
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.position = Vector2(-260, -170)
	map_panel.custom_minimum_size = Vector2(520, 340)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	var title := Label.new(); title.text = "خريطة طور سيناء — انتقال سريع وعلامات GPS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
	for k in GameManager.FAST_TRAVEL.keys():
		var dest: Dictionary = GameManager.FAST_TRAVEL[k]
		var btn := _make_btn("انتقال إلى: %s" % dest["name"], Vector2(230, 48), func():
			if player:
				player.global_position = dest["pos"]
				player.mounted_node = null; player.mount_type = ""
			map_panel.visible = false
			GameManager.toast_requested.emit("انتقلت إلى %s ✨" % dest["name"])
		)
		grid.add_child(btn)
	vb.add_child(grid)
	vb.add_child(_make_btn("إغلاق الخريطة", Vector2(160, 44), func(): map_panel.visible = false))
	map_panel.add_child(vb)
	add_child(map_panel)

func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-200, -140)
	settings_panel.custom_minimum_size = Vector2(400, 280)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	var t := Label.new(); t.text = "الإعدادات ووقت اليوم"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var tod_row := HBoxContainer.new(); tod_row.add_theme_constant_override("separation", 8)
	tod_row.add_child(_make_btn("صباح", Vector2(82, 42), func(): if world_ref: world_ref._apply_time_of_day(0.22)))
	tod_row.add_child(_make_btn("ظهر", Vector2(82, 42), func(): if world_ref: world_ref._apply_time_of_day(0.42)))
	tod_row.add_child(_make_btn("غروب", Vector2(82, 42), func(): if world_ref: world_ref._apply_time_of_day(0.68)))
	tod_row.add_child(_make_btn("ليل", Vector2(82, 42), func(): if world_ref: world_ref._apply_time_of_day(0.88)))
	vb.add_child(tod_row)
	vb.add_child(_make_btn("العودة لبئر الواحة", Vector2(200, 44), func():
		if player:
			player.global_position = Vector3(GameManager.WELL_POS.x, 3.0, 10.0)
		settings_panel.visible = false
	))
	vb.add_child(_make_btn("كمّل اللعب", Vector2(200, 44), func(): settings_panel.visible = false))
	settings_panel.add_child(vb)
	add_child(settings_panel)

func _build_shop_panel() -> void:
	shop_panel = PanelContainer.new()
	shop_panel.visible = false
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.position = Vector2(-210, -145)
	shop_panel.custom_minimum_size = Vector2(420, 290)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	var t := Label.new(); t.text = "متجر سوق الطور — ترقيات السلاح والشفاء"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	vb.add_child(_make_btn("⚔️ صقل السيف (+15 ضرر) — 120 دينار", Vector2(360, 44), func():
		if GameManager.dinars >= 120:
			GameManager.sword_lv += 1; GameManager.add_dinars(-120)
			GameManager.toast_requested.emit("ترقية السيف للمستوى %d!" % GameManager.sword_lv)
	))
	vb.add_child(_make_btn("🏹 ترقية القوس (+12 ضرر) — 110 دينار", Vector2(360, 44), func():
		if GameManager.dinars >= 110:
			GameManager.bow_lv += 1; GameManager.add_dinars(-110)
			GameManager.toast_requested.emit("ترقية القوس للمستوى %d!" % GameManager.bow_lv)
	))
	vb.add_child(_make_btn("💧 شفاء كامل — 40 دينار", Vector2(360, 44), func():
		if GameManager.dinars >= 40:
			GameManager.hp = GameManager.max_hp; GameManager.stamina = 100.0; GameManager.add_dinars(-40)
			GameManager.toast_requested.emit("تم الشفاء الكامل!")
	))
	vb.add_child(_make_btn("إغلاق", Vector2(180, 42), func(): shop_panel.visible = false))
	shop_panel.add_child(vb)
	add_child(shop_panel)

func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var jr := Rect2(joy_bg.global_position, joy_bg.size).grow(24.0)
		if t.pressed:
			if jr.has_point(t.position) and joy_finger == -1:
				joy_finger = t.index
				_update_joy(t.position)
			elif t.position.x > get_viewport().get_visible_rect().size.x * 0.45 and cam_finger == -1:
				cam_finger = t.index
				last_cam_pos = t.position
		else:
			if t.index == joy_finger:
				joy_finger = -1
				joy_knob.position = Vector2(39, 39)
				player.move_input = Vector2.ZERO
			elif t.index == cam_finger:
				cam_finger = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_finger:
			_update_joy(d.position)
		elif d.index == cam_finger:
			var delta_p := d.position - last_cam_pos
			last_cam_pos = d.position
			player.apply_camera_orbit(delta_p.x, delta_p.y)

func _update_joy(pos: Vector2) -> void:
	var center := joy_bg.global_position + joy_bg.size * 0.5
	var off := pos - center
	var max_r := 44.0
	if off.length() > max_r:
		off = off.normalized() * max_r
	joy_knob.position = Vector2(39, 39) + off
	player.move_input = off / max_r

func _show_toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_lbl.visible = true
	toast_timer = 3.0

func _process(delta: float) -> void:
	hp_bar.value = GameManager.hp
	st_bar.value = GameManager.stamina
	stats_lbl.text = "%d دينار | ★ %d" % [GameManager.dinars, GameManager.respect]
	wanted_lbl.text = "الثأر: %d/5" % GameManager.wanted
	if player:
		zone_lbl.text = GameManager.zone_name(player.global_position)
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_lbl.visible = false
