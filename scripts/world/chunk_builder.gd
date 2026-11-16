class_name ChunkBuilder
extends RefCounted
## Recebe a coordenada de um chunk e devolve malha, colisão, itens,
## ruínas e tufos de vegetação daquele pedaço. Não sabe quantos chunks
## existem nem onde o jogador está, e sempre amostra em coordenada global.

const SCRAP_ID := "sucata"
const CELL_ID := "celula"

## Pools de props por tipo de aglomerado. Modelos vêm da PSX Mega Pack.
const PROP_SUPPLY := ["barrel", "barrel_b", "crate", "wood_crate", "cardboard"]
const PROP_RUIN := ["concrete_block", "pipe_short", "crate", "barrel"]
const PROP_GROWTH := ["planter", "cactus", "planter", "cactus", "concrete_block"]
const PROP_UTILITY := ["pipe", "pipe_short", "screen", "lamp", "concrete_block"]

var cfg: TerrainConfig
var field: NoiseField
var state: WorldState

# Centro da máquina (mundo). Props não nascem em cima dela nem do spawn.
var machine_center := Vector2(1e12, 1e12)

# Locais de lore e outras áreas protegidas: nada nasce em cima delas.
var lore_centers: Array[Vector2] = []

# Casas, prédios e ruínas planejados: `{center: Vector2, radius: float}`.
# Itens, ruínas procedurais, props, vegetação e grama nascem fora delas.
var protected_areas: Array[Dictionary] = []

# Buracos dos poços das cavernas (mundo): `{center: Vector2, radius: float}`.
var holes: Array[Dictionary] = []


func _init(config: TerrainConfig, noise_field: NoiseField, world_state: WorldState) -> void:
	cfg = config
	field = noise_field
	state = world_state


func build(cx: int, cz: int) -> Dictionary:
	var size := cfg.chunk_size
	var cells := cfg.chunk_cells
	var step := cfg.cell_size
	var origin := Vector2(cx * size, cz * size)
	var n := cells + 1

	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for j in n:
		for i in n:
			heights[j * n + i] = field.height_at(origin.x + i * step, origin.y + j * step)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var faces := PackedVector3Array()

	for j in cells:
		for i in cells:
			var wx := origin.x + (i + 0.5) * step
			var wz := origin.y + (j + 0.5) * step
			if _near_hole(wx, wz, 0.0):
				continue

			var x0 := origin.x + i * step
			var x1 := x0 + step
			var z0 := origin.y + j * step
			var z1 := z0 + step
			var p00 := Vector3(x0, heights[j * n + i], z0)
			var p10 := Vector3(x1, heights[j * n + i + 1], z0)
			var p11 := Vector3(x1, heights[(j + 1) * n + i + 1], z1)
			var p01 := Vector3(x0, heights[(j + 1) * n + i], z1)

			var band := field.band_for_norm(field.height_norm(wx, wz))
			var col := field.band_color(band, wx, wz)
			col.a = float(band) / 10.0

			_add_tri(verts, normals, colors, uvs, faces, p00, p01, p11, col, true)
			_add_tri(verts, normals, colors, uvs, faces, p00, p11, p10, col, true)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var items := _build_items(cx, cz, origin)
	var structures := _build_structures(cx, cz, origin)
	var props := _build_props(cx, cz, origin, items, structures)
	return {
		"mesh": mesh,
		"faces": faces,
		"items": items,
		"structures": structures,
		"props": props,
		"vegetation": _build_vegetation(cx, cz, origin, items, structures, props),
		"grass": _build_grass(cx, cz, origin),
		"origin": Vector3(origin.x, 0.0, origin.y),
	}


func _add_tri(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		uvs: PackedVector2Array, faces: PackedVector3Array,
		a: Vector3, b: Vector3, c: Vector3, col: Color, collide: bool) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	for p in [a, b, c]:
		verts.append(p)
		normals.append(n)
		colors.append(col)
		uvs.append(Vector2(p.x, p.z) * 0.15)
	if collide:
		faces.append(a)
		faces.append(b)
		faces.append(c)


func _build_items(cx: int, cz: int, origin: Vector2) -> Array:
	var result: Array = []
	var samples := 6
	var spacing := cfg.chunk_size / float(samples)
	for j in samples:
		for i in samples:
			if result.size() >= cfg.max_items_per_chunk:
				return result
			var idx := j * samples + i
			var hx := field.hash01(cx * 97 + i, cz * 89 + j, cfg.world_seed)
			var hz := field.hash01(cx * 53 + i + 11, cz * 71 + j + 7, cfg.world_seed + 3)
			var wx := origin.x + (i + 0.15 + 0.7 * hx) * spacing
			var wz := origin.y + (j + 0.15 + 0.7 * hz) * spacing
			if not field.is_walkable(wx, wz):
				continue
			if _near_protected(wx, wz, 5.0):
				continue
			var band := field.band_at(wx, wz)
			if band < NoiseField.BAND_SAND:
				continue
			if field.item_density(wx, wz) < cfg.item_threshold:
				continue
			if field.slope_at(wx, wz) > 0.95:
				continue
			var key := "%d:%d:%d:%d" % [cfg.world_seed, cx, cz, idx]
			if state.is_collected(key):
				continue
			var amount := 1
			var item_id := SCRAP_ID
			var roll := field.hash01(idx, cx * 37 + cz, cfg.world_seed + 11)
			if roll > 0.66:
				item_id = CELL_ID
				amount = 2 if roll > 0.90 else 1
			elif field.hash01(idx, cx * 31 + cz, cfg.world_seed) > 0.82:
				amount = 2
			result.append({
				"key": key,
				"id": item_id,
				"amount": amount,
				"position": Vector3(wx, field.height_at(wx, wz) + 0.55, wz),
			})
	return result


func _build_structures(cx: int, cz: int, origin: Vector2) -> Array:
	var result: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx, cfg.world_seed, cz))
	var count := rng.randi_range(0, 2)
	for i in count:
		var wx := origin.x + rng.randf_range(10.0, cfg.chunk_size - 10.0)
		var wz := origin.y + rng.randf_range(10.0, cfg.chunk_size - 10.0)
		if Vector2(wx, wz).length() < 24.0:
			continue
		if _near_hole(wx, wz, 18.4):
			continue
		if _near_lore(wx, wz, 14.0):
			continue
		if _near_protected(wx, wz, 8.0):
			continue
		if not field.is_walkable(wx, wz):
			continue
		var band := field.band_at(wx, wz)
		if band < NoiseField.BAND_SAND or band > NoiseField.BAND_ROCK:
			continue
		# Só em terreno quase plano: encostas faziam as lajes parecerem flutuar.
		if field.slope_at(wx, wz) > 0.55:
			continue

		var kind := rng.randi_range(0, 2)
		var size := Vector3.ONE
		match kind:
			0:
				# Monólito vertical.
				size = Vector3(rng.randf_range(2.4, 4.2), rng.randf_range(7.0, 19.0), rng.randf_range(2.4, 4.2))
			1:
				# Parede / painel.
				size = Vector3(rng.randf_range(8.0, 15.0), rng.randf_range(5.0, 10.0), rng.randf_range(1.3, 2.1))
			_:
				# Bloco baixo, quase uma fundação exposta.
				size = Vector3(rng.randf_range(3.8, 6.5), rng.randf_range(2.4, 4.4), rng.randf_range(3.8, 6.5))

		var ground := field.height_at(wx, wz)
		var embed := rng.randf_range(0.9, 1.5)
		var shade := rng.randf_range(0.42, 0.62)
		var rot := rng.randf_range(-0.5, 0.5)

		# Amostra a pegada rotacionada inteira. Assim a base fica sempre abaixo
		# do ponto mais alto do terreno e nenhum canto parece flutuar.
		var cos_r := cos(rot)
		var sin_r := sin(rot)
		var max_ground := ground
		var min_ground := ground
		for gz in 3:
			for gx in 3:
				var lx := (float(gx) - 1.0) * size.x * 0.5
				var lz := (float(gz) - 1.0) * size.z * 0.5
				var sx := wx + lx * cos_r + lz * sin_r
				var sz := wz - lx * sin_r + lz * cos_r
				var h := field.height_at(sx, sz)
				max_ground = maxf(max_ground, h)
				min_ground = minf(min_ground, h)

		result.append({
			"kind": kind,
			"position": Vector3(wx, max_ground - embed + size.y * 0.5, wz),
			"rotation": rot,
			"size": size,
			"tint": Color(shade, shade * 0.985, shade * 0.94),
			"moss": rng.randf_range(0.2, 0.8),
		})

		# Sapata mais larga e enterrada: fecha a base nas encostas e evita
		# a leitura de "bloco flutuando" vista de longe.
		var plinth_bottom := min_ground - 2.6
		var plinth_top := max_ground + 0.12
		var plinth_height := plinth_top - plinth_bottom
		var plinth := Vector3(size.x + 2.0, plinth_height, size.z + 2.0)
		result.append({
			"kind": 3,
			"position": Vector3(wx, (plinth_bottom + plinth_top) * 0.5, wz),
			"rotation": rot,
			"size": plinth,
			"tint": Color(shade * 0.82, shade * 0.80, shade * 0.76),
			"moss": rng.randf_range(0.3, 0.9),
		})
	return result


## Aglomerados determinísticos de props importados: suprimentos, ruínas,
## vegetação e utilidades. Cada chunk sorteia 0–2 núcleos; os objetos são
## espaçados e evitam itens, estruturas, a máquina e o poço da caverna.
func _build_props(cx: int, cz: int, origin: Vector2, items: Array, structures: Array) -> Array:
	var result: Array = []
	var placed: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx * 131 + 17, cfg.world_seed ^ 0x50524F50, cz * 197 + 41))

	var roll := rng.randf()
	var clusters := 0
	if roll >= 0.18:
		clusters = 1
	if roll >= 0.82:
		clusters = 2

	for cluster_index in clusters:
		var center := _find_prop_center(origin, rng, items, structures)
		if center.x > 1e11:
			continue
		var kind := rng.randi_range(0, 3)
		var count := rng.randi_range(3, 5)
		for i in count:
			var id := ""
			if kind == 1 and i == 0:
				id = "pillar" if rng.randf() < 0.65 else "wall"
			else:
				var pool: Array = PROP_SUPPLY
				match kind:
					1:
						pool = PROP_RUIN
					2:
						pool = PROP_GROWTH
					3:
						pool = PROP_UTILITY
				id = str(pool[rng.randi_range(0, pool.size() - 1)])

			var angle := rng.randf() * TAU
			var radius := rng.randf_range(1.4, 4.2)
			var wx := center.x + cos(angle) * radius
			var wz := center.y + sin(angle) * radius
			var ground := field.height_at(wx, wz)
			if not _prop_spot_clear(wx, wz, ground, items, structures, placed):
				continue

			var scale_mult := rng.randf_range(0.85, 1.15)
			if id == "pillar" or id == "wall":
				scale_mult = rng.randf_range(0.95, 1.08)
			var rot := rng.randf() * TAU
			var half := AssetLibrary.footprint(id, scale_mult)
			var cos_r := cos(rot)
			var sin_r := sin(rot)
			var min_ground := ground
			for gz in 3:
				for gx in 3:
					var lx := (float(gx) - 1.0) * half.x
					var lz := (float(gz) - 1.0) * half.y
					var sx := wx + lx * cos_r - lz * sin_r
					var sz := wz + lx * sin_r + lz * cos_r
					min_ground = minf(min_ground, field.height_at(sx, sz))
			# Base no ponto mais baixo da pegada: nenhum canto flutua, e a
			# inclinação parcial acompanha o declive sem exagerar.
			var embed := clampf(0.04 + field.slope_at(wx, wz) * 0.16, 0.04, 0.16)
			var tilt := Vector3.UP
			var normal := field.normal_at(wx, wz)
			if normal.distance_squared_to(Vector3.UP) > 0.000001:
				var max_tilt := 10.0
				if id == "pillar" or id == "wall" or id == "doorway":
					max_tilt = 15.0
				elif half.length() < 0.5:
					max_tilt = 7.0
				var tilt_deg := minf(rad_to_deg(Vector3.UP.angle_to(normal)), max_tilt)
				var axis := Vector3.UP.cross(normal)
				if axis.length_squared() > 0.000001:
					tilt = (Quaternion(axis.normalized(), deg_to_rad(tilt_deg)) * Vector3.UP).normalized()
			var base_y := min_ground - embed + AssetLibrary.base_offset(id, scale_mult)
			placed.append(Vector3(wx, base_y, wz))
			result.append({
				"asset": id,
				"position": Vector3(wx, base_y, wz),
				"rotation": rot,
				"scale": scale_mult,
				"normal": tilt,
				"ground_min": min_ground,
			})
	return result


func _find_prop_center(origin: Vector2, rng: RandomNumberGenerator, items: Array, structures: Array) -> Vector2:
	var margin := 10.0
	for attempt in 12:
		var x := origin.x + rng.randf_range(margin, cfg.chunk_size - margin)
		var z := origin.y + rng.randf_range(margin, cfg.chunk_size - margin)
		var ground := field.height_at(x, z)
		if _prop_spot_clear(x, z, ground, items, structures, []):
			return Vector2(x, z)
	return Vector2(1e12, 1e12)


func _prop_spot_clear(x: float, z: float, ground: float, items: Array,
		structures: Array, placed: Array) -> bool:
	if _near_hole(x, z, 4.5):
		return false
	if Vector2(x, z).distance_to(machine_center) < 15.0:
		return false
	if _near_lore(x, z, 8.0):
		return false
	if _near_protected(x, z, 7.0):
		return false
	if ground < field.water_y() + 0.9:
		return false
	if not field.is_walkable(x, z):
		return false
	if field.slope_at(x, z) > 0.95:
		return false
	var band := field.band_at(x, z)
	if band < NoiseField.BAND_SAND or band > NoiseField.BAND_ROCK:
		return false
	for item in items:
		var item_pos: Vector3 = item["position"]
		if Vector2(x - item_pos.x, z - item_pos.z).length() < 2.8:
			return false
	for structure in structures:
		var structure_pos: Vector3 = structure["position"]
		if Vector2(x - structure_pos.x, z - structure_pos.z).length() < 6.0:
			return false
	for other in placed:
		if Vector2(x - other.x, z - other.z).length() < 1.5:
			return false
	return true


func _near_lore(x: float, z: float, radius: float) -> bool:
	for center in lore_centers:
		if Vector2(x, z).distance_to(center) < radius:
			return true
	return false


func _near_protected(x: float, z: float, extra: float) -> bool:
	for area in protected_areas:
		var center: Vector2 = area["center"]
		if Vector2(x, z).distance_to(center) < float(area["radius"]) + extra:
			return true
	return false


## `extra` soma uma margem ao raio do poço; qualquer obstáculo nasce fora dele.
func _near_hole(x: float, z: float, extra: float) -> bool:
	for hole in holes:
		var center: Vector2 = hole["center"]
		if Vector2(x, z).distance_to(center) < float(hole["radius"]) + extra:
			return true
	return false


## Vegetação determinística por chunk: árvores vivas e mortas, arbustos,
## samambaias e pedras. A amostragem de pegada e o enterramento seguem a mesma
## regra dos props importados para nada flutuar em encostas.
func _build_vegetation(cx: int, cz: int, origin: Vector2, items: Array,
		structures: Array, props: Array) -> Array:
	var result: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx * 211 + 7, cfg.world_seed ^ 0x564547, cz * 173 + 13))
	var plan := [
		["tree_a", rng.randi_range(3, 5)],
		["tree_b", rng.randi_range(1, 3)],
		["bush", rng.randi_range(7, 11)],
		["fern", rng.randi_range(8, 12)],
		["rock_small", rng.randi_range(4, 7)],
		["rock_large", rng.randi_range(1, 3)],
		["stump", rng.randi_range(0, 2)],
		["log", rng.randi_range(0, 2)],
		["mushroom", rng.randi_range(1, 3)],
	]
	for entry in plan:
		var kind := str(entry[0])
		var count := int(entry[1])
		for i in count:
			var spot := _find_vegetation_spot(origin, rng, kind, items, structures, props)
			if spot.x > 1e11:
				continue
			var scale_mult := rng.randf_range(0.78, 1.22)
			if kind == "fern":
				scale_mult = rng.randf_range(0.70, 1.45)
			elif kind == "bush":
				scale_mult = rng.randf_range(0.82, 1.32)
			elif kind == "rock_large":
				scale_mult = rng.randf_range(0.80, 1.18)
			elif kind == "log":
				scale_mult = rng.randf_range(0.90, 1.40)
			elif kind == "stump" or kind == "mushroom":
				scale_mult = rng.randf_range(0.85, 1.30)
			var rot := rng.randf() * TAU
			var half := 0.5 * scale_mult
			match kind:
				"bush":
					half = 0.62 * scale_mult
				"fern":
					half = 0.34 * scale_mult
				"rock_small":
					half = 0.62 * scale_mult
				"rock_large":
					half = 0.98 * scale_mult
				"stump":
					half = 0.38 * scale_mult
				"log":
					half = 1.10 * scale_mult
				"mushroom":
					half = 0.28 * scale_mult
			var cos_r := cos(rot)
			var sin_r := sin(rot)
			var min_ground := spot.y
			for gz in 3:
				for gx in 3:
					var lx := (float(gx) - 1.0) * half
					var lz := (float(gz) - 1.0) * half
					var sx := spot.x + lx * cos_r - lz * sin_r
					var sz := spot.y + lx * sin_r + lz * cos_r
					min_ground = minf(min_ground, field.height_at(sx, sz))
			var embed := 0.16 + field.slope_at(spot.x, spot.y) * 0.16
			if kind == "fern":
				embed = 0.05
			elif kind == "bush":
				embed = 0.10
			elif kind == "rock_small" or kind == "rock_large":
				embed = 0.12 + field.slope_at(spot.x, spot.y) * 0.22
			elif kind == "stump":
				embed = 0.10
			elif kind == "log":
				embed = 0.06
			elif kind == "mushroom":
				embed = 0.02
			var max_tilt := 4.0
			if kind == "bush":
				max_tilt = 11.0
			elif kind == "fern":
				max_tilt = 14.0
			elif kind == "rock_small" or kind == "rock_large":
				max_tilt = 20.0
			elif kind == "stump":
				max_tilt = 8.0
			elif kind == "log":
				max_tilt = 16.0
			elif kind == "mushroom":
				max_tilt = 12.0
			var tilt := Vector3.UP
			var normal := field.normal_at(spot.x, spot.y)
			if normal.distance_squared_to(Vector3.UP) > 0.000001:
				var tilt_deg := minf(rad_to_deg(Vector3.UP.angle_to(normal)), max_tilt)
				var axis := Vector3.UP.cross(normal)
				if axis.length_squared() > 0.000001:
					tilt = (Quaternion(axis.normalized(), deg_to_rad(tilt_deg)) * Vector3.UP).normalized()
			result.append({
				"kind": kind,
				"position": Vector3(spot.x, min_ground - embed, spot.y),
				"rotation": rot,
				"scale": scale_mult,
				"normal": tilt,
				"ground_min": min_ground,
			})
	return result


func _find_vegetation_spot(origin: Vector2, rng: RandomNumberGenerator, kind: String,
		items: Array, structures: Array, props: Array) -> Vector2:
	var margin := 8.0
	for attempt in 24:
		var x := origin.x + rng.randf_range(margin, cfg.chunk_size - margin)
		var z := origin.y + rng.randf_range(margin, cfg.chunk_size - margin)
		var ground := field.height_at(x, z)
		var slope_limit := 0.85
		var band_min := NoiseField.BAND_FIELD
		var band_max := NoiseField.BAND_FIELD
		if kind == "tree_b":
			slope_limit = 1.05
			band_max = NoiseField.BAND_ROCK
		elif kind == "bush" or kind == "fern":
			slope_limit = 1.15
			band_min = NoiseField.BAND_SAND
			band_max = NoiseField.BAND_FIELD
		elif kind == "stump" or kind == "log" or kind == "mushroom":
			slope_limit = 1.15
			band_min = NoiseField.BAND_SAND
			band_max = NoiseField.BAND_FIELD
		elif kind == "rock_small" or kind == "rock_large":
			slope_limit = 1.75
			band_min = NoiseField.BAND_SAND
			band_max = NoiseField.BAND_ROCK
		if _veg_spot_clear(x, z, ground, kind, slope_limit, band_min, band_max,
				items, structures, props):
			return Vector2(x, z)
	return Vector2(1e12, 1e12)


func _veg_spot_clear(x: float, z: float, ground: float, kind: String, slope_limit: float,
		band_min: int, band_max: int, items: Array, structures: Array, props: Array) -> bool:
	if _near_hole(x, z, 5.0):
		return false
	if Vector2(x, z).distance_to(machine_center) < 18.0:
		return false
	if _near_lore(x, z, 9.0):
		return false
	if _near_protected(x, z, 8.0):
		return false
	if ground < field.water_y() + 0.9:
		return false
	if not field.is_walkable(x, z):
		return false
	if field.slope_at(x, z) > slope_limit:
		return false
	var band := field.band_at(x, z)
	if band < band_min or band > band_max:
		return false
	if kind == "tree_a" and band != NoiseField.BAND_FIELD and band != NoiseField.BAND_SAND:
		return false
	for item in items:
		var item_pos: Vector3 = item["position"]
		if Vector2(x - item_pos.x, z - item_pos.z).length() < 2.4:
			return false
	for structure in structures:
		var structure_pos: Vector3 = structure["position"]
		if Vector2(x - structure_pos.x, z - structure_pos.z).length() < 4.5:
			return false
	for prop in props:
		var prop_pos: Vector3 = prop["position"]
		if Vector2(x - prop_pos.x, z - prop_pos.z).length() < 1.7:
			return false
	return true


func _build_grass(cx: int, cz: int, origin: Vector2) -> Array:
	var result: Array = []
	var samples := 24
	var spacing := cfg.chunk_size / float(samples)
	for j in samples:
		for i in samples:
			var hx := field.hash01(cx * 131 + i, cz * 17 + j, cfg.world_seed + 9)
			if hx > 0.46:
				continue
			var wx := origin.x + (i + hx * 3.0) * spacing
			var wz := origin.y + (j + field.hash01(i, j, cx + cz) * 3.0) * spacing
			var band := field.band_at(wx, wz)
			if band != NoiseField.BAND_FIELD and band != NoiseField.BAND_SAND:
				continue
			if _near_protected(wx, wz, 10.0):
				continue
			if field.slope_at(wx, wz) > 1.1:
				continue
			result.append({
				"position": Vector3(wx, field.height_at(wx, wz), wz),
				"scale": 0.55 + field.hash01(i * 3, j * 5, cx) * 0.60,
				"rotation": field.hash01(j, i, cz) * TAU,
			})
	return result
