class_name TerrainConfig
extends Resource
## Todos os parâmetros do mundo num só lugar. Mudar qualquer campo e
## regerar produz um terreno diferente; manter os campos produz o mesmo.

@export_group("Semente e ruído")
@export var world_seed: int = 20251107
@export var noise_scale: float = 0.0048
@export_range(1, 8) var octaves: int = 5
@export_range(0.1, 0.9) var persistence: float = 0.48
@export_range(1.0, 4.0) var lacunarity: float = 2.1
@export var max_height: float = 78.0

@export_group("Curva e faixas de altura")
@export var height_curve: Curve
@export_range(0.0, 1.0) var water_level: float = 0.155
@export_range(0.0, 1.0) var band_sand: float = 0.215
@export_range(0.0, 1.0) var band_field: float = 0.56
@export_range(0.0, 1.0) var band_rock: float = 0.84
@export_range(0.0, 1.0) var terrace_strength: float = 0.35
@export var terrace_step: float = 0.032

@export_group("Chunks")
@export_range(16, 96) var chunk_cells: int = 48
@export var cell_size: float = 2.0
@export_range(1, 3) var load_radius: int = 1

@export_group("Itens")
@export_range(0.0, 1.0) var item_threshold: float = 0.66
@export var item_noise_scale: float = 0.028
@export var max_items_per_chunk: int = 2

@export_group("Mundo")
@export var floating_origin_limit: float = 1000.0

var chunk_size: float:
	get:
		return chunk_cells * cell_size


func _init() -> void:
	if height_curve == null:
		height_curve = Curve.new()
		height_curve.min_value = 0.0
		height_curve.max_value = 1.0
		# Planícies largas, encostas suaves e picos raros.
		height_curve.add_point(Vector2(0.00, 0.00), 0.0, 0.0)
		height_curve.add_point(Vector2(0.32, 0.14), 0.0, 0.0)
		height_curve.add_point(Vector2(0.55, 0.38), 0.0, 0.0)
		height_curve.add_point(Vector2(0.74, 0.63), 0.0, 0.0)
		height_curve.add_point(Vector2(0.90, 0.84), 0.0, 0.0)
		height_curve.add_point(Vector2(1.00, 1.00), 0.0, 0.0)
