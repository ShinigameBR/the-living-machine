class_name SelfTest
extends RefCounted
## Verificações rápidas dos sistemas procedurais. Rodar com:
## godot --headless --path . -- --selftest

static var _failures := 0


static func run() -> bool:
	_failures = 0
	_test_noise()
	_test_chunk_seams()
	_test_items_deterministic()
	_test_cave_connectivity()
	_test_inventory()
	_test_core_plan()
	_test_save_roundtrip()
	print("--- %d falha(s) ---" % _failures)
	return _failures == 0


static func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


static func _test_noise() -> void:
	print("[ruído e faixas]")
	var cfg := TerrainConfig.new()
	cfg.world_seed = 424242
	var a := NoiseField.new(cfg)
	var b := NoiseField.new(cfg)
	var h1 := a.height_at(123.0, -45.0)
	var h2 := b.height_at(123.0, -45.0)
	_check(is_equal_approx(h1, h2), "mesma semente = mesma altura")

	cfg.world_seed = 999
	var other := NoiseField.new(cfg)
	_check(not is_equal_approx(h1, other.height_at(123.0, -45.0)), "semente diferente = terreno diferente")

	var bands := {}
	var min_h := 999.0
	var max_h := -999.0
	for i in 80:
		for j in 80:
			var x := i * 17.0
			var z := j * 17.0
			var h := a.height_at(x, z)
			min_h = minf(min_h, h)
			max_h = maxf(max_h, h)
			bands[a.band_at(x, z)] = true
	_check(bands.size() >= 4, "pelo menos 4 faixas no mundo (%d)" % bands.size())
	_check(max_h - min_h > 10.0, "variação de altura significativa (%.1f m)" % (max_h - min_h))


static func _test_chunk_seams() -> void:
	print("[chunks e costura]")
	var cfg := TerrainConfig.new()
	cfg.world_seed = 424242
	var field := NoiseField.new(cfg)
	var state := WorldState.new(cfg.world_seed)
	var builder := ChunkBuilder.new(cfg, field, state)
	var west := builder.build(0, 0)
	var east := builder.build(1, 0)
	var boundary := cfg.chunk_size
	var west_heights := _boundary_heights(west["mesh"], boundary)
	var east_heights := _boundary_heights(east["mesh"], boundary)
	_check(west_heights.size() > 0, "chunk oeste tem vértices na borda")
	_check(west_heights == east_heights, "alturas idênticas na costura (%d vértices)" % west_heights.size())
	_check((west["faces"] as PackedVector3Array).size() > 0, "colisão gerada")

	var sample := builder.build(3, -2)
	var sample_again := builder.build(3, -2)
	var keys_a := []
	var keys_b := []
	for item in sample["items"]:
		keys_a.append(item["key"])
	for item in sample_again["items"]:
		keys_b.append(item["key"])
	_check(str(keys_a) == str(keys_b), "chunk reconstruído gera os mesmos itens")


static func _boundary_heights(mesh: ArrayMesh, x: float) -> Array:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var unique := {}
	for v in verts:
		if absf(v.x - x) < 0.0005:
			unique[snappedf(v.y, 0.001)] = true
	var heights := unique.keys()
	heights.sort()
	return heights


static func _test_items_deterministic() -> void:
	print("[itens por densidade]")
	var cfg := TerrainConfig.new()
	cfg.world_seed = 777
	var field := NoiseField.new(cfg)
	var state := WorldState.new(cfg.world_seed)
	var builder := ChunkBuilder.new(cfg, field, state)

	var found := false
	var walkable_ok := true
	for cx in range(-4, 5):
		for cz in range(-4, 5):
			for item in builder.build(cx, cz)["items"]:
				found = true
				var pos: Vector3 = item["position"]
				if not field.is_walkable(pos.x, pos.z):
					walkable_ok = false
	_check(found, "itens aparecem por mapa de densidade")
	_check(walkable_ok, "itens só nascem em faixas caminháveis")

	if found:
		var item: Dictionary = builder.build(0, 0)["items"][0] if not builder.build(0, 0)["items"].is_empty() else {}
		if not item.is_empty():
			state.mark_collected(item["key"])
			var rebuilt: Array = builder.build(0, 0)["items"]
			var still_there := false
			for entry in rebuilt:
				if entry["key"] == item["key"]:
					still_there = true
			_check(not still_there, "item coletado não reaparece no chunk")


static func _test_cave_connectivity() -> void:
	print("[caverna]")
	var cave := CaveGenerator.new()
	var ok := cave.generate(1337, 46, 38, 2.0, -12.0)
	_check(ok, "caverna gerada")
	_check(cave.solid[cave.entrance_cell.y * cave.width + cave.entrance_cell.x] == CaveGenerator.EMPTY, "entrada vazia")

	var total_empty := 0
	for cell in cave.solid:
		if cell == CaveGenerator.EMPTY:
			total_empty += 1
	var reachable := cave.cells_by_distance().size()
	_check(total_empty > 100, "caverna tem área utilizável (%d células)" % total_empty)
	_check(reachable == total_empty, "todas as células vazias são alcançáveis (%d/%d)" % [reachable, total_empty])

	cave.set_origin_from_entrance(Vector2(50, 50))
	var entrance := cave.entrance_world()
	_check(Vector2(entrance.x, entrance.z).distance_to(Vector2(50, 50)) < 0.01, "poço alinhado com a entrada")
	var mesh_data := cave.build_mesh()
	_check((mesh_data["mesh"] as ArrayMesh).get_surface_count() == 1, "malha da caverna gerada")
	_check((mesh_data["faces"] as PackedVector3Array).size() > 0, "colisão da caverna gerada")


static func _test_inventory() -> void:
	print("[inventário]")
	var inventory := Inventory.new()
	var leftover := inventory.add_item("sucata", 1250)
	_check(leftover == 62, "empilhamento respeita o limite (99 por pilha)")
	_check(inventory.count("sucata") == 1188, "contagem após encher os 12 slots")
	_check(int(inventory.slots[0]["count"]) == 99, "primeiro slot cheio")

	var nuclei := Inventory.new()
	var added := 0
	for i in 13:
		if nuclei.add_item("nucleo", 1) == 0:
			added += 1
	_check(added == Inventory.CAPACITY, "núcleos ocupam slots únicos (%d)" % added)
	_check(nuclei.is_full(), "inventário cheio detectado")

	var state := WorldState.new(1)
	for i in Inventory.CAPACITY:
		state.inventory.add_item("nucleo", 1)
	var collected := state.collect_item("k1", "sucata", 1)
	_check(not collected and not state.is_collected("k1"), "coleta falha com inventário cheio")


static func _test_core_plan() -> void:
	print("[núcleos por semente]")
	var totals := {}
	var valid := true
	for seed_value in range(1, 33):
		var plan := GameWorld.core_plan_for_seed(seed_value)
		var total := int(plan["total"])
		var underground := int(plan["underground"])
		var surface := int(plan["surface"])
		totals[total] = true
		if total < GameWorld.MIN_TOTAL_CORES or total > GameWorld.MAX_TOTAL_CORES:
			valid = false
		if (surface < 2
				or underground < GameWorld.MIN_UNDERGROUND_CORES
				or underground > GameWorld.MAX_UNDERGROUND_CORES):
			valid = false
		if surface + underground != total:
			valid = false
	_check(valid, "plano de núcleos respeita superfície + cavernas")
	_check(totals.size() >= 3, "sementes variam o total de núcleos (%d valores)" % totals.size())
	var repeat_a := GameWorld.core_plan_for_seed(4242)
	var repeat_b := GameWorld.core_plan_for_seed(4242)
	_check(repeat_a == repeat_b, "mesma semente = mesmo plano de núcleos")


static func _test_save_roundtrip() -> void:
	print("[save]")
	var state := WorldState.new(31415)
	state.collect_item("k2", "sucata", 3)
	state.collect_core("core:31415:0")
	state.set_total_cores(7)
	state.health = 42.0
	state.elapsed = 12.5
	var data := state.to_save(Vector3(10.0, 20.0, 30.0))

	var loaded := WorldState.new(0)
	loaded.apply_save(data)
	_check(loaded.world_seed == 31415, "semente restaurada")
	_check(loaded.collected.has("k2"), "chaves coletadas restauradas")
	_check(loaded.inventory.count("sucata") == 3, "inventário restaurado")
	_check(loaded.cores_collected == 1, "núcleos restaurados")
	_check(loaded.total_cores == 7, "total sorteado de núcleos restaurado")
	_check(is_equal_approx(loaded.health, 42.0), "vida restaurada")
	_check(is_equal_approx(loaded.elapsed, 12.5), "tempo restaurado")

	# A pistola é parte do progresso: precisa sobreviver ao save/load.
	state.has_weapon = true
	var armed := state.to_save(Vector3.ZERO)
	var armed_loaded := WorldState.new(0)
	armed_loaded.apply_save(armed)
	_check(armed_loaded.has_weapon, "pistola restaurada do save")
	_check(int(armed.get("version", 0)) == WorldState.SAVE_VERSION,
		"save usa a versão atual (%d)" % WorldState.SAVE_VERSION)

	# Saves antigos (v1) não tinham o campo: assumem arma em punho.
	var legacy := {
		"version": 1,
		"seed": 7,
		"collected": [],
		"inventory": [],
		"cores": 0,
		"health": 80.0,
		"elapsed": 1.0,
		"player": [0.0, 0.0, 0.0],
	}
	var legacy_state := WorldState.new(0)
	legacy_state.apply_save(legacy)
	_check(legacy_state.has_weapon, "save v1 assume a arma em punho")
	_check(legacy_state.total_cores == WorldState.DEFAULT_TOTAL_CORES,
		"save v1 mantém o total padrão até o mundo replanejar")
	_check(is_equal_approx(legacy_state.health, 80.0), "save v1 mantém vida")
