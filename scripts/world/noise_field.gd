class_name NoiseField
extends RefCounted
## Camada de ruído: recebe coordenada global e devolve altura / faixa / cor.
## Não conhece chunks, malhas nem jogador.

const BAND_WATER := 0
const BAND_SAND := 1
const BAND_FIELD := 2
const BAND_ROCK := 3
const BAND_METAL := 4

const BAND_NAMES := ["ÁGUA", "AREIA", "CAMPO", "ROCHA", "ESTRUTURA"]

var cfg: TerrainConfig
var terrain_noise: FastNoiseLite
var item_noise: FastNoiseLite

# Áreas aplainadas ao redor das entradas das cavernas (coordenadas de mundo).
# Cada item tem `center: Vector2`, `radius: float` e `height_norm: float`.
var flatten_areas: Array[Dictionary] = []


func _init(config: TerrainConfig) -> void:
	cfg = config

	terrain_noise = FastNoiseLite.new()
	terrain_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	terrain_noise.seed = cfg.world_seed
	terrain_noise.frequency = cfg.noise_scale
	terrain_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	terrain_noise.fractal_octaves = cfg.octaves
	terrain_noise.fractal_gain = cfg.persistence
	terrain_noise.fractal_lacunarity = cfg.lacunarity

	# Ruído independente do terreno: mapa de densidade dos itens.
	item_noise = FastNoiseLite.new()
	item_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	item_noise.seed = cfg.world_seed + 7919
	item_noise.frequency = cfg.item_noise_scale
	item_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	item_noise.fractal_octaves = 2
	item_noise.fractal_gain = 0.5


func reseed(new_seed: int) -> void:
	cfg.world_seed = new_seed
	terrain_noise.seed = new_seed
	item_noise.seed = new_seed + 7919


func _curve_sample(t: float) -> float:
	if cfg.height_curve == null:
		return t
	return cfg.height_curve.sample(clampf(t, 0.0, 1.0))


## Altura normalizada (0..1) sem achatamento local.
func raw_height_norm(x: float, z: float) -> float:
	var n := terrain_noise.get_noise_2d(x, z)
	var t := clampf(n * 0.5 + 0.5, 0.0, 1.0)
	return _curve_sample(t)


## Fase de terraços: cria patamares de concreto nas elevações altas.
func _terrace(h: float) -> float:
	if cfg.terrace_strength <= 0.0 or h <= cfg.band_field:
		return h
	var step: float = maxf(cfg.terrace_step, 0.001)
	var units: float = h / step
	var floor_units: float = floorf(units)
	var f: float = units - floor_units
	var eased: float = smoothstep(0.25, 0.85, f)
	var stepped: float = (floor_units + eased) * step
	return lerpf(h, stepped, cfg.terrace_strength)


## Altura normalizada final, já com o achatamento das clareiras das cavernas.
func height_norm(x: float, z: float) -> float:
	var h := _terrace(raw_height_norm(x, z))
	for area in flatten_areas:
		var radius: float = area["radius"]
		if radius <= 0.0:
			continue
		var center: Vector2 = area["center"]
		var d := Vector2(x, z).distance_to(center)
		if d < radius + 16.0:
			var w: float = 1.0 - smoothstep(radius, radius + 16.0, d)
			h = lerpf(h, float(area["height_norm"]), w)
	return clampf(h, 0.0, 1.0)


func height_at(x: float, z: float) -> float:
	return height_norm(x, z) * cfg.max_height


func water_y() -> float:
	return cfg.water_level * cfg.max_height


func band_for_norm(h: float) -> int:
	if h < cfg.water_level:
		return BAND_WATER
	if h < cfg.band_sand:
		return BAND_SAND
	if h < cfg.band_field:
		return BAND_FIELD
	if h < cfg.band_rock:
		return BAND_ROCK
	return BAND_METAL


func band_at(x: float, z: float) -> int:
	return band_for_norm(height_norm(x, z))


func is_walkable_norm(h: float) -> bool:
	return h >= cfg.water_level + 0.008


func is_walkable(x: float, z: float) -> bool:
	return is_walkable_norm(height_norm(x, z))


func slope_at(x: float, z: float) -> float:
	var d := 1.5
	var hx := height_at(x + d, z) - height_at(x - d, z)
	var hz := height_at(x, z + d) - height_at(x, z - d)
	return maxf(absf(hx), absf(hz)) / (2.0 * d)


## Normal da superfície por diferenças centrais. Usada para apoiar props e
## ruínas no declive em vez de deixá-los flutuando na horizontal.
func normal_at(x: float, z: float, d: float = 0.75) -> Vector3:
	var hx := (height_at(x + d, z) - height_at(x - d, z)) / (2.0 * d)
	var hz := (height_at(x, z + d) - height_at(x, z - d)) / (2.0 * d)
	return Vector3(-hx, 1.0, -hz).normalized()


func item_density(x: float, z: float) -> float:
	return item_noise.get_noise_2d(x, z) * 0.5 + 0.5


func hash01(x: int, y: int, s: int = 0) -> float:
	var h := int(x) * 374761393 + int(y) * 668265263 + int(s) * 2147483647
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0x1000000)


func band_color(band: int, x: float, z: float) -> Color:
	var variation := hash01(int(floor(x)), int(floor(z)), band) * 0.12 - 0.06
	match band:
		BAND_WATER:
			return Color(0.035, 0.065, 0.062) * (1.0 + variation)
		BAND_SAND:
			return Color(0.315, 0.285, 0.225) * (1.0 + variation)
		BAND_FIELD:
			return Color(0.135, 0.185, 0.120) * (1.0 + variation)
		BAND_ROCK:
			return Color(0.255, 0.255, 0.240) * (1.0 + variation)
		_:
			return Color(0.345, 0.350, 0.335) * (1.0 + variation)
