extends CanvasLayer
## Custom Desert Gold & Obsidian Arabic HUD (Cairo Font, Styled Rounded Buttons, Splash Screen, Custom-Drawn Interactive Map!)

var player: CharacterBody3D
var world_ref: Node
var arabic_font: Font = null

var hp_bar: ProgressBar
var st_bar: ProgressBar
var stats_lbl: Label
var wanted_lbl: Label
var zone_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_timer: float = 0.0

var joy_bg: Panel
var joy_knob: Panel
var joy_finger: int = -1
var cam_finger: int = -1
var last_cam_pos: Vector2 = Vector2.ZERO

var splash_overlay: Control
var map_panel: PanelContainer
var map_canvas: Control
var settings_panel: PanelContainer
var shop_panel: PanelContainer

var sb_panel: StyleBoxFlat
var sb_btn: StyleBoxFlat
var sb_btn_press: StyleBoxFlat
var sb_btn_gold: StyleBoxFlat
var sb_circle: StyleBoxFlat

func _ready() -> void:
	if ResourceLoader.exists("res://assets/fonts/Cairo.ttf"):
		arabic_font = load("res://assets/fonts/Cairo.ttf") as Font
	_init_styles()
	_build_hud()
	_build_map_panel()
	_build_settings_panel()
	_build_shop_panel()
	_build_splash_screen()
	GameManager.toast_requested.connect(_show_toast)

func _make_sb(bg: Color, border: Color, bw: int, rad: int, pad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	return s

func _init_styles() -> void:
	sb_panel = _make_sb(Color(0.08, 0.05, 0.03, 0.76), Color(0.95, 0.74, 0.38, 0.55), 2, 18, 10)
	sb_btn = _make_sb(Color(0.11, 0.07, 0.04, 0.80), Color(0.94, 0.72, 0.36, 0.65), 2, 14, 8)
	sb_btn_press = _make_sb(Color(0.84, 0.52, 0.14, 0.94), Color(1.0, 0.95, 0.82, 0.95), 2, 14, 8)
	sb_btn_gold = _make_sb(Color(0.92, 0.62, 0.14, 0.96), Color(1.0, 0.94, 0.74, 0.95), 2, 18, 10)
	sb_circle = _make_sb(Color(0.12, 0.07, 0.04, 0.82), Color(0.95, 0.75, 0.38, 0.78), 2, 48, 4)

func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if arabic_font:
		lbl.add_theme_font_override("font", arabic_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)

func _make_btn(txt: String, min_sz: Vector2, cb: Callable, is_circle: bool = false, is_gold: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	if arabic_font:
		b.add_theme_font_override("font", arabic_font)
	b.add_theme_font_size_override("font_size", 15 if is_gold else 13)
	b.add_theme_color_override("font_color", Color(0.18, 0.08, 0.02) if is_gold else Color(1.0, 0.95, 0.85))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	var normal_sb := sb_btn_gold if is_gold else (sb_circle if is_circle else sb_btn)
	b.add_theme_stylebox_override("normal", normal_sb)
	b.add_theme_stylebox_override("hover", normal_sb)
	b.add_theme_stylebox_override("pressed", sb_btn_press)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b

func _make_bar(w: float, h: float, fill_col: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size = Vector2(w, h)
	p.max_value = 100; p.value = 100; p.show_percentage = false
	p.add_theme_stylebox_override("background", _make_sb(Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.2), 1, 8, 0))
	p.add_theme_stylebox_override("fill", _make_sb(fill_col, fill_col, 0, 8, 0))
	return p

func _build_hud() -> void:
	# Top-left stats glass card
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", sb_panel)
	top_bar.position = Vector2(16, 14)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 12)
	hp_bar = _make_bar(106, 11, Color(0.92, 0.26, 0.22))
	st_bar = _make_bar(72, 9, Color(0.95, 0.78, 0.18))
	stats_lbl = Label.new(); stats_lbl.text = "200 🪙 | ★ 0"; _style_label(stats_lbl, 13, Color(1.0, 0.86, 0.45))
	wanted_lbl = Label.new(); wanted_lbl.text = "الثأر: 0/5"; _style_label(wanted_lbl, 13, Color(1.0, 0.65, 0.55))
	zone_lbl = Label.new(); zone_lbl.text = "ميناء الطور"; _style_label(zone_lbl, 13, Color(0.65, 0.92, 1.0))
	hb.add_child(hp_bar); hb.add_child(st_bar); hb.add_child(stats_lbl); hb.add_child(wanted_lbl); hb.add_child(zone_lbl)
	top_bar.add_child(hb)
	add_child(top_bar)

	# Top-right utility buttons
	var utils := HBoxContainer.new()
	utils.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	utils.position = Vector2(-362, 14)
	utils.add_theme_constant_override("separation", 8)
	utils.add_child(_make_btn("🗺️ خريطة", Vector2(88, 44), func():
		map_panel.visible = not map_panel.visible
		if map_canvas: map_canvas.queue_redraw()
	))
	utils.add_child(_make_btn("📷 كاميرا", Vector2(84, 44), func(): if player: player.cycle_camera_mode()))
	utils.add_child(_make_btn("🛒 متجر", Vector2(78, 44), func(): shop_panel.visible = not shop_panel.visible))
	utils.add_child(_make_btn("⚙️", Vector2(46, 44), func(): settings_panel.visible = not settings_panel.visible))
	add_child(utils)

	# Top-center toast notification
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", sb_panel)
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.position = Vector2(-190, 68)
	toast_panel.custom_minimum_size = Vector2(380, 34)
	toast_panel.visible = false
	toast_lbl = Label.new(); toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(toast_lbl, 14, Color(1.0, 0.94, 0.76))
	toast_panel.add_child(toast_lbl)
	add_child(toast_panel)

	# Circular Golden Virtual Joystick (bottom-left)
	joy_bg = Panel.new()
	joy_bg.add_theme_stylebox_override("panel", _make_sb(Color(0.08, 0.05, 0.03, 0.44), Color(0.95, 0.76, 0.42, 0.62), 2, 72, 0))
	joy_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_bg.position = Vector2(26, -158)
	joy_bg.size = Vector2(130, 130)
	joy_knob = Panel.new()
	joy_knob.add_theme_stylebox_override("panel", _make_sb(Color(0.92, 0.62, 0.18, 0.92), Color(1.0, 0.95, 0.80, 0.95), 2, 30, 0))
	joy_knob.size = Vector2(54, 54); joy_knob.position = Vector2(38, 38)
	joy_bg.add_child(joy_knob)
	add_child(joy_bg)

	# Right-side Action Cluster (Circular gold-rimmed buttons!)
	var acts := VBoxContainer.new()
	acts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	acts.position = Vector2(-286, -154)
	acts.add_theme_constant_override("separation", 10)
	var r1 := HBoxContainer.new(); r1.add_theme_constant_override("separation", 10)
	r1.add_child(_make_btn("ركوب", Vector2(60, 56), func(): if player: player.toggle_mount(), true))
	r1.add_child(_make_btn("تفادي", Vector2(60, 56), func(): if player: player.do_roll(), true))
	r1.add_child(_make_btn("قفز", Vector2(60, 56), func(): if player: player.do_jump(), true))
	var sp := _make_btn("عدو", Vector2(60, 56), func(): pass, true)
	sp.button_down.connect(func(): if player: player.sprint_held = true)
	sp.button_up.connect(func(): if player: player.sprint_held = false)
	r1.add_child(sp)

	var r2 := HBoxContainer.new(); r2.alignment = BoxContainer.ALIGNMENT_END; r2.add_theme_constant_override("separation", 12)
	r2.add_child(_make_btn("🏹 قوس", Vector2(78, 66), func(): if player: player.do_bow(), true))
	r2.add_child(_make_btn("⚔️ سيف", Vector2(96, 74), func(): if player: player.do_sword(), true, true))
	acts.add_child(r1); acts.add_child(r2)
	add_child(acts)

func _build_map_panel() -> void:
	map_panel = PanelContainer.new()
	map_panel.add_theme_stylebox_override("panel", sb_panel)
	map_panel.visible = false
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.position = Vector2(-310, -210)
	map_panel.custom_minimum_size = Vector2(620, 420)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8)
	var title := Label.new(); title.text = "خريطة طور سيناء — اضغط لوضع علامة GPS أو انتقال سريع"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 16, Color(1.0, 0.85, 0.42))
	vb.add_child(title)

	# Custom drawn interactive map!
	map_canvas = Control.new()
	map_canvas.custom_minimum_size = Vector2(580, 270)
	map_canvas.draw.connect(_draw_interactive_map)
	map_canvas.gui_input.connect(_on_map_input)
	vb.add_child(map_canvas)

	var ft_row := HBoxContainer.new(); ft_row.alignment = BoxContainer.ALIGNMENT_CENTER; ft_row.add_theme_constant_override("separation", 6)
	for k in GameManager.FAST_TRAVEL.keys():
		var dest: Dictionary = GameManager.FAST_TRAVEL[k]
		ft_row.add_child(_make_btn(dest["name"], Vector2(104, 38), func():
			if player:
				player.global_position = dest["pos"]; player.mounted_node = null; player.mount_type = ""
			map_panel.visible = false; GameManager.toast_requested.emit("انتقلت إلى %s ✨" % dest["name"])
		))
	vb.add_child(ft_row)
	vb.add_child(_make_btn("إغلاق الخريطة", Vector2(160, 38), func(): map_panel.visible = false))
	map_panel.add_child(vb)
	add_child(map_panel)

func _draw_interactive_map() -> void:
	if map_canvas == null: return
	var sz := map_canvas.size
	var to_uv := func(wx: float, wz: float) -> Vector2:
		return Vector2(((wx + GameManager.WORLD_HALF_X) / (GameManager.WORLD_HALF_X * 2.0)) * sz.x,
			((wz + GameManager.WORLD_HALF_Z) / (GameManager.WORLD_HALF_Z * 2.0)) * sz.y)
	# Red Sea background
	map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.36, 0.48))
	# Sinai Land Polygon
	var pts := PackedVector2Array()
	for z in range(-160, 170, 10):
		pts.append(to_uv.call(GameManager.shore_x(float(z)), float(z)))
	pts.append(Vector2(sz.x, sz.y)); pts.append(Vector2(sz.x, 0))
	map_canvas.draw_colored_polygon(pts, Color(0.84, 0.65, 0.38))
	# Mountains strip
	var mx: float = to_uv.call(94.0, 0.0).x
	map_canvas.draw_rect(Rect2(mx, 0, sz.x - mx, sz.y), Color(0.55, 0.25, 0.16))
	# Oasis circle & Pier
	map_canvas.draw_circle(to_uv.call(GameManager.WELL_POS.x, GameManager.WELL_POS.z), 20.0, Color(0.24, 0.50, 0.20, 0.85))
	map_canvas.draw_circle(to_uv.call(GameManager.WELL_POS.x, GameManager.WELL_POS.z), 5.0, Color(0.22, 0.78, 0.96))
	var p1: Vector2 = to_uv.call(GameManager.PIER_X_MIN, -5.5)
	var p2: Vector2 = to_uv.call(GameManager.PIER_X_MAX, 5.5)
	map_canvas.draw_rect(Rect2(p1, p2 - p1), Color(0.36, 0.20, 0.09))
	# Road
	map_canvas.draw_line(to_uv.call(-56, 0), to_uv.call(118, 0), Color(0.96, 0.85, 0.62, 0.75), 5.0)
	# Waypoint & Player
	if GameManager.active_waypoint:
		map_canvas.draw_circle(to_uv.call(GameManager.waypoint_pos.x, GameManager.waypoint_pos.z), 8.0, Color(0.28, 0.94, 0.52))
	if player:
		map_canvas.draw_circle(to_uv.call(player.global_position.x, player.global_position.z), 6.5, Color(1, 1, 1))

func _on_map_input(event: InputEvent) -> void:
	var tapped: bool = false
	var tap_pos: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			tapped = true
			tap_pos = mb.position
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			tapped = true
			tap_pos = st.position
	if tapped and map_canvas.size.x > 0.0 and map_canvas.size.y > 0.0:
		var u: Vector2 = tap_pos / map_canvas.size
		var wx: float = -GameManager.WORLD_HALF_X + u.x * (GameManager.WORLD_HALF_X * 2.0)
		var wz: float = -GameManager.WORLD_HALF_Z + u.y * (GameManager.WORLD_HALF_Z * 2.0)
		GameManager.set_waypoint(Vector3(wx, 0.0, wz))
		map_canvas.queue_redraw()

func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new(); settings_panel.add_theme_stylebox_override("panel", sb_panel)
	settings_panel.visible = false; settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-210, -145); settings_panel.custom_minimum_size = Vector2(420, 290)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	var t := Label.new(); t.text = "الإعدادات ووقت اليوم"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(t, 18, Color(1.0, 0.84, 0.40)); vb.add_child(t)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 8)
	row.add_child(_make_btn("صباح", Vector2(84, 42), func(): if world_ref: world_ref._apply_time_of_day(0.22)))
	row.add_child(_make_btn("ظهر", Vector2(84, 42), func(): if world_ref: world_ref._apply_time_of_day(0.42)))
	row.add_child(_make_btn("غروب", Vector2(84, 42), func(): if world_ref: world_ref._apply_time_of_day(0.68)))
	row.add_child(_make_btn("ليل", Vector2(84, 42), func(): if world_ref: world_ref._apply_time_of_day(0.88)))
	vb.add_child(row)
	vb.add_child(_make_btn("العودة لبئر الواحة", Vector2(220, 44), func():
		if player: player.global_position = Vector3(GameManager.WELL_POS.x, 3.0, 10.0)
		settings_panel.visible = false
	))
	vb.add_child(_make_btn("كمّل اللعب", Vector2(220, 46), func(): settings_panel.visible = false, false, true))
	settings_panel.add_child(vb); add_child(settings_panel)

func _build_shop_panel() -> void:
	shop_panel = PanelContainer.new(); shop_panel.add_theme_stylebox_override("panel", sb_panel)
	shop_panel.visible = false; shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.position = Vector2(-220, -155); shop_panel.custom_minimum_size = Vector2(440, 310)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	var t := Label.new(); t.text = "متجر سوق الطور — ترقيات السلاح"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(t, 18, Color(1.0, 0.84, 0.40)); vb.add_child(t)
	vb.add_child(_make_btn("⚔️ صقل السيف (+15 ضرر) — 120 🪙", Vector2(380, 44), func():
		if GameManager.dinars >= 120:
			GameManager.sword_lv += 1; GameManager.add_dinars(-120); GameManager.toast_requested.emit("ترقية السيف للمستوى %d!" % GameManager.sword_lv)
	))
	vb.add_child(_make_btn("🏹 ترقية القوس (+12 ضرر) — 110 🪙", Vector2(380, 44), func():
		if GameManager.dinars >= 110:
			GameManager.bow_lv += 1; GameManager.add_dinars(-110); GameManager.toast_requested.emit("ترقية القوس للمستوى %d!" % GameManager.bow_lv)
	))
	vb.add_child(_make_btn("💧 شفاء كامل — 40 🪙", Vector2(380, 44), func():
		if GameManager.dinars >= 40:
			GameManager.hp = GameManager.max_hp; GameManager.stamina = 100.0; GameManager.add_dinars(-40); GameManager.toast_requested.emit("تم الشفاء الكامل!")
	))
	vb.add_child(_make_btn("إغلاق", Vector2(180, 42), func(): shop_panel.visible = false, false, true))
	shop_panel.add_child(vb); add_child(shop_panel)

func _build_splash_screen() -> void:
	splash_overlay = Control.new()
	splash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/splash.jpg"):
		var bg := TextureRect.new()
		bg.texture = load("res://assets/splash.jpg") as Texture2D
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		splash_overlay.add_child(bg)
	var dim := ColorRect.new(); dim.color = Color(0.06, 0.03, 0.01, 0.45); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	splash_overlay.add_child(dim)

	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", sb_panel)
	card.set_anchors_preset(Control.PRESET_CENTER); card.position = Vector2(-240, -135); card.custom_minimum_size = Vector2(480, 270)
	var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 12)
	var badge := Label.new(); badge.text = "✦ نسخة Godot 4.3 PBR + HDRI — v4.1 ✦"; badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(badge, 14, Color(1.0, 0.86, 0.45)); vb.add_child(badge)
	var h1 := Label.new(); h1.text = "طور سيناء: فجر الجاهلية"; h1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(h1, 32, Color(1.0, 0.92, 0.68)); vb.add_child(h1)
	var sub := Label.new(); sub.text = "خامات PBR حقيقية 1K · سماء HDRI واقعية · حصان 3D متحرك\nخريطة تفاعلية · نظام ثأر · حفظ تلقائي"; sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(sub, 14, Color(0.98, 0.94, 0.84)); vb.add_child(sub)
	vb.add_child(_make_btn("ابدأ المغامرة", Vector2(280, 56), func():
		splash_overlay.visible = false
		GameManager.toast_requested.emit("أهلاً بك في طور سيناء v4.1! 🌅")
	, false, true))
	card.add_child(vb); splash_overlay.add_child(card)
	add_child(splash_overlay)

func _input(event: InputEvent) -> void:
	if player == null or (splash_overlay and splash_overlay.visible): return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var jr := Rect2(joy_bg.global_position, joy_bg.size).grow(28.0)
		if t.pressed:
			if jr.has_point(t.position) and joy_finger == -1:
				joy_finger = t.index; _update_joy(t.position)
			elif t.position.x > get_viewport().get_visible_rect().size.x * 0.45 and cam_finger == -1:
				cam_finger = t.index; last_cam_pos = t.position
		else:
			if t.index == joy_finger:
				joy_finger = -1; joy_knob.position = Vector2(38, 38); player.move_input = Vector2.ZERO
			elif t.index == cam_finger:
				cam_finger = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_finger: _update_joy(d.position)
		elif d.index == cam_finger:
			var dp := d.position - last_cam_pos; last_cam_pos = d.position
			player.apply_camera_orbit(dp.x, dp.y)

func _update_joy(pos: Vector2) -> void:
	var c := joy_bg.global_position + joy_bg.size * 0.5
	var off := pos - c; var max_r := 44.0
	if off.length() > max_r: off = off.normalized() * max_r
	joy_knob.position = Vector2(38, 38) + off
	player.move_input = off / max_r

func _show_toast(msg: String) -> void:
	toast_lbl.text = msg; toast_panel.visible = true; toast_timer = 3.0

func _process(delta: float) -> void:
	hp_bar.value = GameManager.hp; st_bar.value = GameManager.stamina
	stats_lbl.text = "%d 🪙 | ★ %d" % [GameManager.dinars, GameManager.respect]
	wanted_lbl.text = "الثأر: %d/5" % GameManager.wanted
	if player: zone_lbl.text = GameManager.zone_name(player.global_position)
	if map_panel and map_panel.visible and map_canvas: map_canvas.queue_redraw()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0: toast_panel.visible = false
