class_name ChunkManager
extends Node3D
## Mantém a grade (2*raio+1)² ao redor do jogador. Cada chunk é uma malha
## própria. Chunks que saem da grade são descartados. A posição é sempre a
## coordenada global; o floating origin é aplicado pelo nó pai do mundo.

signal chunk_loaded(chunk: Node3D, data: Dictionary)
signal chunk_unloading(chunk: Node3D)

var cfg: TerrainConfig
var builder: ChunkBuilder
var terrain_material: ShaderMaterial
var concrete_material: ShaderMaterial
var grass_material: ShaderMaterial
var vegetation_material: ShaderMaterial

var chunks: Dictionary = {}
var pending: Array[Vector2i] = []
var current_coord := Vector2i(2147483647, 2147483647)
var _grass_mesh: ArrayMesh
var _material_cache: Dictionary = {}
var _enabled := false


func setup(config: TerrainConfig, chunk_builder: ChunkBuilder,
		terrain_mat: ShaderMaterial, concrete_mat: ShaderMaterial, grass_mat: ShaderMaterial,
		vegetation_mat: ShaderMaterial = null) -> void:
	cfg = config
	builder = chunk_builder
	terrain_material = terrain_mat
	concrete_material = concrete_mat
	grass_material = grass_mat
	vegetation_material = vegetation_mat
	_grass_mesh = _build_grass_mesh()
	_enabled = true


func reset() -> void:
	for coord in chunks.keys():
		var node: Node3D = chunks[coord]
		chunk_unloading.emit(node)
		remove_child(node)
		node.queue_free()
	chunks.clear()
	pending.clear()
	current_coord = Vector2i(2147483647, 2147483647)


func update_grid(true_player_pos: Vector3) -> void:
	if not _enabled:
		return
	var coord := Vector2i(
		floori(true_player_pos.x / cfg.chunk_size),
		floori(true_player_pos.z / cfg.chunk_size)
	)
	if coord == current_coord and pending.is_empty() and _grid_complete(coord):
		return
	current_coord = coord
	_refresh_grid(coord)


func warmup(true_player_pos: Vector3) -> void:
	update_grid(true_player_pos)
	# No início, constrói tudo de uma vez para o jogador nunca nascer no vazio.
	var limit := (cfg.load_radius * 2 + 1) * (cfg.load_radius * 2 + 1)
	var guard := 0
	while not pending.is_empty() and guard < limit:
		var coord: Vector2i = pending.pop_front()
		_build_chunk(coord)
		guard += 1


func _grid_complete(coord: Vector2i) -> bool:
	var radius := cfg.load_radius
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if not chunks.has(coord + Vector2i(dx, dz)):
				return false
	return true


func _refresh_grid(center: Vector2i) -> void:
	var radius := cfg.load_radius
	var desired := {}
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			desired[center + Vector2i(dx, dz)] = true

	# Pedidos antigos (de uma posição anterior) não devem ser construídos:
	# descartá-los evita gastar frames com chunks que já saíram da grade.
	var fresh: Array[Vector2i] = []
	for coord in pending:
		if desired.has(coord) and not chunks.has(coord):
			fresh.append(coord)
	pending = fresh
	for coord in desired.keys():
		if not chunks.has(coord) and not pending.has(coord):
			pending.append(coord)

	for coord in chunks.keys():
		if not desired.has(coord):
			var node: Node3D = chunks[coord]
			chunk_unloading.emit(node)
			chunks.erase(coord)
			remove_child(node)
			node.queue_free()

	pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - center).length_squared() < Vector2(b - center).length_squared()
	)


func _process(_delta: float) -> void:
	if not _enabled or pending.is_empty():
		return
	# Um chunk por frame evita travadas perceptíveis.
	var coord: Vector2i = pending.pop_front()
	_build_chunk(coord)


func _build_chunk(coord: Vector2i) -> void:
	if chunks.has(coord):
		return
	var data := builder.build(coord.x, coord.y)
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [coord.x, coord.y]
	# A malha já é gerada em coordenadas globais; o nó fica na origem do mundo.
	node.position = Vector3.ZERO

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = data["mesh"]
	mesh_instance.material_override = terrain_material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(mesh_instance)

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(data["faces"])
	shape.shape = concave
	body.add_child(shape)
	node.add_child(body)

	for structure in data["structures"]:
		_add_structure(node, structure)

	for prop in data.get("props", []):
		_add_prop(node, prop)

	for plant in data.get("vegetation", []):
		_add_vegetation(node, plant)

	var grass: Array = data["grass"]
	if not grass.is_empty():
		_add_grass(node, grass)

	add_child(node)
	chunks[coord] = node
	chunk_loaded.emit(node, data)


func _add_structure(parent: Node3D, def: Dictionary) -> void:
	var size: Vector3 = def["size"]
	var mesh := BoxMesh.new()
	mesh.size = size

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _concrete_variant(def["tint"], def["moss"])
	instance.position = def["position"] - parent.position
	instance.rotation.y = def["rotation"]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)

	var body := StaticBody3D.new()
	body.position = instance.position
	body.rotation.y = def["rotation"]
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


func _add_prop(parent: Node3D, def: Dictionary) -> void:
	var node := AssetLibrary.spawn(parent, str(def["asset"]), def["position"],
		float(def["rotation"]), float(def["scale"]), true, "prefab_props",
		def.get("normal", Vector3.UP))
	node.add_to_group("grounded_props")
	node.set_meta("ground_min", float(def.get("ground_min", def["position"].y)))


func _add_vegetation(parent: Node3D, def: Dictionary) -> void:
	var kind := str(def["kind"])
	var scale_mult := float(def["scale"])
	var rot := float(def["rotation"])
	var basis := Basis(Vector3.UP, rot)
	var normal: Vector3 = def.get("normal", Vector3.UP)
	if normal.distance_squared_to(Vector3.UP) > 0.000001:
		var axis := Vector3.UP.cross(normal)
		if axis.length_squared() > 0.000001:
			basis = Basis(axis.normalized(), Vector3.UP.angle_to(normal)) * basis
	var instance := MeshInstance3D.new()
	instance.name = "Veg_%s" % kind
	instance.mesh = VegetationLibrary.mesh(kind)
	instance.material_override = vegetation_material
	instance.transform = Transform3D(basis.scaled(Vector3.ONE * scale_mult), def["position"])
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	instance.add_to_group("vegetation")
	instance.add_to_group("grounded_vegetation")
	instance.set_meta("kind", kind)
	instance.set_meta("ground_min", float(def.get("ground_min", def["position"].y)))
	instance.set_meta("visual_base_y", float(def["position"].y))

	var radius := VegetationLibrary.collision_radius(kind)
	if radius <= 0.0:
		return
	var body := StaticBody3D.new()
	body.name = "VegBody_%s" % kind
	var shape := CollisionShape3D.new()
	if kind == "rock_large":
		var sphere := SphereShape3D.new()
		sphere.radius = radius * scale_mult
		shape.shape = sphere
		body.position = def["position"] + Vector3(0.0, radius * scale_mult * 0.62, 0.0)
	else:
		var cylinder := CylinderShape3D.new()
		var trunk_height := 4.0
		if kind == "tree_b":
			trunk_height = 5.0
		elif kind == "stump":
			trunk_height = 0.9
		cylinder.radius = radius * scale_mult
		cylinder.height = trunk_height * scale_mult
		shape.shape = cylinder
		body.position = def["position"] + Vector3(0.0, cylinder.height * 0.5, 0.0)
	body.add_child(shape)
	parent.add_child(body)



func _add_grass(parent: Node3D, tufts: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _grass_mesh
	multimesh.instance_count = tufts.size()
	for i in tufts.size():
		var tuft: Dictionary = tufts[i]
		var basis := Basis(Vector3.UP, tuft["rotation"]).scaled(Vector3.ONE * tuft["scale"])
		var local: Vector3 = tuft["position"] - parent.position
		multimesh.set_instance_transform(i, Transform3D(basis, local))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = grass_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _concrete_variant(tint: Color, moss: float) -> ShaderMaterial:
	var key := "%.3f_%.2f" % [tint.r, moss]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat: ShaderMaterial = concrete_material.duplicate()
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("moss", moss)
	_material_cache[key] = mat
	return mat


func _build_grass_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	# Tufo de lâminas finas e curvas, em vez de três triângulos gigantes.
	# Cada lâmina tem três segmentos com largura decrescente; a cor escurece
	# na base e clareia na ponta. Duas flores pequenas variam a silhueta.
	var blade_count := 8
	for blade in blade_count:
		var r_angle := _grass_hash(blade, 11, 3)
		var r_radius := _grass_hash(blade, 23, 5)
		var r_height := _grass_hash(blade, 37, 7)
		var r_width := _grass_hash(blade, 41, 11)
		var r_lean := _grass_hash(blade, 53, 13)
		var r_hue := _grass_hash(blade, 67, 17)
		var angle := TAU * float(blade) / float(blade_count) + r_angle * 0.55
		var root := Vector3(cos(angle), 0.0, sin(angle)) * (0.02 + r_radius * 0.13)
		var height := 0.42 + r_height * 0.55
		var width := 0.038 + r_width * 0.028
		var lean := 0.10 + r_lean * 0.42
		var curl := (r_angle - 0.5) * 0.85
		var base_col := Color(0.075, 0.120, 0.055).lerp(
			Color(0.105, 0.165, 0.075), r_hue)
		var tip_col := Color(0.180, 0.280, 0.105).lerp(
			Color(0.290, 0.310, 0.150), r_hue * 0.8)
		var segments := 3
		for seg in segments:
			var t0 := float(seg) / float(segments)
			var t1 := float(seg + 1) / float(segments)
			var a0 := angle + curl * t0 * t0
			var a1 := angle + curl * t1 * t1
			var side0 := Vector3(-sin(a0), 0.0, cos(a0))
			var side1 := Vector3(-sin(a1), 0.0, cos(a1))
			var p0 := root + Vector3(cos(a0), 0.0, sin(a0)) * (lean * t0 * t0) \
				+ Vector3.UP * (height * t0)
			var p1 := root + Vector3(cos(a1), 0.0, sin(a1)) * (lean * t1 * t1) \
				+ Vector3.UP * (height * t1)
			var w0 := width * (1.0 - t0 * 0.92)
			var w1 := width * (1.0 - t1 * 0.92)
			var c0 := base_col.lerp(tip_col, t0)
			var c1 := base_col.lerp(tip_col, t1)
			_add_grass_quad(verts, normals, colors, uvs,
				p0 - side0 * w0, p0 + side0 * w0,
				p1 + side1 * w1, p1 - side1 * w1, c0, c0, c1, c1)

	# Flores: caule fino e uma coroa de quatro triângulos.
	for flower in 2:
		var fr := _grass_hash(flower, 97, 19)
		if fr > 0.35:
			continue
		var fa := TAU * fr + float(flower) * 2.1
		var fdir := Vector3(cos(fa), 0.0, sin(fa))
		var fbase := fdir * 0.05
		var ftip := fbase + fdir * (0.08 + fr * 0.10) + Vector3.UP * (0.30 + fr * 0.26)
		var fside := Vector3(-sin(fa), 0.0, cos(fa)) * 0.008
		var stem0 := Color(0.100, 0.160, 0.070)
		var stem1 := Color(0.180, 0.250, 0.100)
		_add_grass_quad(verts, normals, colors, uvs,
			fbase - fside, fbase + fside, ftip + fside, ftip - fside,
			stem0, stem0, stem1, stem1)

		var head := ftip + Vector3(0.0, 0.02, 0.0)
		var s := 0.045 + fr * 0.020
		var petal := Color(0.64, 0.62, 0.30).lerp(Color(0.72, 0.52, 0.28), fr)
		var e0 := head + Vector3(cos(fa), 0.0, sin(fa)) * s
		var e1 := head + Vector3(-sin(fa), 0.0, cos(fa)) * s
		var e2 := head - Vector3(cos(fa), 0.0, sin(fa)) * s
		var e3 := head - Vector3(-sin(fa), 0.0, cos(fa)) * s
		var top := head + Vector3.UP * (s * 1.1)
		for edge in [[e0, e1], [e1, e2], [e2, e3], [e3, e0]]:
			var pa: Vector3 = edge[0]
			var pb: Vector3 = edge[1]
			for point in [pa, pb, top]:
				verts.append(point)
				normals.append(Vector3.UP)
				colors.append(petal)
				uvs.append(Vector2(point.x, point.y))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_grass_quad(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, uv: PackedVector2Array,
		a: Vector3, b: Vector3, cc: Vector3, d: Vector3,
		ca: Color, cb: Color, ccol: Color, cd: Color) -> void:
	for pair in [[a, ca], [b, cb], [cc, ccol]]:
		var point: Vector3 = pair[0]
		var col: Color = pair[1]
		v.append(point)
		n.append(Vector3.UP)
		c.append(col)
		uv.append(Vector2(point.x, point.y))
	for pair in [[a, ca], [cc, ccol], [d, cd]]:
		var point: Vector3 = pair[0]
		var col: Color = pair[1]
		v.append(point)
		n.append(Vector3.UP)
		c.append(col)
		uv.append(Vector2(point.x, point.y))


func _grass_hash(a: int, b: int, c: int) -> float:
	var h := int(a) * 374761393 + int(b) * 668265263 + int(c) * 2147483647
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0x1000000)
