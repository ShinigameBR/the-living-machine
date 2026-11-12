class_name VegetationLibrary
extends RefCounted
## Vegetação e rochas low-poly geradas por código, no mesmo vocabulário visual
## do resto do protótipo: faces planas, cores por vértice e nenhuma textura.
## A mata é o que toma de volta a megaestrutura, então as silhuetas precisam
## ler de longe mesmo com poucos triângulos.

const FOLIAGE := Color(0.115, 0.205, 0.105)
const FOLIAGE_DARK := Color(0.075, 0.145, 0.075)
const FOLIAGE_MOSS := Color(0.160, 0.245, 0.125)
const BARK := Color(0.185, 0.160, 0.125)
const DEAD_WOOD := Color(0.235, 0.215, 0.180)
const STONE := Color(0.335, 0.330, 0.305)
const MOSS_STONE := Color(0.155, 0.230, 0.120)

static var _cache: Dictionary = {}


static func has_kind(kind: String) -> bool:
	return kind in ["tree_a", "tree_b", "bush", "fern", "rock_small", "rock_large"]


static func mesh(kind: String) -> Mesh:
	if _cache.has(kind):
		return _cache[kind]
	var built: ArrayMesh
	match kind:
		"tree_a":
			built = _make_tree_a()
		"tree_b":
			built = _make_tree_b()
		"bush":
			built = _make_bush()
		"fern":
			built = _make_fern()
		"rock_small":
			built = _make_rock(0.62, 0.42, 0.52, 0.24, 0.55, 17)
		"rock_large":
			built = _make_rock(1.22, 0.78, 1.02, 0.30, 0.72, 41)
		_:
			push_warning("Vegetação desconhecida: %s" % kind)
			built = ArrayMesh.new()
	_cache[kind] = built
	return built


## Altura aproximada da base ao topo, já na escala 1 do modelo.
static func height(kind: String) -> float:
	match kind:
		"tree_a":
			return 6.1
		"tree_b":
			return 5.6
		"bush":
			return 1.15
		"fern":
			return 0.9
		"rock_small":
			return 0.75
		"rock_large":
			return 1.5
	return 1.0


## Raio de colisão do tronco/rocha. Zero para vegetação atravessável.
static func collision_radius(kind: String) -> float:
	match kind:
		"tree_a":
			return 0.46
		"tree_b":
			return 0.40
		"rock_large":
			return 0.95
	return 0.0


static func _make_tree_a() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	# Raízes e tronco.
	_add_prism(v, n, c, 0.0, 0.0, -0.55, 0.65, 0.48, 0.24, 6, BARK, 0.0, 3)
	_add_prism(v, n, c, 0.0, 0.0, 0.45, 3.35, 0.23, 0.15, 6, BARK, 0.0, 7)
	# Três camadas de copa, cada uma com uma leve irregularidade.
	_add_prism(v, n, c, 0.02, -0.04, 2.15, 3.85, 1.72, 1.06, 7, FOLIAGE_DARK, 1.0, 11)
	_add_prism(v, n, c, -0.08, 0.06, 3.05, 4.85, 1.34, 0.62, 7, FOLIAGE, 1.0, 13)
	_add_prism(v, n, c, 0.07, -0.03, 4.15, 6.05, 0.92, 0.02, 7, FOLIAGE_MOSS, 1.0, 17)
	return _finish(v, n, c)


static func _make_tree_b() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	_add_prism(v, n, c, 0.0, 0.0, -0.55, 0.55, 0.44, 0.22, 6, BARK, 0.0, 21)
	_add_prism(v, n, c, 0.0, 0.0, 0.35, 5.35, 0.20, 0.055, 5, DEAD_WOOD, 0.0, 23)
	# Galhos secos, sem folhagem, para contrastar com as árvores vivas.
	_add_limb(v, n, c, Vector3(0.0, 2.7, 0.0), Vector3(1.35, 3.65, 0.35), 0.12, 0.035, 4, DEAD_WOOD)
	_add_limb(v, n, c, Vector3(0.05, 3.35, 0.0), Vector3(-1.20, 4.15, -0.40), 0.10, 0.03, 4, DEAD_WOOD)
	_add_limb(v, n, c, Vector3(-0.02, 4.15, 0.0), Vector3(0.85, 5.05, 0.55), 0.08, 0.025, 4, DEAD_WOOD)
	_add_limb(v, n, c, Vector3(0.02, 4.55, 0.0), Vector3(-0.75, 5.25, 0.30), 0.06, 0.02, 4, DEAD_WOOD)
	# Um tufo de musgo no alto, lembrando que a mata está retomando tudo.
	_add_blob(v, n, c, Vector3(0.02, 5.30, 0.0), Vector3(0.22, 0.16, 0.20), 0.25, FOLIAGE_MOSS, 1.0, 29)
	return _finish(v, n, c)


static func _make_bush() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	_add_prism(v, n, c, 0.0, 0.0, -0.20, 0.55, 0.17, 0.10, 5, BARK, 0.0, 31)
	_add_blob(v, n, c, Vector3(0.22, 0.58, 0.02), Vector3(0.58, 0.48, 0.52), 0.20, FOLIAGE, 1.0, 33)
	_add_blob(v, n, c, Vector3(-0.32, 0.48, 0.10), Vector3(0.50, 0.42, 0.48), 0.22, FOLIAGE_DARK, 1.0, 37)
	_add_blob(v, n, c, Vector3(0.03, 0.78, -0.26), Vector3(0.44, 0.36, 0.40), 0.24, FOLIAGE_MOSS, 1.0, 41)
	return _finish(v, n, c)


static func _make_fern() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var center := Vector3(0.0, 0.18, 0.0)
	for i in 7:
		var ang := TAU * float(i) / 7.0 + 0.21
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var p0 := dir * 0.03 + Vector3.UP * 0.02
		var p1 := dir * 0.38 + Vector3.UP * 0.52
		var p2 := dir * 0.78 + Vector3.UP * 0.42
		var p3 := dir * 1.02 + Vector3.UP * 0.08
		var w0 := 0.025
		var w1 := 0.13
		var w2 := 0.09
		var leaf_a := FOLIAGE.lerp(FOLIAGE_MOSS, float(i % 3) * 0.18)
		_add_quad(v, n, c, p0 - side * w0, p0 + side * w0, p1 + side * w1, p1 - side * w1, leaf_a, 1.0, center)
		_add_quad(v, n, c, p1 - side * w1, p1 + side * w1, p2 + side * w2, p2 - side * w2, leaf_a, 1.0, center)
		_add_tri(v, n, c, p2 - side * w2, p2 + side * w2, p3, leaf_a * 0.92, 1.0, center)
	return _finish(v, n, c)


static func _make_rock(sx: float, sy: float, sz: float, jitter: float, moss_amount: float, salt: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	_add_blob(v, n, c, Vector3(0.0, sy * 0.58, 0.0), Vector3(sx, sy, sz), jitter,
		STONE, 0.0, salt, moss_amount)
	return _finish(v, n, c)


static func _add_quad(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray,
		a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color, wind: float,
		center: Vector3) -> void:
	_add_tri(v, n, c, a, b, cc, col, wind, center)
	_add_tri(v, n, c, a, cc, d, col, wind, center)


static func _add_tri(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray,
		a: Vector3, b: Vector3, cc: Vector3, col: Color, wind: float,
		center: Vector3) -> void:
	var normal := (b - a).cross(cc - a)
	if normal.length_squared() < 1e-10:
		return
	normal = normal.normalized()
	if normal.dot((a + b + cc) / 3.0 - center) < 0.0:
		var swap := b
		b = cc
		cc = swap
		normal = -normal
	var tint := Color(col.r, col.g, col.b, wind)
	for point in [a, b, cc]:
		v.append(point)
		n.append(normal)
		c.append(tint)


## Prisma de `sides` lados, de y0/r0 até y1/r1. Fechado é desnecessário:
## o shader usa cull_disabled e as bases ficam enterradas.
static func _add_prism(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray,
		cx: float, cz: float, y0: float, y1: float, r0: float, r1: float,
		sides: int, col: Color, wind: float, salt: int) -> void:
	var center := Vector3(cx, (y0 + y1) * 0.5, cz)
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var p0 := Vector3(cx + cos(a0) * r0, y0, cz + sin(a0) * r0)
		var p1 := Vector3(cx + cos(a1) * r0, y0, cz + sin(a1) * r0)
		var p2 := Vector3(cx + cos(a1) * r1, y1, cz + sin(a1) * r1)
		var p3 := Vector3(cx + cos(a0) * r1, y1, cz + sin(a0) * r1)
		var shade := 0.82 + 0.30 * _hash01(i, salt, 3)
		var face := Color(col.r * shade, col.g * shade, col.b * shade, wind)
		_add_quad(v, n, c, p0, p1, p2, p3, face, wind, center)


static func _add_limb(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray,
		from: Vector3, to: Vector3, r0: float, r1: float, sides: int, col: Color) -> void:
	var axis := (to - from).normalized()
	var helper := Vector3.UP if absf(axis.y) < 0.92 else Vector3.RIGHT
	var side_a := axis.cross(helper).normalized()
	var side_b := axis.cross(side_a).normalized()
	var center := (from + to) * 0.5
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var d0 := side_a * cos(a0) + side_b * sin(a0)
		var d1 := side_a * cos(a1) + side_b * sin(a1)
		var p0 := from + d0 * r0
		var p1 := from + d1 * r0
		var p2 := to + d1 * r1
		var p3 := to + d0 * r1
		_add_quad(v, n, c, p0, p1, p2, p3, col, 0.0, center)


## Icosfera achatada e irregular, com faces planas.
static func _add_blob(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray,
		center: Vector3, scale: Vector3, jitter: float, col: Color, wind: float,
		salt: int, moss_amount: float = 0.0) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var base := [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var points: Array[Vector3] = []
	points.resize(12)
	for i in 12:
		var disp := 1.0 + (_hash01(i, salt, 5) - 0.5) * jitter
		points[i] = center + Vector3(base[i].x * scale.x, base[i].y * scale.y, base[i].z * scale.z) * disp
	var shape_center := center
	for fi in faces.size():
		var face: Array = faces[fi]
		var pa: Vector3 = points[face[0]]
		var pb: Vector3 = points[face[1]]
		var pc: Vector3 = points[face[2]]
		var shade := 0.78 + 0.34 * _hash01(fi, salt, 7)
		var face_col := Color(col.r * shade, col.g * shade, col.b * shade, wind)
		if moss_amount > 0.0:
			var highest := maxf(pa.y, maxf(pb.y, pc.y))
			var topness := clampf((highest - (center.y - scale.y)) / maxf(scale.y * 2.0, 0.001), 0.0, 1.0)
			face_col = face_col.lerp(Color(MOSS_STONE.r, MOSS_STONE.g, MOSS_STONE.b, wind),
				moss_amount * topness * 0.80)
		_add_tri(v, n, c, pa, pb, pc, face_col, wind, shape_center)


static func _finish(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _hash01(x: int, y: int, z: int = 0) -> float:
	var h := int(x) * 374761393 + int(y) * 668265263 + int(z) * 2147483647
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0x1000000)
