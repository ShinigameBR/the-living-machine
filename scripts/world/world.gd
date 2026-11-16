class_name GameWorld
extends Node3D
## Orquestra o mundo: ambiente, chunks, caverna, itens, máquina e
## floating origin. Todo conteúdo 3D vive sob `world_root`, que é deslocado
## quando o jogador se afasta demais da origem. A posição "verdadeira" é
## sempre `position + origin_offset`.

signal message(text: String)
signal lore_revealed(title: String, body: String)
signal health_changed(value: float)
signal cores_changed(collected: int, total: int)
signal victory
signal player_died

const SAVE_PATH := "user://the_living_machine_save.json"
const CAVE_DEPTH := 10.0
const CAVE_CEILING := 8.0
const SHAFT_HALF := 5.9
const CAVE_COUNT := 3
## O total de núcleos é sorteado por semente: nunca é uma constante de jogo.
## A superfície recebe o restante depois de reservar de 2 a 3 para as cavernas.
const MIN_TOTAL_CORES := 4
const MAX_TOTAL_CORES := 8
const MIN_UNDERGROUND_CORES := 2
const MAX_UNDERGROUND_CORES := 3
## Anéis de busca dos núcleos de superfície, do mais próximo ao mais distante.
const SURFACE_CORE_RADII := [170.0, 300.0, 450.0, 620.0, 760.0, 900.0]
const STUN_RANGE := 22.0
const STUN_SECONDS := 3.4
const START_CELLS := 0
const START_AMMO := 12
const WEAPON_PICKUP_KEY := "weapon:0"
const WEAPON_OFFSET := Vector3(-9.0, 0.0, 13.0)

var cfg: TerrainConfig
var field: NoiseField
var state: WorldState
var player: Player

var world_root: Node3D
var chunks: ChunkManager
var landmarks: Node3D
var water: MeshInstance3D
var day_night: DayNightCycle

## Cada caverna guarda `generator`, `entrance`, `rim_y`, `floor_y` e `lift`.
## `cave`, `cave_entrance`, `cave_rim_y` e `cave_floor_y` apontam para a
## primeira delas para compatibilidade com HUD, telas e saves antigos.
var caves: Array[Dictionary] = []
var cave: CaveGenerator
var cave_entrance := Vector2.ZERO
var cave_rim_y := 0.0
var cave_floor_y := 0.0
var machine_pos := Vector3.ZERO

## Casas, prédios e ruínas construídos com módulos do Mega Pack.
## Cada item guarda `kind`, `center`, `radius`, `height_norm` e, depois do
## BuildNodes, o nó `node` com toda a construção.
var structures: Array[Dictionary] = []

var _terrain_mat: ShaderMaterial
var _concrete_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _vegetation_mat: ShaderMaterial
var _cave_mat: ShaderMaterial
var _sky_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _moon: DirectionalLight3D
var _pickups: Array[Node] = []
var _weapon_pickup: ItemPickup
var _cores: Array[Dictionary] = []
var _lore_sites: Array[Dictionary] = []
var _seekers: Array[Seeker] = []
var _machine_node: Node3D
var _socket_meshes: Array[MeshInstance3D] = []
var _lift_node: Node3D
var _origin_offset := Vector3.ZERO
var _elapsed := 0.0
var _toxic_accum := 0.0
var _damage_sound_cooldown := 0.0
var _hit_sound_cooldown := 0.0
var _initialized := false
var _was_in_water := false
var _splash_cooldown := 0.0
var _ripples: Array[Vector4] = [Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0)]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_setup_environment()


func setup(seed_value: int) -> void:
	state = WorldState.new(seed_value)
	player = Player.new()
	player.world = self
	add_child(player)
	player.died.connect(func() -> void: player_died.emit())

	_rebuild(seed_value, {})
	var spawn := _spawn_position()
	player.teleport(spawn)
	chunks.warmup(spawn)
	_initialized = true


func _setup_environment() -> void:
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.52)
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.44, 0.41)
	env.fog_density = 0.0085
	env.fog_sky_affect = 0.85
	env.background_energy_multiplier = 1.0
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -38.0, 0.0)
	sun.light_color = Color(0.86, 0.87, 0.82)
	sun.light_energy = 1.25
	sun.light_angular_distance = 0.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 1.15
	sun.shadow_blur = 1.2
	sun.shadow_opacity = 0.9
	add_child(sun)

	_moon = DirectionalLight3D.new()
	_moon.light_color = Color(0.56, 0.68, 0.92)
	_moon.light_energy = 0.0
	_moon.shadow_enabled = false
	add_child(_moon)

	day_night = DayNightCycle.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup(env, _sky_mat, sun, _moon)

	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = load("res://shaders/terrain.gdshader")
	_concrete_mat = ShaderMaterial.new()
	_concrete_mat.shader = load("res://shaders/concrete.gdshader")
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = load("res://shaders/grass.gdshader")
	_vegetation_mat = ShaderMaterial.new()
	_vegetation_mat.shader = load("res://shaders/vegetation.gdshader")


func _rebuild(seed_value: int, save_data: Dictionary) -> void:
	_teardown()
	_plan(seed_value)
	if save_data.is_empty():
		state.reset(seed_value)
	else:
		state.apply_save(save_data)
	BuildNodes.new(self).run()
	if player != null:
		player.set_armed(state.has_weapon)
	_initialized = true


func _teardown() -> void:
	if chunks != null:
		chunks.reset()
	if world_root != null:
		remove_child(world_root)
		world_root.queue_free()
	world_root = null
	chunks = null
	landmarks = null
	water = null
	_cave_mat = null
	_water_mat = null
	_was_in_water = false
	_pickups.clear()
	_cores.clear()
	_lore_sites.clear()
	_seekers.clear()
	caves.clear()
	structures.clear()
	_socket_meshes.clear()
	_machine_node = null
	_lift_node = null
	_weapon_pickup = null
	_origin_offset = Vector3.ZERO
	state.origin_offset = Vector3.ZERO


func _plan(seed_value: int) -> void:
	cfg = TerrainConfig.new()
	cfg.world_seed = seed_value
	field = NoiseField.new(cfg)

	# 1. Posição da máquina (perto da origem, em terra firme). A laje mede
	# 11 x 11 m e o pórtico chega a 9 m do centro: achatar o terreno sob todo o
	# conjunto evita que as bordas da laje flutuem em encostas.
	machine_pos = _find_ground_near(Vector2.ZERO, 6.0, 46.0, 0)
	var machine_flat := field.height_norm(machine_pos.x, machine_pos.z)
	field.flatten_areas.append({
		"center": Vector2(machine_pos.x, machine_pos.z),
		"radius": 14.0,
		"height_norm": machine_flat,
	})
	machine_pos.y = field.height_at(machine_pos.x, machine_pos.z)

	# 2. Cavernas: uma perto do spawn e duas progressivamente mais distantes.
	caves.clear()
	var ranges := [[64.0, 118.0], [210.0, 310.0], [360.0, 500.0]]
	for i in ranges.size():
		var range: Array = ranges[i]
		var entrance := _find_cave_entrance(i, float(range[0]), float(range[1]))
		var raw_norm := field.raw_height_norm(entrance.x, entrance.y)
		var flat_norm := clampf(raw_norm, cfg.water_level + 0.07, 0.72)
		var rim_y := flat_norm * cfg.max_height
		var floor_y := rim_y - CAVE_DEPTH
		var generator := CaveGenerator.new()
		generator.ceiling_height = CAVE_CEILING
		var cave_ok := generator.generate(seed_value ^ (0x5EEDCAFE + i * 7919),
			46, 38, 2.0, floor_y)
		if not cave_ok:
			push_warning("Caverna %d não gerada; usando semente alternativa." % i)
			generator.generate(seed_value + 777 + i * 101, 46, 38, 2.0, floor_y)
		generator.set_origin_from_entrance(entrance)
		# O centro do poço cai exatamente na entrada gerada.
		entrance = Vector2(generator.entrance_world().x, generator.entrance_world().z)
		field.flatten_areas.append({
			"center": entrance,
			"radius": 14.0,
			"height_norm": flat_norm,
		})
		caves.append({
			"generator": generator,
			"entrance": entrance,
			"rim_y": rim_y,
			"floor_y": floor_y,
			"index": i,
		})

	cave = caves[0]["generator"]
	cave_entrance = caves[0]["entrance"]
	cave_rim_y = caves[0]["rim_y"]
	cave_floor_y = caves[0]["floor_y"]

	# 3. Núcleos: a quantidade é sorteada pela semente (superfície + cavernas).
	_plan_cores(seed_value)

	# 4. Registros de lore espalhados longe do eixo principal.
	_plan_lore(seed_value)

	# 5. Casas, prédios e ruínas: aplaina o terreno e reserva a área antes de
	# os chunks serem gerados, para nada nascer dentro das paredes.
	_plan_structures(seed_value)


## Sorteio determinístico do total de núcleos da semente. Fica separado para
## que o plano do mundo e os testes usem exatamente a mesma regra.
static func core_plan_for_seed(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 17 + 31
	var total := rng.randi_range(MIN_TOTAL_CORES, MAX_TOTAL_CORES)
	var max_underground := mini(MAX_UNDERGROUND_CORES, mini(CAVE_COUNT, total - 2))
	var underground := rng.randi_range(MIN_UNDERGROUND_CORES, max_underground)
	return {
		"total": total,
		"underground": underground,
		"surface": total - underground,
	}


func _plan_cores(seed_value: int) -> void:
	_cores.clear()
	var plan := core_plan_for_seed(seed_value)
	# Cada expedição tem um total diferente: 4 a 8 núcleos, dos quais 2 ou 3
	# ficam no fundo das cavernas e o restante na superfície. O total é
	# publicado no estado antes de qualquer coleta, para a HUD, os sockets da
	# máquina e o save usarem exatamente o mesmo número.
	var underground: int = plan["underground"]
	var surface: int = plan["surface"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 17 + 31

	for i in surface:
		var found := Vector3.ZERO
		var ok := false
		var base_radius: float = SURFACE_CORE_RADII[
			mini(i, SURFACE_CORE_RADII.size() - 1)]
		for attempt in 90:
			var angle := rng.randf() * TAU
			var radius: float = base_radius * (0.88 + 0.24 * rng.randf())
			var x := machine_pos.x + cos(angle) * radius
			var z := machine_pos.z + sin(angle) * radius
			if not _clear_of_caves(Vector2(x, z), 18.0):
				continue
			var clear := true
			for core in _cores:
				var core_pos: Vector3 = core["position"]
				if Vector2(x - core_pos.x, z - core_pos.z).length() < 90.0:
					clear = false
					break
			if not clear:
				continue
			if not field.is_walkable(x, z):
				continue
			var band := field.band_at(x, z)
			if band < NoiseField.BAND_SAND or band > NoiseField.BAND_ROCK:
				continue
			if field.slope_at(x, z) > 1.15:
				continue
			found = Vector3(x, field.height_at(x, z) + 1.1, z)
			ok = true
			break
		if not ok:
			var emergency_angle := TAU * float(i) / float(surface) + 0.6
			found = machine_pos + Vector3(cos(emergency_angle), 0.0, sin(emergency_angle)) * base_radius
			found.y = field.height_at(found.x, found.z) + 1.1
			push_warning("Núcleo %d em posição de emergência (mapa difícil)." % i)
		_cores.append({
			"key": "core:%d:%d" % [seed_value, i],
			"position": found,
			"index": i,
			"underground": false,
		})

	# Um núcleo subterrâneo por caverna sorteada, distribuídos da primeira à
	# mais distante para que a busca não se concentre num único poço.
	var cave_indices: Array[int] = []
	for j in underground:
		if underground <= 1:
			cave_indices.append(0)
		else:
			cave_indices.append(
				int(round(float(j) * float(CAVE_COUNT - 1) / float(underground - 1))))
	for cave_index in cave_indices:
		var entry: Dictionary = caves[cave_index]
		var generator: CaveGenerator = entry["generator"]
		var cave_cells := generator.cells_by_distance()
		var cave_core_pos := Vector3.ZERO
		if not cave_cells.is_empty():
			cave_core_pos = cave_cells[0]["position"] + Vector3(0.0, 0.8, 0.0)
		else:
			cave_core_pos = generator.entrance_world() + Vector3(0.0, 0.8, 0.0)
		var index := _cores.size()
		_cores.append({
			"key": "core:%d:%d" % [seed_value, index],
			"position": cave_core_pos,
			"index": index,
			"underground": true,
			"cave_index": cave_index,
		})

	# Fonte da verdade para HUD, sockets e save neste mundo.
	state.set_total_cores(_cores.size())


## Cinco registros fixos por semente (carta, pixação, estátua, maquete e diário).
## Cada um tem um texto curto de lore e um prop físico no mundo. As posições
## entram no ChunkBuilder antes dos chunks carregarem, então nada nasce em cima.
func _plan_lore(seed_value: int) -> void:
	_lore_sites.clear()
	var defs := [
		{
			"id": "carta",
			"kind": "carta",
			"title": "CARTA DE UMA CRIANÇA",
			"short": "CARTA",
			"prompt": "[E]  LER CARTA",
			"body": "Achei este caderno no setor 9. A máquina não é uma fábrica: é um bicho. Ela come o mato e devolve calor. Se você está lendo isto, ainda dá tempo de desligar. — M.",
		},
		{
			"id": "pixacao",
			"kind": "pixacao",
			"title": "PIXAÇÃO NO CONCRETO",
			"short": "PIXAÇÃO",
			"prompt": "[E]  LER PIXAÇÃO",
			"body": "NÃO DESPERTE O CORAÇÃO.\nELE JÁ ESTAVA ACORDADO.\n\nA tinta escorreu antes de secar. Alguém escreveu por cima: 'tarde demais'.",
		},
		{
			"id": "estatua",
			"kind": "estatua",
			"title": "ESTÁTUA SEM ROSTO",
			"short": "ESTÁTUA",
			"prompt": "[E]  OBSERVAR ESTÁTUA",
			"body": "A estátua não tem rosto. Os operários diziam que era mais fácil esquecer quem a construiu do que aquilo que ela fazia. A placa foi raspada, mas ainda se lê: 'OBEDIÊNCIA'.",
		},
		{
			"id": "maquete",
			"kind": "maquete",
			"title": "MAQUETE DO NÚCLEO",
			"short": "MAQUETE",
			"prompt": "[E]  EXAMINAR MAQUETE",
			"body": "Uma miniatura da máquina, com três esferas nos encaixes. Duas brilham. A terceira foi arrancada e deixou um buraco. No verso da base: 'MEDO É UM PROJETO'.",
		},
		{
			"id": "diario",
			"kind": "diario",
			"title": "DIÁRIO DE CAMPO",
			"short": "DIÁRIO",
			"prompt": "[E]  LER DIÁRIO",
			"body": "Dia 41. O ronco não vem do subsolo. Vem de dentro da parede. Não olhe para o buraco à noite. Dia 42. Eu olhei.",
		},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 29 + 613
	for i in defs.size():
		var def: Dictionary = defs[i]
		var spot := _find_lore_spot(rng, i)
		def["position"] = spot
		def["read_key"] = "lore:%d:%s" % [seed_value, str(def["id"])]
		_lore_sites.append(def)


## Quatro construções fixas por semente: duas casas, um prédio de dois
## pavimentos e uma ruína. Cada uma aplaina o próprio terreno e reserva um
## raio de proteção para que chunks, props e vegetação não nasçam dentro dela.
func _plan_structures(seed_value: int) -> void:
	structures.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 41 + 811
	var kinds := ["house", "house", "building", "ruin"]
	for i in kinds.size():
		var kind: String = kinds[i]
		var found := Vector2(1e12, 1e12)
		var min_radius := 88.0
		var max_radius := 380.0
		for attempt in 240:
			var angle := rng.randf() * TAU
			var radius := rng.randf_range(min_radius, max_radius)
			var x := machine_pos.x + cos(angle) * radius
			var z := machine_pos.z + sin(angle) * radius
			var point := Vector2(x, z)
			if not _structure_spot_clear(point, 16.0):
				continue
			if not field.is_walkable(x, z):
				continue
			if field.slope_at(x, z) > 0.85:
				continue
			if field.band_at(x, z) < NoiseField.BAND_SAND:
				continue
			if field.height_at(x, z) < water_y() + 2.0:
				continue
			found = point
			break
		if found.x > 90000.0:
			var fallback_angle := TAU * float(i) / float(kinds.size()) + 0.9
			var fallback_radius := 150.0 + float(i) * 55.0
			found = Vector2(
				machine_pos.x + cos(fallback_angle) * fallback_radius,
				machine_pos.z + sin(fallback_angle) * fallback_radius)
			push_warning("Estrutura %d em posição de emergência (mapa difícil)." % i)
		var flat_norm := clampf(field.height_norm(found.x, found.y),
			cfg.water_level + 0.035, 0.70)
		field.flatten_areas.append({
			"center": found,
			"radius": 13.0,
			"height_norm": flat_norm,
		})
		structures.append({
			"id": "structure_%d" % i,
			"kind": kind,
			"center": found,
			"radius": 15.0,
			"height_norm": flat_norm,
			"height": flat_norm * cfg.max_height,
			"rotation": rng.randf_range(-0.35, 0.35),
			"index": i,
		})


func _structure_spot_clear(point: Vector2, extra: float) -> bool:
	if point.distance_to(Vector2(machine_pos.x, machine_pos.z)) < 42.0 + extra:
		return false
	if not _clear_of_caves(point, 40.0 + extra):
		return false
	for core in _cores:
		var core_pos: Vector3 = core["position"]
		if point.distance_to(Vector2(core_pos.x, core_pos.z)) < 36.0 + extra:
			return false
	for site in _lore_sites:
		var site_pos: Vector3 = site["position"]
		if point.distance_to(Vector2(site_pos.x, site_pos.z)) < 26.0 + extra:
			return false
	for entry in structures:
		var center: Vector2 = entry["center"]
		if point.distance_to(center) < 58.0 + extra:
			return false
	return true


func _find_lore_spot(rng: RandomNumberGenerator, index: int) -> Vector3:
	for attempt in 90:
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(52.0, 118.0)
		var x := machine_pos.x + cos(angle) * radius
		var z := machine_pos.z + sin(angle) * radius
		if Vector2(x, z).distance_to(cave_entrance) < 26.0:
			continue
		if not _clear_of_caves(Vector2(x, z), 26.0):
			continue
		if not field.is_walkable(x, z):
			continue
		if field.slope_at(x, z) > 0.85:
			continue
		var band := field.band_at(x, z)
		if band < NoiseField.BAND_SAND or band > NoiseField.BAND_ROCK:
			continue
		if field.height_at(x, z) < water_y() + 1.4:
			continue
		var clear := true
		for core in _cores:
			var core_pos: Vector3 = core["position"]
			if Vector2(x - core_pos.x, z - core_pos.z).length() < 14.0:
				clear = false
				break
		if not clear:
			continue
		for site in _lore_sites:
			var site_pos: Vector3 = site["position"]
			if Vector2(x - site_pos.x, z - site_pos.z).length() < 34.0:
				clear = false
				break
		if not clear:
			continue
		return Vector3(x, field.height_at(x, z), z)
	# Emergência: anel em volta da máquina, sempre em terra firme.
	var fallback_angle := TAU * float(index) / 5.0 + 0.9
	var fx := machine_pos.x + cos(fallback_angle) * 70.0
	var fz := machine_pos.z + sin(fallback_angle) * 70.0
	return Vector3(fx, field.height_at(fx, fz), fz)


func _find_ground_near(center: Vector2, min_radius: float, max_radius: float, angle_offset: float) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.world_seed + int(center.x * 13.0 + center.y * 7.0)
	for ring in 12:
		var radius := lerpf(min_radius, max_radius, float(ring) / 11.0)
		for step in 24:
			var angle := angle_offset + TAU * float(step) / 24.0 + rng.randf_range(-0.1, 0.1)
			var x := center.x + cos(angle) * radius
			var z := center.y + sin(angle) * radius
			if field.is_walkable(x, z) and field.slope_at(x, z) < 1.4:
				return Vector3(x, field.height_at(x, z), z)
	return Vector3(center.x, field.height_at(center.x, center.y), center.y)


func _find_cave_entrance(index: int, min_radius: float, max_radius: float) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.world_seed + 90210 + index * 104729
	var origin2 := Vector2(machine_pos.x, machine_pos.z)
	for attempt in 140:
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(min_radius, max_radius)
		var x := origin2.x + cos(angle) * radius
		var z := origin2.y + sin(angle) * radius
		# alinha ao grid de 2 m para o buraco cair certinho entre os vértices
		x = roundf(x / cfg.cell_size) * cfg.cell_size
		z = roundf(z / cfg.cell_size) * cfg.cell_size
		var h := field.raw_height_norm(x, z)
		if h < cfg.water_level + 0.13 or h > 0.70:
			continue
		if field.slope_at(x, z) > 1.1:
			continue
		if not _clear_of_caves(Vector2(x, z), 60.0):
			continue
		return Vector2(x, z)
	# Emergência determinística: anel na distância média, longe das outras.
	var fallback_angle := TAU * float(index) / float(CAVE_COUNT) + 0.7
	var fallback := origin2 + Vector2(cos(fallback_angle), sin(fallback_angle)) \
		* (min_radius + max_radius) * 0.5
	fallback.x = roundf(fallback.x / cfg.cell_size) * cfg.cell_size
	fallback.y = roundf(fallback.y / cfg.cell_size) * cfg.cell_size
	return fallback


func _clear_of_caves(point: Vector2, radius: float) -> bool:
	for entry in caves:
		var entrance: Vector2 = entry["entrance"]
		if point.distance_to(entrance) < radius:
			return false
	return true


func _spawn_position() -> Vector3:
	var forward := Vector3(0.0, 0.0, 8.0)
	var pos := machine_pos + forward
	pos.y = field.height_at(pos.x, pos.z) + 0.4
	return pos


func _process(delta: float) -> void:
	if not _initialized or state == null or player == null:
		return
	_elapsed += delta
	state.elapsed = _elapsed
	_damage_sound_cooldown = maxf(0.0, _damage_sound_cooldown - delta)
	_hit_sound_cooldown = maxf(0.0, _hit_sound_cooldown - delta)

	var true_pos := player.global_position + _origin_offset
	_apply_floating_origin(true_pos)
	chunks.update_grid(true_pos)
	_update_water_fx(delta)

	if player.input_enabled and player._is_in_water():
		state.damage(4.5 * delta)
		_toxic_accum += delta
		if _toxic_accum >= 0.25:
			_toxic_accum = 0.0
			health_changed.emit(state.health)
			if _damage_sound_cooldown <= 0.0:
				_damage_sound_cooldown = 2.5
				message.emit("ÁGUA TÓXICA")
				AudioDirector.play("damage", -21.0, 1.35)
		if state.health <= 0.0 and player.input_enabled:
			player.input_enabled = false
			player.died.emit()


func _apply_floating_origin(_true_pos: Vector3) -> void:
	# A decisão usa a posição *local* (o que está sendo renderizado). A posição
	# verdadeira nunca muda; apenas a origem do mundo desliza.
	var local := player.global_position
	if Vector2(local.x, local.z).length() < cfg.floating_origin_limit:
		return
	var shift := Vector3(
		roundf(local.x / 32.0) * 32.0,
		0.0,
		roundf(local.z / 32.0) * 32.0
	)
	_origin_offset += shift
	world_root.position = -_origin_offset
	player.global_position -= shift
	state.origin_offset = _origin_offset


func _update_water_fx(delta: float) -> void:
	# A água é tóxica, mas agora tem resposta física: o corpo flutua e a
	# superfície reage com ondas circulares ao entrar e ao se mover.
	_splash_cooldown = maxf(0.0, _splash_cooldown - delta)
	if water != null:
		var local := player.global_position
		var snapped := Vector2(roundf(local.x / 64.0) * 64.0, roundf(local.z / 64.0) * 64.0)
		if Vector2(water.global_position.x, water.global_position.z).distance_squared_to(snapped) > 0.5:
			water.global_position = Vector3(snapped.x, water_y(), snapped.y)

	var in_water: bool = player._is_in_water()
	if in_water and not _was_in_water:
		_spawn_ripple(player.global_position.x, player.global_position.z, 1.0)
		_splash_cooldown = 0.6
		AudioDirector.play("splash", -12.0, randf_range(0.90, 1.10))
	elif in_water and _splash_cooldown <= 0.0:
		var speed := Vector2(player.velocity.x, player.velocity.z).length()
		if speed > 1.2:
			_spawn_ripple(player.global_position.x, player.global_position.z, clampf(speed / 9.0, 0.25, 0.75))
			_splash_cooldown = 0.38
	_was_in_water = in_water

	for i in _ripples.size():
		_ripples[i].z += delta
	_apply_ripples()


func _spawn_ripple(x: float, z: float, strength: float) -> void:
	# Reaproveita o espaço mais antigo (3 ondas simultâneas).
	var oldest := 0
	for i in _ripples.size():
		if _ripples[i].z > _ripples[oldest].z:
			oldest = i
	_ripples[oldest] = Vector4(x, z, 0.0, strength)


func _apply_ripples() -> void:
	if _water_mat == null:
		return
	for i in _ripples.size():
		_water_mat.set_shader_parameter("ripple_%d" % i, _ripples[i])


func water_y() -> float:
	return field.water_y()


func character_height_at(x: float, z: float) -> float:
	return field.height_at(x, z)


# --- Interação -------------------------------------------------------------

func find_interaction(from: Vector3, forward: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_score := 3.6

	for node in _pickups:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not node.is_inside_tree():
			continue
		var to: Vector3 = node.global_position - from
		var dist: float = to.length()
		if dist > 3.4:
			continue
		if dist > 1.2 and to.normalized().dot(forward) < 0.35:
			continue
		if dist < best_score:
			best_score = dist
			var is_cell: bool = node.item_id == ChunkBuilder.CELL_ID
			best = {
				"kind": "scrap",
				"node": node,
				"prompt": "[E]  COLETAR %s" % ("MUNIÇÃO" if is_cell else "SUCATA"),
			}

	if _weapon_pickup != null and is_instance_valid(_weapon_pickup) \
			and _weapon_pickup.is_inside_tree():
		var to: Vector3 = _weapon_pickup.global_position - from
		var dist: float = to.length()
		if dist <= 3.6 and (dist <= 1.2 or to.normalized().dot(forward) >= 0.3) \
				and dist < best_score:
			best_score = dist
			best = {
				"kind": "weapon",
				"node": _weapon_pickup,
				"prompt": "[E]  PEGAR PISTOLA",
			}

	for core in _cores:
		var node: Node3D = core.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var to: Vector3 = node.global_position - from
		var dist: float = to.length()
		if dist > 4.2:
			continue
		if dist > 1.4 and to.normalized().dot(forward) < 0.2:
			continue
		if dist < best_score + 0.6:
			best_score = dist
			best = {
				"kind": "core",
				"node": node,
				"prompt": "[E]  RECOLHER NÚCLEO",
			}

	for site in _lore_sites:
		var marker: Node3D = site.get("node")
		if marker == null or not is_instance_valid(marker) or not marker.is_inside_tree():
			continue
		var to: Vector3 = marker.global_position - from
		var dist: float = to.length()
		if dist > 4.4:
			continue
		if dist > 1.2 and to.normalized().dot(forward) < 0.18:
			continue
		if dist < best_score:
			best_score = dist
			best = {
				"kind": "lore",
				"node": marker,
				"site": site,
				"prompt": str(site.get("prompt", "[E]  LER REGISTRO")),
			}

	if _machine_node != null:
		var center := _machine_node.global_position + Vector3(0.0, 2.0, 0.0)
		var dist := from.distance_to(center)
		if dist < 8.5:
			var prompt := "[E]  REATIVAR A MÁQUINA"
			if state.cores_collected < state.total_cores:
				prompt = "MÁQUINA INERTE — NÚCLEOS %d/%d" % [state.cores_collected, state.total_cores]
			best = {"kind": "machine", "node": _machine_node, "prompt": prompt}
			best_score = dist

	for entry in caves:
		var lift: Node3D = entry.get("lift")
		if lift == null or not is_instance_valid(lift):
			continue
		var dist := from.distance_to(lift.global_position + Vector3(0.0, 1.0, 0.0))
		if dist < 3.8 and dist < best_score:
			best_score = dist
			best = {
				"kind": "lift",
				"node": lift,
				"cave_index": int(entry["index"]),
				"prompt": "[E]  SUBIR À SUPERFÍCIE",
			}

	return best


func do_interaction(target: Dictionary, _who: Player) -> void:
	match str(target.get("kind", "")):
		"scrap":
			_collect_scrap(target["node"])
		"weapon":
			_collect_weapon(target["node"])
		"core":
			_collect_core(target["node"])
		"machine":
			_activate_machine()
		"lift":
			_use_lift(int(target.get("cave_index", 0)))
		"lore":
			_read_lore(target["site"])


func _read_lore(site: Dictionary) -> void:
	var key := str(site.get("read_key", "lore:%s" % str(site.get("id", "?"))))
	var first := not state.is_collected(key)
	state.mark_collected(key)
	lore_revealed.emit(str(site.get("title", "REGISTRO")), str(site.get("body", "")))
	AudioDirector.play("interact", -13.0)
	if first:
		message.emit("REGISTRO ARQUIVADO — %s" % str(site.get("short", "LORE")))


func _collect_scrap(node: ItemPickup) -> void:
	if not is_instance_valid(node):
		return
	if state.collect_item(node.key, node.item_id, node.amount):
		_pickups.erase(node)
		var is_cell: bool = node.item_id == ChunkBuilder.CELL_ID
		var label := "MUNIÇÃO" if is_cell else "SUCATA"
		message.emit("%s +%d" % [label, node.amount])
		if not is_cell:
			state.heal(2.0)
			health_changed.emit(state.health)
		AudioDirector.play("pickup", -11.0, randf_range(0.94, 1.06) * (1.25 if is_cell else 1.0))
		node.queue_free()
	else:
		message.emit("INVENTÁRIO CHEIO — ITEM NO CHÃO")


## A pistola é um item único no mundo, fora do inventário de sucata: marca a
## chave no save, arma o jogador e entrega a munição inicial da arma.
func _collect_weapon(node: ItemPickup) -> void:
	if not is_instance_valid(node) or state.has_weapon:
		return
	state.set_has_weapon(true)
	state.mark_collected(WEAPON_PICKUP_KEY)
	var added := START_AMMO
	if START_AMMO > 0:
		added -= state.inventory.add_item(ChunkBuilder.CELL_ID, START_AMMO)
	player.set_armed(true)
	_weapon_pickup = null
	node.queue_free()
	if added > 0:
		message.emit("PISTOLA EQUIPADA — MUNIÇÃO +%d" % added)
	else:
		message.emit("PISTOLA EQUIPADA — INVENTÁRIO CHEIO")
	AudioDirector.play("pickup", -9.0, 0.82)
	AudioDirector.play("pistol_impact", -18.0, 0.6)
	save_game(false)


func _collect_core(node: ItemPickup) -> void:
	for i in _cores.size():
		var entry: Dictionary = _cores[i]
		if entry.get("node") == node:
			if not state.collect_core(node.key):
				if state.is_collected(node.key):
					return
				message.emit("INVENTÁRIO CHEIO — NÚCLEO NO CHÃO")
				return
			node.queue_free()
			_cores.remove_at(i)
			cores_changed.emit(state.cores_collected, state.total_cores)
			message.emit("NÚCLEO %d/%d RECUPERADO" % [state.cores_collected, state.total_cores])
			AudioDirector.play("core", -7.0)
			_update_sockets()
			save_game(false)
			if state.cores_collected >= state.total_cores:
				message.emit("A MÁQUINA REAGE — VOLTE AO NÚCLEO CENTRAL")
			return


func _activate_machine() -> void:
	if state.cores_collected < state.total_cores:
		message.emit("FALTAM %d NÚCLEOS" % (state.total_cores - state.cores_collected))
		AudioDirector.play("ui_deny", -12.0)
		return
	message.emit("A MÁQUINA DESPERTA")
	AudioDirector.play("machine", -8.0)
	victory.emit()


func _use_lift(cave_index: int) -> void:
	if cave_index < 0 or cave_index >= caves.size():
		return
	var true_surface := _surface_exit_position(caves[cave_index])
	player.teleport(_to_local(true_surface))
	chunks.warmup(true_surface)
	message.emit("DE VOLTA À SUPERFÍCIE")
	AudioDirector.play("load", -11.0)


## Converte uma coordenada global verdadeira para a coordenada renderizada
## (local ao mundo) considerando o deslocamento acumulado do floating origin.
func _to_local(true_position: Vector3) -> Vector3:
	return true_position - _origin_offset


## O inverso de `_to_local`: recebe a posição renderizada e devolve a
## coordenada global verdadeira. Usado pela IA do seeker, que consulta o
## terreno em coordenadas verdadeiras mas se move em coordenadas locais.
func _to_true(local_position: Vector3) -> Vector3:
	return local_position + _origin_offset


func _surface_exit_position(entry: Dictionary) -> Vector3:
	var entrance: Vector2 = entry["entrance"]
	var rim_y: float = entry["rim_y"]
	for i in 8:
		var angle := TAU * float(i) / 8.0 + 0.4
		var pos := Vector3(
			entrance.x + cos(angle) * 8.5,
			0.0,
			entrance.y + sin(angle) * 8.5
		)
		if field.is_walkable(pos.x, pos.z):
			pos.y = field.height_at(pos.x, pos.z) + 0.4
			return pos
	return Vector3(entrance.x, rim_y + 0.5, entrance.y)


func _update_sockets() -> void:
	for i in _socket_meshes.size():
		var mat: ShaderMaterial = _socket_meshes[i].material_override
		var lit := i < state.cores_collected
		mat.set_shader_parameter("glow_color", Color(0.55, 0.9, 0.85) if lit else Color(0.18, 0.22, 0.21))
		mat.set_shader_parameter("glow_boost", 1.6 if lit else 0.5)


# --- Chamadas do jogador / save -------------------------------------------

func new_game(seed_value: int) -> void:
	_elapsed = 0.0
	_was_in_water = false
	_splash_cooldown = 0.0
	_ripples = [Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0)]
	_rebuild(seed_value, {})
	var spawn := _spawn_position()
	player.teleport(spawn)
	chunks.warmup(spawn)
	if day_night != null:
		day_night.set_time(DayNightCycle.START_TIME)
	message.emit("NOVA EXPEDIÇÃO — SEMENTE %d" % seed_value)


## Dados de navegação para a HUD (indicador de objetivo e mapa). As posições são
## coordenadas globais verdadeiras; a HUD converte com o floating origin.
func navigation_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _machine_node != null and is_instance_valid(_machine_node):
		out.append({
			"id": "machine",
			"label": "NÚCLEO CENTRAL",
			"short": "MÁQUINA",
			"kind": "machine",
			"position": machine_pos + Vector3(0.0, 2.0, 0.0),
			"underground": false,
		})
	for i in _cores.size():
		var entry: Dictionary = _cores[i]
		var node: Node3D = entry.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var pos: Vector3 = entry["position"]
		var core_index := int(entry.get("index", i))
		var underground := bool(entry.get("underground", false))
		out.append({
			"id": str(entry["key"]),
			"label": "NÚCLEO %d" % (core_index + 1),
			"short": "NÚCLEO %d" % (core_index + 1),
			"kind": "core",
			"position": pos,
			"underground": underground,
		})
	for entry in caves:
		var entrance: Vector2 = entry["entrance"]
		var rim_y: float = entry["rim_y"]
		var index := int(entry["index"])
		out.append({
			"id": "cave_%d" % index,
			"label": "ENTRADA DA CAVERNA %d" % (index + 1),
			"short": "CAVERNA %d" % (index + 1),
			"kind": "cave",
			"position": Vector3(entrance.x, rim_y, entrance.y),
			"underground": false,
		})
	return out


## Índice da caverna em que a posição verdadeira está, ou -1 na superfície.
func cave_index_at(true_pos: Vector3) -> int:
	for entry in caves:
		var generator: CaveGenerator = entry["generator"]
		var local := Vector2(true_pos.x, true_pos.z) - generator.origin_xz
		var inside := local.x > -2.0 and local.x < generator.width * generator.cell_size + 2.0 \
			and local.y > -2.0 and local.y < generator.height * generator.cell_size + 2.0
		if inside and true_pos.y < float(entry["rim_y"]) - 2.0:
			return int(entry["index"])
	return -1


func player_cave_index() -> int:
	if player == null:
		return -1
	return cave_index_at(player.global_position + _origin_offset)


func is_player_underground() -> bool:
	return player_cave_index() >= 0


# --- Inimigo ---------------------------------------------------------------

func set_seekers_active(value: bool) -> void:
	for seeker in _seekers:
		if is_instance_valid(seeker):
			seeker.set_active(value)


func seeker_count() -> int:
	var count := 0
	for seeker in _seekers:
		if is_instance_valid(seeker):
			count += 1
	return count


func seeker_active_count() -> int:
	var count := 0
	for seeker in _seekers:
		if is_instance_valid(seeker) and seeker.active:
			count += 1
	return count


## 0 = seguro, 1 = criatura praticamente em cima do jogador. A HUD usa isso
## para trocar o status e pulsar o aviso vermelho.
func seeker_danger_level() -> float:
	if player == null:
		return 0.0
	var player_cave := player_cave_index()
	var danger := 0.0
	for seeker in _seekers:
		if not is_instance_valid(seeker) or not seeker.active:
			continue
		if seeker.cave_index != player_cave:
			continue
		var dx := seeker.global_position.x - player.global_position.x
		var dz := seeker.global_position.z - player.global_position.z
		var dy := absf(seeker.global_position.y - player.global_position.y)
		if dy > 7.0:
			continue
		var distance := Vector2(dx, dz).length()
		danger = maxf(danger, clampf(1.0 - distance / 26.0, 0.0, 1.0))
	return danger


func surface_seeker() -> Seeker:
	for seeker in _seekers:
		if is_instance_valid(seeker) and not seeker.cave_dweller:
			return seeker
	return null


func cave_seeker() -> Seeker:
	for seeker in _seekers:
		if is_instance_valid(seeker) and seeker.cave_dweller:
			return seeker
	return null


## Disparo da pistola: consome munição e faz um hitscan curto. A arma nunca
## mata — apenas interrompe o Seeker por alguns segundos.
func fire_stun(origin: Vector3, direction: Vector3,
		muzzle_visual: Vector3 = Vector3.ZERO) -> bool:
	if state == null or player == null:
		return false
	if not state.has_weapon:
		message.emit("SEM ARMA — ENCONTRE A PISTOLA")
		AudioDirector.play("ui_deny", -14.0)
		return false
	if state.inventory.count(ChunkBuilder.CELL_ID) <= 0:
		message.emit("SEM MUNIÇÃO — A PISTOLA ESTÁ VAZIA")
		AudioDirector.play("ui_deny", -14.0)
		return false
	state.inventory.remove_item(ChunkBuilder.CELL_ID, 1)
	AudioDirector.play("pistol_shot", -8.0, randf_range(0.94, 1.04))
	var forward := direction.normalized()
	var tracer_from := muzzle_visual
	if tracer_from == Vector3.ZERO:
		tracer_from = origin + forward * 0.45
	if forward.length_squared() < 0.5:
		return true
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + forward * STUN_RANGE, 0xFFFFFFFF, [player.get_rid()])
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	var tracer_to := origin + forward * STUN_RANGE
	if not hit.is_empty():
		tracer_to = hit.get("position", tracer_to)
		var collider = hit.get("collider")
		if collider is Seeker:
			(collider as Seeker).stun(STUN_SECONDS)
			AudioDirector.play("pistol_impact", -7.0)
			message.emit("SEEKER ATORDOADO")
		else:
			AudioDirector.play("pistol_impact", -16.0, 1.45)
	_spawn_tracer(tracer_from, tracer_to)
	return true


## Traço luminoso curtíssimo entre o cano e o ponto de impacto. Some em ~0,1 s
## para não poluir a leitura PSX.
func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var distance := from.distance_to(to)
	if distance < 0.05 or world_root == null:
		return
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Tracer"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.012
	cylinder.bottom_radius = 0.012
	cylinder.height = distance
	cylinder.radial_segments = 4
	cylinder.rings = 1
	mesh_instance.mesh = cylinder
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.86, 0.52, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.74, 0.34)
	mat.emission_energy_multiplier = 2.2
	mesh_instance.material_override = mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mesh_instance)
	var dir := (to - from).normalized()
	var axis := Vector3.UP.cross(dir)
	if axis.length_squared() > 0.000001:
		mesh_instance.basis = Basis(axis.normalized(), Vector3.UP.angle_to(dir))
	mesh_instance.global_position = from + dir * distance * 0.5
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color", Color(1.0, 0.75, 0.42, 0.0), 0.10)
	tween.tween_callback(mesh_instance.queue_free)


func damage_player(amount: float, cause: String = "") -> void:
	if amount <= 0.0:
		return
	state.damage(amount)
	health_changed.emit(state.health)
	if _hit_sound_cooldown <= 0.0:
		AudioDirector.play("damage", -10.0)
		_hit_sound_cooldown = 0.35
	if amount >= 6.0 and cause != "":
		message.emit("DANO DE %s" % cause)


func save_game(announce: bool = true) -> bool:
	if state == null or player == null:
		return false
	var true_pos := player.global_position + _origin_offset
	var data := state.to_save(true_pos)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if announce:
		message.emit("PROGRESSO SALVO")
	AudioDirector.play("save", -13.0)
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		message.emit("NENHUM SAVE ENCONTRADO")
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		message.emit("SAVE CORROMPIDO")
		return false
	var data: Dictionary = parsed
	var saved_pos := Vector3.ZERO
	var p = data.get("player", [0.0, 0.0, 0.0])
	if p is Array and p.size() >= 3:
		saved_pos = Vector3(float(p[0]), float(p[1]), float(p[2]))
	var seed_value := int(data.get("seed", cfg.world_seed))
	_rebuild(seed_value, data)
	_elapsed = state.elapsed
	player.teleport(saved_pos)
	chunks.warmup(saved_pos)
	player.set_active(player.input_enabled)
	message.emit("PROGRESSO CARREGADO")
	AudioDirector.play("load", -12.0)
	cores_changed.emit(state.cores_collected, state.total_cores)
	health_changed.emit(state.health)
	return true


func respawn_player() -> void:
	state.health = 100.0
	health_changed.emit(state.health)
	var spawn := _spawn_position()
	player.teleport(_to_local(spawn))
	chunks.warmup(spawn)
	player.set_active(true)


func collected_surface_cores() -> int:
	return state.cores_collected


## Construtor interno dos nós. Fica numa classe separada para manter
## este arquivo legível.
class BuildNodes:
	extends RefCounted
	const SHAFT_HALF := 5.9
	const CAVE_DEPTH := 10.0
	var w: GameWorld

	func _init(world: GameWorld) -> void:
		w = world

	func run() -> void:
		w.world_root = Node3D.new()
		w.world_root.name = "WorldRoot"
		w.add_child(w.world_root)

		w.landmarks = Node3D.new()
		w.landmarks.name = "Landmarks"
		w.world_root.add_child(w.landmarks)

		var builder := ChunkBuilder.new(w.cfg, w.field, w.state)
		for entry in w.caves:
			builder.holes.append({
				"center": entry["entrance"],
				"radius": SHAFT_HALF - 0.4,
			})
		builder.machine_center = Vector2(w.machine_pos.x, w.machine_pos.z)
		for site in w._lore_sites:
			var site_pos: Vector3 = site["position"]
			builder.lore_centers.append(Vector2(site_pos.x, site_pos.z))
		for structure in w.structures:
			builder.protected_areas.append({
				"center": structure["center"],
				"radius": float(structure["radius"]),
			})
		var weapon_anchor := w.machine_pos + GameWorld.WEAPON_OFFSET
		builder.protected_areas.append({
			"center": Vector2(weapon_anchor.x, weapon_anchor.z),
			"radius": 4.5,
		})
		w.chunks = ChunkManager.new()
		w.chunks.name = "Chunks"
		w.chunks.setup(w.cfg, builder, w._terrain_mat, w._concrete_mat, w._grass_mat,
			w._vegetation_mat)
		w.chunks.chunk_loaded.connect(w._on_chunk_loaded)
		w.chunks.chunk_unloading.connect(w._on_chunk_unloading)
		w.world_root.add_child(w.chunks)

		_build_water()
		_build_caves()
		_build_shafts()
		_build_entrance_dressing()
		_build_machine()
		_build_machine_dressing()
		_build_lore()
		_build_weapon_pickup()
		_build_structures()
		_build_cores()
		_build_seekers()
		w._update_sockets()

	func _build_water() -> void:
		var plane := PlaneMesh.new()
		plane.size = Vector2(1300.0, 1300.0)
		plane.subdivide_width = 48
		plane.subdivide_depth = 48
		w.water = MeshInstance3D.new()
		w.water.mesh = plane
		w._water_mat = ShaderMaterial.new()
		w._water_mat.shader = load("res://shaders/water.gdshader")
		w.water.material_override = w._water_mat
		w.water.position.y = w.field.water_y()
		w.water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w._water_mat.render_priority = 1
		w.world_root.add_child(w.water)
		w._apply_ripples()

	func _build_caves() -> void:
		for entry in w.caves:
			var index := int(entry["index"])
			var generator: CaveGenerator = entry["generator"]
			var data := generator.build_mesh()
			var mesh_instance := MeshInstance3D.new()
			mesh_instance.name = "CaveMesh_%d" % index
			mesh_instance.mesh = data["mesh"]
			var mat: ShaderMaterial = w._concrete_mat.duplicate()
			mat.set_shader_parameter("tint", Color(0.33, 0.32, 0.285))
			mat.set_shader_parameter("moss", 0.18)
			mat.set_shader_parameter("grime", 0.4)
			mesh_instance.material_override = mat
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			w.landmarks.add_child(mesh_instance)

			var body := StaticBody3D.new()
			body.name = "CaveBody_%d" % index
			var shape := CollisionShape3D.new()
			var concave := ConcavePolygonShape3D.new()
			concave.backface_collision = true
			concave.set_faces(data["faces"])
			shape.shape = concave
			body.add_child(shape)
			w.landmarks.add_child(body)

			var entrance := generator.entrance_world()
			var light := OmniLight3D.new()
			light.position = entrance + Vector3(0.0, 4.0, 0.0)
			light.light_color = Color(0.95, 0.82, 0.6)
			light.light_energy = 2.2
			light.omni_range = 20.0
			light.omni_attenuation = 1.2
			w.landmarks.add_child(light)

			var cells := generator.cells_by_distance()
			if not cells.is_empty():
				var deepest: Dictionary = cells[0]
				var cave_light := OmniLight3D.new()
				cave_light.position = deepest["position"] + Vector3(0.0, 3.0, 0.0)
				cave_light.light_color = Color(0.45, 0.9, 0.82)
				cave_light.light_energy = 1.6
				cave_light.omni_range = 14.0
				_interior_light(cave_light)
				w.landmarks.add_child(cave_light)

	func _build_shafts() -> void:
		w._lift_node = null
		for entry in w.caves:
			var index := int(entry["index"])
			var entrance: Vector2 = entry["entrance"]
			var rim_y: float = entry["rim_y"]
			var floor_y: float = entry["floor_y"]
			var top := rim_y + 0.7
			var bottom := floor_y - 0.4
			var height := top - bottom
			var center_y := (top + bottom) * 0.5
			var wall_length := SHAFT_HALF * 2.0 + 2.4
			var thickness := 1.3

			var walls := [
				Vector3(0.0, 0.0, -SHAFT_HALF - thickness * 0.5),
				Vector3(0.0, 0.0, SHAFT_HALF + thickness * 0.5),
				Vector3(-SHAFT_HALF - thickness * 0.5, 0.0, 0.0),
				Vector3(SHAFT_HALF + thickness * 0.5, 0.0, 0.0),
			]
			for i in walls.size():
				var offset: Vector3 = walls[i]
				var size := Vector3(wall_length, height, thickness)
				if absf(offset.x) > 0.01:
					size = Vector3(thickness, height, wall_length)
				var wall_pos := Vector3(entrance.x + offset.x, center_y, entrance.y + offset.z)
				_add_box(w.landmarks, wall_pos, size, Color(0.27, 0.26, 0.235), 0.12, true)

			# Plataforma do elevador no fundo do poço.
			var lift := Node3D.new()
			lift.name = "Lift_%d" % index
			w.landmarks.add_child(lift)
			lift.position = Vector3(entrance.x, floor_y + 0.12, entrance.y)
			_add_box(lift, Vector3.ZERO, Vector3(3.4, 0.24, 3.4), Color(0.34, 0.33, 0.30), 0.1, true)
			_add_box(lift, Vector3(0.0, 0.18, 1.5), Vector3(3.4, 0.12, 0.12), Color(0.55, 0.45, 0.20), 0.0, false)
			var lift_light := OmniLight3D.new()
			lift_light.position = Vector3(0.0, 1.4, 0.0)
			lift_light.light_color = Color(0.95, 0.78, 0.42)
			lift_light.light_energy = 1.0
			lift_light.omni_range = 6.0
			lift.add_child(lift_light)
			entry["lift"] = lift
			AssetLibrary.spawn(w.landmarks, "sign",
				Vector3(entrance.x, floor_y + 1.55, entrance.y + SHAFT_HALF - 0.05),
				PI, 1.4, false)
			if w._lift_node == null:
				w._lift_node = lift

			# Escada de serviço encostada numa das paredes, com trilhos contínuos
			# ligando o piso ao topo do poço.
			var ladder_x := entrance.x
			var ladder_z := entrance.y - SHAFT_HALF + 0.25
			var last_rung_y := floor_y + 0.8
			var rung_mat: ShaderMaterial = w._concrete_mat.duplicate()
			rung_mat.set_shader_parameter("tint", Color(0.40, 0.38, 0.31))
			rung_mat.set_shader_parameter("moss", 0.25)
			for step in 10:
				var y := floor_y + 0.8 + step * 0.8
				if y > rim_y - 0.4:
					break
				var rung := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(2.6, 0.12, 0.12)
				rung.mesh = box
				rung.material_override = rung_mat
				rung.position = Vector3(ladder_x, y, ladder_z)
				w.landmarks.add_child(rung)
				last_rung_y = y
			var rail_bottom := floor_y + 0.1
			var rail_top := last_rung_y + 0.5
			var rail_height := rail_top - rail_bottom
			for side in [-1.3, 1.3]:
				var rail := MeshInstance3D.new()
				var rail_box := BoxMesh.new()
				rail_box.size = Vector3(0.12, rail_height, 0.12)
				rail.mesh = rail_box
				rail.material_override = rung_mat
				rail.position = Vector3(ladder_x + side, (rail_bottom + rail_top) * 0.5, ladder_z)
				w.landmarks.add_child(rail)

	func _build_entrance_dressing() -> void:
		for entry in w.caves:
			var index := int(entry["index"])
			var entrance: Vector2 = entry["entrance"]
			var floor_y: float = entry["floor_y"]
			# Quatro pilares marcam a boca da caverna a partir de longe.
			for i in 4:
				var angle := TAU * float(i) / 4.0 + PI * 0.25
				var x := entrance.x + cos(angle) * 9.4
				var z := entrance.y + sin(angle) * 9.4
				var ground := w.field.height_at(x, z)
				_grounded("pillar", x, z, angle, 1.0, true, false)
				if i == 0:
					_grounded("lamp", x, z, angle, 1.0, false)
					var lamp_light := OmniLight3D.new()
					lamp_light.position = Vector3(x, ground + 1.2, z)
					lamp_light.light_color = Color(1.0, 0.78, 0.46)
					lamp_light.light_energy = 1.1
					lamp_light.omni_range = 9.0
					w.landmarks.add_child(lamp_light)

			# Suprimentos e um monitor no fundo do poço, ao lado do elevador.
			AssetLibrary.spawn(w.landmarks, "crate", Vector3(entrance.x + 2.9, floor_y, entrance.y - 1.6), 0.35, 1.0)
			AssetLibrary.spawn(w.landmarks, "barrel", Vector3(entrance.x + 4.2, floor_y, entrance.y - 2.7), 0.0, 1.0)
			AssetLibrary.spawn(w.landmarks, "barrel_b", Vector3(entrance.x + 3.0, floor_y, entrance.y - 3.3), 0.8, 1.0)
			AssetLibrary.spawn(w.landmarks, "crate", Vector3(entrance.x - 2.9, floor_y, entrance.y - 2.2), -0.2, 1.0)
			var wall_crate_top := floor_y + AssetLibrary.collision_size("crate").y
			var screen_facing := Vector2(2.9, 2.2).normalized()
			var screen_yaw := atan2(screen_facing.x, screen_facing.y)
			_screen_on_crate(entrance.x - 2.9, entrance.y - 2.2,
				screen_yaw, wall_crate_top)
			var screen_light := OmniLight3D.new()
			screen_light.position = Vector3(
				entrance.x - 2.9 + screen_facing.x * 0.80, wall_crate_top + 0.40,
				entrance.y - 2.2 + screen_facing.y * 0.80)
			screen_light.light_color = Color(0.48, 0.86, 0.78)
			screen_light.light_energy = 1.0
			screen_light.omni_range = 5.5
			w.landmarks.add_child(screen_light)

			# Tubulação empilhada no canto do poço.
			for corner in [Vector2(SHAFT_HALF - 1.3, -SHAFT_HALF + 1.3),
					Vector2(-SHAFT_HALF + 1.3, -SHAFT_HALF + 1.3)]:
				for i in 3:
					var y := floor_y + i * 3.3
					AssetLibrary.spawn(w.landmarks, "pipe",
						Vector3(entrance.x + corner.x, y, entrance.y + corner.y), 0.0, 1.0, false)

	func _build_machine_dressing() -> void:
		var base := w.machine_pos

		# Pórtico de pilares em volta da base. As vigas são mais longas que o
		# modelo original para alcançar os dois pilares e cunhas preenchem a
		# diferença de cota quando o terreno é inclinado.
		var portal := [Vector2(-8.0, 4.0), Vector2(8.0, 4.0),
				Vector2(-8.0, -4.0), Vector2(8.0, -4.0)]
		var grounds := {}
		for spec in portal:
			var x: float = base.x + spec.x
			var z: float = base.z + spec.y
			var ground := _site_ground(x, z, Vector2(0.78, 0.78))
			grounds[spec] = ground
			AssetLibrary.spawn(w.landmarks, "pillar", Vector3(x, ground - 0.12, z),
				0.0, 1.0, true, "grounded_props")

		const BEAM_SCALE := 1.65
		for z_side in [4.0, -4.0]:
			var left_spec := Vector2(-8.0, z_side)
			var right_spec := Vector2(8.0, z_side)
			var left_ground: float = grounds[left_spec]
			var right_ground: float = grounds[right_spec]
			var pillar_top := maxf(left_ground, right_ground) + 8.88
			var beam_y := pillar_top + AssetLibrary.base_offset("beam", BEAM_SCALE)
			AssetLibrary.spawn(w.landmarks, "beam", Vector3(base.x, beam_y, base.z + z_side),
				0.0, BEAM_SCALE, false)
			for spec in [left_spec, right_spec]:
				var pillar_ground: float = grounds[spec]
				var gap := pillar_top - (pillar_ground + 8.88)
				if gap > 0.05:
					_add_box(w.landmarks,
						Vector3(base.x + spec.x, pillar_ground + 8.88 + gap * 0.5, base.z + spec.y),
						Vector3(1.5, gap + 0.24, 1.5), Color(0.27, 0.265, 0.25), 0.2, false)

		# Parede caída e estoque de suprimentos atrás da máquina.
		var wall_x := base.x - 11.0
		var wall_z := base.z - 8.0
		_grounded("wall", wall_x, wall_z, deg_to_rad(22.0), 1.0, true, false)

		var stock := [
			{"id": "barrel", "x": -8.6, "z": -7.0, "rot": 0.2},
			{"id": "barrel_b", "x": -9.8, "z": -6.1, "rot": 1.1},
			{"id": "crate", "x": -7.2, "z": -6.6, "rot": 0.5},
			{"id": "wood_crate", "x": -8.0, "z": -8.1, "rot": 0.9},
			{"id": "cardboard", "x": -9.3, "z": -8.4, "rot": 0.0},
		]
		for item in stock:
			var x: float = base.x + float(item["x"])
			var z: float = base.z + float(item["z"])
			_grounded(str(item["id"]), x, z, float(item["rot"]))

		# Monitor de controle assentado no topo do caixote, sem enterrar.
		var monitor_x := base.x
		var monitor_z := base.z - 7.7
		var crate := _grounded("crate", monitor_x, monitor_z, 0.1)
		var crate_top: float = float(crate.get_meta("grounded_y")) \
			+ AssetLibrary.collision_size("crate").y
		var screen_pos := _screen_on_crate(monitor_x, monitor_z, 0.0, crate_top)
		var monitor_light := OmniLight3D.new()
		monitor_light.position = screen_pos + Vector3(
			AssetLibrary.center_offset("screen").x, 0.40,
			AssetLibrary.center_offset("screen").y + 0.70)
		monitor_light.light_color = Color(0.48, 0.86, 0.78)
		monitor_light.light_energy = 1.0
		monitor_light.omni_range = 6.0
		w.landmarks.add_child(monitor_light)

		var lamp_x := base.x + 8.0
		var lamp_z := base.z - 1.8
		_grounded("lamp", lamp_x, lamp_z, -0.8, 1.0, false)
		var service_light := OmniLight3D.new()
		service_light.position = Vector3(lamp_x, w.field.height_at(lamp_x, lamp_z) + 1.2, lamp_z)
		service_light.light_color = Color(1.0, 0.78, 0.46)
		service_light.light_energy = 1.0
		service_light.omni_range = 8.0
		w.landmarks.add_child(service_light)

		# Vegetação sobrevivendo junto ao concreto.
		for spec in [Vector2(7.4, 2.6), Vector2(8.4, 1.8), Vector2(-7.4, 2.4)]:
			var x: float = base.x + spec.x
			var z: float = base.z + spec.y
			var id := "planter" if spec.x < 0.0 or spec.y > 2.2 else "cactus"
			_grounded(id, x, z, float(int(x * 3.0) % 7), 1.0, true)

		# Passarela elevada atrás da máquina, com apoios que alcançam o chão.
		var cat_x := base.x
		var cat_z := base.z - 11.0
		var cat_ground := _site_ground(cat_x, cat_z, AssetLibrary.footprint("catwalk", 1.0))
		var cat_base := cat_ground + 3.0
		AssetLibrary.spawn(w.landmarks, "catwalk",
			Vector3(cat_x, cat_base + AssetLibrary.base_offset("catwalk"), cat_z),
			0.0, 1.0, false, "prefab_props")
		for support in [-3.2, 3.2]:
			var sx: float = cat_x + float(support)
			var sz: float = cat_z
			var sup_ground := _site_ground(sx, sz, Vector2(0.5, 0.5))
			var needed := maxf(1.0, cat_base - sup_ground + 0.35)
			var pipe_scale := clampf(needed / AssetLibrary.collision_size("pipe").y, 1.0, 1.8)
			AssetLibrary.spawn(w.landmarks, "pipe", Vector3(sx, sup_ground - 0.18, sz),
				0.0, pipe_scale, true)
			_add_box(w.landmarks, Vector3(sx, sup_ground - 0.30, sz),
				Vector3(1.05, 0.36, 1.05), Color(0.28, 0.275, 0.255), 0.3, false)

	## Monitor de tubo em cima de um caixote. A origem do modelo fica no fundo
	## da carcaça e deslocada para a esquerda; o corpo é recuado pelo centro
	## medido para ficar em cima do caixote. `yaw` aponta a tela para +Z local.
	func _screen_on_crate(x: float, z: float, yaw: float, crate_top: float) -> Vector3:
		var center := AssetLibrary.center_offset("screen")
		var side := Vector3(cos(yaw), 0.0, -sin(yaw))
		var forward := Vector3(sin(yaw), 0.0, cos(yaw))
		var offset := side * center.x + forward * center.y
		var pos := Vector3(x - offset.x,
			crate_top + AssetLibrary.base_offset("screen"), z - offset.z)
		AssetLibrary.spawn(w.landmarks, "screen", pos, yaw, 1.0, false, "prefab_props")
		return pos

	## Luzes de ambiente em espaços fechados projetam sombra. As luzes
	## pequenas de fachada continuam sem sombra: cada omni com sombra custa um
	## cubemap de seis faces no renderizador Compatibility.
	func _interior_light(light: OmniLight3D) -> void:
		light.shadow_enabled = true
		light.shadow_bias = 0.06
		light.shadow_normal_bias = 1.4
		light.shadow_blur = 1.1
		light.shadow_opacity = 0.92

	func _site_ground(x: float, z: float, half: Vector2) -> float:
		var min_ground := w.field.height_at(x, z)
		for gz in 3:
			for gx in 3:
				var sx := x + (float(gx) - 1.0) * half.x
				var sz := z + (float(gz) - 1.0) * half.y
				min_ground = minf(min_ground, w.field.height_at(sx, sz))
		return min_ground

	## Instancia um prop diretamente no chão, amostrando a pegada inteira e
	## enterrando a base. `lean` acompanha a normal do terreno até 12°.
	func _grounded(id: String, x: float, z: float, rot: float,
			scale_mult: float = 1.0, collide: bool = true, lean: bool = true) -> Node3D:
		var half := AssetLibrary.footprint(id, scale_mult)
		var min_ground := _site_ground(x, z, half)
		var slope := w.field.slope_at(x, z)
		var embed := 0.05 + slope * 0.06
		var normal := Vector3.UP
		if lean:
			var sampled := w.field.normal_at(x, z)
			if sampled.distance_squared_to(Vector3.UP) > 0.000001 \
					and rad_to_deg(Vector3.UP.angle_to(sampled)) <= 12.0:
				normal = sampled
		var node := AssetLibrary.spawn(w.landmarks, id, Vector3(x, min_ground - embed, z),
			rot, scale_mult, collide, "grounded_props", normal)
		node.set_meta("ground_min", min_ground)
		return node

	# --- pistola no mundo -------------------------------------------------

	## Bancada improvisada perto do spawn: mesa, munição e a pistola. É o único
	## ponto que arma o jogador; a chave fica marcada no save ao coletar.
	func _build_weapon_pickup() -> void:
		w._weapon_pickup = null
		if w.state.is_collected(GameWorld.WEAPON_PICKUP_KEY) or w.state.has_weapon:
			return
		var anchor: Vector3 = w.machine_pos + GameWorld.WEAPON_OFFSET
		var table := _grounded("table", anchor.x, anchor.z, deg_to_rad(-34.0), 1.0, true, false)
		var top: float = float(table.get_meta("grounded_y")) \
			+ AssetLibrary.collision_size("table").y
		AssetLibrary.spawn(w.landmarks, "ammo_box",
			Vector3(anchor.x + 0.56, top + 0.02, anchor.z + 0.06),
			deg_to_rad(18.0), 1.0, false, "structures")
		AssetLibrary.spawn(w.landmarks, "ammo_loose",
			Vector3(anchor.x + 0.30, top + 0.02, anchor.z + 0.36),
			deg_to_rad(-40.0), 1.0, false, "structures")
		AssetLibrary.spawn(w.landmarks, "cigs",
			Vector3(anchor.x + 0.34, top + 0.02, anchor.z - 0.30),
			deg_to_rad(72.0), 1.0, false, "structures")
		AssetLibrary.spawn(w.landmarks, "lighter",
			Vector3(anchor.x - 0.46, top + 0.02, anchor.z - 0.24),
			0.0, 1.0, false, "structures")

		var pickup := ItemPickup.new()
		pickup.name = "WeaponPickup"
		pickup.key = GameWorld.WEAPON_PICKUP_KEY
		pickup.item_id = "pistola"
		pickup.display_name = "PISTOLA"
		pickup.is_weapon = true
		pickup.position = Vector3(anchor.x - 0.04, top + 0.55, anchor.z - 0.08)
		w.landmarks.add_child(pickup)
		w._weapon_pickup = pickup

		var light := OmniLight3D.new()
		light.position = Vector3(anchor.x, top + 1.05, anchor.z)
		light.light_color = Color(1.0, 0.76, 0.42)
		light.light_energy = 1.3
		light.omni_range = 7.5
		light.omni_attenuation = 1.3
		w.landmarks.add_child(light)

	# --- casas, prédios e ruínas ------------------------------------------

	const STOREY := 3.0
	const UPPER := 2.6

	func _build_structures() -> void:
		for entry in w.structures:
			var kind := str(entry["kind"])
			var center: Vector2 = entry["center"]
			var node := Node3D.new()
			node.name = "Structure_%d_%s" % [int(entry["index"]), kind]
			node.position = Vector3(center.x, float(entry["height"]), center.y)
			node.rotation.y = float(entry["rotation"])
			w.landmarks.add_child(node)
			entry["node"] = node
			match kind:
				"building":
					_build_building(node, entry)
				"ruin":
					_build_ruin(node, entry)
				_:
					_build_house(node, entry)

	## Instancia um módulo arquitetônico em coordenadas locais da construção.
	func _place(parent: Node3D, id: String, x: float, z: float, y: float,
			rot: float = 0.0, scale_mult: float = 1.0,
			collide: bool = true) -> Node3D:
		return AssetLibrary.spawn(parent, id, Vector3(x, y, z), rot, scale_mult,
			collide, "structures")

	func _wall(parent: Node3D, x: float, z: float, y: float,
			rot: float = 0.0, id: String = "wall_2") -> Node3D:
		return _place(parent, id, x, z, y, rot, 1.0, true)

	## Portal vazado: o módulo é só visual; ombreiras e verga recebem colisão
	## para que a parede continue sólida sem fechar a passagem.
	func _doorway(parent: Node3D, x: float, z: float, y: float,
			rot: float = 0.0) -> void:
		_place(parent, "doorway_2", x, z, y, rot, 1.0, false)
		var side := Vector3(cos(rot), 0.0, -sin(rot))
		var forward := Vector3(sin(rot), 0.0, cos(rot))
		for s in [-1.0, 1.0]:
			_add_box(parent, Vector3(x, y + 1.5, z) + side * (s * 1.52),
				Vector3(1.02, 3.0, 0.26), Color(0.30, 0.285, 0.255), 0.2, true)
		_add_box(parent, Vector3(x, y + 2.55, z),
			Vector3(2.04, 0.9, 0.26), Color(0.30, 0.285, 0.255), 0.2, true)
		_place(parent, "door_loose", x + side.x, z + side.z,
			y, rot + PI * 0.5, 1.0, false).position += forward * 0.12

	## Rampa invisível que acompanha a escada de madeira. Sobe de +Z (baixo)
	## para -Z (alto), com o topo alinhado ao piso superior.
	func _add_ramp(parent: Node3D, base: Vector3, rise: float, run: float,
			width: float) -> void:
		var length := sqrt(run * run + rise * rise)
		var body := StaticBody3D.new()
		body.name = "StairRamp"
		body.position = base + Vector3(0.0, rise * 0.5 - 0.10, 0.0)
		body.rotation.x = atan2(rise, run)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, 0.24, length)
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)

	## Casa térrea de 8 x 8 m: quatro módulos de piso e oito de parede.
	func _build_house(parent: Node3D, entry: Dictionary) -> void:
		for cx in [-2.0, 2.0]:
			for cz in [-2.0, 2.0]:
				_place(parent, "floor_2", cx, cz, 0.05, 0.0, 1.0, false)
		_doorway(parent, -2.0, 4.0, 0.0)
		_wall(parent, 2.0, 4.0, 0.0, 0.0, "window_1")
		_wall(parent, -2.0, -4.0, 0.0, PI, "wall_2")
		_wall(parent, 2.0, -4.0, 0.0, PI, "window_2")
		for cz in [-2.0, 2.0]:
			_wall(parent, -4.0, cz, 0.0, PI * 0.5, "window_2")
			_wall(parent, 4.0, cz, 0.0, -PI * 0.5, "wall_2")

		# Telhado plano com uma laje de colisão única.
		for cx in [-2.0, 2.0]:
			for cz in [-2.0, 2.0]:
				_place(parent, "floor_1", cx, cz, 3.0, 0.0, 1.0, false)
		_add_box(parent, Vector3(0.0, 3.12, 0.0), Vector3(8.5, 0.22, 8.5),
			Color(0.24, 0.235, 0.225), 0.35, true)

		_house_furniture(parent, entry)

	func _house_furniture(parent: Node3D, entry: Dictionary) -> void:
		_place(parent, "carpet", 0.0, 0.0, 0.065, 0.0, 1.0, false)
		# Cabeceira do modelo fica no +X; girar PI encosta a cabeceira na
		# parede oeste. O colchão tem 0,49 m de altura (escala 0,81).
		_place(parent, "bed", -2.45, -2.55, 0.0, PI, 0.9, true)
		_place(parent, "pillow", -3.11, -2.55, 0.50, 0.0, 1.0, false)
		_place(parent, "shelf", 3.45, -1.2, 0.0, -PI * 0.5, 1.0, true)
		_place(parent, "cabinet", -3.5, 1.2, 0.0, PI * 0.5, 1.0, true)
		_place(parent, "table", 0.7, 1.4, 0.0, 0.35, 1.0, true)
		_place(parent, "chair", 0.4, 2.55, 0.0, PI, 1.0, true)
		_place(parent, "chair", 1.7, 0.7, 0.0, -PI * 0.5, 1.0, true)
		_place(parent, "ceiling_lamp", 0.0, 0.0, 2.95, 0.0, 1.0, false)
		_place(parent, "cigs", 0.92, 1.10, 0.96, 0.0, 1.0, false)
		_place(parent, "lighter", 0.42, 1.55, 0.96, 0.0, 1.0, false)
		# Sinais de vida: louça, comida e um quadro na parede do fundo.
		_place(parent, "plate", 0.55, 1.45, 0.965, 0.35, 1.0, false)
		_place(parent, "canned", 0.95, 1.22, 0.965, 0.5, 0.8, false)
		_place(parent, "photo_frame", 0.32, 1.62, 0.965, -0.4, 1.0, false)
		_place(parent, "painting", 0.0, -3.92, 1.75, 0.0, 1.0, false)
		_place(parent, "planter", 3.2, -3.25, 0.06, 0.0, 1.0, true)

		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 2.55, 0.0)
		light.light_color = Color(1.0, 0.78, 0.48)
		light.light_energy = 1.15
		light.omni_range = 8.0
		_interior_light(light)
		parent.add_child(light)

		_loot(parent, entry, "ammo", ChunkBuilder.CELL_ID, 4, Vector3(0.7, 1.49, 1.4))

	## Prédio de dois pavimentos (8 x 12 m) com escada e vão no piso superior.
	func _build_building(parent: Node3D, entry: Dictionary) -> void:
		for cx in [-2.0, 2.0]:
			for cz in [-4.0, 0.0, 4.0]:
				_place(parent, "floor_1", cx, cz, 0.05, 0.0, 1.0, false)

		_doorway(parent, -2.0, 6.0, 0.0)
		_wall(parent, 2.0, 6.0, 0.0, 0.0, "window_1")
		_wall(parent, -2.0, -6.0, 0.0, PI, "wall_2")
		_wall(parent, 2.0, -6.0, 0.0, PI, "window_2")
		for cz in [-4.0, 0.0, 4.0]:
			_wall(parent, -4.0, cz, 0.0, PI * 0.5,
				"window_2" if is_equal_approx(cz, 0.0) else "wall_2")
			_wall(parent, 4.0, cz, 0.0, -PI * 0.5, "wall_2")

		# Piso superior com vão para a escada (célula x=2, z=0).
		for cx in [-2.0, 2.0]:
			for cz in [-4.0, 0.0, 4.0]:
				if is_equal_approx(cx, 2.0) and is_equal_approx(cz, 0.0):
					continue
				_place(parent, "floor_2", cx, cz, UPPER, 0.0, 1.0, false)
				_add_box(parent, Vector3(cx, UPPER - 0.10, cz),
					Vector3(4.0, 0.20, 4.0), Color(0.27, 0.265, 0.25), 0.3, true)

		_place(parent, "stairs_wood", 2.0, 0.0, 0.0, 0.0, 1.0, false)
		_add_ramp(parent, Vector3(2.0, 0.0, 0.0), UPPER, 4.0, 2.0)

		for x in [-2.0, 2.0]:
			_wall(parent, x, 6.0, UPPER, 0.0, "window_1")
			_wall(parent, x, -6.0, UPPER, PI, "window_2")
		for cz in [-4.0, 0.0, 4.0]:
			_wall(parent, -4.0, cz, UPPER, PI * 0.5, "window_2")
			_wall(parent, 4.0, cz, UPPER, -PI * 0.5, "window_1")

		for cx in [-2.0, 2.0]:
			for cz in [-4.0, 0.0, 4.0]:
				_place(parent, "floor_1", cx, cz, UPPER + STOREY, 0.0, 1.0, false)
		_add_box(parent, Vector3(0.0, UPPER + STOREY + 0.12, 0.0),
			Vector3(8.5, 0.22, 12.5), Color(0.23, 0.225, 0.215), 0.4, true)

		_building_furniture(parent, entry)

	func _building_furniture(parent: Node3D, entry: Dictionary) -> void:
		_place(parent, "carpet", 0.0, 1.0, 0.065, 0.0, 1.0, false)
		_place(parent, "table", 0.0, 2.6, 0.0, 0.0, 1.0, true)
		_place(parent, "chair", 0.0, 3.7, 0.0, PI, 1.0, true)
		_place(parent, "sofa", -3.7, 0.4, 0.0, PI * 0.5, 1.0, true)
		_place(parent, "tv_table", 2.0, 4.6, 0.0, PI, 1.0, true)
		_place(parent, "shelf", -3.5, -3.0, 0.0, PI * 0.5, 1.0, true)
		_place(parent, "ceiling_lamp", 0.0, 2.0, 2.45, 0.0, 1.0, false)
		_place(parent, "notebook", -0.2, 2.45, 0.965, 0.25, 0.8, false)
		_place(parent, "plate", 0.35, 2.7, 0.965, 0.0, 1.0, false)
		_place(parent, "painting", 0.0, -5.92, 1.8, 0.0, 1.0, false)
		_place(parent, "planter", 3.2, -5.25, 0.06, 0.0, 1.0, true)

		var ground_light := OmniLight3D.new()
		ground_light.position = Vector3(0.0, 2.30, 2.0)
		ground_light.light_color = Color(1.0, 0.78, 0.48)
		ground_light.light_energy = 1.0
		ground_light.omni_range = 8.5
		_interior_light(ground_light)
		parent.add_child(ground_light)

		# Dormitório no pavimento superior.
		_place(parent, "bed", -2.4, -4.4, UPPER, PI, 0.9, true)
		_place(parent, "pillow", -3.06, -4.4, UPPER + 0.50, 0.0, 1.0, false)
		_place(parent, "open_book", -2.05, -4.55, UPPER + 0.505, 0.9, 1.0, false)
		_place(parent, "wardrobe", 3.3, -4.8, UPPER, -PI * 0.5, 1.0, true)
		_place(parent, "shelf", -3.6, -0.6, UPPER, PI * 0.5, 1.0, true)
		_place(parent, "cabinet", 3.5, -3.6, UPPER, -PI * 0.5, 1.0, true)
		_place(parent, "ceiling_lamp", 0.0, 0.0, UPPER + 2.55, 0.0, 1.0, false)

		var upper_light := OmniLight3D.new()
		upper_light.position = Vector3(0.0, UPPER + 2.35, -2.0)
		upper_light.light_color = Color(1.0, 0.76, 0.46)
		upper_light.light_energy = 1.0
		upper_light.omni_range = 8.5
		_interior_light(upper_light)
		parent.add_child(upper_light)

		_loot(parent, entry, "ammo", ChunkBuilder.CELL_ID, 4, Vector3(0.0, 1.49, 2.6))

	## Ruína: casca de paredes quebradas, entulho e uma fogueira baixa.
	func _build_ruin(parent: Node3D, entry: Dictionary) -> void:
		_place(parent, "floor_2", -2.0, -1.5, 0.05, 0.0, 1.0, false)
		_place(parent, "floor_2", 2.0, 1.5, 0.05, 0.12, 1.0, false)
		_wall(parent, -2.0, 2.0, 0.0, 0.06, "wall_2")
		_wall(parent, 2.0, -2.0, 0.0, PI * 0.5 + 0.08, "wall_half")
		_wall(parent, 2.0, 2.0, 0.0, PI * 0.5 - 0.12, "wall_2")
		_wall(parent, -3.0, -2.0, 0.0, 0.2, "window_2")
		_place(parent, "concrete_block", 2.0, 2.0, 0.0, 0.4, 1.0, true)
		_place(parent, "crate", 0.8, 0.2, 0.0, 0.4, 1.0, true)
		_place(parent, "barrel", -1.6, -0.9, 0.0, 0.2, 1.0, true)
		_place(parent, "concrete_block", 1.6, -1.2, 0.0, 0.9, 1.0, true)
		_place(parent, "concrete_block", -0.6, 1.8, 0.0, 1.5, 0.8, true)
		_place(parent, "pipe_short", 2.6, 0.6, 0.0, 0.4, 1.0, true)
		_place(parent, "plate", 0.8, 0.2, 0.825, 0.2, 1.0, false)
		_place(parent, "canned", 1.02, 0.06, 0.825, 0.7, 0.8, false)
		_place(parent, "open_book", 0.55, 0.36, 0.825, -0.4, 1.0, false)
		_place(parent, "planter", -2.7, 1.5, 0.06, 0.0, 1.0, true)

		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 1.1, 0.0)
		light.light_color = Color(1.0, 0.62, 0.30)
		light.light_energy = 0.8
		light.omni_range = 6.5
		light.omni_attenuation = 1.4
		_interior_light(light)
		parent.add_child(light)
		_glow_box(parent, Vector3(0.0, 0.18, 0.0), Vector3(0.30, 0.10, 0.30),
			Color(1.0, 0.55, 0.24), 0.9)
		_loot(parent, entry, "ammo", ChunkBuilder.CELL_ID, 3, Vector3(0.8, 1.36, 0.2))

	## Item de saque dentro de uma construção. A chave é determinística e a
	## coleta passa pelo mesmo inventário dos itens dos chunks.
	func _loot(parent: Node3D, entry: Dictionary, suffix: String,
			item_id: String, amount: int, local_pos: Vector3) -> void:
		var key := "structure:%d:%s" % [int(entry["index"]), suffix]
		if w.state.is_collected(key):
			return
		var pickup := ItemPickup.new()
		pickup.name = "Loot_%s" % suffix
		pickup.key = key
		pickup.item_id = item_id
		pickup.display_name = "MUNIÇÃO" if item_id == ChunkBuilder.CELL_ID else "SUCATA"
		pickup.amount = amount
		pickup.position = local_pos
		parent.add_child(pickup)
		w._pickups.append(pickup)

	func _build_lore() -> void:
		for entry in w._lore_sites:
			var site_pos: Vector3 = entry["position"]
			var marker := Node3D.new()
			marker.name = "Lore_%s" % str(entry["id"])
			marker.position = site_pos + Vector3(0.0, 0.9, 0.0)
			w.landmarks.add_child(marker)
			entry["node"] = marker
			var rot := fposmod(absf(site_pos.x * 7.0 + site_pos.z * 3.0), TAU)
			match str(entry["kind"]):
				"carta":
					_lore_carta(site_pos, rot)
				"pixacao":
					_lore_pixacao(site_pos, rot)
				"estatua":
					_lore_estatua(site_pos, rot)
				"maquete":
					_lore_maquete(site_pos, rot)
				"diario":
					_lore_diario(site_pos, rot)
			var light := OmniLight3D.new()
			light.position = site_pos + Vector3(0.0, 2.0, 0.0)
			light.light_color = Color(0.95, 0.66, 0.34)
			light.light_energy = 0.65
			light.omni_range = 5.5
			light.omni_attenuation = 1.4
			w.landmarks.add_child(light)

	func _lore_carta(pos: Vector3, rot: float) -> void:
		var crate := _grounded("crate", pos.x, pos.z, rot, 1.0, true)
		var top := float(crate.get_meta("grounded_y")) + AssetLibrary.collision_size("crate").y
		AssetLibrary.spawn(w.landmarks, "open_book",
			Vector3(pos.x, top + 0.02, pos.z), rot + 0.35, 1.0, false, "lore_props")
		_glow_box(w.landmarks, Vector3(pos.x + 0.34, top + 0.09, pos.z - 0.12),
			Vector3(0.07, 0.10, 0.07), Color(0.98, 0.76, 0.38), 0.55)
		_grounded("concrete_block", pos.x - 1.7, pos.z + 0.9, rot + 0.4, 0.7, true, false)

	func _lore_pixacao(pos: Vector3, rot: float) -> void:
		var wall := _grounded("wall", pos.x, pos.z, rot, 0.9, true, false)
		var base_y := float(wall.get_meta("grounded_y"))
		var forward := Vector3(sin(rot), 0.0, cos(rot))
		var side := Vector3(cos(rot), 0.0, -sin(rot))
		var colors := [Color(0.70, 0.32, 0.17), Color(0.70, 0.58, 0.20),
			Color(0.42, 0.58, 0.45)]
		for row in 4:
			var count := 3 + (row % 3)
			for c in count:
				var offset_x := (float(c) - float(count - 1) * 0.5) * 0.52
				var p := Vector3(pos.x, base_y + 1.35 + row * 0.44, pos.z) \
					+ forward * 0.16 + side * offset_x
				_glow_box(w.landmarks, p, Vector3(0.38, 0.13, 0.045),
					colors[row % colors.size()], 0.55, rot)

	func _lore_estatua(pos: Vector3, rot: float) -> void:
		var ground := _site_ground(pos.x, pos.z, Vector2(0.9, 0.9))
		_add_box(w.landmarks, Vector3(pos.x, ground + 0.50, pos.z),
			Vector3(1.5, 1.1, 1.5), Color(0.30, 0.30, 0.285), 0.25, true)
		var top := ground + 1.05
		var tint := Color(0.36, 0.355, 0.33)
		_add_box(w.landmarks, Vector3(pos.x, top + 0.06, pos.z),
			Vector3(1.7, 0.12, 1.7), tint, 0.35, false)
		_add_box(w.landmarks, Vector3(pos.x - 0.18, top + 0.72, pos.z),
			Vector3(0.22, 1.30, 0.24), tint, 0.4, false)
		_add_box(w.landmarks, Vector3(pos.x + 0.18, top + 0.72, pos.z),
			Vector3(0.22, 1.30, 0.24), tint, 0.4, false)
		_add_box(w.landmarks, Vector3(pos.x, top + 1.72, pos.z),
			Vector3(0.70, 0.85, 0.42), tint.lightened(0.05), 0.35, false)
		_add_box(w.landmarks, Vector3(pos.x, top + 2.30, pos.z),
			Vector3(0.36, 0.36, 0.36), tint.lightened(0.10), 0.3, false)
		var arm := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.16, 0.90, 0.16)
		arm.mesh = mesh
		arm.position = Vector3(pos.x + 0.44, top + 1.95, pos.z)
		arm.rotation.z = deg_to_rad(-28.0)
		var arm_mat: ShaderMaterial = w._concrete_mat.duplicate()
		arm_mat.set_shader_parameter("tint", tint)
		arm_mat.set_shader_parameter("moss", 0.4)
		arm.material_override = arm_mat
		w.landmarks.add_child(arm)
		AssetLibrary.spawn(w.landmarks, "plate",
			Vector3(pos.x, top + 0.13, pos.z), rot + 0.2, 1.0, false, "lore_props")

	func _lore_maquete(pos: Vector3, rot: float) -> void:
		var crate := _grounded("crate", pos.x, pos.z, rot, 1.0, true)
		var crate_top: float = float(crate.get_meta("grounded_y")) \
			+ AssetLibrary.collision_size("crate").y
		var deck := crate_top + 0.10
		_add_box(w.landmarks, Vector3(pos.x, crate_top + 0.05, pos.z),
			Vector3(2.2, 0.10, 1.4), Color(0.30, 0.295, 0.275), 0.15, false)
		_add_box(w.landmarks, Vector3(pos.x, deck + 0.06, pos.z),
			Vector3(1.5, 0.12, 1.5), Color(0.26, 0.26, 0.245), 0.2, false)
		var mbase := deck + 0.12
		_add_box(w.landmarks, Vector3(pos.x, mbase + 0.34, pos.z),
			Vector3(0.62, 0.68, 0.62), Color(0.34, 0.335, 0.31), 0.25, false)
		_add_box(w.landmarks, Vector3(pos.x, mbase + 0.95, pos.z),
			Vector3(0.26, 0.60, 0.26), Color(0.42, 0.41, 0.38), 0.2, false)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.34
		torus.outer_radius = 0.46
		torus.rings = 8
		torus.ring_segments = 6
		ring.mesh = torus
		ring.position = Vector3(pos.x, mbase + 1.10, pos.z)
		var ring_mat: ShaderMaterial = w._concrete_mat.duplicate()
		ring_mat.set_shader_parameter("tint", Color(0.42, 0.41, 0.38))
		ring_mat.set_shader_parameter("moss", 0.15)
		ring.material_override = ring_mat
		w.landmarks.add_child(ring)
		for i in 3:
			var angle := TAU * float(i) / 3.0 - PI * 0.5
			var p := Vector3(pos.x + cos(angle) * 0.33, mbase + 0.42, pos.z + sin(angle) * 0.33)
			_glow_box(w.landmarks, p, Vector3(0.16, 0.16, 0.16),
				Color(0.55, 0.90, 0.85) if i < 2 else Color(0.18, 0.22, 0.21),
				1.1 if i < 2 else 0.25)
		AssetLibrary.spawn(w.landmarks, "sign",
			Vector3(pos.x, deck + 0.11, pos.z - 0.86), rot, 0.75, false, "lore_props")

	func _lore_diario(pos: Vector3, rot: float) -> void:
		var crate := _grounded("crate", pos.x, pos.z, rot, 1.0, true)
		var top := float(crate.get_meta("grounded_y")) + AssetLibrary.collision_size("crate").y
		AssetLibrary.spawn(w.landmarks, "notebook",
			Vector3(pos.x, top + 0.02, pos.z), rot + 0.20, 1.0, false, "lore_props")
		AssetLibrary.spawn(w.landmarks, "photo_frame",
			Vector3(pos.x + 0.52, top + 0.02, pos.z + 0.16), rot - 0.30, 1.0, false, "lore_props")
		_grounded("barrel", pos.x - 1.25, pos.z - 0.40, rot + 0.6)
		_grounded("lamp", pos.x + 1.30, pos.z - 0.90, rot + 2.1, 1.0, false)

	func _glow_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color,
			boost: float = 0.9, rot_y: float = 0.0) -> MeshInstance3D:
		var box := BoxMesh.new()
		box.size = size
		var instance := MeshInstance3D.new()
		instance.mesh = box
		instance.position = pos
		instance.rotation.y = rot_y
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/item.gdshader")
		mat.set_shader_parameter("glow_color", color)
		mat.set_shader_parameter("glow_boost", boost)
		mat.set_shader_parameter("pulse_speed", 0.6)
		instance.material_override = mat
		parent.add_child(instance)
		return instance

	func _build_seekers() -> void:
		w._seekers.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = w.cfg.world_seed ^ 0xA11CE

		# Quatro criaturas de superfície. Cada uma guarda sua própria casa e
		# respeita a distância das outras para não nascerem empilhadas.
		var surface_points: Array[Vector2] = []
		for i in 4:
			var chosen := Vector2(1e12, 1e12)
			for attempt in 160:
				var angle := rng.randf() * TAU
				var radius := rng.randf_range(58.0, 170.0)
				var x := w.machine_pos.x + cos(angle) * radius
				var z := w.machine_pos.z + sin(angle) * radius
				var point := Vector2(x, z)
				if not w._clear_of_caves(point, 24.0):
					continue
				if not w.field.is_walkable(x, z):
					continue
				if w.field.slope_at(x, z) > 0.9:
					continue
				if w.field.height_at(x, z) < w.water_y() + 1.5:
					continue
				var too_close := false
				for other in surface_points:
					if point.distance_to(other) < 45.0:
						too_close = true
						break
				if too_close:
					continue
				chosen = point
				break
			if chosen.x > 90000.0:
				var fallback := w._find_ground_near(Vector2(w.machine_pos.x, w.machine_pos.z),
					62.0, 150.0, TAU * float(i) / 4.0 + 0.4)
				chosen = Vector2(fallback.x, fallback.z)
			surface_points.append(chosen)
			var ground := w.field.height_at(chosen.x, chosen.y)
			_spawn_seeker(Vector3(chosen.x, ground, chosen.y), -1, "Seeker_Surface_%d" % i)

		# Uma criatura por caverna, no meio do labirinto e longe do núcleo.
		for entry in w.caves:
			var index := int(entry["index"])
			var generator: CaveGenerator = entry["generator"]
			var cells := generator.cells_by_distance()
			var pos := generator.entrance_world()
			if not cells.is_empty():
				var cell: Dictionary = cells[mini(cells.size() - 1, cells.size() / 2)]
				pos = cell["position"] + Vector3(0.0, 0.12, 0.0)
			_spawn_seeker(pos, index, "Seeker_Cave_%d" % index)

	func _spawn_seeker(pos: Vector3, cave_idx: int, node_name: String) -> void:
		var seeker := Seeker.new()
		seeker.name = node_name
		seeker.world = w
		seeker.cave_index = cave_idx
		seeker.cave_dweller = cave_idx >= 0
		seeker.home = pos
		seeker.home_radius = 8.0 if cave_idx >= 0 else 13.0
		seeker.position = pos
		w.landmarks.add_child(seeker)
		w._seekers.append(seeker)

	func _build_machine() -> void:
		var base := w.machine_pos
		w._machine_node = Node3D.new()
		w._machine_node.name = "TheMachine"
		w.landmarks.add_child(w._machine_node)
		w._machine_node.position = base

		_add_box(w._machine_node, Vector3(0.0, 0.35, 0.0), Vector3(11.0, 1.4, 11.0), Color(0.30, 0.30, 0.285), 0.35, true)
		_add_box(w._machine_node, Vector3(0.0, 4.8, 0.0), Vector3(3.6, 8.0, 3.6), Color(0.34, 0.335, 0.31), 0.30, true)
		_add_box(w._machine_node, Vector3(0.0, 9.1, 0.0), Vector3(5.4, 0.9, 5.4), Color(0.26, 0.255, 0.24), 0.4, true)
		_add_box(w._machine_node, Vector3(0.0, 10.2, 0.0), Vector3(1.4, 1.4, 1.4), Color(0.42, 0.41, 0.38), 0.25, true)

		# Encaixes de núcleo ao redor da base, um por núcleo da expedição,
		# cada um sobre um pedestal que nasce no topo da laje (nada flutua).
		for i in w.state.total_cores:
			var angle := TAU * float(i) / float(w.state.total_cores) - PI * 0.5
			var support := _add_box(w._machine_node,
				Vector3(cos(angle) * 3.7, 1.55, sin(angle) * 3.7),
				Vector3(0.85, 1.0, 0.85), Color(0.24, 0.245, 0.23), 0.35, false)
			support.name = "SocketSupport_%d" % i
			support.set_meta("fixture", "socket_support")
			var socket := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.55
			sphere.height = 1.1
			sphere.radial_segments = 7
			sphere.rings = 4
			socket.mesh = sphere
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/item.gdshader")
			mat.set_shader_parameter("glow_color", Color(0.18, 0.22, 0.21))
			mat.set_shader_parameter("glow_boost", 0.5)
			socket.material_override = mat
			socket.position = Vector3(cos(angle) * 3.7, 2.15, sin(angle) * 3.7)
			w._machine_node.add_child(socket)
			w._socket_meshes.append(socket)

		var heart := MeshInstance3D.new()
		var heart_mesh := SphereMesh.new()
		heart_mesh.radius = 0.85
		heart_mesh.height = 1.7
		heart_mesh.radial_segments = 8
		heart_mesh.rings = 4
		heart.mesh = heart_mesh
		var heart_mat := ShaderMaterial.new()
		heart_mat.shader = load("res://shaders/item.gdshader")
		heart_mat.set_shader_parameter("glow_color", Color(0.75, 0.42, 0.20))
		heart_mat.set_shader_parameter("glow_boost", 0.9)
		heart_mat.set_shader_parameter("pulse_speed", 1.1)
		heart.material_override = heart_mat
		heart.position = Vector3(0.0, 11.4, 0.0)
		heart.name = "Heart"
		w._machine_node.add_child(heart)

		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 5.0, 0.0)
		light.light_color = Color(0.95, 0.62, 0.32)
		light.light_energy = 1.8
		light.omni_range = 16.0
		_interior_light(light)
		w._machine_node.add_child(light)

	func _build_cores() -> void:
		for entry in w._cores:
			var key: String = entry["key"]
			if w.state.is_collected(key):
				continue
			var pos: Vector3 = entry["position"]
			var pickup := ItemPickup.new()
			pickup.key = key
			pickup.item_id = "nucleo"
			pickup.display_name = "NÚCLEO"
			pickup.is_core = true
			pickup.position = pos
			w.landmarks.add_child(pickup)
			entry["node"] = pickup

	func _add_box(parent: Node3D, pos: Vector3, size: Vector3, tint: Color, moss: float, collide: bool) -> MeshInstance3D:
		var box := BoxMesh.new()
		box.size = size
		var instance := MeshInstance3D.new()
		instance.mesh = box
		instance.position = pos
		var mat: ShaderMaterial = w._concrete_mat.duplicate()
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("moss", moss)
		instance.material_override = mat
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(instance)
		if collide:
			var body := StaticBody3D.new()
			body.position = pos
			var shape := CollisionShape3D.new()
			var box_shape := BoxShape3D.new()
			box_shape.size = size
			shape.shape = box_shape
			body.add_child(shape)
			parent.add_child(body)
		return instance


# --- Callbacks de chunks ---------------------------------------------------

func _on_chunk_loaded(chunk: Node3D, data: Dictionary) -> void:
	for def in data["items"]:
		var pickup := ItemPickup.new()
		pickup.key = def["key"]
		pickup.item_id = def["id"]
		pickup.amount = def["amount"]
		pickup.display_name = "MUNIÇÃO" if str(def["id"]) == ChunkBuilder.CELL_ID else "SUCATA"
		pickup.position = def["position"] - chunk.position
		chunk.add_child(pickup)
		_pickups.append(pickup)


func _on_chunk_unloading(chunk: Node3D) -> void:
	var kept: Array[Node] = []
	for node in _pickups:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		# Itens pertencem ao chunk que está saindo: descarta a referência antes
		# de o nó ser removido da árvore (evita acessar global_position fora dela).
		if chunk.is_ancestor_of(node):
			continue
		kept.append(node)
	_pickups = kept
