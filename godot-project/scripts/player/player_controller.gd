extends CharacterBody3D
## Pro Mobile Movement Controller — State Machine, Coyote Time, Dodge Roll, 3-Hit Sword Combo, Bow & SpringArm Camera

enum State { IDLE, MOVE, SPRINT, JUMP, ROLL, ATTACK }

var state: int = State.IDLE
var move_input: Vector2 = Vector2.ZERO
var sprint_held: bool = false
var cam_yaw: float = PI * 0.5
var cam_pitch: float = -0.32
var cam_mode: int = 0 # 0: Close 3P, 1: Wide 3P, 2: First-Person

var walk_speed: float = 10.5
var sprint_speed: float = 16.5
var jump_velocity: float = 11.8
var gravity: float = 28.0
var coyote_timer: float = 0.0
var roll_timer: float = 0.0
var roll_dir: Vector3 = Vector3.ZERO
var combo_step: int = 0
var attack_timer: float = 0.0
var bow_cd: float = 0.0
var hurt_flash: float = 0.0
var anim_phase: float = 0.0

var mounted_node: Node3D = null
var mount_type: String = "" # "", "horse", "camel", "boat"

var visual_root: Node3D
var leg_l: MeshInstance3D
var leg_r: MeshInstance3D
var sword_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D

var world_ref: Node = null

func _ready() -> void:
	_build_collision()
	_build_visual()
	_build_camera()

func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.65
	cap.height = 2.4
	col.shape = cap
	col.position.y = 1.25
	add_child(col)

func _build_visual() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var robe_mat := StandardMaterial3D.new()
	robe_mat.albedo_color = Color(0.11, 0.30, 0.39)
	robe_mat.roughness = 0.82

	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color(0.85, 0.64, 0.35)
	armor_mat.roughness = 0.58

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.96, 0.91, 0.80)

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.55, 0.38)

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.12, 0.09, 0.06)

	var robe := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.55
	rm.bottom_radius = 0.78
	rm.height = 1.75
	robe.mesh = rm
	robe.material_override = robe_mat
	robe.position.y = 1.35
	visual_root.add_child(robe)

	var torso := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.1, 0.85, 0.62)
	torso.mesh = tm
	torso.material_override = armor_mat
	torso.position.y = 1.9
	visual_root.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.42
	hm.height = 0.84
	head.mesh = hm
	head.material_override = skin_mat
	head.position.y = 2.75
	visual_root.add_child(head)

	var ghutra := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.47
	gm.height = 0.75
	ghutra.mesh = gm
	ghutra.material_override = head_mat
	ghutra.position = Vector3(0, 2.86, -0.05)
	visual_root.add_child(ghutra)

	var agal := MeshInstance3D.new()
	var am := TorusMesh.new()
	am.inner_radius = 0.35
	am.outer_radius = 0.43
	agal.mesh = am
	agal.material_override = dark_mat
	agal.position.y = 3.05
	visual_root.add_child(agal)

	leg_l = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.3, 0.82, 0.32)
	leg_l.mesh = lm
	leg_l.material_override = dark_mat
	leg_l.position = Vector3(-0.26, 0.41, 0)
	visual_root.add_child(leg_l)

	leg_r = leg_l.duplicate()
	leg_r.position.x = 0.26
	visual_root.add_child(leg_r)

	sword_pivot = Node3D.new()
	sword_pivot.position = Vector3(0.75, 2.05, 0.1)
	visual_root.add_child(sword_pivot)

	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.11, 0.22, 2.4)
	blade.mesh = bm
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.95, 0.97, 1.0)
	blade_mat.metallic = 0.75
	blade_mat.roughness = 0.22
	blade.material_override = blade_mat
	blade.position = Vector3(0, 0.1, 1.18)
	sword_pivot.add_child(blade)

func _build_camera() -> void:
	spring_arm = SpringArm3D.new()
	spring_arm.position = Vector3(0, 2.8, 0)
	spring_arm.spring_length = 11.5
	spring_arm.margin = 0.4
	add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 60.0
	camera.far = 450.0
	camera.current = true
	spring_arm.add_child(camera)

func apply_camera_orbit(dx: float, dy: float) -> void:
	var s := 0.0065 * GameManager.cam_sens
	cam_yaw -= dx * s
	cam_pitch = clampf(cam_pitch - dy * s * 0.75, -1.05, 0.22)

func cycle_camera_mode() -> void:
	cam_mode = (cam_mode + 1) % 3
	visual_root.visible = (cam_mode != 2)
	var names := ["كاميرا ثالثة قريبة", "كاميرا ثالثة واسعة", "منظور أول"]
	GameManager.toast_requested.emit(names[cam_mode])

func do_jump() -> void:
	if mount_type == "boat":
		return
	if is_on_floor() or coyote_timer > 0.0:
		velocity.y = jump_velocity * (1.15 if mounted_node != null else 1.0)
		coyote_timer = 0.0
		state = State.JUMP
		GameManager.vibrate(16)

func do_roll() -> void:
	if roll_timer > 0.0 or mounted_node != null or GameManager.stamina < 20.0:
		return
	GameManager.stamina = maxf(0.0, GameManager.stamina - 20.0)
	roll_timer = 0.34
	hurt_flash = 0.38 # brief i-frames during dodge roll!
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir := (fwd * -move_input.y + right * move_input.x)
	if dir.length() < 0.1:
		dir = Vector3(sin(visual_root.rotation.y), 0, cos(visual_root.rotation.y))
	roll_dir = dir.normalized()
	state = State.ROLL
	GameManager.vibrate(22)

func do_sword() -> void:
	if attack_timer > 0.08:
		return
	combo_step = (combo_step % 3) + 1
	attack_timer = 0.28
	state = State.ATTACK
	GameManager.vibrate(26)
	if world_ref and world_ref.has_method("player_sword_hit"):
		var dmg := (28.0 if mounted_node == null else 40.0) + float(GameManager.sword_lv - 1) * 15.0 + float(combo_step * 5)
		world_ref.player_sword_hit(global_position, dmg, 6.2 if mounted_node == null else 8.2)

func do_bow() -> void:
	if bow_cd > 0.0:
		return
	bow_cd = maxf(0.24, 0.45 - float(GameManager.bow_lv - 1) * 0.06)
	GameManager.vibrate(18)
	var yaw := (cam_yaw + PI) if cam_mode == 2 else visual_root.rotation.y
	var dir := Vector3(sin(yaw), 0, cos(yaw)).normalized()
	if world_ref and world_ref.has_method("spawn_arrow"):
		world_ref.spawn_arrow(global_position + Vector3(0, 2.3, 0) + dir * 1.4, dir, 30.0 + float(GameManager.bow_lv - 1) * 12.0)

func toggle_mount() -> void:
	if mounted_node != null:
		mounted_node = null
		mount_type = ""
		visual_root.position.y = 0.0
		GameManager.toast_requested.emit("ترجّلت على قدميك")
		GameManager.vibrate(25)
		return
	if world_ref and world_ref.has_method("find_nearest_mount"):
		var found = world_ref.find_nearest_mount(global_position, 9.5)
		if found != null:
			mounted_node = found["node"]
			mount_type = found["type"]
			global_position = mounted_node.global_position
			visual_root.position.y = 2.0 if mount_type != "boat" else 0.85
			GameManager.toast_requested.emit("ركبت %s!" % found["label"])
			GameManager.vibrate(35)
		else:
			GameManager.toast_requested.emit("اقرب من فرس أو جمل أو قارب!")

func _physics_process(delta: float) -> void:
	# Timers
	if bow_cd > 0.0:
		bow_cd -= delta
	if hurt_flash > 0.0:
		hurt_flash -= delta
	if attack_timer > 0.0:
		attack_timer -= delta
		var p := 1.0 - attack_timer / 0.28
		var dir_sign := 1.0 if combo_step % 2 == 1 else -1.0
		sword_pivot.rotation.y = dir_sign * (-1.6 + p * 3.2)
	else:
		sword_pivot.rotation.y = lerpf(sword_pivot.rotation.y, 0.0, delta * 12.0)

	# Gravity & Coyote Time
	if mount_type == "boat":
		global_position.y = lerpf(global_position.y, 0.15, delta * 8.0)
		velocity.y = 0.0
	else:
		if is_on_floor():
			coyote_timer = 0.14
		else:
			coyote_timer = maxf(0.0, coyote_timer - delta)
			velocity.y -= gravity * delta

	# Movement input relative to camera yaw
	var kb_in := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb_in.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb_in.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb_in.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb_in.y += 1.0
	var inp := (move_input + kb_in).limit_length(1.0)

	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var wish := (fwd * -inp.y + right * inp.x)

	if roll_timer > 0.0:
		roll_timer -= delta
		velocity.x = roll_dir.x * 23.0
		velocity.z = roll_dir.z * 23.0
		visual_root.rotation.x = lerpf(visual_root.rotation.x, TAU, delta * 10.0)
	else:
		visual_root.rotation.x = 0.0
		var sprinting := (sprint_held or Input.is_key_pressed(KEY_SHIFT)) and inp.length() > 0.1 and GameManager.stamina > 2.0
		if sprinting:
			GameManager.stamina = maxf(0.0, GameManager.stamina - delta * 22.0)
		else:
			GameManager.stamina = minf(100.0, GameManager.stamina + delta * 18.0)

		var base_spd := walk_speed
		if mount_type == "horse":
			base_spd = 26.0
		elif mount_type == "camel":
			base_spd = 20.0
		elif mount_type == "boat":
			base_spd = 22.0
		var target_spd := base_spd * (1.42 if sprinting else 1.0)
		var target_vel := wish * target_spd
		velocity.x = lerpf(velocity.x, target_vel.x, delta * 11.0)
		velocity.z = lerpf(velocity.z, target_vel.z, delta * 11.0)

		if wish.length() > 0.08:
			var target_yaw := atan2(wish.x, wish.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, delta * 12.0)
			anim_phase += delta * (13.0 if sprinting else 9.0)
			leg_l.rotation.x = sin(anim_phase) * 0.65
			leg_r.rotation.x = -leg_l.rotation.x
		else:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, delta * 10.0)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, delta * 10.0)

	move_and_slide()

	# Keep player within bounds / water constraints
	global_position.x = clampf(global_position.x, -GameManager.WORLD_HALF_X + 10.0, 144.0)
	global_position.z = clampf(global_position.z, -GameManager.WORLD_HALF_Z + 10.0, GameManager.WORLD_HALF_Z - 10.0)
	if mount_type == "boat":
		global_position.x = minf(global_position.x, GameManager.shore_x(global_position.z) - 5.5)
	elif not GameManager.is_on_pier(global_position.x, global_position.z):
		global_position.x = maxf(global_position.x, GameManager.shore_x(global_position.z) + 1.0)

	if mounted_node != null:
		mounted_node.global_position = Vector3(global_position.x, global_position.y, global_position.z)
		mounted_node.rotation.y = visual_root.rotation.y

	# Update SpringArm3D camera smoothly
	spring_arm.rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	var target_len := 11.5
	if cam_mode == 1:
		target_len = 21.0
	elif cam_mode == 2:
		target_len = 0.0
	elif mount_type == "boat":
		target_len = 19.5
	elif mounted_node != null:
		target_len = 15.5
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, delta * 7.0)
	spring_arm.position.y = lerpf(spring_arm.position.y, 4.1 if mounted_node != null else 2.8, delta * 8.0)

	# Oasis Well passive healing
	if Vector2(global_position.x - GameManager.WELL_POS.x, global_position.z - GameManager.WELL_POS.z).length() < 11.0:
		GameManager.hp = minf(GameManager.max_hp, GameManager.hp + delta * 18.0)

	# Wanted evade logic
	if GameManager.wanted > 0:
		GameManager.evade_timer -= delta * (1.8 if mount_type == "boat" else 0.7)
		if GameManager.evade_timer <= 0.0:
			GameManager.clear_wanted()
			GameManager.toast_requested.emit("هربت من فرسان الثأر وهدأت القبيلة! ✨")

func take_damage(dmg: float) -> void:
	if hurt_flash > 0.0:
		return
	hurt_flash = 0.42
	GameManager.hp = maxf(0.0, GameManager.hp - dmg)
	GameManager.vibrate(60)
	GameManager.stats_changed.emit()
	if GameManager.hp <= 0.0:
		GameManager.hp = GameManager.max_hp
		global_position = Vector3(GameManager.WELL_POS.x, 3.0, GameManager.WELL_POS.z + 8.0)
		mounted_node = null
		mount_type = ""
		GameManager.clear_wanted()
		GameManager.toast_requested.emit("استفقت عند بئر الواحة — استجمع قواك!")
