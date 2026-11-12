class_name Player
extends CharacterBody3D
## Controlador em primeira pessoa: andar, correr, pular, olhar, lanterna,
## dano de queda e interação. Toda a lógica do mundo fica fora daqui.

signal prompt_changed(text: String)
signal died
signal flashlight_changed(on: bool)

const WALK_SPEED := 5.4
const SPRINT_SPEED := 8.4
const ACCELERATION := 16.0
const JUMP_VELOCITY := 6.2
const GRAVITY := 24.0
const MOUSE_SENSITIVITY := 0.0023
const SAFE_FALL_SPEED := 20.0
const EYE_HEIGHT := 1.62
const FIRE_COOLDOWN := 0.55
const WEAPON_BASE := Vector3(0.25, -0.20, -0.55)

var input_enabled := false
var world: Node = null

var camera: Camera3D
var head: Node3D
var flashlight: SpotLight3D
var weapon: Node3D

var _muzzle_light: OmniLight3D
var _fire_cooldown := 0.0
var _recoil := 0.0

var _pitch := 0.0
var _bob_time := 0.0
var _step_accum := 0.0
var _was_on_floor := true
var _dying := false
var _flashlight_on := false
var _prompt_cooldown := 0.0
var _last_prompt := ""


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.75
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	head = Node3D.new()
	head.position.y = EYE_HEIGHT
	add_child(head)

	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.05
	camera.far = 420.0
	camera.current = true
	head.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.position = Vector3(0.22, -0.12, 0.0)
	flashlight.light_color = Color(1.0, 0.93, 0.78)
	flashlight.light_energy = 7.8
	flashlight.spot_range = 46.0
	flashlight.spot_angle = 35.0
	flashlight.spot_attenuation = 0.92
	flashlight.shadow_enabled = false
	flashlight.visible = _flashlight_on
	camera.add_child(flashlight)

	_build_weapon()

	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(52.0)
	slide_on_ceiling = true


func apply_look(relative: Vector2) -> void:
	if not input_enabled:
		return
	rotation.y -= relative.x * MOUSE_SENSITIVITY
	_pitch = clampf(_pitch - relative.y * MOUSE_SENSITIVITY, deg_to_rad(-88.0), deg_to_rad(88.0))
	head.rotation.x = _pitch


# --- aturdidor -------------------------------------------------------------

## Arma procedural em primeira pessoa. Fica sempre em punho: o retículo da HUD
## só aparece junto com ela. O modelo é montado por caixas para manter o
## visual PSX sem depender de assets externos.
func _build_weapon() -> void:
	weapon = Node3D.new()
	weapon.name = "StunGun"
	weapon.position = WEAPON_BASE
	camera.add_child(weapon)

	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.20, 0.22, 0.20)
	shell.roughness = 0.72
	shell.metallic = 0.25

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.10, 0.11, 0.10)
	dark.roughness = 0.85

	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.16, 0.42, 0.38)
	glow.emission_enabled = true
	glow.emission = Color(0.35, 0.95, 0.86)
	glow.emission_energy_multiplier = 1.8

	_weapon_box(Vector3(0.09, 0.10, 0.34), Vector3(0.0, 0.0, -0.10), shell)
	_weapon_box(Vector3(0.06, 0.15, 0.08), Vector3(0.0, -0.11, 0.03), dark)
	_weapon_box(Vector3(0.11, 0.05, 0.12), Vector3(0.0, -0.04, 0.06), dark)
	_weapon_box(Vector3(0.02, 0.03, 0.22), Vector3(0.0, 0.06, -0.16), shell)

	var barrel := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.026
	cylinder.bottom_radius = 0.032
	cylinder.height = 0.24
	cylinder.radial_segments = 8
	barrel.mesh = cylinder
	barrel.material_override = dark
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	barrel.position = Vector3(0.0, 0.005, -0.30)
	barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon.add_child(barrel)

	for i in 2:
		var coil := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.038
		torus.outer_radius = 0.055
		torus.rings = 8
		torus.ring_segments = 6
		coil.mesh = torus
		coil.material_override = glow
		coil.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		coil.position = Vector3(0.0, 0.005, -0.20 - i * 0.07)
		coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		weapon.add_child(coil)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = Vector3(0.0, 0.01, -0.40)
	_muzzle_light.light_color = Color(0.45, 0.98, 0.90)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 3.2
	weapon.add_child(_muzzle_light)


func _weapon_box(size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon.add_child(instance)
	return instance


func _fire() -> void:
	if _fire_cooldown > 0.0 or world == null:
		return
	var forward := -camera.global_transform.basis.z
	var fired := bool(world.fire_stun(camera.global_position, forward))
	_fire_cooldown = FIRE_COOLDOWN
	_recoil = 1.0 if fired else 0.4
	if fired and _muzzle_light != null:
		_muzzle_light.light_energy = 2.6


func _update_weapon(delta: float) -> void:
	if weapon == null:
		return
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_recoil = move_toward(_recoil, 0.0, delta * 4.0)
	if _muzzle_light != null:
		_muzzle_light.light_energy = move_toward(_muzzle_light.light_energy, 0.0, delta * 20.0)
	if not input_enabled:
		weapon.position = weapon.position.lerp(WEAPON_BASE, delta * 8.0)
		weapon.rotation = weapon.rotation.lerp(Vector3.ZERO, delta * 8.0)
		return
	var bob := Vector3(sin(_bob_time) * 0.012, absf(cos(_bob_time)) * 0.010, 0.0)
	weapon.position = WEAPON_BASE + bob + Vector3(0.0, 0.01 * _recoil, 0.08 * _recoil)
	weapon.rotation = Vector3(-0.18 * _recoil, 0.02, 0.03)


func _physics_process(delta: float) -> void:
	_update_weapon(delta)
	if not input_enabled:
		velocity.x = move_toward(velocity.x, 0.0, ACCELERATION * delta * 2.0)
		velocity.z = move_toward(velocity.z, 0.0, ACCELERATION * delta * 2.0)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	if Input.is_action_just_pressed("flashlight"):
		_flashlight_on = not _flashlight_on
		flashlight.visible = _flashlight_on
		flashlight_changed.emit(_flashlight_on)
		AudioDirector.play("interact", -15.0, 1.45)

	if Input.is_action_just_pressed("fire"):
		_fire()

	var in_water := _is_in_water()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if in_water:
		speed *= 0.55

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, direction.x * speed, ACCELERATION * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, ACCELERATION * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCELERATION * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCELERATION * delta)

	if in_water and world != null:
		# Flutuação: o corpo sobe até a cabeça ficar fora da água, mas a
		# correnteza tóxica puxa para baixo. Pular impulsiona para cima.
		var surface: float = world.water_y()
		var target := surface - 1.05
		var buoyancy := clampf((target - global_position.y) * 9.0, -3.5, 12.0)
		velocity.y = move_toward(velocity.y, buoyancy, 18.0 * delta)
		if Input.is_action_pressed("jump"):
			velocity.y = move_toward(velocity.y, 3.4, 16.0 * delta)
	elif is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
			AudioDirector.play("jump", -14.0)
	else:
		velocity.y -= GRAVITY * delta

	var previous_fall_speed := velocity.y
	move_and_slide()

	if is_on_floor() and not _was_on_floor and not in_water:
		if previous_fall_speed < -6.0:
			AudioDirector.play("land", -12.0, clampf(1.18 - absf(previous_fall_speed) * 0.008, 0.82, 1.15))
		if previous_fall_speed < -SAFE_FALL_SPEED and world != null:
			var excess := absf(previous_fall_speed) - SAFE_FALL_SPEED
			world.damage_player(excess * 4.5, "QUEDA")
	_was_on_floor = is_on_floor()

	_update_head_bob(delta, direction, in_water)
	_update_footsteps(delta, direction, in_water)
	_update_interaction(delta)

	if world != null and world.state != null and world.state.health <= 0.0 and not _dying:
		_dying = true
		input_enabled = false
		died.emit()


func _is_in_water() -> bool:
	if world == null:
		return false
	var water: float = world.water_y()
	return global_position.y + 0.55 < water


func _update_head_bob(delta: float, direction: Vector3, in_water: bool) -> void:
	var moving := direction.length_squared() > 0.01 and is_on_floor()
	if moving:
		var rate := 11.0 if Input.is_action_pressed("sprint") else 8.0
		_bob_time += delta * rate
	else:
		_bob_time = lerpf(_bob_time, 0.0, delta * 6.0)
	var bob := sin(_bob_time) * 0.035 if moving else 0.0
	var sway := cos(_bob_time * 0.5) * 0.025 if moving else 0.0
	head.position.y = lerpf(head.position.y, EYE_HEIGHT + bob, delta * 12.0)
	head.rotation.z = lerpf(head.rotation.z, sway, delta * 10.0)
	if in_water:
		head.rotation.z += sin(Time.get_ticks_msec() * 0.002) * 0.01


func _update_footsteps(delta: float, direction: Vector3, in_water: bool) -> void:
	if not is_on_floor() or direction.length_squared() < 0.01:
		_step_accum = maxf(0.0, _step_accum - delta * 3.0)
		return
	var rate := 1.1 if in_water else (2.4 if Input.is_action_pressed("sprint") else 1.6)
	_step_accum += delta * rate
	if _step_accum >= 1.0:
		_step_accum = 0.0
		AudioDirector.play_step(in_water)


func _update_interaction(delta: float) -> void:
	_prompt_cooldown -= delta
	if _prompt_cooldown > 0.0:
		return
	_prompt_cooldown = 0.1
	var prompt := ""
	if world != null:
		var forward := -camera.global_transform.basis.z
		var target: Dictionary = world.find_interaction(camera.global_position, forward)
		if not target.is_empty():
			prompt = str(target.get("prompt", ""))
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)


func try_interact() -> void:
	if not input_enabled or world == null:
		return
	var forward := -camera.global_transform.basis.z
	var target: Dictionary = world.find_interaction(camera.global_position, forward)
	if not target.is_empty():
		world.do_interaction(target, self)


func teleport(target: Vector3) -> void:
	global_position = target
	velocity = Vector3.ZERO
	_was_on_floor = true


func set_active(active: bool) -> void:
	input_enabled = active
	if active:
		_dying = false
