class_name VegetationLibrary
extends RefCounted
## Vegetação e rochas low-poly geradas por código, no mesmo vocabulário visual
## do resto do protótipo: faces planas, cores por vértice e nenhuma textura.
## A mata é o que toma de volta a megaestrutura, então as silhuetas precisam
## ler de longe mesmo com poucos triângulos.

const FOLIAGE := Color(0.115, 0.205, 0.105)
const FOLIAGE_DARK := Color(0.075, 0.145, 0.075)
const FOLIAGE_MOSS := Color(0.160, 0.245, 0.125)
const FOLIAGE_LIGHT := Color(0.190, 0.290, 0.140)
const BARK := Color(0.185, 0.160, 0.125)
const DEAD_WOOD := Color(0.235, 0.215, 0.180)
const STONE := Color(0.335, 0.330, 0.305)
const MOSS_STONE := Color(0.155, 0.230, 0.120)
const MUSHROOM_CAP := Color(0.560, 0.315, 0.185)
const MUSHROOM_STEM := Color(0.520, 0.485, 0.390)

static var _cache: Dictionary = {}


static func has_kind(kind: String) -> bool:
	return kind in ["tree_a", "tree_b", "bush", "fern", "rock_small", "rock_large",
		"stump", "log", "mushroom"]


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
		"stump":
			built = _make_stump()
		"log":
			built = _make_log()
		"mushroom":
			built = _make_mushrooms()
		_:
			push_warning("Vegetação desconhecida: %s" % kind)
			built = ArrayMesh.new()
	_cache[kind] = built
	return built


## Altura aproximada da base ao topo, já na escala 1 do modelo.
static func height(kind: String) -> float:
	match kind:
		"tree_a":
			return 7.2
		"tree_b":
			return 6.5
		"bush":
			return 1.35
		"fern":
			return 1.0
		"rock_small":
			return 0.75
		"rock_large":
			return 1.5
		"stump":
			return 1.1
		"log":
			return 0.62
		"mushroom":
			return 0.46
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
		"stump":
			return 0.32
	return 0.0


static func _make_tree_a() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	# Raízes abertas e tronco em dois segmentos, levemente deslocados para
	# perder a silhueta de cone de natal.
	for i in 4:
		var ang := TAU * float(i) / 4.0 + 0.37
		_add_limb(v, n, c, Vector3(0.0, 0.62, 0.0),
			Vector3(cos(ang) * (0.72 + 0.10 * float(i % 2)), 0.10,
				sin(ang) * (0.72 + 0.10 * float(i % 2))),
			0.20, 0.025, 5, BARK)
	_add_prism(v, n, c, 0.0, 0.0, -0.30, 2.25, 0.34, 0.245, 6, BARK, 0.0, 3)
	_add_prism(v, n, c, 0.09, 0.04, 2.15, 4.15, 0.245, 0.145, 6, BARK, 0.0, 5)

	# Galhos que sustentam as bolhas da copa. A copa é larga e em camadas,
	# com tons diferentes, em vez de três anéis empilhados.
	var tips := [
		Vector3(1.55, 5.25, 0.30), Vector3(-1.45, 5.40, -0.28),
		Vector3(0.55, 5.75, 1.30), Vector3(-0.42, 5.80, -1.22),
		Vector3(0.12, 6.30, -0.10),
	]
	for tip in tips:
		_add_limb(v, n, c, Vector3(0.08, 3.65, 0.02), tip, 0.145, 0.045, 5, BARK)

	var canopy := [
		[Vector3(-1.15, 4.72, -0.10), Vector3(1.05, 0.66, 0.95), FOLIAGE_DARK],
		[Vector3(1.18, 4.82, 0.18), Vector3(1.10, 0.70, 1.00), FOLIAGE_DARK],
		[Vector3(0.05, 5.15, 0.75), Vector3(1.15, 0.78, 1.02), FOLIAGE],
		[Vector3(-0.55, 5.35, -0.72), Vector3(1.08, 0.76, 0.92), FOLIAGE],
		[Vector3(1.62, 5.62, 0.32), Vector3(0.98, 0.67, 0.88), FOLIAGE],
		[Vector3(-1.52, 5.70, -0.26), Vector3(0.94, 0.64, 0.86), FOLIAGE_MOSS],
		[Vector3(0.15, 5.92, -0.62), Vector3(1.22, 0.80, 1.02), FOLIAGE_MOSS],
		[Vector3(-0.18, 6.42, 0.22), Vector3(0.92, 0.66, 0.84), FOLIAGE_LIGHT],
	]
	for blob in canopy:
		var center: Vector3 = blob[0]
		var radius: Vector3 = blob[1]
		var col: Color = blob[2]
		_add_blob(v, n, c, center, radius, 0.20, col, 1.0, 11 + int(center.x * 7.0))
	return _finish(v, n, c)


static func _make_tree_b() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in 4:
		var ang := TAU * float(i) / 4.0 + 0.18
		_add_limb(v, n, c, Vector3(0.0, 0.52, 0.0),
			Vector3(cos(ang) * 0.60, 0.08, sin(ang) * 0.60),
			0.16, 0.02, 5, DEAD_WOOD)
	_add_prism(v, n, c, 0.0, 0.0, -0.25, 2.35, 0.30, 0.215, 6, BARK, 0.0, 21)
	_add_prism(v, n, c, -0.05, 0.02, 2.25, 4.95, 0.215, 0.10, 6, DEAD_WOOD, 0.0, 23)

	# Galhos secos com bifurcações: a árvore morta tem que ler como uma
	# gavinha quebrada, não como um poste com três varetas.
	var forks := [
		[Vector3(0.05, 2.75, 0.0), Vector3(1.45, 3.95, 0.42)],
		[Vector3(1.10, 3.72, 0.30), Vector3(1.92, 4.58, 0.88)],
		[Vector3(-0.02, 3.30, 0.0), Vector3(-1.35, 4.42, -0.46)],
		[Vector3(-0.98, 4.12, -0.34), Vector3(-1.82, 4.86, -1.02)],
		[Vector3(-0.06, 3.95, 0.0), Vector3(0.72, 5.14, 0.58)],
		[Vector3(0.52, 4.82, 0.42), Vector3(1.16, 5.62, 0.16)],
		[Vector3(0.0, 4.55, 0.0), Vector3(-0.62, 5.48, 0.34)],
	]
	for branch in forks:
		var from: Vector3 = branch[0]
		var to: Vector3 = branch[1]
		_add_limb(v, n, c, from, to, 0.105, 0.022, 5, DEAD_WOOD)
	_add_limb(v, n, c, Vector3(0.02, 4.92, 0.0), Vector3(0.32, 5.92, -0.12),
		0.075, 0.012, 4, DEAD_WOOD)
	_add_limb(v, n, c, Vector3(-0.02, 4.92, 0.0), Vector3(-0.48, 5.72, 0.40),
		0.060, 0.010, 4, DEAD_WOOD)

	# Musgo agarrado ao tronco e ao galho mais alto.
	_add_blob(v, n, c, Vector3(0.02, 5.02, 0.0), Vector3(0.24, 0.12, 0.20),
		0.28, FOLIAGE_MOSS, 1.0, 29)
	_add_blob(v, n, c, Vector3(-0.10, 0.72, 0.05), Vector3(0.34, 0.22, 0.28),
		0.30, FOLIAGE_MOSS, 0.8, 31)
	return _finish(v, n, c)


static func _make_bush() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	_add_prism(v, n, c, 0.0, 0.0, -0.22, 0.52, 0.15, 0.09, 5, BARK, 0.0, 31)
	var lobes := [
		[Vector3(0.28, 0.62, 0.02), Vector3(0.55, 0.44, 0.50), FOLIAGE, 33],
		[Vector3(-0.34, 0.52, 0.10), Vector3(0.48, 0.40, 0.45), FOLIAGE_DARK, 37],
		[Vector3(0.02, 0.86, -0.25), Vector3(0.42, 0.34, 0.38), FOLIAGE_MOSS, 41],
		[Vector3(-0.18, 0.80, 0.30), Vector3(0.38, 0.31, 0.35), FOLIAGE_LIGHT, 43],
		[Vector3(0.42, 0.42, -0.34), Vector3(0.35, 0.28, 0.32), FOLIAGE_DARK, 47],
	]
	for lobe in lobes:
		_add_blob(v, n, c, lobe[0], lobe[1], 0.24, lobe[2], 1.0, int(lobe[3]))
	return _finish(v, n, c)


static func _make_fern() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var center := Vector3(0.0, 0.20, 0.0)
	var fronds := 9
	for i in fronds:
		var ang := TAU * float(i) / float(fronds) + 0.17
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var lean := 0.82 + 0.20 * _hash01(i, 53, 2)
		var p0 := dir * 0.02 + Vector3.UP * 0.03
		var p1 := dir * (0.32 * lean) + Vector3.UP * (0.52 + 0.16 * _hash01(i, 59, 3))
		var p2 := dir * (0.68 * lean) + Vector3.UP * (0.45 + 0.10 * _hash01(i, 61, 5))
		var p3 := dir * (1.02 * lean) + Vector3.UP * 0.10
		var w0 := 0.022
		var w1 := 0.115 + 0.03 * _hash01(i, 67, 7)
		var w2 := 0.075
		var leaf_a := FOLIAGE.lerp(FOLIAGE_MOSS, float(i % 3) * 0.20)
		var leaf_b := leaf_a.lerp(FOLIAGE_LIGHT, 0.28)
		_add_quad(v, n, c, p0 - side * w0, p0 + side * w0,
			p1 + side * w1, p1 - side * w1, leaf_a, 1.0, center)
		_add_quad(v, n, c, p1 - side * w1, p1 + side * w1,
			p2 + side * w2, p2 - side * w2, leaf_b, 1.0, center)
		_add_tri(v, n, c, p2 - side * w2, p2 + side * w2, p3,
			leaf_a * 0.92, 1.0, center)
	return _finish(v, n, c)


static func _make_stump() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in 3:
		var ang := TAU * float(i) / 3.0 + 0.40
		_add_limb(v, n, c, Vector3(0.0, 0.48, 0.0),
			Vector3(cos(ang) * 0.72, 0.04, sin(ang) * 0.72),
			0.14, 0.020, 5, BARK)
	_add_prism(v, n, c, 0.0, 0.0, -0.22, 0.78, 0.31, 0.255, 6, BARK, 0.0, 71)
	_add_limb(v, n, c, Vector3(0.12, 0.55, 0.06), Vector3(0.58, 0.98, 0.20),
		0.10, 0.026, 5, DEAD_WOOD)
	_add_blob(v, n, c, Vector3(0.0, 0.80, 0.0), Vector3(0.29, 0.07, 0.26),
		0.18, MOSS_STONE, 0.25, 73)
	return _finish(v, n, c)


static func _make_log() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	_add_limb(v, n, c, Vector3(-1.32, 0.23, 0.0), Vector3(1.32, 0.23, 0.0),
		0.23, 0.20, 7, BARK)
	# Tampas nas pontas para o tronco não parecer oco.
	_add_blob(v, n, c, Vector3(-1.33, 0.23, 0.0), Vector3(0.06, 0.22, 0.22),
		0.12, DEAD_WOOD, 0.0, 77)
	_add_blob(v, n, c, Vector3(1.33, 0.23, 0.0), Vector3(0.06, 0.20, 0.20),
		0.12, DEAD_WOOD, 0.0, 79)
	_add_limb(v, n, c, Vector3(0.45, 0.34, 0.0), Vector3(0.58, 0.86, 0.18),
		0.075, 0.018, 4, DEAD_WOOD)
	_add_limb(v, n, c, Vector3(-0.42, 0.32, 0.0), Vector3(-0.62, 0.74, -0.20),
		0.060, 0.014, 4, DEAD_WOOD)
	_add_blob(v, n, c, Vector3(-0.15, 0.44, 0.0), Vector3(0.92, 0.07, 0.16),
		0.22, MOSS_STONE, 0.0, 83)
	return _finish(v, n, c)


static func _make_mushrooms() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var spots := [
		[Vector3(0.0, 0.0, 0.0), 1.0],
		[Vector3(0.22, 0.0, 0.10), 0.72],
		[Vector3(-0.18, 0.0, 0.16), 0.58],
	]
	for i in spots.size():
		var spot: Vector3 = spots[i][0]
		var mult: float = spots[i][1]
		var stem_h := 0.26 * mult + 0.08
		_add_prism(v, n, c, spot.x, spot.z, 0.0, stem_h,
			0.045 * mult + 0.015, 0.035 * mult + 0.012, 5, MUSHROOM_STEM,
			0.0, 87 + i)
		_add_blob(v, n, c, Vector3(spot.x, stem_h + 0.015, spot.z),
			Vector3(0.15 * mult + 0.04, 0.055 * mult + 0.025, 0.15 * mult + 0.04),
			0.16, MUSHROOM_CAP, 0.0, 91 + i)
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
