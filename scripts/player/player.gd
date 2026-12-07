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
const WEAPON_BASE := Vector3(0.135, -0.145, -0.30)
const WEAPON_YAW := 0.042
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 2.2
const STAMINA_REGEN := 14.0
const STAMINA_REGEN_DELAY := 1.1
const STAMINA_EXHAUSTED_RECOVER := 28.0
const STAMINA_SHOW_BELOW := 34.0
## Corrige a base do GLB: no modelo o cano aponta para +Y/+X, a empunhadura
## para -X/-Y e a espessura para ±Z. O resultado deixa o cano em -Z, a
## empunhadura para baixo e a arma alinhada ao eixo da câmera.
const PISTOL_BASIS := Basis(
	Vector3(0.0, 0.971, -0.239),
	Vector3(0.0, -0.239, -0.971),
	Vector3(-1.0, 0.0, 0.0))

var input_enabled := false
var world: Node = null

var camera: Camera3D
var head: Node3D
var flashlight: SpotLight3D
var weapon: Node3D

var _muzzle: Node3D
var _muzzle_light: OmniLight3D
var _fire_cooldown := 0.0
var _recoil := 0.0
var _weapon_armed := false

var _pitch := 0.0
var _bob_time := 0.0
var _step_accum := 0.0
var _was_on_floor := true
var _dying := false
var _flashlight_on := false
var _prompt_cooldown := 0.0
var _last_prompt := ""
var stamina := STAMINA_MAX
var _stamina_delay := 0.0
var _stamina_exhausted := false
var _camera_shake := 0.0
var _camera_shake_time := 0.0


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


# --- pistola ---------------------------------------------------------------

## Pistola real (PSX Mega Pack) em primeira pessoa. Fica escondida até o
## jogador encontrar a arma no mundo; o retículo da HUD acompanha esse estado.
func _build_weapon() -> void:
	weapon = Node3D.new()
	weapon.name = "Pistol"
	weapon.position = WEAPON_BASE
	weapon.rotation.y = WEAPON_YAW
	weapon.visible = _weapon_armed
	camera.add_child(weapon)

	var model := AssetLibrary.make("pistol")
	model.name = "PistolModel"
	model.basis = PISTOL_BASIS
	model.position = Vector3(0.0, 0.006, 0.0)
	AssetLibrary.set_shadows(model, false)
	weapon.add_child(model)

	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0.0, 0.014, -0.086)
	weapon.add_child(_muzzle)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = _muzzle.position
	_muzzle_light.light_color = Color(1.0, 0.78, 0.42)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 6.0
	_muzzle_light.omni_attenuation = 1.4
	weapon.add_child(_muzzle_light)


func has_weapon() -> bool:
	return _weapon_armed


## Liga/desliga a arma em punho. Chamado ao coletar a pistola e após o load.
func set_armed(armed: bool) -> void:
	_weapon_armed = armed
	if weapon != null:
		weapon.visible = armed


func _fire() -> void:
	if not _weapon_armed or _fire_cooldown > 0.0 or world == null:
		return
	var forward := -camera.global_transform.basis.z
	var muzzle_pos: Vector3 = _muzzle.global_position if _muzzle != null \
		else camera.global_position
	var fired := bool(world.fire_stun(camera.global_position, forward, muzzle_pos))
	_fire_cooldown = FIRE_COOLDOWN
	_recoil = 1.0 if fired else 0.2
	if fired and _muzzle_light != null:
		_muzzle_light.light_energy = 5.2


func _update_weapon(delta: float) -> void:
	if weapon == null:
		return
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_recoil = move_toward(_recoil, 0.0, delta * 4.5)
	if _muzzle_light != null:
		_muzzle_light.light_energy = move_toward(_muzzle_light.light_energy, 0.0, delta * 26.0)
	if not _weapon_armed or not input_enabled:
		weapon.position = weapon.position.lerp(WEAPON_BASE, delta * 8.0)
		weapon.rotation = weapon.rotation.lerp(Vector3(0.0, WEAPON_YAW, 0.0), delta * 8.0)
		return
	var bob := Vector3(sin(_bob_time) * 0.012, absf(cos(_bob_time)) * 0.010, 0.0)
	weapon.position = WEAPON_BASE + bob \
		+ Vector3(0.0, 0.012 * _recoil, 0.075 * _recoil)
	weapon.rotation = Vector3(-0.26 * _recoil, WEAPON_YAW, 0.035 * _recoil)


func _physics_process(delta: float) -> void:
	_update_weapon(delta)
	if not input_enabled:
		velocity.x = move_toward(velocity.x, 0.0, ACCELERATION * delta * 2.0)
		velocity.z = move_toward(velocity.z, 0.0, ACCELERATION * delta * 2.0)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		_update_camera_shake(delta, 0.0)
		return

	if Input.is_action_just_pressed("flashlight"):
		_flashlight_on = not _flashlight_on
		flashlight.visible = _flashlight_on
		flashlight_changed.emit(_flashlight_on)
		AudioDirector.play("interact", -15.0, 1.45)

	if Input.is_action_just_pressed("fire"):
		_fire()

	var in_water := _is_in_water()
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var wants_sprint := Input.is_action_pressed("sprint") and direction != Vector3.ZERO and is_on_floor() and not in_water
	if _stamina_exhausted and stamina >= STAMINA_EXHAUSTED_RECOVER:
		_stamina_exhausted = false
	var sprinting := wants_sprint and stamina > 1.0 and not _stamina_exhausted
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		_stamina_delay = STAMINA_REGEN_DELAY
		if stamina <= 0.0:
			_stamina_exhausted = true
	else:
		_stamina_delay = maxf(0.0, _stamina_delay - delta)
		if _stamina_delay <= 0.0:
			stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)

	var speed := WALK_SPEED
	if sprinting:
		speed = SPRINT_SPEED
	elif _stamina_exhausted and wants_sprint:
		speed = WALK_SPEED * 0.92
	if in_water:
		speed *= 0.55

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

	_update_head_bob(delta, direction, in_water, sprinting)
	_update_footsteps(delta, direction, in_water, sprinting)
	_update_camera_shake(delta, 0.0)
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


func _update_head_bob(delta: float, direction: Vector3, in_water: bool, sprinting: bool = false) -> void:
	var moving := direction.length_squared() > 0.01 and is_on_floor()
	if moving:
		var rate := 11.0 if sprinting else 8.0
		_bob_time += delta * rate
	else:
		_bob_time = lerpf(_bob_time, 0.0, delta * 6.0)
	var bob := sin(_bob_time) * 0.035 if moving else 0.0
	var sway := cos(_bob_time * 0.5) * 0.025 if moving else 0.0
	head.position.y = lerpf(head.position.y, EYE_HEIGHT + bob, delta * 12.0)
	head.rotation.z = lerpf(head.rotation.z, sway, delta * 10.0)
	if in_water:
		head.rotation.z += sin(Time.get_ticks_msec() * 0.002) * 0.01


func _update_footsteps(delta: float, direction: Vector3, in_water: bool, sprinting: bool = false) -> void:
	if not is_on_floor() or direction.length_squared() < 0.01:
		_step_accum = maxf(0.0, _step_accum - delta * 3.0)
		return
	var rate := 1.1 if in_water else (2.4 if sprinting else 1.6)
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


func add_camera_shake(amount: float) -> void:
	_camera_shake = minf(0.22, _camera_shake + amount)


func _update_camera_shake(delta: float, extra: float) -> void:
	_camera_shake = maxf(0.0, _camera_shake - delta * 0.55)
	var amount := _camera_shake + extra
	_camera_shake_time += delta * (8.0 + amount * 18.0)
	var shake_x := sin(_camera_shake_time * 17.0) * amount * 0.018
	var shake_y := sin(_camera_shake_time * 23.0) * amount * 0.012
	camera.rotation.x = lerpf(camera.rotation.x, shake_y, delta * 10.0)
	camera.rotation.z = lerpf(camera.rotation.z, shake_x, delta * 10.0)
	if amount <= 0.001:
		camera.rotation.x = lerpf(camera.rotation.x, 0.0, delta * 8.0)
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, delta * 8.0)


func set_active(active: bool) -> void:
	input_enabled = active
	if active:
		_dying = false
