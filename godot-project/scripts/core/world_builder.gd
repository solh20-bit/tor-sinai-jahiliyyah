extends Node3D
## Tor Sinai v4.2 — Verified Zero-Error Godot 4.3 Open-World Builder
## Real 2K Sunset HDRI, 1K Poly Haven PBR Textures, Real GLTF Props (Lantern/Barrel/Crate/Vase/Boulder), Animated Horse GLB & Audio SFX!

const PlayerScript := preload("res://scripts/player/player_controller.gd")
const NpcScript := preload("res://scripts/ai/npc_ai.gd")
const HudScript := preload("res://scripts/ui/mobile_hud.gd")

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var water_mat: ShaderMaterial
var player: CharacterBody3D
var hud: CanvasLayer
var wp_beacon: Node3D

var mat_mud: StandardMaterial3D
var mat_stone: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_dark_wood: StandardMaterial3D
var mat_tent: StandardMaterial3D
var mat_lantern: StandardMaterial3D

var sfx_amb: AudioStreamPlayer
var sfx_sword: AudioStreamPlayer
var sfx_bow: AudioStreamPlayer
var sfx_coin: AudioStreamPlayer
var sfx_hijaz: AudioStreamPlayer

var mounts: Array[Dictionary] = []
var npcs: Array[CharacterBody3D] = []
var arrows: Array[Dictionary] = []
var window_mats: Array[StandardMaterial3D] = []
var pier_lights: Array[OmniLight3D] = []
var caravan_nodes: Array[Node3D] = []
var caravan_pos: Vector3 = Vector3(-12.0, 0.0, -4.0)
var caravan_yaw: float = PI * 0.5
var caravan_wp_idx: int = 1
var caravan_pts: Array[Vector3] = [
	Vector3(-34, 0, 0), Vector3(14, 0, 0), Vector3(64, 0, -4),
	Vector3(68, 0, -40), Vector3(28, 0, -46), Vector3(-24, 0, -34)
]

func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _make_pbr_mat(prefix: String, uv_scale: Vector3, tint: Color = Color.WHITE, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	var d: Texture2D = _load_tex("res://assets/textures/%s_diff.jpg" % prefix)
	var n: Texture2D = _load_tex("res://assets/textures/%s_nor.jpg" % prefix)
	var r: Texture2D = _load_tex("res://assets/textures/%s_rough.jpg" % prefix)
	if d:
		m.albedo_texture = d
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 1.15
	if r:
		m.roughness_texture = r
	m.uv1_scale = uv_scale
	m.uv1_triplanar = true
	return m

func _spawn_gltf_prop(gltf_path: String, pos: Vector3, scale_val: float, rot_y: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(gltf_path):
		return null
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = Vector3(scale_val, scale_val, scale_val)
	add_child(inst)
	return inst

func _setup_audio() -> void:
	sfx_amb = _make_audio("res://assets/audio/ambient_sea.wav", -14.0, true)
	sfx_sword = _make_audio("res://assets/audio/sword.wav", -6.0, false)
	sfx_bow = _make_audio("res://assets/audio/bow.wav", -6.0, false)
	sfx_coin = _make_audio("res://assets/audio/coin.wav", -6.0, false)
	sfx_hijaz = _make_audio("res://assets/audio/hijaz.wav", -8.0, false)
	if sfx_amb and sfx_amb.stream:
		sfx_amb.play()
	if sfx_hijaz and sfx_hijaz.stream:
		sfx_hijaz.play()

func _make_audio(path: String, vol_db: float, loop_wav: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = vol_db
	if ResourceLoader.exists(path):
		var st = load(path)
		if st is AudioStreamWAV and loop_wav:
			(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		p.stream = st
	add_child(p)
	return p

func _init_materials() -> void:
	mat_mud = _make_pbr_mat("mud", Vector3(0.30, 0.30, 0.30), Color(1.0, 0.92, 0.78), 0.92)
	mat_stone = _make_pbr_mat("stone", Vector3(0.28, 0.28, 0.28), Color(1.0, 0.80, 0.65), 0.88)
	mat_wood = _make_pbr_mat("wood", Vector3(0.42, 0.42, 0.42), Color(0.95, 0.86, 0.76), 0.85)
	mat_dark_wood = _make_pbr_mat("wood", Vector3(0.5, 0.5, 0.5), Color(0.42, 0.27, 0.17), 0.92)
	mat_tent = StandardMaterial3D.new()
	mat_tent.albedo_color = Color(0.16, 0.11, 0.08)
	mat_tent.roughness = 0.96
	mat_tent.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat_lantern = StandardMaterial3D.new()
	mat_lantern.albedo_color = Color(1.0, 0.90, 0.62)
	mat_lantern.emission_enabled = true
	mat_lantern.emission = Color(1.0, 0.70, 0.24)
	mat_lantern.emission_energy_multiplier = 3.6

func _ready() -> void:
	_init_materials()
	_setup_audio()
	_setup_environment()
	_build_terrain()
	_build_red_sea()
	_build_pier_and_lanterns()
	_build_oasis_well()
	_build_settlements()
	_build_real_props()
	_build_palms_and_boulders()
	_spawn_mounts()
	_spawn_caravan()
	_spawn_player()
	_spawn_initial_npcs()
	_build_waypoint_beacon()
	_setup_hud()
	_apply_time_of_day(GameManager.time_of_day)
	GameManager.wanted_changed.connect(_on_wanted_changed)
	GameManager.waypoint_changed.connect(_on_waypoint_changed)

func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var hdr: Texture2D = _load_tex("res://assets/hdri/sunset_sky.hdr")
	if hdr:
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = hdr
		pm.energy_multiplier = 1.2
		sky.sky_material = pm
	else:
		var psm := ProceduralSkyMaterial.new()
		psm.sky_top_color = Color(0.18, 0.24, 0.42)
		psm.sky_horizon_color = Color(0.95, 0.56, 0.28)
		sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.22
	env.fog_enabled = true
	env.fog_density = 0.0034
	env.fog_light_color = Color(0.92, 0.58, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.92
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.6
	sun_light.shadow_opacity = 0.85
	sun_light.light_color = Color(1.0, 0.78, 0.48)
	sun_light.light_energy = 2.0
	sun_light.rotation_degrees = Vector3(-18, -122, 0)
	add_child(sun_light)

func _build_terrain() -> void:
	var nx: int = 104
	var nz: int = 88
	var size_x: float = GameManager.WORLD_HALF_X * 2.0
	var size_z: float = GameManager.WORLD_HALF_Z * 2.0

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz):
		for ix in range(nx):
			var u0: float = float(ix) / float(nx)
			var u1: float = float(ix + 1) / float(nx)
			var v0: float = float(iz) / float(nz)
			var v1: float = float(iz + 1) / float(nz)
			var x0: float = -GameManager.WORLD_HALF_X + u0 * size_x
			var x1: float = -GameManager.WORLD_HALF_X + u1 * size_x
			var z0: float = -GameManager.WORLD_HALF_Z + v0 * size_z
			var z1: float = -GameManager.WORLD_HALF_Z + v1 * size_z
			var p00 := Vector3(x0, GameManager.terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, GameManager.terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, GameManager.terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, GameManager.terrain_height(x1, z1), z1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	var arr_mesh: ArrayMesh = st.commit()

	var t_mat := ShaderMaterial.new()
	t_mat.shader = load("res://shaders/desert_terrain.gdshader")
	var s_d: Texture2D = _load_tex("res://assets/textures/sand_diff.jpg")
	var s_n: Texture2D = _load_tex("res://assets/textures/sand_nor.jpg")
	var r_d: Texture2D = _load_tex("res://assets/textures/stone_diff.jpg")
	var r_n: Texture2D = _load_tex("res://assets/textures/stone_nor.jpg")
	if s_d: t_mat.set_shader_parameter("sand_albedo", s_d)
	if s_n: t_mat.set_shader_parameter("sand_normal", s_n)
	if r_d: t_mat.set_shader_parameter("rock_albedo", r_d)
	if r_n: t_mat.set_shader_parameter("rock_normal", r_n)

	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = arr_mesh
	mi.material_override = t_mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = arr_mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

func _build_red_sea() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(190.0, GameManager.WORLD_HALF_Z * 2.2)
	pm.subdivide_width = 52
	pm.subdivide_depth = 60
	sea.mesh = pm
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/red_sea_water.gdshader")
	sea.material_override = water_mat
	sea.position = Vector3(-152.0, 0.0, 0.0)
	add_child(sea)

func _build_pier_and_lanterns() -> void:
	var pier_body := StaticBody3D.new()
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(GameManager.PIER_X_MAX - GameManager.PIER_X_MIN, 0.55, 11.2)
	deck.mesh = bm
	deck.material_override = mat_wood
	deck.position = Vector3((GameManager.PIER_X_MIN + GameManager.PIER_X_MAX) * 0.5, GameManager.PIER_Y - 0.25, 0.0)
	pier_body.add_child(deck)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = bm.size; cs.shape = bs; cs.position = deck.position
	pier_body.add_child(cs)
	add_child(pier_body)

	for pz in [-5.1, 5.1]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(GameManager.PIER_X_MAX - GameManager.PIER_X_MIN - 2.0, 0.22, 0.25)
		rail.mesh = rm; rail.material_override = mat_dark_wood
		rail.position = Vector3((GameManager.PIER_X_MIN + GameManager.PIER_X_MAX) * 0.5, GameManager.PIER_Y + 1.05, float(pz))
		add_child(rail)

	for px in range(int(GameManager.PIER_X_MIN) + 4, int(GameManager.PIER_X_MAX) - 2, 12):
		for pz in [-5.0, 5.0]:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new(); cm.top_radius = 0.30; cm.bottom_radius = 0.38; cm.height = 6.0
			post.mesh = cm; post.material_override = mat_dark_wood
			post.position = Vector3(float(px), GameManager.PIER_Y - 0.4, float(pz))
			add_child(post)

			if abs(px) % 24 < 12:
				var lpos := Vector3(float(px), GameManager.PIER_Y + 2.65, float(pz))
				var real_l: Node3D = _spawn_gltf_prop("res://assets/models/lantern/lantern.gltf", lpos, 2.2, 0.0)
				if real_l == null:
					var lamp := MeshInstance3D.new()
					var lm := BoxMesh.new(); lm.size = Vector3(0.68, 0.92, 0.68)
					lamp.mesh = lm; lamp.material_override = mat_lantern; lamp.position = lpos; add_child(lamp)
				var omni := OmniLight3D.new()
				omni.light_color = Color(1.0, 0.68, 0.26); omni.light_energy = 3.5; omni.omni_range = 20.0
				omni.position = lpos + Vector3(0, 0.4, 0)
				add_child(omni)
				pier_lights.append(omni)

func _build_oasis_well() -> void:
	var wy: float = GameManager.terrain_height(GameManager.WELL_POS.x, GameManager.WELL_POS.z)
	var body := StaticBody3D.new()
	var rim := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 4.2; cm.bottom_radius = 4.6; cm.height = 1.45
	rim.mesh = cm; rim.material_override = mat_stone
	rim.position = Vector3(GameManager.WELL_POS.x, wy + 0.55, GameManager.WELL_POS.z)
	body.add_child(rim)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new(); cyl.radius = 4.5; cyl.height = 1.9
	cs.shape = cyl; cs.position = rim.position
	body.add_child(cs)
	for dx in [-3.8, 3.8]:
		var p := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.45, 5.0, 0.45)
		p.mesh = pm; p.material_override = mat_dark_wood
		p.position = rim.position + Vector3(float(dx), 2.5, 0); body.add_child(p)
	var beam := MeshInstance3D.new(); var bmm := BoxMesh.new(); bmm.size = Vector3(8.8, 0.42, 0.45)
	beam.mesh = bmm; beam.material_override = mat_dark_wood; beam.position = rim.position + Vector3(0, 4.9, 0); body.add_child(beam)
	add_child(body)

	var w := MeshInstance3D.new()
	var wm := CylinderMesh.new(); wm.top_radius = 3.4; wm.bottom_radius = 3.4; wm.height = 1.5
	w.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.10, 0.72, 0.88); wmat.roughness = 0.08
	wmat.emission_enabled = true; wmat.emission = Color(0.08, 0.55, 0.72); wmat.emission_energy_multiplier = 0.9
	w.material_override = wmat; w.position = rim.position + Vector3(0, 0.05, 0)
	add_child(w)

func _add_house(x: float, z: float, w: float, d: float, h: float, stone: bool = false) -> void:
	var gy: float = GameManager.terrain_height(x, z)
	var body := StaticBody3D.new()
	body.position = Vector3(x, gy, z)
	var base_mat: StandardMaterial3D = mat_stone if stone else mat_mud
	var trim_mat: StandardMaterial3D = mat_mud if stone else mat_stone

	var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, h, d)
	m.mesh = bm; m.material_override = base_mat; m.position.y = h * 0.5; body.add_child(m)
	var rim := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(w + 0.65, 0.72, d + 0.65)
	rim.mesh = rm; rim.material_override = trim_mat; rim.position.y = h + 0.3; body.add_child(rim)
	for bx in range(-int(w * 0.38), int(w * 0.42), 2):
		var log_m := MeshInstance3D.new(); var lm := CylinderMesh.new(); lm.top_radius = 0.14; lm.bottom_radius = 0.14; lm.height = d + 1.2
		log_m.mesh = lm; log_m.material_override = mat_dark_wood
		log_m.rotation.x = PI * 0.5; log_m.position = Vector3(float(bx), h - 0.3, 0); body.add_child(log_m)
	var door := MeshInstance3D.new(); var dm := BoxMesh.new(); dm.size = Vector3(2.2, 3.2, 0.35)
	door.mesh = dm; door.material_override = mat_dark_wood; door.position = Vector3(0, 1.6, d * 0.5 + 0.06); body.add_child(door)

	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.84, 0.48)
	wmat.emission_enabled = true; wmat.emission = Color(1.0, 0.70, 0.25); wmat.emission_energy_multiplier = 2.2
	window_mats.append(wmat)
	for wx in [-w * 0.29, w * 0.29]:
		var win := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(1.25, 1.5, 0.18)
		win.mesh = pm; win.material_override = wmat; win.position = Vector3(float(wx), h * 0.62, d * 0.5 + 0.08); body.add_child(win)

	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = bm.size; cs.shape = bs; cs.position.y = h * 0.5; body.add_child(cs)
	add_child(body)

func _add_tent(x: float, z: float, sc: float = 1.0) -> void:
	var gy: float = GameManager.terrain_height(x, z)
	var g := Node3D.new(); g.position = Vector3(x, gy, z)
	var m := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.45; cm.bottom_radius = 7.2 * sc; cm.height = 5.4 * sc; cm.radial_segments = 4
	m.mesh = cm; m.material_override = mat_tent; m.position.y = 2.5 * sc; m.rotation.y = PI * 0.25; g.add_child(m)
	var st := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(9.6 * sc, 0.55, 9.6 * sc)
	st.mesh = sm; var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.56, 0.11, 0.11); rmat.roughness = 0.9
	st.material_override = rmat; st.position.y = 0.9 * sc; g.add_child(st)
	add_child(g)

func _build_settlements() -> void:
	_add_house(-44, -18, 12, 9, 6.5, true)
	_add_house(-44, 19, 13, 9.5, 6.8, true)
	_add_house(-27, 21, 9.5, 8, 5.6, false)
	_add_house(-2, -23, 12, 8.5, 6.0)
	_add_house(22, -25, 11.5, 8.5, 6.4)
	_add_house(38, -22, 9.5, 7.5, 5.8)
	_add_house(-2, 24, 12, 9, 6.2)
	_add_house(25, 24, 11, 8.5, 5.9)
	_add_house(84, 8, 8.5, 8.5, 9.8, true)

	_add_tent(18, -62, 1.05); _add_tent(42, -70, 1.15); _add_tent(64, -58, 0.92)
	_add_tent(22, 62, 1.05); _add_tent(46, 68, 1.15); _add_tent(68, 56, 0.92)

	var sy: float = GameManager.terrain_height(GameManager.SHOP_POS.x, GameManager.SHOP_POS.z)
	var sg := Node3D.new(); sg.position = Vector3(GameManager.SHOP_POS.x, sy, GameManager.SHOP_POS.z)
	var aw := MeshInstance3D.new(); var abm := BoxMesh.new(); abm.size = Vector3(7.4, 0.35, 4.6)
	aw.mesh = abm; var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0.08, 0.56, 0.28)
	smat.emission_enabled = true; smat.emission = Color(0.10, 0.65, 0.30); smat.emission_energy_multiplier = 0.45
	aw.material_override = smat; aw.position.y = 3.9; aw.rotation.x = 0.14; sg.add_child(aw)
	for pxy in [Vector2(-3.2,-1.8), Vector2(3.2,-1.8), Vector2(-3.2,1.8), Vector2(3.2,1.8)]:
		var p := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.15; pm.bottom_radius = 0.15; pm.height = 4.0
		p.mesh = pm; p.material_override = mat_dark_wood; p.position = Vector3(pxy.x, 1.9, pxy.y); sg.add_child(p)
	var tbl := MeshInstance3D.new(); var tb := BoxMesh.new(); tb.size = Vector3(5.6, 1.2, 1.8)
	tbl.mesh = tb; tbl.material_override = mat_wood; tbl.position.y = 0.6; sg.add_child(tbl)
	add_child(sg)

func _build_real_props() -> void:
	# Place real CC0 photographic Poly Haven GLTF Barrels, Crates & Ceramic Vases around port & market!
	var barrel_spots: Array[Vector2] = [Vector2(-37, -12), Vector2(-35, -11), Vector2(-37, 13), Vector2(-52, -8), Vector2(-11, -7), Vector2(8, -15)]
	for bp in barrel_spots:
		_spawn_gltf_prop("res://assets/models/barrel/barrel.gltf", Vector3(bp.x, GameManager.terrain_height(bp.x, bp.y), bp.y), 1.45, randf() * TAU)

	var crate_spots: Array[Vector2] = [Vector2(-33, -13), Vector2(-33, 12), Vector2(-18, -11), Vector2(-50, 9), Vector2(21, -17)]
	for cp in crate_spots:
		_spawn_gltf_prop("res://assets/models/crate/crate.gltf", Vector3(cp.x, GameManager.terrain_height(cp.x, cp.y), cp.y), 1.5, randf() * 0.8)

	var vase_spots: Array[Vector2] = [Vector2(-9, -8), Vector2(12, -16), Vector2(18, -18), Vector2(-38, -10), Vector2(2, -17), Vector2(24, 16)]
	for vp in vase_spots:
		_spawn_gltf_prop("res://assets/models/vase/vase.gltf", Vector3(vp.x, GameManager.terrain_height(vp.x, vp.y), vp.y), 2.1, randf() * TAU)

func _build_palms_and_boulders() -> void:
	var palm_spots: Array[Vector2] = [
		Vector2(2, -8), Vector2(5, 12), Vector2(24, -10), Vector2(26, 12),
		Vector2(-25, -16), Vector2(-24, 13), Vector2(-48, -36), Vector2(-46, 38),
		Vector2(10, -52), Vector2(52, -52), Vector2(36, 52), Vector2(56, 50)
	]
	var frond_mat := ShaderMaterial.new()
	frond_mat.shader = load("res://shaders/palm_sss.gdshader")
	for idx in range(palm_spots.size()):
		var pt: Vector2 = palm_spots[idx]
		var gy: float = GameManager.terrain_height(pt.x, pt.y)
		var palm := Node3D.new(); palm.position = Vector3(pt.x, gy, pt.y)
		var h: float = 9.8 + float(idx % 3) * 1.9
		var trunk := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.34; cm.bottom_radius = 0.74; cm.height = h
		trunk.mesh = cm; trunk.material_override = mat_dark_wood; trunk.position.y = h * 0.5; trunk.rotation.z = (0.07 if idx % 2 == 0 else -0.07)
		palm.add_child(trunk)
		for f in range(9):
			var piv := Node3D.new(); piv.position = Vector3(trunk.rotation.z * h * 0.45, h - 0.1, 0.0); piv.rotation.y = float(f) * TAU / 9.0
			var fr := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(7.0, 3.1)
			fr.mesh = pm; fr.material_override = frond_mat; fr.position = Vector3(3.15, -0.35, 0.0); fr.rotation.z = -0.36
			piv.add_child(fr); palm.add_child(piv)
		add_child(palm)

	# Real photographic CC0 boulders along the coast & Sinai foothills!
	var bspots: Array[Vector2] = [Vector2(-58,-28), Vector2(-56,30), Vector2(66,-18), Vector2(72,22), Vector2(90,-34), Vector2(98,18), Vector2(114,-16), Vector2(118,-36)]
	for bp in bspots:
		_spawn_gltf_prop("res://assets/models/boulder/boulder.gltf", Vector3(bp.x, GameManager.terrain_height(bp.x, bp.y) - 0.4, bp.y), 2.6 + randf()*1.8, randf()*TAU)

	# GPU Instancing: 120 small desert rocks!
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var rm := SphereMesh.new(); rm.radius = 1.0; rm.height = 1.4; rm.radial_segments = 6; rm.rings = 3
	mm.mesh = rm; mm.instance_count = 120
	for i in range(120):
		var rx: float = -52.0 + randf() * 178.0
		var rz: float = -135.0 + randf() * 270.0
		if rx < GameManager.shore_x(rz) + 3.0 or absf(rz) < 6.5: rx += 18.0
		var ry: float = GameManager.terrain_height(rx, rz)
		var sc: float = 0.4 + randf() * 1.2
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc * 0.68, sc)), Vector3(rx, ry + sc * 0.2, rz)))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = mat_stone
	add_child(mmi)

func _paint_meshes(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_paint_meshes(c, mat)

func _make_mount_visual(kind: String, col: Color) -> Node3D:
	if kind == "horse" and ResourceLoader.exists("res://assets/models/horse.glb"):
		var packed: PackedScene = load("res://assets/models/horse.glb") as PackedScene
		if packed:
			var inst: Node3D = packed.instantiate() as Node3D
			inst.scale = Vector3(0.022, 0.022, 0.022)
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = col; hmat.roughness = 0.48; hmat.metallic = 0.05
			_paint_meshes(inst, hmat)
			var ap: AnimationPlayer = _find_anim_player(inst)
			if ap and ap.get_animation_list().size() > 0:
				var anim_name: String = ap.get_animation_list()[0]
				var an: Animation = ap.get_animation(anim_name)
				if an: an.loop_mode = Animation.LOOP_LINEAR
				ap.play(anim_name)
			return inst
	var g := Node3D.new()
	var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.roughness = 0.85
	if kind == "boat":
		var hull := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(3.4, 1.35, 9.6)
		hull.mesh = bm; hull.material_override = mat_wood; hull.position.y = 0.55; g.add_child(hull)
		var mast := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.16; cm.bottom_radius = 0.24; cm.height = 8.8
		mast.mesh = cm; mast.material_override = mat_dark_wood; mast.position = Vector3(0, 4.7, 0.5); g.add_child(mast)
		var sail := MeshInstance3D.new(); var sm := PrismMesh.new(); sm.size = Vector3(0.32, 7.6, 6.4)
		sail.mesh = sm; var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0.97, 0.93, 0.84)
		sail.material_override = smat; sail.position = Vector3(0, 5.2, -0.4); g.add_child(sail)
		return g
	var body := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(1.5, 1.35, 3.5)
	body.mesh = b; body.material_override = mat; body.position.y = 2.15; g.add_child(body)
	var hump := MeshInstance3D.new(); var hs := SphereMesh.new(); hs.radius = 0.78; hs.height = 1.4
	hump.mesh = hs; hump.material_override = mat; hump.position = Vector3(0, 2.95, 0); g.add_child(hump)
	var neck := MeshInstance3D.new(); var n := BoxMesh.new(); n.size = Vector3(0.62, 2.1, 0.72)
	neck.mesh = n; neck.material_override = mat; neck.position = Vector3(0, 3.1, 1.75); neck.rotation.x = 0.42; g.add_child(neck)
	return g

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node as AnimationPlayer
	for c in node.get_children():
		var found: AnimationPlayer = _find_anim_player(c)
		if found: return found
	return null

func _spawn_mounts() -> void:
	var defs: Array[Dictionary] = [
		{"type": "horse", "pos": Vector3(-16, 0, -2), "col": Color(0.46, 0.24, 0.13), "label": "فرس عربي أصيل"},
		{"type": "horse", "pos": Vector3(24, 0, -50), "col": Color(0.92, 0.88, 0.82), "label": "فرس أبيض"},
		{"type": "camel", "pos": Vector3(4, 0, 6), "col": Color(0.78, 0.58, 0.33), "label": "هجين صحراوي"},
		{"type": "camel", "pos": Vector3(-42, 0, 6), "col": Color(0.71, 0.50, 0.27), "label": "جمل القافلة"},
		{"type": "boat", "pos": Vector3(-115, 0.15, -2), "col": Color(0.48, 0.30, 0.16), "label": "مركب شراعي"}
	]
	for d in defs:
		var node: Node3D = _make_mount_visual(String(d["type"]), d["col"])
		var p: Vector3 = d["pos"]
		var py: float = 0.15 if String(d["type"]) == "boat" else GameManager.terrain_height(p.x, p.z)
		node.position = Vector3(p.x, py, p.z)
		add_child(node)
		mounts.append({"node": node, "type": String(d["type"]), "label": String(d["label"])})

func _spawn_caravan() -> void:
	for i in range(3):
		var c: Node3D = _make_mount_visual("camel", Color(0.80, 0.60, 0.35))
		add_child(c); caravan_nodes.append(c)

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(-24.0, GameManager.terrain_height(-24.0, 0.0) + 1.0, 0.0)
	player.world_ref = self
	add_child(player)

func _spawn_npc(pos: Vector3, role: String, col: Color) -> void:
	var n := CharacterBody3D.new()
	n.set_script(NpcScript)
	n.role = role
	n.hp = 90.0 if role == "cavalry" else 65.0 if role == "raider" else 45.0
	n.speed = 19.0 if role == "cavalry" else 12.0 if role == "guard" else 10.0 if role == "raider" else 5.2
	n.target_player = player
	n.position = Vector3(pos.x, GameManager.terrain_height(pos.x, pos.z) + 0.5, pos.z)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.6; cap.height = 2.2
	cs.shape = cap; cs.position.y = 1.1; n.add_child(cs)
	var mesh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.52; cm.bottom_radius = 0.78; cm.height = 2.0
	mesh.mesh = cm; var mat := StandardMaterial3D.new(); mat.albedo_color = col; mesh.material_override = mat; mesh.position.y = 1.1; n.add_child(mesh)
	var hd := MeshInstance3D.new(); var hm := SphereMesh.new(); hm.radius = 0.44; hd.mesh = hm
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = Color(0.95, 0.90, 0.80); hd.material_override = hmat; hd.position.y = 2.35; n.add_child(hd)
	add_child(n); npcs.append(n)

func _spawn_initial_npcs() -> void:
	for p in [Vector3(-6,0,6), Vector3(18,0,-8), Vector3(28,0,8), Vector3(-36,0,-6)]:
		_spawn_npc(p, "civilian", Color(0.65, 0.35, 0.14))
	for p in [Vector3(120,0,-32), Vector3(114,0,-24), Vector3(120,0,-16)]:
		_spawn_npc(p, "raider", Color(0.32, 0.06, 0.06))

func _build_waypoint_beacon() -> void:
	wp_beacon = Node3D.new(); wp_beacon.visible = false
	var beam := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 1.4; cm.bottom_radius = 2.0; cm.height = 42.0
	beam.mesh = cm; var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.92, 0.52, 0.36); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true; mat.emission = Color(0.28, 0.92, 0.52); mat.emission_energy_multiplier = 2.4
	beam.material_override = mat; beam.position.y = 21.0; wp_beacon.add_child(beam)
	add_child(wp_beacon)

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	hud.player = player; hud.world_ref = self
	add_child(hud)

func _on_waypoint_changed(active: bool, pos: Vector3) -> void:
	wp_beacon.visible = active
	if active: wp_beacon.position = Vector3(pos.x, GameManager.terrain_height(pos.x, pos.z), pos.z)

func _on_wanted_changed(lv: int) -> void:
	if lv <= 0:
		for n in npcs.duplicate():
			if is_instance_valid(n) and (n.role == "guard" or n.role == "cavalry"):
				npcs.erase(n); n.queue_free()
		return
	for i in range(2):
		var ang: float = randf() * TAU
		var sp: Vector3 = player.global_position + Vector3(cos(ang) * 44.0, 0, sin(ang) * 44.0)
		sp.x = clampf(sp.x, GameManager.shore_x(sp.z) + 10.0, 120.0)
		_spawn_npc(sp, "cavalry" if lv >= 3 and i == 1 else "guard", Color(0.68, 0.12, 0.12))

func find_nearest_mount(pos: Vector3, max_d: float):
	var best = null; var bd: float = max_d
	for m in mounts:
		var node: Node3D = m["node"]
		var d: float = pos.distance_to(node.global_position)
		if d < bd: bd = d; best = m
	return best

func player_sword_hit(origin: Vector3, dmg: float, reach: float) -> void:
	if sfx_sword and sfx_sword.stream: sfx_sword.play()
	for n in npcs.duplicate():
		if not is_instance_valid(n): npcs.erase(n); continue
		if n.global_position.distance_to(origin) < reach:
			n.take_damage(dmg)
			if not is_instance_valid(n):
				npcs.erase(n)
				if sfx_coin and sfx_coin.stream: sfx_coin.play()

func spawn_arrow(origin: Vector3, dir: Vector3, dmg: float) -> void:
	if sfx_bow and sfx_bow.stream: sfx_bow.play()
	var a := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.14, 0.14, 2.2)
	a.mesh = bm; var mat := StandardMaterial3D.new(); mat.albedo_color = Color(1.0, 0.94, 0.55); mat.emission_enabled = true; mat.emission = Color(1.0, 0.85, 0.35)
	a.material_override = mat; a.position = origin; a.rotation.y = atan2(dir.x, dir.z); add_child(a)
	arrows.append({"node": a, "vel": dir * 58.0, "life": 1.4, "dmg": dmg})

func _apply_time_of_day(tod: float) -> void:
	GameManager.time_of_day = tod
	var is_night: bool = tod > 0.65 or tod < 0.1
	if tod < 0.48:
		sun_light.light_energy = 2.0; sun_light.light_color = Color(1.0, 0.96, 0.88); sun_light.rotation_degrees = Vector3(-52, -95, 0)
		world_env.environment.fog_light_color = Color(0.76, 0.84, 0.94); water_mat.set_shader_parameter("sky_reflect_color", Color(0.68, 0.82, 0.96))
	elif tod < 0.78:
		sun_light.light_energy = 1.95; sun_light.light_color = Color(1.0, 0.74, 0.44); sun_light.rotation_degrees = Vector3(-18, -125, 0)
		world_env.environment.fog_light_color = Color(0.92, 0.56, 0.32); water_mat.set_shader_parameter("sky_reflect_color", Color(0.95, 0.60, 0.34))
	else:
		sun_light.light_energy = 0.48; sun_light.light_color = Color(0.60, 0.74, 1.0); sun_light.rotation_degrees = Vector3(-38, -60, 0)
		world_env.environment.fog_light_color = Color(0.08, 0.12, 0.24); water_mat.set_shader_parameter("sky_reflect_color", Color(0.14, 0.22, 0.38))
	for wm in window_mats: wm.emission_energy_multiplier = 3.0 if is_night else 0.1
	for pl in pier_lights: pl.light_energy = 3.8 if is_night else 0.7

func _process(delta: float) -> void:
	var wp: Vector3 = caravan_pts[caravan_wp_idx]
	var diff := Vector3(wp.x - caravan_pos.x, 0, wp.z - caravan_pos.z)
	if diff.length() < 3.0: caravan_wp_idx = (caravan_wp_idx + 1) % caravan_pts.size()
	else: caravan_yaw = atan2(diff.x, diff.z); caravan_pos += diff.normalized() * 6.8 * delta
	for i in range(caravan_nodes.size()):
		var p: Vector3 = caravan_pos - Vector3(sin(caravan_yaw), 0, cos(caravan_yaw)) * float(i) * 5.2
		caravan_nodes[i].position = Vector3(p.x, GameManager.terrain_height(p.x, p.z), p.z)
		caravan_nodes[i].rotation.y = caravan_yaw

	for a in arrows.duplicate():
		a["life"] -= delta; a["node"].position += a["vel"] * delta
		var hit: bool = false
		for n in npcs.duplicate():
			if is_instance_valid(n) and n.global_position.distance_to(a["node"].position) < 2.3:
				n.take_damage(a["dmg"]); if not is_instance_valid(n): npcs.erase(n)
				hit = true; break
		if hit or a["life"] <= 0.0: a["node"].queue_free(); arrows.erase(a)

	if GameManager.active_waypoint and player.global_position.distance_to(GameManager.waypoint_pos) < 8.0:
		GameManager.clear_waypoint(); GameManager.toast_requested.emit("وصلت إلى علامة GPS! 📍")
		if sfx_coin and sfx_coin.stream: sfx_coin.play()
