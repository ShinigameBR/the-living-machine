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
		var trunk_height := 4.5 if kind == "tree_b" else 3.4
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
	# Três lâminas cruzadas, triangulares, bem low-poly.
	for blade in 3:
		var angle := float(blade) * PI / 3.0
		var dir := Vector3(cos(angle), 0.0, sin(angle)) * 0.28
		var tip := Vector3(cos(angle + 0.4) * 0.12, 1.0, sin(angle + 0.4) * 0.12)
		var a := -dir
		var b := dir
		var tint := Color(0.11, 0.16, 0.09).lightened(0.05 * blade)
		for p in [a, b, tip]:
			verts.append(p)
			normals.append(Vector3.UP)
			colors.append(tint)
			uvs.append(Vector2(p.x, p.y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
