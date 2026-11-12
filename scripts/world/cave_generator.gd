class_name CaveGenerator
extends RefCounted
## Caverna 2D por autômato celular de Moore, com flood fill para remover
## regiões pequenas e corredor garantido a partir da entrada.
## Gera também a malha (piso, paredes e teto) e os triângulos de colisão.

const SOLID := 1
const EMPTY := 0

var width: int = 46
var height: int = 38
var cell_size: float = 2.0
var floor_y: float = 0.0
var ceiling_height: float = 6.5
var solid := PackedByteArray()
var entrance_cell := Vector2i.ZERO
var origin_xz := Vector2.ZERO
var generation_attempts: int = 0


func generate(seed_value: int, w: int = 46, h: int = 38, cell: float = 2.0, cave_floor_y: float = 0.0) -> bool:
	width = w
	height = h
	cell_size = cell
	floor_y = cave_floor_y
	generation_attempts = 0

	for attempt in 6:
		generation_attempts += 1
		if _try_generate(seed_value + attempt * 1013):
			return true
	return false


func _try_generate(seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	# 1. Preenchimento aleatório com paredes.
	solid.resize(width * height)
	for y in height:
		for x in width:
			var border := x == 0 or y == 0 or x == width - 1 or y == height - 1
			solid[_index(x, y)] = SOLID if border or rng.randf() < 0.44 else EMPTY

	# 2. Autômato celular de Moore, 5 iterações.
	for iteration in 5:
		var next := solid.duplicate()
		for y in range(1, height - 1):
			for x in range(1, width - 1):
				var walls := _neighbor_wall_count(x, y)
				if walls > 4:
					next[_index(x, y)] = SOLID
				elif walls < 4:
					next[_index(x, y)] = EMPTY
		solid = next

	# 3. Flood fill: mantém só a maior região vazia.
	var largest := _largest_empty_region()
	if largest.size() < 120:
		return false
	var keep := {}
	for idx in largest:
		keep[idx] = true
	for i in solid.size():
		if solid[i] == EMPTY and not keep.has(i):
			solid[i] = SOLID

	# 4. Entrada no centro + corredor até a região principal.
	entrance_cell = Vector2i(width / 2, height / 2)
	_carve_square(entrance_cell, 2)
	var target := _nearest_region_cell(entrance_cell, largest)
	if target == Vector2i(-1, -1):
		return false
	_carve_corridor(entrance_cell, target)
	return true


func _index(x: int, y: int) -> int:
	return y * width + x


func _is_solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= width or y >= height:
		return true
	return solid[_index(x, y)] == SOLID


func _neighbor_wall_count(x: int, y: int) -> int:
	var count := 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			if _is_solid(x + dx, y + dy):
				count += 1
	return count


func _largest_empty_region() -> Array:
	var visited := PackedByteArray()
	visited.resize(width * height)
	var largest: Array = []
	for y in height:
		for x in width:
			var start := _index(x, y)
			if visited[start] == 1 or solid[start] == SOLID:
				continue
			var region: Array = []
			var queue: Array[int] = [start]
			visited[start] = 1
			while not queue.is_empty():
				var idx: int = queue.pop_back()
				region.append(idx)
				var cx := idx % width
				var cy := idx / width
				for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + dir.x
					var ny: int = cy + dir.y
					if nx < 0 or ny < 0 or nx >= width or ny >= height:
						continue
					var nidx := _index(nx, ny)
					if visited[nidx] == 0 and solid[nidx] == EMPTY:
						visited[nidx] = 1
						queue.append(nidx)
			if region.size() > largest.size():
				largest = region
	return largest


func _nearest_region_cell(from: Vector2i, region: Array) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist := 1e20
	var region_set := {}
	for idx in region:
		region_set[idx] = true
	for y in height:
		for x in width:
			if not region_set.has(_index(x, y)):
				continue
			var d := Vector2(x - from.x, y - from.y).length_squared()
			if d < best_dist:
				best_dist = d
				best = Vector2i(x, y)
	return best


func _carve_square(center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if x > 0 and y > 0 and x < width - 1 and y < height - 1:
				solid[_index(x, y)] = EMPTY


func _carve_corridor(from: Vector2i, to: Vector2i) -> void:
	var step_x := signi(to.x - from.x)
	var cur := from
	while cur.x != to.x:
		cur.x += step_x
		_carve_square(cur, 0)
	var step_y := signi(to.y - from.y)
	while cur.y != to.y:
		cur.y += step_y
		_carve_square(cur, 0)


func set_origin_from_entrance(entrance_world_xz: Vector2) -> void:
	origin_xz = entrance_world_xz - Vector2((entrance_cell.x + 0.5) * cell_size, (entrance_cell.y + 0.5) * cell_size)


func cell_center(x: int, y: int) -> Vector3:
	return Vector3(
		origin_xz.x + (x + 0.5) * cell_size,
		floor_y,
		origin_xz.y + (y + 0.5) * cell_size
	)


func entrance_world() -> Vector3:
	return cell_center(entrance_cell.x, entrance_cell.y)


## Células vazias ordenadas pela distância (em células) até a entrada.
func cells_by_distance() -> Array:
	var dist := PackedInt32Array()
	dist.resize(width * height)
	dist.fill(-1)
	var start := _index(entrance_cell.x, entrance_cell.y)
	dist[start] = 0
	var queue: Array[int] = [start]
	var out: Array = []
	while not queue.is_empty():
		var idx: int = queue.pop_front()
		var cx := idx % width
		var cy := idx / width
		if solid[idx] == EMPTY:
			out.append({"cell": Vector2i(cx, cy), "distance": dist[idx], "position": cell_center(cx, cy)})
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + dir.x
			var ny: int = cy + dir.y
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var nidx := _index(nx, ny)
			if dist[nidx] == -1 and solid[nidx] == EMPTY:
				dist[nidx] = dist[idx] + 1
				queue.append(nidx)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] > b["distance"])
	return out


func build_mesh() -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var faces := PackedVector3Array()
	var hole_radius := 5.0

	var floor_color := Color(0.20, 0.19, 0.165)
	var wall_color := Color(0.235, 0.225, 0.20)
	var ceil_color := Color(0.075, 0.075, 0.07)

	for y in height:
		for x in width:
			if _is_solid(x, y):
				continue
			var x0 := origin_xz.x + x * cell_size
			var x1 := x0 + cell_size
			var z0 := origin_xz.y + y * cell_size
			var z1 := z0 + cell_size
			var shade := 0.9 + 0.2 * float((x * 7 + y * 13) % 7) / 7.0
			var center := cell_center(x, y)

			# Piso
			_add_quad(verts, normals, colors, uvs, faces,
				Vector3(x0, floor_y, z0), Vector3(x0, floor_y, z1),
				Vector3(x1, floor_y, z1), Vector3(x1, floor_y, z0),
				Vector3.UP, floor_color * shade, true)

			# Teto (com buraco do poço de entrada)
			if Vector2(center.x, center.z).distance_to(Vector2(entrance_world().x, entrance_world().z)) > hole_radius:
				var cy := floor_y + ceiling_height
				_add_quad(verts, normals, colors, uvs, faces,
					Vector3(x0, cy, z0), Vector3(x1, cy, z0),
					Vector3(x1, cy, z1), Vector3(x0, cy, z1),
					Vector3.DOWN, ceil_color * shade, false)

			# Paredes onde há rocha vizinha
			if _is_solid(x - 1, y):
				_add_quad(verts, normals, colors, uvs, faces,
					Vector3(x0, floor_y, z0), Vector3(x0, floor_y, z1),
					Vector3(x0, floor_y + ceiling_height, z1), Vector3(x0, floor_y + ceiling_height, z0),
					Vector3.RIGHT, wall_color * shade, true)
			if _is_solid(x + 1, y):
				_add_quad(verts, normals, colors, uvs, faces,
					Vector3(x1, floor_y, z0), Vector3(x1, floor_y + ceiling_height, z0),
					Vector3(x1, floor_y + ceiling_height, z1), Vector3(x1, floor_y, z1),
					Vector3.LEFT, wall_color * shade, true)
			if _is_solid(x, y - 1):
				_add_quad(verts, normals, colors, uvs, faces,
					Vector3(x0, floor_y, z0), Vector3(x0, floor_y + ceiling_height, z0),
					Vector3(x1, floor_y + ceiling_height, z0), Vector3(x1, floor_y, z0),
					Vector3.BACK, wall_color * shade, true)
			if _is_solid(x, y + 1):
				_add_quad(verts, normals, colors, uvs, faces,
					Vector3(x0, floor_y, z1), Vector3(x1, floor_y, z1),
					Vector3(x1, floor_y + ceiling_height, z1), Vector3(x0, floor_y + ceiling_height, z1),
					Vector3.FORWARD, wall_color * shade, true)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return {"mesh": mesh, "faces": faces}


func _add_quad(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		uvs: PackedVector2Array, faces: PackedVector3Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, collide: bool) -> void:
	for p in [a, b, c, a, c, d]:
		verts.append(p)
		normals.append(n)
		colors.append(col)
		uvs.append(Vector2(p.x, p.z) * 0.5)
	if collide:
		faces.append(a)
		faces.append(b)
		faces.append(c)
		faces.append(a)
		faces.append(c)
		faces.append(d)
