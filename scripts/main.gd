extends Control
## Ponto de entrada: monta o SubViewport de baixa resolução, o mundo, a HUD
## e controla os estados (título, jogo, pausa, morte, vitória).

enum GameState { TITLE, PLAYING, PAUSED, DEAD, WON }

var viewport: SubViewport
var world: GameWorld
var player: Player
var hud: GameHUD

var game_state := GameState.TITLE
var _seed := 20251107
var _shot_mode := ""
var _shot_frames := -1
var _last_unhandled_mouse := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var do_selftest := false
	var do_playtest := false
	for arg in args:
		if arg == "--selftest":
			do_selftest = true
		elif arg == "--playtest":
			do_playtest = true
		elif arg.begins_with("--seed="):
			_seed = int(arg.substr("--seed=".length()))
		elif arg.begins_with("--shot"):
			_shot_mode = "spawn"
			if "=" in arg:
				_shot_mode = arg.substr(arg.find("=") + 1)

	if do_selftest:
		var ok := SelfTest.run()
		print("SELFTEST: ", "OK" if ok else "FALHOU")
		get_tree().quit(0 if ok else 1)
		return

	viewport = $Retro/SubViewport
	_build_post_process()

	world = GameWorld.new()
	world.name = "World"
	viewport.add_child(world)
	world.setup(_seed)
	player = world.player
	print("SEMENTE %d | MÁQUINA %s | CAVERNA %s" % [_seed, world.machine_pos, world.cave_entrance])

	# A HUD fica na janela raiz, fora do SubViewport de 426×240: assim o texto
	# é rasterizado na resolução real da tela e não sofre com o upscale do
	# mundo nem com o post-process PSX aplicado ao 3D.
	hud = GameHUD.new()
	add_child(hud)
	hud.bind(world)
	hud.set_seed(_seed)
	hud.set_flashlight(false)

	player.prompt_changed.connect(hud.set_prompt)
	player.flashlight_changed.connect(hud.set_flashlight)
	world.message.connect(hud.show_toast)
	world.health_changed.connect(hud.set_health)
	world.lore_revealed.connect(_on_lore_revealed)
	world.player_died.connect(_on_player_died)
	world.victory.connect(_on_victory)
	hud.menu_action.connect(_on_menu_action)
	hud.new_world_requested.connect(_new_game)
	AudioDirector.start_ambient()

	DisplayServer.window_set_title("THE LIVING MACHINE — semente %d" % _seed)

	if _shot_mode != "":
		_start_shot_mode()
	elif do_playtest:
		_run_playtest()
	else:
		_show_title()


func _build_post_process() -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/post_psx.gdshader")
	material.set_shader_parameter("source_size", Vector2(viewport.size))
	$Retro.material = material


# --- estados ---------------------------------------------------------------

func _show_title() -> void:
	game_state = GameState.TITLE
	if world != null and world.state != null:
		_seed = world.state.world_seed
	player.set_active(false)
	_free_mouse()
	hud.close_inventory()
	hud.close_map()
	hud.close_lore()
	hud.set_prompt("")
	hud.show_title(_seed, world.has_save(), _is_fullscreen())


func _begin_play() -> void:
	if world.state.health <= 0.0:
		world.respawn_player()
		hud.set_health(world.state.health)
	game_state = GameState.PLAYING
	hud.hide_overlay()
	hud.close_inventory()
	hud.close_map()
	hud.close_lore()
	hud.set_prompt("")
	player.set_active(true)
	_capture_mouse()


func _pause() -> void:
	game_state = GameState.PAUSED
	player.set_active(false)
	_free_mouse()
	hud.set_prompt("")
	hud.close_inventory()
	hud.close_map()
	hud.close_lore()
	hud.show_pause(world.has_save(), AudioDirector.enabled, _is_fullscreen())


func _resume() -> void:
	_begin_play()


func _on_player_died() -> void:
	if game_state == GameState.DEAD:
		return
	game_state = GameState.DEAD
	player.set_active(false)
	_free_mouse()
	hud.set_prompt("")
	hud.close_lore()
	hud.show_death()
	AudioDirector.play("death", -7.0)


func _on_victory() -> void:
	game_state = GameState.WON
	player.set_active(false)
	_free_mouse()
	hud.set_prompt("")
	hud.close_lore()
	hud.show_victory()
	AudioDirector.play("victory", -6.0)
	world.save_game(false)


## Abre o registro de lore e congela o jogador enquanto a leitura está na tela.
## O texto já foi marcado no WorldState, então o save preserva o achado.
func _on_lore_revealed(title: String, body: String) -> void:
	if game_state != GameState.PLAYING:
		return
	hud.show_lore(title, body)
	hud.set_prompt("")
	player.set_active(false)
	_free_mouse()


func _respawn() -> void:
	world.respawn_player()
	hud.set_health(world.state.health)
	_begin_play()


func _load_game() -> void:
	if not world.load_game():
		return
	player = world.player
	hud.set_health(world.state.health)
	hud.set_prompt("")
	_begin_play()


func _new_game(seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = absi(int(Time.get_unix_time_from_system())) % 99999989
	if seed_value == 0:
		seed_value = 20251107
	_seed = seed_value
	world.new_game(_seed)
	player = world.player
	hud.set_seed(_seed)
	hud.set_health(world.state.health)
	hud.set_prompt("")
	DisplayServer.window_set_title("THE LIVING MACHINE — semente %d" % _seed)
	AudioDirector.start_ambient()
	_begin_play()


func _toggle_inventory() -> void:
	if hud.is_map_open():
		hud.close_map()
	hud.toggle_inventory()
	player.set_active(not hud.is_inventory_open())
	if hud.is_inventory_open():
		hud.set_prompt("")


func _toggle_map() -> void:
	if hud.is_inventory_open():
		hud.close_inventory()
	hud.nav.toggle_map()
	player.set_active(not hud.is_map_open())
	if hud.is_map_open():
		hud.set_prompt("")


func _after_win_continue() -> void:
	_begin_play()


func _on_menu_action(id: String) -> void:
	match id:
		"start", "resume":
			_begin_play()
		"new_game":
			_new_game()
		"seed_dialog":
			var suggestion := _seed if _seed != 0 else 20251107
			hud.menu.open_seed_dialog(suggestion)
		"toggle_sound":
			AudioDirector.set_enabled(not AudioDirector.enabled)
			hud.show_pause(world.has_save(), AudioDirector.enabled, _is_fullscreen())
		"fullscreen":
			_toggle_fullscreen()
		"load":
			_load_game()
		"save":
			if world.save_game():
				hud.show_pause(world.has_save(), AudioDirector.enabled, _is_fullscreen())
		"title":
			_show_title()
		"respawn":
			_respawn()
		"after_win":
			_after_win_continue()
		"quit":
			get_tree().quit()


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_last_unhandled_mouse = event.relative
		if game_state == GameState.PLAYING and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			player.apply_look(event.relative)
			return

	if event.is_action_pressed("fullscreen"):
		_toggle_fullscreen()
		return

	# O painel de lore é modal: qualquer tecla de saída só fecha o registro e
	# devolve o controle ao jogador, sem pausar nem abrir inventário.
	if hud.is_lore_open():
		if event.is_action_pressed("interact") or event.is_action_pressed("pause") \
				or event.is_action_pressed("inventory") or event.is_action_pressed("map"):
			hud.close_lore()
			if game_state == GameState.PLAYING:
				player.set_active(true)
				_capture_mouse()
			return

	if event.is_action_pressed("pause"):
		if game_state == GameState.PLAYING:
			if hud.is_map_open():
				hud.close_map()
				player.set_active(true)
				return
			if hud.is_inventory_open():
				hud.close_inventory()
				player.set_active(true)
				return
			_pause()
		elif game_state == GameState.PAUSED:
			_resume()
		return

	if event.is_action_pressed("quick_save") and (game_state == GameState.PLAYING or game_state == GameState.PAUSED):
		world.save_game()
		return
	if event.is_action_pressed("quick_load") and (game_state == GameState.PLAYING or game_state == GameState.PAUSED):
		_load_game()
		return

	if game_state == GameState.DEAD:
		if event.is_action_pressed("interact") or event.is_action_pressed("restart"):
			_respawn()
		return

	if game_state == GameState.WON:
		if event.is_action_pressed("restart"):
			_new_game()
		elif event.is_action_pressed("interact"):
			_after_win_continue()
		return

	if game_state != GameState.PLAYING:
		return

	if event.is_action_pressed("inventory"):
		_toggle_inventory()
	elif event.is_action_pressed("map"):
		_toggle_map()
	elif event.is_action_pressed("skip_time"):
		world.day_night.skip()
		world.message.emit("HORA AVANÇADA — %s" % world.day_night.clock_text())
	elif event.is_action_pressed("interact"):
		player.try_interact()


func _process(_delta: float) -> void:
	if _shot_frames > 0:
		_shot_frames -= 1
		if _shot_frames == 0:
			_capture_shot()


# --- playtest ---------------------------------------------------------------

var _playtest_failures := 0


func _playtest_check(condition: bool, label: String) -> void:
	if condition:
		print("  OK   ", label)
	else:
		_playtest_failures += 1
		print("  FAIL ", label)


func _wait_physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _wait_frames(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## Ponto mais baixo da geometria visível (AABB de cada malha em espaço global).
## Os testes de apoio usam a geometria real, não metadados, para pegar modelos
## que ficaram sem `base_offset` ou com a origem fora da base.
func _visual_bottom(node: Node3D) -> float:
	var bottom := INF
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var box := mi.get_aabb()
			for corner in 8:
				var local := box.position + Vector3(
					box.size.x if corner & 1 else 0.0,
					box.size.y if corner & 2 else 0.0,
					box.size.z if corner & 4 else 0.0)
				bottom = minf(bottom, (mi.global_transform * local).y)
		for child in cur.get_children():
			stack.append(child)
	return bottom


## Maior altura de terreno sob a pegada do prop, em coordenadas verdadeiras
## (o floating origin desloca x/z do que é renderizado, não do terreno).
func _max_ground_under(node: Node3D, half: Vector2) -> float:
	var true_pos := node.global_position + world._origin_offset
	var highest := -INF
	for gz in 5:
		for gx in 5:
			var sx := true_pos.x + (float(gx) / 4.0 - 0.5) * 2.0 * half.x
			var sz := true_pos.z + (float(gz) / 4.0 - 0.5) * 2.0 * half.y
			highest = maxf(highest, world.field.height_at(sx, sz))
	return highest


## Testa o fluxo jogável completo sem interação humana: nascer, coletar os
## núcleos sorteados para a semente, ativar a máquina, salvar/carregar e
## deslocar a origem.
func _run_playtest() -> void:
	game_state = GameState.PLAYING
	hud.hide_overlay()
	hud.close_inventory()
	player.set_active(true)
	# A IA é suspensa: os teletestes não devem depender de combate.
	world.set_seekers_active(false)
	await _wait_physics(45)

	print("[spawn]")
	_playtest_check(viewport.size == Vector2i(426, 240),
		"resolução interna fixa em 426×240 (%s)" % viewport.size)
	_playtest_check(player.is_on_floor(), "jogador pousa no terreno")
	print("  pos=%s terreno=%.2f" % [
		player.global_position,
		world.field.height_at(player.global_position.x, player.global_position.z)
	])
	_playtest_check(player.global_position.y > world.water_y(), "spawn acima da água")
	_playtest_check(not player.flashlight.visible, "lanterna começa desligada")
	_playtest_check(player.flashlight.light_energy >= 7.5 and player.flashlight.spot_range >= 45.0,
		"lanterna reforçada (energia %.1f, alcance %.0f m)" % [
			player.flashlight.light_energy, player.flashlight.spot_range])
	_playtest_check(player.weapon != null and player.weapon.get_child_count() >= 3,
		"pistola em primeira pessoa montada")
	_playtest_check(not player.has_weapon() and not player.weapon.visible,
		"jogador começa desarmado")
	_playtest_check(world.state.inventory.count("celula") == GameWorld.START_CELLS,
		"munição inicial vazia (%d)" % world.state.inventory.count("celula"))
	_playtest_check(hud._scrap_label.text == "CARGA 0",
		"painel esconde MUNIÇÃO sem arma (%s)" % hud._scrap_label.text)
	_playtest_check(world.cfg.load_radius == 2, "raio de carregamento = 2")
	_playtest_check(world.chunks.chunks.size() == 25, "25 chunks carregados (%d)" % world.chunks.chunks.size())
	var true_pos: Vector3 = player.global_position + world._origin_offset
	var center_coord := Vector2i(
		floori(true_pos.x / world.cfg.chunk_size),
		floori(true_pos.z / world.cfg.chunk_size)
	)
	_playtest_check(world.chunks._grid_complete(center_coord), "grade de chunks completa")

	print("[pistola coletável]")
	hud.nav.set_focus(false)
	hud.nav._objective_peek = false
	_playtest_check(not hud.nav.reticle_visible(), "mira não aparece sem arma")
	_playtest_check(world._weapon_pickup != null and is_instance_valid(world._weapon_pickup),
		"pistola instanciada perto do spawn")
	if world._weapon_pickup != null:
		var pickup_pos: Vector3 = world._weapon_pickup.global_position
		var stand := pickup_pos + Vector3(2.1, 0.0, 1.6)
		stand.y = world.field.height_at(stand.x, stand.z) + 0.45
		player.teleport(stand)
		await _wait_physics(4)
		_aim(player, pickup_pos)
		await _wait_physics(2)
		player.try_interact()
		await _wait_physics(3)
	_playtest_check(world.state.has_weapon and player.has_weapon(),
		"pistola equipada ao coletar")
	_playtest_check(world.state.inventory.count("celula") == GameWorld.START_AMMO,
		"pistola entrega %d de munição (%d)" % [
			GameWorld.START_AMMO, world.state.inventory.count("celula")])
	_playtest_check(world._weapon_pickup == null, "item da pistola removido do mundo")
	_playtest_check(world.state.is_collected(GameWorld.WEAPON_PICKUP_KEY),
		"coleta da pistola marcada no save")
	_playtest_check(hud._scrap_label.text.begins_with("CARGA ") and "MUNIÇÃO" in hud._scrap_label.text,
		"painel mostra CARGA e MUNIÇÃO com a arma (%s)" % hud._scrap_label.text)
	hud.nav.set_focus(false)
	hud.nav._objective_peek = false
	_playtest_check(hud.nav.reticle_visible(), "mira aparece com a pistola em punho")

	print("[streaming de chunks]")
	# Caminha em passos contínuos por vários chunks, atravessando o floating
	# origin, e confirma que a grade de 25 chunks acompanha o jogador.
	var stream_ok := true
	var stream_detail := ""
	var stream_shift := 0.0
	var walk_true := player.global_position + world._origin_offset
	var origin_start: Vector3 = world._origin_offset
	for step in 44:
		walk_true.x += world.cfg.chunk_size * 0.25
		walk_true.z += world.cfg.chunk_size * 0.125
		walk_true.y = world.field.height_at(walk_true.x, walk_true.z) + 1.0
		player.teleport(world._to_local(walk_true))
		await _wait_physics(4)
		await _wait_frames(16)
		stream_shift = maxf(stream_shift, (world._origin_offset - origin_start).length())
		var expected := Vector2i(
			floori(walk_true.x / world.cfg.chunk_size),
			floori(walk_true.z / world.cfg.chunk_size)
		)
		var followed := world.chunks.current_coord == expected
		var complete := world.chunks._grid_complete(expected)
		if not followed or not complete:
			stream_ok = false
			stream_detail = "passo %d: esperado %s, atual %s, completo=%s" % [
				step, expected, world.chunks.current_coord, complete]
			break
	# Volta ao spawn para o resto do playtest.
	var spawn_back: Vector3 = world._spawn_position()
	player.teleport(world._to_local(spawn_back))
	world.chunks.warmup(spawn_back)
	await _wait_physics(4)
	_playtest_check(stream_ok,
		"25 chunks acompanham o jogador em 44 passos (%s)" % stream_detail)
	_playtest_check(stream_shift > 100.0,
		"streaming atravessou o floating origin (%.0f m)" % stream_shift)

	var initial_targets: Array[Dictionary] = world.navigation_targets()
	_playtest_check(initial_targets.size() >= 8,
		"navegação lista máquina, 3 cavernas e %d núcleos (%d)" % [
			world.state.total_cores, initial_targets.size()])
	_playtest_check(world.state.total_cores >= GameWorld.MIN_TOTAL_CORES
			and world.state.total_cores <= GameWorld.MAX_TOTAL_CORES,
		"total de núcleos sorteado dentro do intervalo (%d)" % world.state.total_cores)
	_playtest_check(world._cores.size() == world.state.total_cores,
		"plano do mundo e estado usam o mesmo total (%d)" % world.state.total_cores)
	_playtest_check(world.caves.size() == 3, "3 cavernas planejadas (%d)" % world.caves.size())

	print("[hud]")
	_playtest_check(hud.get_parent() == self,
		"HUD desenha na janela raiz, fora do SubViewport")
	_playtest_check($Retro.material is ShaderMaterial,
		"post-process PSX aplicado somente ao mundo")
	_playtest_check(hud._ui_group is CanvasGroup and hud._ui_group.material is ShaderMaterial,
		"UI recebe passe PSX próprio via CanvasGroup")
	var status_panel: Panel = hud._status_panel
	var status_right := hud._status_label.position.x + hud._status_label.size.x
	_playtest_check(hud._status_label.get_theme_font_size("font_size") >= 6,
		"status do HUD usa fonte legível (6 px)")
	_playtest_check(status_panel.size.x - status_right >= 4.0,
		"status SEGURO respeita a margem do painel (%.0f px)" % (status_panel.size.x - status_right))
	_playtest_check(hud._health_label.get_theme_font_size("font_size") >= 6,
		"rótulos do painel usam fonte legível (6 px)")
	var health_label_right := hud._health_label.position.x + hud._health_label.get_minimum_size().x
	_playtest_check(health_label_right < hud._health_value.position.x,
		"rótulo de integridade não colide com o valor")
	_playtest_check(hud._health_value.position.y + hud._health_value.size.y <= 23.0,
		"valor de integridade fica acima da barra")
	_playtest_check(hud._scrap_label.position.y + hud._scrap_label.get_minimum_size().y <= status_panel.size.y - 2.0,
		"linha de carga fica dentro do painel")
	var load_text := hud._scrap_label.text
	hud._scrap_label.text = "CARGA 99 | MUNIÇÃO 99"
	var load_width := hud._scrap_label.get_minimum_size().x
	hud._scrap_label.text = load_text
	_playtest_check(hud._scrap_label.position.x + load_width <= status_panel.size.x - 4.0,
		"linha CARGA | MUNIÇÃO cabe no painel (%.0f px)" % load_width)
	var nav: NavHUD = hud.nav
	nav.set_focus(false)
	nav._objective_peek = false
	_playtest_check(nav.reticle_visible(), "mira da pistola visível em jogo")
	nav.set_focus(true)
	_playtest_check(nav.reticle_visible(), "mira continua ao mirar uma interação")
	nav.set_focus(false)
	nav._objective_peek = true
	_playtest_check(nav.reticle_visible(), "mira aparece durante a leitura de objetivo (Q)")
	nav._objective_peek = false
	var map_far := nav.map_origin_for(Vector3(480.0, 0.0, 320.0))
	_playtest_check(map_far != nav.map_origin_for(Vector3.ZERO),
		"mapa acompanha a posição do jogador")
	_playtest_check(nav.map_span_for(Vector2.ZERO) >= 300.0, "mapa cobre os alvos distantes")

	print("[inimigo e props importados]")
	_playtest_check(world.seeker_count() >= 6, "seekers instanciados (%d)" % world.seeker_count())
	_playtest_check(world.surface_seeker() != null, "seeker de superfície existe")
	_playtest_check(world.cave_seeker() != null, "seeker da caverna existe")
	var cave_seekers := 0
	for entry in world.caves:
		for seeker_node in world._seekers:
			if is_instance_valid(seeker_node) and seeker_node.cave_index == int(entry["index"]):
				cave_seekers += 1
	_playtest_check(cave_seekers == world.caves.size(),
		"uma criatura por caverna (%d)" % cave_seekers)
	var cave_lifts := 0
	for entry in world.caves:
		var lift: Node3D = entry.get("lift")
		if lift != null and is_instance_valid(lift):
			cave_lifts += 1
	_playtest_check(cave_lifts == world.caves.size(), "elevador em cada caverna (%d)" % cave_lifts)
	_playtest_check(world.seeker_active_count() == 0, "IA suspensa no playtest")
	_playtest_check(world.seeker_danger_level() == 0.0, "sem perigo com IA suspensa")
	var prefab_count := get_tree().get_nodes_in_group("prefab_props").size()
	_playtest_check(prefab_count > 20, "props importados no mundo (%d)" % prefab_count)
	var grounded: Array[Node] = get_tree().get_nodes_in_group("grounded_props")
	var floating := 0
	var worst_float := 0.0
	for node in grounded:
		if not node.has_meta("visual_base_y") or not node.has_meta("ground_min"):
			continue
		var clearance := float(node.get_meta("visual_base_y")) - float(node.get_meta("ground_min"))
		if clearance > 0.01:
			floating += 1
			worst_float = maxf(worst_float, clearance)
	_playtest_check(grounded.size() >= 12, "props rasteiros registrados (%d)" % grounded.size())
	_playtest_check(floating == 0,
		"nenhum prop flutua sobre o terreno (pior %.2f m)" % worst_float)

	# A checagem acima usa metadados do posicionamento. Esta mede a geometria
	# visível de verdade: a base do modelo não pode ficar acima do ponto mais
	# alto do terreno sob a pegada. Em coordenadas verdadeiras, porque o
	# floating origin já deslocou o mundo renderizado.
	var measured_float := 0
	var worst_measured := 0.0
	for node in grounded:
		if not node is Node3D:
			continue
		var n := node as Node3D
		var bottom := _visual_bottom(n)
		if bottom == INF:
			continue
		var id := str(n.get_meta("asset_id", str(n.name).trim_prefix("Prop_")))
		var half := AssetLibrary.footprint(id, 1.0)
		var gap := bottom - _max_ground_under(n, half)
		if gap > 0.05:
			measured_float += 1
			worst_measured = maxf(worst_measured, gap)
	_playtest_check(measured_float == 0,
		"geometria dos props assenta no terreno (pior %.2f m)" % worst_measured)

	# Caixas de colisão: qualquer modelo sólido usado nos pools de chunk ou na
	# arquitetura precisa de entrada em `AssetLibrary.COLLISION`. Sem ela,
	# `spawn(..., collide=true)` simplesmente não cria corpo estático e o
	# jogador atravessa o objeto.
	var solid_ids := ["pillar", "wall", "barrel", "barrel_b", "crate", "wood_crate",
		"cardboard", "pipe", "pipe_corner", "pipe_short", "concrete_block",
		"planter", "cactus", "screen", "lamp", "wall_2", "wall_half", "window_1",
		"window_2", "floor_1", "floor_2", "bed", "sofa", "chair", "table",
		"coffee_table", "shelf", "cabinet", "wardrobe", "tv_table", "toilet"]
	var missing_collision: Array[String] = []
	for id in solid_ids:
		if AssetLibrary.collision_size(id) == Vector3.ZERO:
			missing_collision.append(id)
	_playtest_check(missing_collision.is_empty(),
		"props sólidos têm caixa de colisão (%s)" % ", ".join(missing_collision))

	var chunk_props := 0
	var chunk_bodies := 0
	for node in get_tree().get_nodes_in_group("prefab_props"):
		var parent := node.get_parent()
		if parent == null or not str(parent.name).begins_with("Chunk_"):
			continue
		var id := str(node.get_meta("asset_id", str(node.name).trim_prefix("Prop_")))
		if not solid_ids.has(id):
			continue
		chunk_props += 1
		if parent.get_node_or_null("PropBody_%s" % id) != null:
			chunk_bodies += 1
	_playtest_check(chunk_props > 0 and chunk_bodies == chunk_props,
		"props de chunk têm corpo estático (%d/%d)" % [chunk_bodies, chunk_props])

	print("[estruturas]")
	_playtest_check(world.structures.size() == 4,
		"4 estruturas planejadas (%d)" % world.structures.size())
	var built_structures := 0
	var ramps := 0
	for entry in world.structures:
		var node: Node3D = entry.get("node")
		if node != null and is_instance_valid(node) and node.get_child_count() >= 8:
			built_structures += 1
		if node != null and node.get_node_or_null("StairRamp") != null:
			ramps += 1
	_playtest_check(built_structures == 4,
		"casas, prédio e ruína instanciados (%d)" % built_structures)
	var structure_modules := get_tree().get_nodes_in_group("structures").size()
	_playtest_check(structure_modules > 60,
		"módulos arquitetônicos no mundo (%d)" % structure_modules)
	_playtest_check(ramps == 1, "prédio de dois pavimentos tem rampa (%d)" % ramps)

	# Módulos de térreo (paredes, pisos, portas e escada) precisam nascer na
	# base da estrutura. Andares superiores e telhados são elevados de propósito.
	const GROUND_MODULES := ["floor_1", "floor_2", "wall_2", "wall_half",
		"window_1", "window_2", "doorway_2", "stairs_wood"]
	var module_float := 0
	var worst_module := 0.0
	for node in get_tree().get_nodes_in_group("structures"):
		if not node is Node3D:
			continue
		var n := node as Node3D
		var id := str(n.get_meta("asset_id", str(n.name).trim_prefix("Prop_")))
		if not GROUND_MODULES.has(id):
			continue
		var parent := n.get_parent()
		if parent == null or not parent is Node3D:
			continue
		var base_y := (parent as Node3D).global_position.y
		var bottom := _visual_bottom(n)
		if bottom == INF or bottom > base_y + 0.9:
			continue
		var gap := bottom - base_y
		if gap > 0.12:
			module_float += 1
			worst_module = maxf(worst_module, gap)
	_playtest_check(module_float == 0,
		"módulos de térreo assentam na estrutura (pior %.2f m)" % worst_module)

	print("[base da máquina]")
	var slab_min := INF
	var slab_max := -INF
	for gz in 5:
		for gx in 5:
			var sx := world.machine_pos.x + (float(gx) / 4.0 - 0.5) * 11.0
			var sz := world.machine_pos.z + (float(gz) / 4.0 - 0.5) * 11.0
			var h := world.field.height_at(sx, sz)
			slab_min = minf(slab_min, h)
			slab_max = maxf(slab_max, h)
	_playtest_check(slab_max - slab_min <= 0.20 and absf(slab_max - world.machine_pos.y) <= 0.20,
		"terreno achatado sob a laje da máquina (variação %.2f m)" % (slab_max - slab_min))
	var structure_base_gap := 0.0
	for entry in world.structures:
		var center: Vector2 = entry["center"]
		structure_base_gap = maxf(structure_base_gap,
			absf(world.field.height_at(center.x, center.y) - float(entry["height"])))
	_playtest_check(structure_base_gap <= 0.01,
		"estruturas assentadas no terreno achatado (%.2f m)" % structure_base_gap)

	print("[vegetação]")
	var veg_nodes: Array[Node] = get_tree().get_nodes_in_group("vegetation")
	var silhouettes := {}
	var missing_material := 0
	for node in veg_nodes:
		if node is not MeshInstance3D:
			continue
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or mesh_node.material_override == null:
			missing_material += 1
		silhouettes[str(mesh_node.get_meta("kind", "?"))] = true
	var veg_floating := 0
	var worst_veg := 0.0
	for node in veg_nodes:
		if not node.has_meta("visual_base_y") or not node.has_meta("ground_min"):
			continue
		var clearance := float(node.get_meta("visual_base_y")) - float(node.get_meta("ground_min"))
		if clearance > 0.01:
			veg_floating += 1
			worst_veg = maxf(worst_veg, clearance)
	_playtest_check(veg_nodes.size() >= 120,
		"vegetação instanciada nos 25 chunks (%d)" % veg_nodes.size())
	var library_kinds := 0
	for kind in ["tree_a", "tree_b", "bush", "fern", "rock_small", "rock_large",
			"stump", "log", "mushroom"]:
		if VegetationLibrary.has_kind(kind):
			library_kinds += 1
	_playtest_check(library_kinds == 9, "9 silhuetas na biblioteca (%d)" % library_kinds)
	_playtest_check(silhouettes.size() >= 4,
		"silhuetas de vegetação no mundo (%d: %s)" % [silhouettes.size(), ", ".join(silhouettes.keys())])
	_playtest_check(missing_material == 0,
		"toda vegetação tem malha e material (%d sem)" % missing_material)
	_playtest_check(veg_floating == 0,
		"nenhuma vegetação flutua (pior %.2f m)" % worst_veg)

	# A grama nasceu de três triângulos enormes. O tufo atual precisa ter
	# lâminas segmentadas e baixas o bastante para não virar uma cerca.
	var grass_mesh: ArrayMesh = world.chunks._grass_mesh
	var grass_box := grass_mesh.get_aabb()
	_playtest_check(grass_box.size.y > 0.7 and grass_box.size.y < 1.25,
		"tufo de grama fino e baixo (altura %.2f m)" % grass_box.size.y)
	_playtest_check(grass_mesh.surface_get_array_len(0) >= 120,
		"grama com lâminas segmentadas (%d vértices)" % grass_mesh.surface_get_array_len(0))

	print("[lore]")
	var lore_found := 0
	var lore_unreadable := 0
	for entry in world._lore_sites:
		var marker: Node3D = entry.get("node")
		if marker == null or not is_instance_valid(marker):
			continue
		lore_found += 1
		var site_pos: Vector3 = entry["position"]
		# 2,2 m na diagonal cabe no raio de leitura mesmo com desnível.
		var stand := Vector3(site_pos.x + 1.6, 0.0, site_pos.z + 1.6)
		stand.y = world.field.height_at(stand.x, stand.z) + 0.5
		player.teleport(world._to_local(stand))
		await _wait_physics(3)
		_aim(player, marker.global_position)
		player.try_interact()
		await _wait_frames(2)
		var opened := hud.is_lore_open()
		var archived := world.state.is_collected(str(entry.get("read_key", "")))
		if not opened or not archived or hud._lore_title.text != str(entry["title"]):
			lore_unreadable += 1
			print("  FAIL registro %s (aberto=%s arquivado=%s)" % [
				str(entry["id"]), opened, archived])
		hud.close_lore()
		player.set_active(true)
	_playtest_check(lore_found == 5, "5 registros de lore instanciados (%d)" % lore_found)
	_playtest_check(lore_unreadable == 0, "todos os registros abrem e são arquivados")

	print("[animações do seeker]")
	var seeker := world.surface_seeker()
	var anim_names: Array = []
	if seeker != null and seeker._anim != null:
		anim_names = seeker._anim.get_animation_list()
	var missing_anims := 0
	for expected in ["Idle", "Walk", "Run", "Alert", "Attack_Left", "Attack_Right", "Death", "Hit"]:
		if not anim_names.has(expected):
			missing_anims += 1
			print("  falta animação ", expected)
	_playtest_check(seeker != null and seeker._anim != null,
		"seeker usa AnimationPlayer importado")
	_playtest_check(missing_anims == 0,
		"8 animações do seeker disponíveis (%d)" % anim_names.size())
	_playtest_check(seeker != null and seeker.animation_name() == "Idle",
		"seeker inicia em Idle")
	if seeker != null:
		seeker.set_active(true)
		await _wait_physics(6)
		_playtest_check(seeker.animation_name() != "",
			"locomoção mantém uma animação ativa (%s)" % seeker.animation_name())
		seeker.set_active(false)

	print("[pistola]")
	if seeker != null:
		var cells_before: int = world.state.inventory.count("celula")
		var shots := 0
		var stunned := false
		for attempt in 3:
			var angle := TAU * float(attempt) / 3.0
			var stand_true: Vector3 = seeker.home + Vector3(cos(angle) * 3.0, 0.0, sin(angle) * 3.0)
			stand_true.y = world.field.height_at(stand_true.x, stand_true.z) + 0.5
			player.teleport(world._to_local(stand_true))
			await _wait_physics(3)
			_aim(player, world._to_local(seeker.home) + Vector3(0.0, 1.25, 0.0))
			await _wait_physics(2)
			shots += 1
			var fired: bool = world.fire_stun(player.camera.global_position,
				-player.camera.global_transform.basis.z)
			await _wait_physics(1)
			if fired and seeker.is_stunned():
				stunned = true
				break
		_playtest_check(stunned, "pistola atordoa o seeker sem matá-lo")
		_playtest_check(world.state.inventory.count("celula") == cells_before - shots,
			"cada disparo consome uma munição (%d/%d)" % [
				cells_before - world.state.inventory.count("celula"), shots])

	print("[suportes dos encaixes]")
	var socket_supports := 0
	for i in world.state.total_cores:
		var support := world._machine_node.get_node_or_null("SocketSupport_%d" % i)
		if support != null and str(support.get_meta("fixture", "")) == "socket_support":
			socket_supports += 1
	_playtest_check(socket_supports == world.state.total_cores,
		"%d pedestais sob os encaixes (%d)" % [world.state.total_cores, socket_supports])

	print("[núcleos]")
	var cores: Array = []
	for entry in world._cores:
		var core_node: Node3D = entry.get("node")
		if core_node != null and is_instance_valid(core_node):
			cores.append({"key": str(entry["key"]), "position": core_node.global_position})
	_playtest_check(cores.size() == world.state.total_cores,
		"%d núcleos planejados" % world.state.total_cores)
	for core in cores:
		# `core_node.global_position` já é a coordenada renderizada/local;
		# convertê-la de novo subtrairia a origem duas vezes depois do
		# floating origin.
		var core_pos: Vector3 = core["position"]
		player.teleport(core_pos + Vector3(0.0, -0.55, 0.0))
		await _wait_physics(4)
		_aim(player, core_pos)
		player.try_interact()
		await _wait_physics(3)
		_playtest_check(world.state.is_collected(str(core["key"])), "núcleo coletado: %s" % str(core["key"]))
	_playtest_check(world.state.cores_collected == world.state.total_cores,
		"contador de núcleos = %d" % world.state.total_cores)
	_playtest_check(world.state.inventory.count("nucleo") == world.state.total_cores,
		"%d núcleos no inventário" % world.state.total_cores)

	print("[máquina e vitória]")
	# Fica dentro do raio de interação mesmo quando o terreno ao redor da
	# máquina é mais baixo: a distância é medida até o centro elevado dela.
	var machine_stand: Vector3 = world.machine_pos + Vector3(0.0, 0.0, 6.0)
	machine_stand.y = world.field.height_at(machine_stand.x, machine_stand.z) + 0.4
	player.teleport(world._to_local(machine_stand))
	await _wait_physics(5)
	_face(player, world.machine_pos + Vector3(0.0, 2.0, 0.0))
	player.try_interact()
	await _wait_physics(3)
	_playtest_check(game_state == GameState.WON,
		"máquina reativada com os %d núcleos" % world.state.total_cores)

	print("[save/load]")
	world.save_game(false)
	var saved_seed: int = world.state.world_seed
	_playtest_check(world.has_save(), "arquivo de save existe")
	_playtest_check(world.load_game(), "save carregado e mundo reconstruído")
	await _wait_physics(5)
	_playtest_check(world.state.world_seed == saved_seed, "semente restaurada")
	_playtest_check(world.state.cores_collected == world.state.total_cores, "núcleos restaurados")
	_playtest_check(world.state.inventory.count("nucleo") == world.state.total_cores, "inventário restaurado")
	_playtest_check(world.state.has_weapon and player.has_weapon(),
		"pistola continua equipada após o load")
	_playtest_check(world._weapon_pickup == null, "pistola não reaparece no mundo após o load")
	_playtest_check(world.chunks.chunks.size() == 25, "25 chunks recarregados após load")

	print("[floating origin]")
	var before: Vector3 = world._origin_offset
	var far := Vector3(1500.0, 0.0, 0.0)
	far.y = world.field.height_at(far.x, far.z) + 0.6
	player.teleport(far)
	await _wait_physics(4)
	await _wait_frames(3)
	var shifted: Vector3 = world._origin_offset - before
	_playtest_check(shifted.length() > 100.0, "origem flutuante deslocou (%.0f m)" % shifted.length())
	var true_now: Vector3 = player.global_position + world._origin_offset
	_playtest_check(absf(true_now.x - far.x) < 1.0, "posição verdadeira preservada")
	var seeker_after_shift := world.surface_seeker()
	if seeker_after_shift != null:
		_playtest_check(
			seeker_after_shift.global_position.distance_to(seeker_after_shift.home_local()) < 40.0,
			"seeker mantém a casa após floating origin"
		)
		seeker_after_shift.set_active(true)
		await _wait_physics(8)
		_playtest_check(
			seeker_after_shift.global_position.distance_to(seeker_after_shift.home_local()) < 3.0,
			"seeker dormente fica ancorado após floating origin"
		)
		seeker_after_shift.set_active(false)

	print("[elevador após floating origin]")
	var expected_surface: Vector3 = world._surface_exit_position(world.caves[0])
	world._use_lift(0)
	await _wait_physics(4)
	var lift_true: Vector3 = player.global_position + world._origin_offset
	_playtest_check(lift_true.distance_to(expected_surface) < 1.5, "elevador retorna à superfície correta")
	_playtest_check(
		world.world_root.position.is_equal_approx(-world._origin_offset),
		"world_root mantém o deslocamento"
	)

	print("[respawn após floating origin]")
	var expected_spawn: Vector3 = world._spawn_position()
	world.respawn_player()
	await _wait_physics(30)
	var respawn_true: Vector3 = player.global_position + world._origin_offset
	_playtest_check(respawn_true.distance_to(expected_spawn) < 2.0, "respawn volta ao spawn correto")
	_playtest_check(is_equal_approx(world.state.health, 100.0), "vida restaurada no respawn")
	var spawn_coord := Vector2i(
		floori(expected_spawn.x / world.cfg.chunk_size),
		floori(expected_spawn.z / world.cfg.chunk_size)
	)
	_playtest_check(world.chunks._grid_complete(spawn_coord), "chunks do spawn reconstruídos")
	_playtest_check(world.state.inventory.count("nucleo") == world.state.total_cores, "inventário preservado após respawn")

	print("[navegação e telas]")
	var targets: Array[Dictionary] = world.navigation_targets()
	_playtest_check(targets.size() >= 4, "alvos de navegação após coleta (%d)" % targets.size())
	var has_machine := false
	var cave_entries := 0
	for target in targets:
		if str(target["kind"]) == "machine":
			has_machine = true
		elif str(target["kind"]) == "cave":
			cave_entries += 1
	_playtest_check(has_machine and cave_entries == world.caves.size(),
		"máquina e %d cavernas aparecem no mapa" % cave_entries)
	_playtest_check(not world.is_player_underground(), "jogador na superfície fora da caverna")
	hud.show_title(world.state.world_seed, world.has_save())
	_playtest_check(hud.menu.visible, "tela de título abre")
	var title_labels: Array[String] = []
	for button in hud.menu._buttons:
		title_labels.append(button.text)
	_playtest_check(title_labels.size() >= 3 and title_labels[0].contains("SAVE")
		and title_labels[2].contains("SESSÃO"),
		"título diferencia o save da sessão atual")
	hud.menu.open_seed_dialog(20251107)
	_playtest_check(hud.menu.is_seed_dialog_open(), "diálogo de semente abre")
	hud.menu._seed_input.text = "abc"
	hud.menu._confirm_seed()
	_playtest_check(hud.menu.is_seed_dialog_open(), "semente inválida é rejeitada")
	hud.menu._close_seed_dialog()
	_playtest_check(not hud.menu.is_seed_dialog_open(), "diálogo de semente fecha")
	hud.show_pause(world.has_save(), AudioDirector.enabled)
	_playtest_check(hud.menu.visible, "tela de pausa abre")
	_playtest_check(hud.menu._telemetry_panel.visible, "pausa mostra telemetria")
	_playtest_check(hud.menu._telemetry_grid.get_child_count() == 10, "telemetria tem 5 linhas")
	await _wait_frames(1)
	var actions_height := hud.menu._buttons_box.get_combined_minimum_size().y
	var actions_room := hud.menu._menu_panel.size.y - 14.0
	_playtest_check(actions_height <= actions_room,
		"sete ações da pausa cabem no painel (%.0f/%.0f px)" % [actions_height, actions_room])
	_playtest_check(InputMap.has_action("peek"), "tecla Q registra o objetivo")
	_playtest_check(InputMap.has_action("fullscreen"), "tecla F11 alterna a tela cheia")
	var footer_label: Label = hud.menu._footer
	var footer_font := footer_label.get_theme_font("font")
	var footer_size := footer_label.get_theme_font_size("font_size")
	var footer_w := 0.0
	for line in footer_label.text.split("\n"):
		footer_w = maxf(footer_w, footer_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, footer_size).x)
	_playtest_check(footer_w + 24.0 <= 426.0, "controles da pausa cabem na tela (%.0f px)" % footer_w)

	print("[mouse]")
	var clicked := {"id": ""}
	hud.menu.action.connect(func(id: String) -> void:
		if clicked["id"] == "":
			clicked["id"] = id
	)
	await _wait_frames(2)
	var mouse_button: Button = hud.menu._buttons[0]
	var button_center := mouse_button.get_global_rect().get_center()
	var window_point: Vector2 = get_viewport().get_final_transform() * button_center
	var motion := InputEventMouseMotion.new()
	motion.position = window_point
	motion.global_position = window_point
	get_viewport().push_input(motion)
	await _wait_frames(1)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	press.position = window_point
	press.global_position = window_point
	get_viewport().push_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	get_viewport().push_input(release)
	await _wait_frames(2)
	_playtest_check(str(clicked["id"]) == "resume", "clique de mouse aciona o menu")

	_last_unhandled_mouse = Vector2.ZERO
	var look := InputEventMouseMotion.new()
	look.relative = Vector2(120.0, 0.0)
	look.position = window_point
	look.global_position = window_point
	get_viewport().push_input(look)
	await _wait_frames(1)
	_playtest_check(absf(_last_unhandled_mouse.x) > 1.0,
		"mouse continua chegando à câmera depois do clique")

	hud.show_death()
	_playtest_check(hud.menu.visible, "tela de morte abre")
	hud.show_victory()
	_playtest_check(hud.menu.visible, "tela de vitória abre")
	hud.hide_overlay()

	print("[áudio]")
	var audio_ids := ["step_0", "step_1", "step_2", "step_water", "jump", "land", "splash",
		"pickup", "core", "interact", "damage", "save", "load", "victory", "death",
		"machine", "ui_move", "ui_select", "ui_back", "ui_deny",
		"seeker_rumble", "seeker_alert", "seeker_hit", "pistol_shot", "pistol_impact"]
	var missing_audio := 0
	for audio_id in audio_ids:
		if not AudioDirector.has_stream(audio_id):
			missing_audio += 1
	_playtest_check(missing_audio == 0, "todos os efeitos sonoros sintetizados (%d)" % audio_ids.size())
	AudioDirector.set_enabled(false)
	_playtest_check(not AudioDirector.enabled, "som pode ser desligado")
	AudioDirector.set_enabled(true)
	_playtest_check(AudioDirector.enabled, "som pode ser religado")

	print("[dia/noite]")
	world.day_night.set_time(0.5)
	_playtest_check(world.day_night.clock_text() == "12:00", "relógio marca 12:00")
	_playtest_check(world.day_night.phase() == "DIA", "meio-dia é DIA")
	world.day_night.set_time(0.02)
	_playtest_check(world.day_night.phase() == "NOITE", "madrugada é NOITE")
	var before_time := world.day_night.time_of_day
	world.day_night.skip()
	_playtest_check(absf(world.day_night.time_of_day - before_time) > 0.05, "T avança o relógio")
	world.day_night.set_time(DayNightCycle.START_TIME)

	print("[água]")
	var water_spot := Vector2(99999.0, 99999.0)
	for ring in 50:
		var radius := 20.0 + ring * 30.0
		for step in 36:
			var angle := TAU * float(step) / 36.0
			var wx := cos(angle) * radius
			var wz := sin(angle) * radius
			if world.field.height_at(wx, wz) < world.water_y() - 2.5:
				water_spot = Vector2(wx, wz)
				break
		if water_spot.x < 90000.0:
			break
	_playtest_check(water_spot.x < 90000.0, "ponto de água encontrado (nível %.1f m)" % world.water_y())
	if water_spot.x < 90000.0:
		var dive := Vector3(water_spot.x, world.water_y() - 2.2, water_spot.y)
		player.teleport(world._to_local(dive))
		world.chunks.warmup(dive)
		await _wait_physics(75)
		var true_dive: Vector3 = player.global_position + world._origin_offset
		_playtest_check(true_dive.y > world.water_y() - 1.7, "jogador flutua com a cabeça fora d'água")
		_playtest_check(world.state.health < 100.0, "água tóxica drena integridade")

	print("--- %d falha(s) ---" % _playtest_failures)
	print("PLAYTEST: ", "OK" if _playtest_failures == 0 else "FALHOU")
	get_tree().quit(0 if _playtest_failures == 0 else 1)


# --- screenshot / debug -----------------------------------------------------

func _start_shot_mode() -> void:
	game_state = GameState.PLAYING
	hud.hide_overlay()
	player.set_active(false)
	_free_mouse()
	if _shot_mode == "title":
		_show_title()
		_shot_frames = 40
		return
	if _shot_mode == "seed":
		_show_title()
		hud.menu.open_seed_dialog(_seed)
		_shot_frames = 40
		return
	if _shot_mode == "pause":
		_pause()
		_shot_frames = 40
		return
	match _shot_mode:
		"cave":
			var cells := world.cave.cells_by_distance()
			if not cells.is_empty():
				var deepest: Dictionary = cells[0]
				var pos: Vector3 = deepest["position"] + Vector3(0.0, 0.4, 0.0)
				player.teleport(pos)
				world.chunks.warmup(pos)
				_face(player, world.cave.entrance_world())
		"machine":
			var pos := _ground_view(world.machine_pos + Vector3(15.0, 0.0, 15.0), 0.5)
			player.teleport(pos)
			world.chunks.warmup(pos)
			_face(player, world.machine_pos + Vector3(0.0, 6.0, 0.0))
		"entrance":
			var pos := _ground_view(Vector3(world.cave_entrance.x + 16.0, 0.0, world.cave_entrance.y + 16.0), 1.2)
			player.teleport(pos)
			world.chunks.warmup(pos)
			_face(player, Vector3(world.cave_entrance.x, world.cave_rim_y, world.cave_entrance.y))
		"wide":
			var pos := _ground_view(world.machine_pos + Vector3(58.0, 0.0, 58.0), 1.0)
			player.teleport(pos)
			world.chunks.warmup(pos)
			_face(player, world.machine_pos + Vector3(0.0, 6.0, 0.0))
		"seeker":
			var seeker := world.surface_seeker()
			if seeker != null:
				seeker.set_physics_process(false)
				var pos := _ground_view(seeker.home + Vector3(0.0, 0.0, 12.0), 0.6)
				player.teleport(pos)
				world.chunks.warmup(pos)
				_face(player, seeker.global_position + Vector3(0.0, 1.3, 0.0))
			else:
				var pos := world._spawn_position()
				player.teleport(pos)
				world.chunks.warmup(pos)
				_face(player, world.machine_pos + Vector3(0.0, 5.0, 0.0))
		"blackhole":
			var pos := world._spawn_position()
			player.teleport(pos)
			world.chunks.warmup(pos)
			_aim(player, player.camera.global_position + Vector3(-0.42, 0.58, -0.70) * 100.0)
		"lore":
			var site: Dictionary = world._lore_sites[0] if not world._lore_sites.is_empty() else {}
			var marker: Node3D = site.get("node")
			var target := world.machine_pos
			if marker != null:
				target = world._to_true(marker.global_position)
			var pos := _ground_view(target + Vector3(3.2, 0.0, 3.2), 0.6)
			player.teleport(world._to_local(pos))
			world.chunks.warmup(pos)
			if marker != null:
				_face(player, marker.global_position)
			hud.show_lore(str(site.get("title", "REGISTRO")), str(site.get("body", "")))
		"house":
			if not world.structures.is_empty():
				var entry: Dictionary = world.structures[0]
				var center: Vector2 = entry["center"]
				var focus := Vector3(center.x, float(entry["height"]) + 1.2, center.y)
				var pos := _ground_view(Vector3(center.x, 0.0, center.y) + Vector3(0.0, 0.0, 15.0), 0.7)
				player.teleport(pos)
				world.chunks.warmup(pos)
				_face(player, focus)
		"weapon":
			var pickup: Node3D = world._weapon_pickup
			if pickup != null:
				var target := world._to_true(pickup.global_position)
				var pos := _ground_view(target + Vector3(2.6, 0.0, 2.2), 0.7)
				player.teleport(world._to_local(pos))
				world.chunks.warmup(pos)
				_aim(player, pickup.global_position)
			elif not world.structures.is_empty():
				var entry: Dictionary = world.structures[0]
				player.set_armed(true)
				var center: Vector2 = entry["center"]
				var pos := _ground_view(Vector3(center.x, 0.0, center.y) + Vector3(0.0, 0.0, 15.0), 0.7)
				player.teleport(pos)
				world.chunks.warmup(pos)
				_face(player, Vector3(center.x, float(entry["height"]) + 1.4, center.y))
			player.set_armed(true)
			# A captura precisa refletir o estado de quem já pegou a pistola:
			# a HUD só mostra MUNIÇÃO depois que a arma está em punho.
			world.state.set_has_weapon(true)
			if world.state.inventory.count(ChunkBuilder.CELL_ID) == 0:
				world.state.inventory.add_item(ChunkBuilder.CELL_ID, GameWorld.START_AMMO)
		_:
			var pos := world._spawn_position()
			player.teleport(pos)
			world.chunks.warmup(pos)
			_face(player, world.machine_pos + Vector3(0.0, 5.0, 0.0))

	match _shot_mode:
		"day":
			world.day_night.set_time(0.46)
		"dusk":
			world.day_night.set_time(0.785)
		"night":
			world.day_night.set_time(0.96)
		"blackhole":
			world.day_night.set_time(0.96)
		"map":
			hud.nav.map_open = true
		"inventory":
			hud.toggle_inventory()
		"objective":
			world.day_night.set_time(0.46)
			hud.nav.force_peek = true
	_shot_frames = 40


func _ground_view(target: Vector3, lift: float) -> Vector3:
	var pos := target
	pos.y = maxf(world.field.height_at(pos.x, pos.z), world.water_y()) + lift
	return pos


func _face(from: Player, target: Vector3) -> void:
	var dir := target - from.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		return
	dir = dir.normalized()
	from.rotation.y = atan2(-dir.x, -dir.z)


func _aim(from: Player, target: Vector3) -> void:
	var dir := target - from.camera.global_position
	if dir.length_squared() < 0.0001:
		return
	var flat := Vector2(dir.x, dir.z)
	if flat.length() > 0.001:
		from.rotation.y = atan2(-dir.x, -dir.z)
	from.head.rotation.x = asin(clampf(dir.normalized().y, -1.0, 1.0))


func _capture_shot() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	var path := "res://screenshots/%s_%d.png" % [_shot_mode, _seed]
	image.save_png(path)
	print("SHOT: ", path)
	get_tree().quit()


func _capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _free_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Alterna tela cheia sem mudar a resolução interna: o SubViewport continua em
## 426×240 e o conjunto é escalado com letterbox pelo stretch do projeto.
func _toggle_fullscreen() -> void:
	if _is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		var usable := DisplayServer.screen_get_usable_rect()
		DisplayServer.window_set_position(
			usable.position + (usable.size - Vector2i(1280, 720)) / 2
		)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	call_deferred("_refresh_display_overlay")


func _refresh_display_overlay() -> void:
	if hud == null or hud.menu == null or hud.menu.is_seed_dialog_open():
		return
	if game_state == GameState.PAUSED:
		hud.show_pause(world.has_save(), AudioDirector.enabled, _is_fullscreen())
	elif game_state == GameState.TITLE:
		hud.show_title(_seed, world.has_save(), _is_fullscreen())
