class_name DayNightCycle
extends Node
## Ciclo dia/noite com céu procedural. Controla sol, lua, luz ambiente,
## névoa e os uniforms do shader de céu. A HUD só consulta o relógio.

signal phase_changed(phase: String, clock: String)

const CYCLE_SECONDS := 1200.0
const START_TIME := 0.25
const SKIP_HOURS := 1.5

var time_of_day := START_TIME
var sky_material: ShaderMaterial
var environment: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D

var _last_minute := -1
var _last_phase := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(env: Environment, sky_mat: ShaderMaterial, sun_light: DirectionalLight3D,
		moon_light: DirectionalLight3D) -> void:
	environment = env
	sky_material = sky_mat
	sun = sun_light
	moon = moon_light
	_apply()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time_of_day = fposmod(time_of_day + delta / CYCLE_SECONDS, 1.0)
	_apply()


func skip(seconds: float = 0.0) -> void:
	var amount := seconds if seconds > 0.0 else SKIP_HOURS / 24.0
	time_of_day = fposmod(time_of_day + amount, 1.0)
	_apply()


func set_time(value: float) -> void:
	time_of_day = fposmod(value, 1.0)
	_apply()


func clock_text() -> String:
	var total_minutes := int(round(time_of_day * 1440.0)) % 1440
	return "%02d:%02d" % [total_minutes / 60, total_minutes % 60]


func phase() -> String:
	var hours := time_of_day * 24.0
	if hours < 5.0 or hours >= 21.0:
		return "NOITE"
	if hours < 7.0:
		return "AURORA"
	if hours < 17.0:
		return "DIA"
	return "CREPÚSCULO"


func darkness() -> float:
	var elevation := sin((time_of_day - 0.25) * TAU)
	return clampf(1.0 - smoothstep(-0.12, 0.22, elevation), 0.0, 1.0)


func _apply() -> void:
	if sun == null or environment == null:
		return

	var angle := (time_of_day - 0.25) * TAU
	var elevation := sin(angle)
	# O sol nasce a leste, culmina e se põe a oeste, com leve inclinação.
	var sun_dir := Vector3(cos(angle), elevation, 0.22).normalized()
	# Luz viaja do sol para o chão: basis.z aponta para o sol.
	sun.basis = Basis.looking_at(-sun_dir, Vector3.UP)
	moon.basis = Basis.looking_at(sun_dir, Vector3.UP)

	var day := smoothstep(-0.12, 0.20, elevation)
	var dusk := clampf(1.0 - absf(elevation) / 0.24, 0.0, 1.0) * smoothstep(-0.30, 0.02, elevation)
	var night := 1.0 - smoothstep(-0.16, 0.14, elevation)

	sun.light_energy = smoothstep(-0.04, 0.22, elevation) * 1.42
	var warm := clampf(1.0 - elevation * 3.2, 0.0, 1.0)
	sun.light_color = Color(0.98, 0.78, 0.55).lerp(Color(0.90, 0.91, 0.86), 1.0 - warm)

	moon.light_energy = smoothstep(-0.02, 0.24, -elevation) * 0.30
	moon.light_color = Color(0.56, 0.68, 0.92)

	environment.ambient_light_color = Color(0.18, 0.21, 0.27).lerp(Color(0.55, 0.57, 0.52), day)
	environment.ambient_light_energy = lerpf(0.13, 0.62, day)
	environment.fog_light_color = Color(0.030, 0.042, 0.055).lerp(Color(0.42, 0.44, 0.41), day)
	environment.fog_density = lerpf(0.014, 0.0085, day)
	environment.background_energy_multiplier = lerpf(0.85, 1.0, day)

	if sky_material != null:
		sky_material.set_shader_parameter("sun_dir", sun_dir)
		sky_material.set_shader_parameter("moon_dir", Vector3(-sun_dir.x, -sun_dir.y, -sun_dir.z))
		sky_material.set_shader_parameter("day_factor", day)
		sky_material.set_shader_parameter("dusk_factor", dusk)
		sky_material.set_shader_parameter("night_factor", night)
		sky_material.set_shader_parameter("star_density", clampf(night * 1.15, 0.0, 1.0))
		sky_material.set_shader_parameter("sun_color", Color(1.0, 0.82, 0.55).lerp(Color(1.0, 0.55, 0.32), warm * 0.6))

	var minute := int(round(time_of_day * 1440.0)) % 1440
	var current_phase := phase()
	if minute != _last_minute or current_phase != _last_phase:
		_last_minute = minute
		_last_phase = current_phase
		phase_changed.emit(current_phase, clock_text())
