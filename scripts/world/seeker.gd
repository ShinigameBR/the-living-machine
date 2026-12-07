class_name Seeker
extends CharacterBody3D
## The Rumbling Seeker: uma criatura cega que patrulha ruínas e cavernas.
## O ronco grave funciona como aviso; à noite ela detecta o jogador de mais
## longe. Não pode ser morta no protótipo: é um perigo de posicionamento.

enum Mode { WANDER, HUNT }

const GRAVITY := 26.0
const ACCELERATION := 9.0
const WANDER_SPEED := 1.7
const CHASE_SPEED := 6.3
const ATTACK_RANGE := 2.7
const ATTACK_DAMAGE := 16.0
const ATTACK_COOLDOWN := 1.35
const LOSE_RANGE := 32.0
const GIVE_UP_TIME := 9.0
const GIVE_UP_FAR_TIME := 3.5
## Fora deste raio (ou no bioma errado) a criatura fica dormente e ancorada em
## casa. Isso evita que ela caia em chunks descarregados longe do jogador.
const SIM_RANGE := 90.0

var world: GameWorld
var home := Vector3.ZERO
var home_radius := 13.0
## -1 = superfície; 0..N-1 = índice da caverna onde a criatura vive.
var cave_index := -1
var cave_dweller := false
var active := true

var _mode := Mode.WANDER
var _stun_left := 0.0
var _wander_target := Vector3.ZERO
var _wander_timer := 0.0
var _attack_cooldown := 0.0
var _stuck_time := 0.0
var _avoid_time := 0.0
var _avoid_side := 1.0
var _hunt_lost_time := 0.0
var _rumble: AudioStreamPlayer3D
var _chase_loop: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()
var _anim: AnimationPlayer
var _anim_state := ""
var _attack_side := false


func _ready() -> void:
	_rng.seed = int(absf(home.x * 131.0 + home.z * 17.0)) + 7
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.62
	capsule.height = 2.5
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 1.25
	add_child(shape)

	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(58.0)
	slide_on_ceiling = true

	var visual := AssetLibrary.make("seeker")
	visual.name = "Body"
	add_child(visual)
	_anim = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null:
		_anim.animation_finished.connect(_on_animation_finished)
		_play_loop("Idle", 0.0)

	_rumble = AudioStreamPlayer3D.new()
	_rumble.stream = AudioDirector.stream_for("seeker_rumble")
	_rumble.volume_db = -8.0
	_rumble.unit_size = 7.0
	_rumble.max_distance = 62.0
	_rumble.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_rumble)
	if _rumble.stream != null:
		_rumble.play()
	_chase_loop = AudioStreamPlayer3D.new()
	_chase_loop.stream = AudioDirector.stream_for("seeker_alert")
	_chase_loop.volume_db = -14.0
	_chase_loop.unit_size = 4.0
	_chase_loop.max_distance = 48.0
	_chase_loop.pitch_scale = 0.72
	_chase_loop.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_chase_loop)
	_pick_wander()


func set_active(value: bool) -> void:
	active = value
	if _rumble != null:
		if value and AudioDirector.enabled:
			_rumble.play()
		else:
			_rumble.stop()
	if _chase_loop != null and (not value or not AudioDirector.enabled):
		_chase_loop.stop()
	visible = value


## Atordoado pelo disparo: para de caçar e não ataca por alguns segundos.
## A criatura nunca morre — a pistola só compra tempo.
func stun(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var already := _stun_left > 0.0
	_stun_left = maxf(_stun_left, seconds)
	if already:
		return
	_mode = Mode.WANDER
	_attack_cooldown = maxf(_attack_cooldown, seconds)
	velocity = Vector3.ZERO
	_play_once("Hit", 1.0)


func is_stunned() -> bool:
	return _stun_left > 0.0


func _apply_stunned(delta: float) -> void:
	_mode = Mode.WANDER
	velocity.x = move_toward(velocity.x, 0.0, ACCELERATION * 3.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, ACCELERATION * 3.0 * delta)
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if _stun_left > 0.0:
		_play_loop("Idle")


## Posição local da casa. `home` é guardada em coordenada verdadeira, então
## precisa ser convertida depois de cada deslocamento de origem flutuante.
func home_local() -> Vector3:
	if world == null:
		return home
	return world._to_local(home)


func _sleep(home_rendered: Vector3) -> void:
	_mode = Mode.WANDER
	_hunt_lost_time = 0.0
	velocity = Vector3.ZERO
	_wander_timer = 0.0
	_play_loop("Idle")
	if _chase_loop != null and _chase_loop.playing:
		_chase_loop.stop()
	if global_position.distance_squared_to(home_rendered) > 0.04:
		global_position = home_rendered


func _physics_process(delta: float) -> void:
	if not active or world == null or world.player == null or not is_inside_tree():
		return
	if _rumble != null:
		_rumble.stream_paused = not AudioDirector.enabled
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_stun_left = maxf(0.0, _stun_left - delta)

	var player: Player = world.player
	var home_rendered := home_local()
	var offset := player.global_position - global_position
	var flat := Vector2(offset.x, offset.z)
	var distance := flat.length()
	var vertical := absf(offset.y)
	# Dorme quando o jogador está longe demais ou em outra camada. Sem chunks
	# carregados por perto, a criatura cairia para sempre; e cada caverna tem
	# sua própria criatura, que não deve caçar através da rocha.
	if distance > SIM_RANGE or world.player_cave_index() != cave_index:
		_sleep(home_rendered)
		_stun_left = 0.0
		return
	if _stun_left > 0.0:
		_apply_stunned(delta)
		return

	var darkness: float = world.day_night.darkness() if world.day_night != null else 0.0
	var detect := lerpf(19.0, 31.0, darkness)
	# A criatura é cega: o raio efetivo depende do barulho dos passos.
	var player_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if player_speed < 0.4:
		detect *= 0.55
	elif player_speed > Player.WALK_SPEED + 0.6:
		detect *= 1.25
	var can_sense := distance < detect and vertical < 7.0
	_update_mode(can_sense, distance, vertical)
	_update_hunt_feedback(delta, distance, can_sense)

	var target := player.global_position
	if _mode == Mode.WANDER:
		target = _wander_target
		_wander_timer -= delta
		# Alvo obsoleto (por exemplo, depois do floating origin): sorteia outro.
		if Vector2(global_position.x - _wander_target.x,
				global_position.z - _wander_target.z).length() > home_radius * 3.0:
			_pick_wander()
			target = _wander_target
		if _wander_timer <= 0.0 or flat.length() > home_radius * 2.2:
			_pick_wander()
			target = _wander_target
		if Vector2(global_position.x - home_rendered.x, global_position.z - home_rendered.z).length() > home_radius * 1.7:
			target = home_rendered

	var desired := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if desired.length_squared() < 0.35:
		desired = Vector3.ZERO
	else:
		desired = desired.normalized()

	if _avoid_time > 0.0:
		_avoid_time -= delta
		desired = desired.rotated(Vector3.UP, _avoid_side * 1.15)
	elif desired != Vector3.ZERO and _hazard_ahead(desired):
		_avoid_side = -_avoid_side
		_avoid_time = 0.7
		desired = desired.rotated(Vector3.UP, _avoid_side * 1.2)

	var speed := CHASE_SPEED if _mode == Mode.HUNT else WANDER_SPEED
	if _mode == Mode.HUNT:
		speed += 0.9 * world.day_night.darkness()
	velocity.x = move_toward(velocity.x, desired.x * speed, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, desired.z * speed, ACCELERATION * delta)
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if desired != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(desired.x, desired.z), delta * 6.0)

	_update_locomotion()

	if _mode == Mode.HUNT:
		if velocity.length() < 0.55 and desired != Vector3.ZERO:
			_stuck_time += delta
		else:
			_stuck_time = 0.0
		if _stuck_time > 1.1:
			_stuck_time = 0.0
			_avoid_side = -_avoid_side
			_avoid_time = 0.8

	if _mode == Mode.HUNT and distance < ATTACK_RANGE and vertical < 2.4 \
			and _attack_cooldown <= 0.0 and player.input_enabled:
		_attack_cooldown = ATTACK_COOLDOWN
		_play_once("Attack_Left" if _attack_side else "Attack_Right", 1.15)
		_attack_side = not _attack_side
		world.damage_player(ATTACK_DAMAGE, "THE SEEKER")
		AudioDirector.play("seeker_hit", -5.0, _rng.randf_range(0.92, 1.05))
		var push := Vector3(offset.x, 0.0, offset.z).normalized()
		player.velocity += push * 5.5 + Vector3.UP * 2.0


func _update_mode(hunting: bool, distance: float, vertical: float) -> void:
	if hunting and _mode == Mode.WANDER:
		_mode = Mode.HUNT
		_hunt_lost_time = 0.0
		_play_once("Alert", 1.0)
		AudioDirector.play("seeker_alert", -7.5, _rng.randf_range(0.88, 1.02))
		if _chase_loop != null and AudioDirector.enabled and not _chase_loop.playing:
			_chase_loop.play()
	elif not hunting and _mode == Mode.HUNT:
		_hunt_lost_time += get_physics_process_delta_time()
		var far := distance > LOSE_RANGE or vertical > 9.0
		var limit := GIVE_UP_FAR_TIME if far else GIVE_UP_TIME
		if _hunt_lost_time >= limit:
			_mode = Mode.WANDER
			_hunt_lost_time = 0.0
			_pick_wander()
			if _chase_loop != null:
				_chase_loop.stop()
	elif hunting and _mode == Mode.HUNT:
		_hunt_lost_time = 0.0


func _update_hunt_feedback(delta: float, distance: float, can_sense: bool) -> void:
	var hunting := _mode == Mode.HUNT and _stun_left <= 0.0
	if _chase_loop != null:
		if hunting and AudioDirector.enabled:
			if not _chase_loop.playing:
				_chase_loop.play()
			var near := clampf(1.0 - distance / 30.0, 0.0, 1.0)
			_chase_loop.volume_db = lerpf(-18.0, -5.0, near)
			_chase_loop.pitch_scale = lerpf(0.72, 0.96, near)
		else:
			if _chase_loop.playing:
				_chase_loop.stop()
	if hunting and world != null and world.player != null:
		var near := clampf(1.0 - distance / 28.0, 0.0, 1.0)
		var pulse := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.012)
		world.player.add_camera_shake(near * pulse * delta * 1.2)


func _hazard_ahead(direction: Vector3) -> bool:
	# `probe` é local (renderizado); as consultas ao mundo usam a coordenada
	# verdadeira, que não muda com o floating origin.
	var here := world._to_true(global_position)
	var probe := here + direction * 2.4
	if cave_dweller:
		return false
	var probe_xz := Vector2(probe.x, probe.z)
	for entry in world.caves:
		if probe_xz.distance_to(entry["entrance"]) < 11.5:
			return true
	var ground: float = world.character_height_at(probe.x, probe.z)
	if ground < world.water_y() + 0.6:
		return true
	# Evita subir em encostas íngremes que o corpo não consegue vencer.
	return ground - here.y > 1.8


func _pick_wander() -> void:
	_wander_timer = _rng.randf_range(3.5, 7.5)
	for attempt in 8:
		var angle := _rng.randf() * TAU
		var radius := _rng.randf_range(2.0, home_radius)
		var spot := home + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		if not cave_dweller:
			var spot_xz := Vector2(spot.x, spot.z)
			var blocked := false
			for entry in world.caves:
				if spot_xz.distance_to(entry["entrance"]) < 10.0:
					blocked = true
					break
			if blocked:
				continue
			spot.y = world.character_height_at(spot.x, spot.z)
			if spot.y < world.water_y() + 0.6:
				continue
		else:
			spot.y = home.y
		_wander_target = world._to_local(spot)
		return
	_wander_target = home_local()


# --- animação -------------------------------------------------------------

## Nome da animação em reprodução. Usado pelo playtest para garantir que o
## AnimationPlayer importado está realmente dirigindo o modelo.
func animation_name() -> String:
	return _anim.current_animation if _anim != null else ""


func _play_loop(anim_name: String, blend: float = 0.24) -> void:
	if _anim == null:
		return
	if _anim_state == anim_name and _anim.current_animation == anim_name and _anim.is_playing():
		return
	if not _anim.has_animation(anim_name):
		return
	_anim_state = anim_name
	# As animações importadas não vêm em loop: sem isso, Idle termina alguns
	# segundos depois do spawn e o modelo congela sem animação ativa.
	var anim := _anim.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	_anim.speed_scale = 1.0
	_anim.play(anim_name, blend)


func _play_once(anim_name: String, speed: float = 1.0) -> void:
	if _anim == null or not _anim.has_animation(anim_name):
		return
	_anim_state = anim_name
	_anim.speed_scale = speed
	_anim.play(anim_name, 0.08)


func _on_animation_finished(_anim_name: String) -> void:
	if _anim_state.begins_with("Attack") or _anim_state == "Alert" \
			or _anim_state.begins_with("Death") or _anim_state == "Hit":
		_anim_state = ""
		_play_loop("Idle", 0.18)


## Escolhe a locomoção pelo estado da IA e ajusta a velocidade da animação.
## One-shots (ataque/alerta) têm prioridade até terminarem.
func _update_locomotion() -> void:
	if _anim == null:
		return
	if _anim_state.begins_with("Attack") or _anim_state == "Alert":
		return
	var planar := Vector2(velocity.x, velocity.z).length()
	var moving := planar > 0.25
	var target := "Idle"
	if moving:
		target = "Run" if _mode == Mode.HUNT else "Walk"
	_play_loop(target)
	if _anim_state == target:
		if moving:
			var base := 5.4 if target == "Run" else 2.0
			_anim.speed_scale = clampf(planar / base, 0.65, 1.55)
		else:
			_anim.speed_scale = 1.0
