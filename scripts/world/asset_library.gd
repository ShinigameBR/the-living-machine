class_name AssetLibrary
extends RefCounted
## Central de assets importados: props da megaestrutura, modelos de item e o
## inimigo. Mantém o filtro de textura em NEAREST para preservar o look PSX e
## aplica escalas de leitura (os modelos originais usam escala de estúdio).

const GLB := {
	"pillar": preload("res://assets/megapack/pillar_1.glb"),
	"wall": preload("res://assets/megapack/wall_1_plain.glb"),
	"beam": preload("res://assets/megapack/beam_1.glb"),
	"catwalk": preload("res://assets/megapack/catwalk_1.glb"),
	"doorway": preload("res://assets/megapack/doorway_1.glb"),
	"barrel": preload("res://assets/megapack/metal_barrel_mp_1.glb"),
	"barrel_b": preload("res://assets/megapack/metal_barrel_mp_2.glb"),
	"crate": preload("res://assets/megapack/supply_crate_1.glb"),
	"wood_crate": preload("res://assets/megapack/wooden_crate_1.glb"),
	"cardboard": preload("res://assets/megapack/cardboard_box_1.glb"),
	"pipe": preload("res://assets/megapack/pipe_1.glb"),
	"pipe_corner": preload("res://assets/megapack/pipe_1_corner.glb"),
	"pipe_short": preload("res://assets/megapack/pipe_1_short.glb"),
	"concrete_block": preload("res://assets/megapack/concrete_block_1.glb"),
	"planter": preload("res://assets/megapack/planter_pot_mp_1_full.glb"),
	"cactus": preload("res://assets/megapack/potted_cactus_mp_1.glb"),
	"screen": preload("res://assets/megapack/monitoring_screen_mp_1.glb"),
	"lamp": preload("res://assets/megapack/lamp_1_on.glb"),
	"flashlight": preload("res://assets/megapack/flashlight_1.glb"),
	"battery": preload("res://assets/megapack/battery_mp_1.glb"),
	"cassette": preload("res://assets/megapack/cassette_tape_mp_1.glb"),
	"pills": preload("res://assets/megapack/pills_bottle_1.glb"),
	"canned": preload("res://assets/megapack/canned_food_mp_1.glb"),
	"open_book": preload("res://assets/megapack/open_book_mp_1.glb"),
	"notebook": preload("res://assets/megapack/notebook_1.glb"),
	"painting": preload("res://assets/megapack/painting_1.glb"),
	"photo_frame": preload("res://assets/megapack/photo_frame_mp_1.glb"),
	"plate": preload("res://assets/megapack/plate_mp_1.glb"),
	"sign": preload("res://assets/megapack/elevator_sign_1.glb"),
	"seeker": preload("res://assets/seeker/The_Rumbling_Seeker.glb"),
}

const OBJ := {
	"circuit": preload("res://assets/psxprops/circuit_case.obj"),
	"multitool": preload("res://assets/psxprops/mtool_closed.obj"),
	"medkit": preload("res://assets/psxprops/medkit.obj"),
}

const OBJ_TEXTURE := {
	"circuit": preload("res://assets/psxprops/electrical_parts_box_psx.png"),
	"multitool": preload("res://assets/psxprops/knife_multitool.png"),
	"medkit": preload("res://assets/psxprops/medkit.png"),
}

const SCALE := {
	"pillar": 3.0,
	"wall": 1.8,
	"beam": 2.5,
	"catwalk": 2.0,
	"doorway": 1.8,
	"barrel": 1.45,
	"barrel_b": 1.45,
	"crate": 2.2,
	"wood_crate": 1.9,
	"cardboard": 1.9,
	"pipe": 1.1,
	"pipe_corner": 2.0,
	"pipe_short": 1.8,
	"concrete_block": 2.7,
	"planter": 4.0,
	"cactus": 4.0,
	"screen": 2.2,
	"lamp": 2.0,
	"flashlight": 1.35,
	"battery": 5.0,
	"cassette": 3.4,
	"pills": 2.6,
	"canned": 2.2,
	"open_book": 1.6,
	"notebook": 3.0,
	"painting": 1.2,
	"photo_frame": 1.6,
	"plate": 1.0,
	"sign": 1.0,
	"circuit": 1.5,
	"multitool": 2.4,
	"medkit": 2.6,
	"seeker": 1.15,
}

const PICKUP_VARIANTS := ["circuit", "multitool", "medkit", "flashlight", "battery", "cassette", "pills", "canned"]

## Caixas de colisão aproximadas, já na escala final de `SCALE`. Props que não
## aparecem aqui são decorativos (vigas, passarelas, lâmpadas, arcos).
const COLLISION := {
	"pillar": Vector3(1.56, 9.0, 1.56),
	"wall": Vector3(7.31, 5.4, 0.22),
	"barrel": Vector3(1.09, 1.57, 1.09),
	"barrel_b": Vector3(1.09, 1.57, 1.09),
	"crate": Vector3(1.47, 0.81, 0.95),
	"wood_crate": Vector3(1.37, 0.68, 0.95),
	"cardboard": Vector3(1.39, 0.70, 1.37),
	"pipe": Vector3(0.29, 3.30, 0.29),
	"pipe_corner": Vector3(0.86, 0.86, 0.52),
	"pipe_short": Vector3(0.47, 2.16, 0.47),
	"planter": Vector3(0.92, 0.83, 0.92),
}

## Meia-extensão da base de cada modelo no plano XZ, já na escala final.
## Serve para amostrar a pegada inteira no terreno e enterrar a base em
## encostas, em vez de apoiar tudo num único ponto central.
const FOOTPRINT := {
	"pillar": Vector2(0.78, 0.78),
	"wall": Vector2(3.65, 0.11),
	"beam": Vector2(5.00, 0.33),
	"catwalk": Vector2(4.00, 2.15),
	"doorway": Vector2(3.68, 0.18),
	"barrel": Vector2(0.54, 0.54),
	"barrel_b": Vector2(0.54, 0.54),
	"crate": Vector2(0.73, 0.47),
	"wood_crate": Vector2(0.68, 0.48),
	"cardboard": Vector2(0.69, 0.68),
	"pipe": Vector2(0.14, 0.14),
	"pipe_corner": Vector2(0.43, 0.26),
	"pipe_short": Vector2(0.23, 0.23),
	"concrete_block": Vector2(0.58, 0.29),
	"planter": Vector2(0.46, 0.46),
	"cactus": Vector2(0.35, 0.35),
	"screen": Vector2(0.58, 0.55),
	"lamp": Vector2(0.76, 0.14),
	"flashlight": Vector2(0.26, 0.11),
	"battery": Vector2(0.24, 0.08),
	"cassette": Vector2(0.25, 0.17),
	"pills": Vector2(0.10, 0.10),
	"canned": Vector2(0.12, 0.12),
}

## Modelos cuja origem não fica na base precisam subir esse tanto para que o
## ponto mais baixo do visual encoste no terreno.
const BASE_OFFSET := {
	"beam": 0.58,
	"catwalk": 0.10,
	"screen": 0.55,
	"lamp": 0.18,
}

static var _obj_materials: Dictionary = {}


static func make(id: String, scale_mult: float = 1.0) -> Node3D:
	var node: Node3D
	if GLB.has(id):
		node = GLB[id].instantiate()
	elif OBJ.has(id):
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = OBJ[id]
		mesh_instance.material_override = _obj_material(id)
		node = mesh_instance
	else:
		push_warning("Asset desconhecido: %s" % id)
		node = Node3D.new()
	_tune(node)
	var factor := float(SCALE.get(id, 1.0)) * scale_mult
	node.scale = Vector3.ONE * factor
	return node


## Modelo de sucata usado no chão. O índice vem da chave determinística do
## item, então o mesmo item sempre tem a mesma aparência.
static func make_pickup_visual(variant: int) -> Node3D:
	var id: String = PICKUP_VARIANTS[posmod(variant, PICKUP_VARIANTS.size())]
	var node := make(id)
	set_shadows(node, false)
	return node


## Instancia um prop, posiciona sobre o terreno e cria a caixa de colisão
## quando o modelo é sólido. Prop e corpo ficam no mesmo pai (chunk ou
## landmark), sempre em coordenadas globais do mundo. `normal` inclina apenas
## o visual para acompanhar o declive; a colisão permanece em pé.
static func spawn(parent: Node3D, id: String, pos: Vector3, rot_y: float,
		scale_mult: float = 1.0, collide: bool = true, group: String = "prefab_props",
		normal: Vector3 = Vector3.UP) -> Node3D:
	var node := make(id, scale_mult)
	node.name = "Prop_%s" % id
	node.position = pos
	node.rotation.y = rot_y
	if normal.distance_squared_to(Vector3.UP) > 0.000001:
		var tilt_axis := Vector3.UP.cross(normal)
		if tilt_axis.length_squared() > 0.000001:
			var scale := node.scale
			node.basis = Basis(tilt_axis.normalized(), Vector3.UP.angle_to(normal)) \
				* Basis(Vector3.UP, rot_y)
			node.scale = scale
	node.set_meta("grounded_y", pos.y)
	node.set_meta("visual_base_y", pos.y - base_offset(id, scale_mult))
	parent.add_child(node)
	if group != "":
		node.add_to_group(group)

	if collide:
		var size := collision_size(id, scale_mult)
		if size != Vector3.ZERO:
			var body := StaticBody3D.new()
			body.name = "PropBody_%s" % id
			body.position = pos + Vector3(0.0, size.y * 0.5, 0.0)
			body.rotation.y = rot_y
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = size
			shape.shape = box
			body.add_child(shape)
			parent.add_child(body)
	return node


static func collision_size(id: String, scale_mult: float = 1.0) -> Vector3:
	var size: Vector3 = COLLISION.get(id, Vector3.ZERO)
	return size * scale_mult


## Meia-extensão XZ da base do modelo, usada para amostrar o terreno sob todo
## o prop. Modelos pequenos sem entrada usam uma pegada conservadora.
static func footprint(id: String, scale_mult: float = 1.0) -> Vector2:
	var half: Vector2 = FOOTPRINT.get(id, Vector2(0.35, 0.35))
	return half * scale_mult


## Deslocamento vertical da origem até a base real do modelo.
static func base_offset(id: String, scale_mult: float = 1.0) -> float:
	return float(BASE_OFFSET.get(id, 0.0)) * scale_mult


static func set_shadows(node: Node, enabled: bool) -> void:
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		set_shadows(child, enabled)


static func _tune(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mesh_instance := node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var mat: Material = mesh_instance.mesh.surface_get_material(surface)
			if mat is BaseMaterial3D:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for child in node.get_children():
		_tune(child)


static func _obj_material(id: String) -> StandardMaterial3D:
	if _obj_materials.has(id):
		return _obj_materials[id]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = OBJ_TEXTURE[id]
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.88
	mat.metallic = 0.0
	mat.metallic_specular = 0.2
	_obj_materials[id] = mat
	return mat
