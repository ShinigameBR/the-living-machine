class_name ItemPickup
extends Node3D
## Item no chão. A chave determinística identifica o item no save.

var key: String = ""
var item_id: String = "sucata"
var display_name: String = "SUCATA"
var amount: int = 1
var is_core := false
var is_weapon := false

var _base_y := 0.0
var _time := 0.0
var _mesh: Node3D


func _ready() -> void:
	_base_y = position.y
	_time = float(randi() % 100) * 0.1
	if is_core:
		var sphere_mesh := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.45
		sphere.height = 0.9
		sphere.radial_segments = 6
		sphere.rings = 3
		sphere_mesh.mesh = sphere
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/item.gdshader")
		mat.set_shader_parameter("glow_color", Color(0.52, 0.88, 0.82))
		mat.set_shader_parameter("pulse_speed", 1.4)
		mat.set_shader_parameter("glow_boost", 1.8)
		sphere_mesh.material_override = mat
		sphere_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh = sphere_mesh

		var light := OmniLight3D.new()
		light.light_color = Color(0.55, 0.95, 0.9)
		light.light_energy = 1.4
		light.omni_range = 7.0
		light.omni_attenuation = 1.4
		add_child(light)
	elif is_weapon:
		_mesh = AssetLibrary.make("pistol")
		_mesh.name = "PistolPickupModel"
		_mesh.basis = Player.PISTOL_BASIS
		_mesh.position.y = -0.22
		AssetLibrary.set_shadows(_mesh, false)
		_add_ring(Color(0.86, 0.68, 0.34), -0.49, 1.4)
	else:
		# Sucata usa os modelos PSX importados; a variante vem da chave
		# determinística, então o mesmo item no save tem sempre o mesmo modelo.
		_mesh = AssetLibrary.make_pickup_visual(absi(int(key.hash())))
		_mesh.position.y = -0.22
		_add_ring(Color(0.80, 0.58, 0.22), -0.49, 0.9)

	add_child(_mesh)


func _add_ring(color: Color, ring_y: float, boost: float) -> void:
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.33
	disc.bottom_radius = 0.36
	disc.height = 0.03
	disc.radial_segments = 10
	disc.rings = 1
	ring.mesh = disc
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = load("res://shaders/item.gdshader")
	ring_mat.set_shader_parameter("glow_color", color)
	ring_mat.set_shader_parameter("pulse_speed", 1.5)
	ring_mat.set_shader_parameter("glow_boost", boost)
	ring.material_override = ring_mat
	ring.position.y = ring_y
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _process(delta: float) -> void:
	_time += delta
	rotation.y += delta * (1.1 if not is_core else 0.5)
	position.y = _base_y + sin(_time * 1.8) * 0.07
	if _mesh != null and not is_weapon:
		_mesh.rotation.x = sin(_time * 0.6) * 0.25
