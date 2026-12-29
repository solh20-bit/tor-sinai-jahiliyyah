extends Node
## Global Autoload singleton for Tor Sinai: Dawn of Jahiliyyah (Godot 4)

signal stats_changed
signal wanted_changed(level: int)
signal mission_changed(title: String, desc: String, timer: float)
signal toast_requested(msg: String)
signal waypoint_changed(active: bool, pos: Vector3)

const SAVE_PATH := "user://tor_sinai_save.json"
const WORLD_HALF_X := 190.0
const WORLD_HALF_Z := 160.0
const WELL_POS := Vector3(14.0, 0.0, 0.0)
const SHOP_POS := Vector3(-14.0, 0.0, -10.0)
const CAVE_POS := Vector3(132.0, 0.0, -26.0)
const PIER_X_MIN := -108.0
const PIER_X_MAX := -56.0
const PIER_Y := 1.75

const FAST_TRAVEL := {
	"port": {"pos": Vector3(-48.0, 2.5, 0.0), "name": "ميناء الطور"},
	"oasis": {"pos": Vector3(14.0, 2.8, 10.0), "name": "واحة النخيل"},
	"north": {"pos": Vector3(30.0, 2.8, -50.0), "name": "القبيلة الشمالية"},
	"south": {"pos": Vector3(32.0, 2.8, 50.0), "name": "القبيلة الجنوبية"},
	"cave": {"pos": Vector3(104.0, 3.8, -20.0), "name": "مغارة سيناء"}
}

var hp: float = 100.0
var max_hp: float = 100.0
var stamina: float = 100.0
var dinars: int = 200
var respect: int = 0
var sword_lv: int = 1
var bow_lv: int = 1
var wanted: int = 0
var wanted_heat: float = 0.0
var evade_timer: float = 0.0
var time_of_day: float = 0.68 # 0.22 morning, 0.42 noon, 0.68 golden sunset, 0.88 night
var quality: int = 1 # 0=Low, 1=Medium, 2=High
var cam_sens: float = 1.0

var active_waypoint: bool = false
var waypoint_pos: Vector3 = Vector3.ZERO
var mission_active: bool = false
var mission_title: String = ""
var mission_desc: String = ""
var mission_timer: float = 0.0

func _ready() -> void:
	load_game()

func shore_x(z: float) -> float:
	return -66.0 + sin(z * 0.031) * 14.0 + cos(z * 0.072 + 1.1) * 6.0

func is_on_pier(x: float, z: float) -> bool:
	return x >= PIER_X_MIN and x <= PIER_X_MAX and z >= -5.5 and z <= 5.5

func terrain_height(x: float, z: float) -> float:
	var sx := shore_x(z)
	if x < sx:
		return max(-5.8, (x - sx) * 0.17)
	var dist := x - sx
	var h := minf(2.7, dist * 0.125)
	if dist > 14.0 and x < 102.0:
		h += sin(x * 0.048) * cos(z * 0.042) * 1.1 + sin((x + z) * 0.026) * 0.65
	var wd := Vector2(x - WELL_POS.x, z - WELL_POS.z).length()
	if wd < 32.0:
		var t := maxf(0.0, 1.0 - wd / 32.0)
		h = lerpf(h, 1.65, t * t)
	if x > 94.0:
		var m := (x - 94.0) / 68.0
		var pass_f := clampf(Vector2(x - CAVE_POS.x, z - CAVE_POS.z).length() / 26.0, 0.14, 1.0)
		var peaks := 1.0 + 0.55 * absf(sin(z * 0.085)) + 0.42 * cos(x * 0.12 - z * 0.07)
		h += pow(m, 1.48) * 52.0 * peaks * pass_f
	return h

func zone_name(pos: Vector3) -> String:
	if pos.x < shore_x(pos.z):
		return "البحر الأحمر"
	if pos.x < -25.0:
		return "ميناء الطور"
	if pos.z < -42.0:
		return "القبيلة الشمالية"
	if pos.z > 42.0:
		return "القبيلة الجنوبية"
	if pos.x > 105.0:
		return "مغارة سيناء"
	if pos.x > 65.0:
		return "سفوح الجبال"
	if Vector2(pos.x - WELL_POS.x, pos.z - WELL_POS.z).length() < 22.0:
		return "واحة النخيل"
	return "سوق الطور"

func add_dinars(amount: int) -> void:
	dinars = max(0, dinars + amount)
	stats_changed.emit()
	save_game()

func raise_wanted(amount: float) -> void:
	wanted_heat = minf(5.0, wanted_heat + amount)
	var new_lv := mini(5, int(ceilf(wanted_heat)))
	if new_lv > wanted:
		wanted = new_lv
		wanted_changed.emit(wanted)
		toast_requested.emit("⚔️ ارتفع الثأر للمستوى %d!" % wanted)
		vibrate(55)
	evade_timer = 11.0

func clear_wanted() -> void:
	wanted = 0
	wanted_heat = 0.0
	evade_timer = 0.0
	wanted_changed.emit(0)

func set_waypoint(pos: Vector3) -> void:
	active_waypoint = true
	waypoint_pos = pos
	waypoint_changed.emit(true, pos)
	toast_requested.emit("تم وضع علامة GPS 📍")

func clear_waypoint() -> void:
	active_waypoint = false
	waypoint_changed.emit(false, Vector3.ZERO)

func vibrate(ms: int) -> void:
	if OS.has_feature("android"):
		Input.vibrate_handheld(ms)

func save_game() -> void:
	var data := {
		"dinars": dinars,
		"respect": respect,
		"sword_lv": sword_lv,
		"bow_lv": bow_lv,
		"quality": quality,
		"cam_sens": cam_sens
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		dinars = int(parsed.get("dinars", 200))
		respect = int(parsed.get("respect", 0))
		sword_lv = int(parsed.get("sword_lv", 1))
		bow_lv = int(parsed.get("bow_lv", 1))
		quality = int(parsed.get("quality", 1))
		cam_sens = float(parsed.get("cam_sens", 1.0))
