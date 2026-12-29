extends CharacterBody3D
## Reusable AI controller for Civilians, Cave Raiders, Tribe Guards, and Mounted Cavalry

var role: String = "civilian" # "civilian" | "raider" | "guard" | "cavalry"
var hp: float = 50.0
var speed: float = 5.5
var home_pos: Vector3 = Vector3.ZERO
var atk_cd: float = 0.0
var wander_timer: float = 0.0
var wander_dir: Vector3 = Vector3.FORWARD
var target_player: Node3D = null
var gravity: float = 28.0

func _ready() -> void:
	home_pos = global_position

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	if atk_cd > 0.0:
		atk_cd -= delta

	var move_dir := Vector3.ZERO
	if target_player != null:
		var diff := target_player.global_position - global_position
		diff.y = 0.0
		var dist := diff.length()
		if (role == "guard" or role == "cavalry") and GameManager.wanted > 0:
			if dist > 3.2:
				move_dir = diff.normalized()
			elif atk_cd <= 0.0:
				atk_cd = 1.0
				target_player.take_damage(14.0 if role == "cavalry" else 9.0)
		elif role == "raider" and dist < 26.0:
			if dist > 3.2:
				move_dir = diff.normalized()
			elif atk_cd <= 0.0:
				atk_cd = 1.1
				target_player.take_damage(10.0)
		else:
			wander_timer -= delta
			if wander_timer <= 0.0:
				wander_timer = 2.0 + randf() * 3.0
				var ang := randf() * TAU
				wander_dir = Vector3(cos(ang), 0, sin(ang))
			move_dir = wander_dir * 0.45

	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	if move_dir.length() > 0.08:
		rotation.y = lerp_angle(rotation.y, atan2(move_dir.x, move_dir.z), delta * 8.0)

	move_and_slide()
	if not GameManager.is_on_pier(global_position.x, global_position.z):
		global_position.x = maxf(global_position.x, GameManager.shore_x(global_position.z) + 1.0)

func take_damage(dmg: float) -> void:
	hp -= dmg
	if role == "civilian":
		GameManager.raise_wanted(0.9)
	if hp <= 0.0:
		GameManager.add_dinars(40 if role == "cavalry" else 30 if role == "raider" else 20)
		GameManager.respect += 12 if role == "raider" else 6
		queue_free()
