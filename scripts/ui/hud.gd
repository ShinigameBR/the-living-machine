class_name GameHUD
extends CanvasLayer
## HUD de jogo e telas de estado. Lê o WorldState por eventos; nunca é fonte
## de dados. A navegação (objetivo e mapa) lê o mundo apenas para desenhar.

signal menu_action(id: String)
signal new_world_requested(seed: int)

const TEXT := Color(0.80, 0.81, 0.76)
const ACCENT := Color(0.88, 0.70, 0.36)
const DIM := Color(0.62, 0.65, 0.57)
const DANGER := Color(0.82, 0.32, 0.24)
const WARN := Color(0.85, 0.55, 0.25)
const CYAN := Color(0.55, 0.88, 0.82)
const PANEL_BG := Color(0.022, 0.031, 0.025, 0.92)
const PANEL_LINE := Color(0.36, 0.42, 0.34, 0.55)

const HEALTH_BAR_WIDTH := 84.0

var state: WorldState
var world: GameWorld

var _ui_group: CanvasGroup
var _root: Control
var _status_panel: Panel
var _scrap_label: Label
var _status_label: Label
var _health_fill: ColorRect
var _health_label: Label
var _health_value: Label
var _prompt_panel: Panel
var _prompt_key_panel: Panel
var _prompt_key: Label
var _prompt_label: Label
var _toast_panel: Panel
var _toast_label: Label
var _inventory_panel: Control
var _inventory_grid: GridContainer
var _inventory_title: Label
var _inventory_summary: Label
var _inventory_open := false
var _lore_panel: Panel
var _lore_title: Label
var _lore_body: Label
var _lore_hint: Label
var _lore_open := false
var _toast_tween: Tween
var _damage_flash: ColorRect
var _damage_tween: Tween
var _last_health := 100.0
var _flashlight_state := true
var _flashlight_initialized := false
var _stamina_panel: Panel
var _stamina_fill: ColorRect
var _stamina_label: Label

var nav: NavHUD
var menu: MenuScreen


func _ready() -> void:
	layer = 10
	_build()


func bind(game_world: GameWorld) -> void:
	world = game_world
	state = game_world.state
	state.inventory_changed.connect(_on_inventory_changed)
	_on_inventory_changed()
	set_health(state.health)
	nav.bind(game_world)


func _build() -> void:
	# A interface inteira passa por um CanvasGroup com um pós-process PSX
	# reduzido: dither, quantização e scanlines discretas sem perder a
	# legibilidade dos textos, e sem tocar no mundo 3D.
	_ui_group = CanvasGroup.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ui_psx.gdshader")
	_ui_group.material = material
	add_child(_ui_group)

	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_group.add_child(_root)
	var viewport := get_viewport()
	if viewport != null:
		viewport.size_changed.connect(_fit_root)
	_fit_root()

	_build_status()
	_build_stamina()
	_build_prompt()
	_build_toast()
	_build_inventory()
	_build_lore()
	_build_damage_flash()

	nav = NavHUD.new()
	_root.add_child(nav)

	menu = MenuScreen.new()
	menu.action.connect(func(id: String) -> void: menu_action.emit(id))
	menu.seed_confirmed.connect(func(seed: int) -> void: new_world_requested.emit(seed))
	_root.add_child(menu)
	menu.visible = false


## O CanvasGroup é um Node2D, portanto o Control raiz não resolve âncoras
## contra a janela. A área lógica é aplicada manualmente.
func _fit_root() -> void:
	if _root == null:
		return
	var rect := get_viewport().get_visible_rect()
	_root.position = Vector2.ZERO
	_root.size = rect.size


# --- status ----------------------------------------------------------------

func _build_status() -> void:
	var panel := _panel(Vector2(4, 4), Vector2(96, 42))
	_status_panel = panel
	_root.add_child(panel)

	var accent := ColorRect.new()
	accent.color = ACCENT
	accent.position = Vector2(0, 0)
	accent.size = Vector2(2, 42)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(accent)

	var system_label := _pos_label("STATUS", 6, 6, 2, DIM)
	panel.add_child(system_label)
	system_label.size = Vector2(30, 9)

	_status_label = _pos_label("SEGURO", 6, 46, 2, CYAN)
	panel.add_child(_status_label)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.size = Vector2(44, 9)

	_health_label = _pos_label("INTEGRIDADE", 6, 6, 12, DIM)
	panel.add_child(_health_label)
	_health_label.size = Vector2(44, 9)
	_health_value = _pos_label("100", 7, 54, 10, ACCENT)
	panel.add_child(_health_value)
	_health_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_health_value.size = Vector2(36, 11)

	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.035, 0.045, 0.035, 0.95)
	bar_bg.position = Vector2(6, 23)
	bar_bg.size = Vector2(HEALTH_BAR_WIDTH, 4)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bar_bg)

	_health_fill = ColorRect.new()
	_health_fill.color = ACCENT
	_health_fill.position = Vector2(7, 24)
	_health_fill.size = Vector2(HEALTH_BAR_WIDTH - 2.0, 2)
	_health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_health_fill)

	_scrap_label = _pos_label("CARGA 0", 6, 6, 29, TEXT)
	panel.add_child(_scrap_label)
	_scrap_label.size = Vector2(84, 9)


func _build_prompt() -> void:
	_prompt_panel = _panel(Vector2.ZERO, Vector2(216, 17))
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.offset_left = -108.0
	_prompt_panel.offset_right = 108.0
	_prompt_panel.offset_top = 172.0
	_prompt_panel.offset_bottom = 189.0
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)

	var accent := ColorRect.new()
	accent.color = ACCENT
	accent.position = Vector2(0, 0)
	accent.size = Vector2(2, 17)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(accent)

	_prompt_key_panel = Panel.new()
	_prompt_key_panel.position = Vector2(7, 3)
	_prompt_key_panel.size = Vector2(15, 11)
	_prompt_key_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_style := StyleBoxFlat.new()
	key_style.bg_color = Color(0.09, 0.11, 0.09, 0.95)
	key_style.border_color = Color(0.62, 0.67, 0.55, 0.8)
	key_style.set_border_width_all(1)
	_prompt_key_panel.add_theme_stylebox_override("panel", key_style)
	_prompt_panel.add_child(_prompt_key_panel)

	_prompt_key = _pos_label("E", 6, 0, 0, ACCENT)
	_prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_key.size = Vector2(15, 10)
	_prompt_key_panel.add_child(_prompt_key)

	_prompt_label = _pos_label("", 6, 28, 4, TEXT)
	_prompt_label.size = Vector2(180, 10)
	_prompt_panel.add_child(_prompt_label)


func _build_toast() -> void:
	_toast_panel = _panel(Vector2.ZERO, Vector2(236, 15))
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -118.0
	_toast_panel.offset_right = 118.0
	_toast_panel.offset_top = 192.0
	_toast_panel.offset_bottom = 207.0
	_toast_panel.modulate.a = 0.0
	_root.add_child(_toast_panel)

	var accent := ColorRect.new()
	accent.color = ACCENT
	accent.position = Vector2(0, 0)
	accent.size = Vector2(2, 15)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(accent)

	_toast_label = _pos_label("", 6, 12, 3, ACCENT)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.size = Vector2(212, 10)
	_toast_panel.add_child(_toast_label)


func _build_inventory() -> void:
	_inventory_panel = Control.new()
	_inventory_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inventory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory_panel.visible = false
	_root.add_child(_inventory_panel)

	var bg := ColorRect.new()
	bg.color = Color(0.010, 0.015, 0.012, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory_panel.add_child(bg)

	var frame := _panel(Vector2.ZERO, Vector2(280, 132))
	frame.anchor_left = 0.5
	frame.anchor_top = 0.5
	frame.anchor_right = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -140.0
	frame.offset_top = -66.0
	frame.offset_right = 140.0
	frame.offset_bottom = 66.0
	_inventory_panel.add_child(frame)

	var accent := ColorRect.new()
	accent.color = ACCENT
	accent.position = Vector2(0, 0)
	accent.size = Vector2(280, 2)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(accent)

	_inventory_title = _pos_label("CARGA DO NÓMADE", 8, 10, 6, ACCENT)
	frame.add_child(_inventory_title)

	var slots := _pos_label("12 SLOTS", 5, 206, 7, DIM)
	slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slots.size = Vector2(64, 8)
	frame.add_child(slots)

	frame.add_child(_pos_label("MUNIÇÃO ALIMENTA A PISTOLA  ·  SUCATA REPARA  ·  NÚCLEO ABRE A MÁQUINA", 5, 10, 19, DIM))

	var divider := ColorRect.new()
	divider.color = Color(0.40, 0.46, 0.38, 0.5)
	divider.position = Vector2(10, 28)
	divider.size = Vector2(260, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(divider)

	_inventory_grid = GridContainer.new()
	_inventory_grid.columns = 4
	_inventory_grid.position = Vector2(12, 32)
	_inventory_grid.add_theme_constant_override("h_separation", 4)
	_inventory_grid.add_theme_constant_override("v_separation", 4)
	frame.add_child(_inventory_grid)

	var footer := ColorRect.new()
	footer.color = Color(0.40, 0.46, 0.38, 0.35)
	footer.position = Vector2(10, 112)
	footer.size = Vector2(260, 1)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(footer)

	_inventory_summary = _pos_label("", 6, 10, 116, TEXT)
	frame.add_child(_inventory_summary)

	var close := _pos_label("[TAB ou Esc] FECHAR", 5, 104, 117, DIM)
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close.size = Vector2(70, 8)
	frame.add_child(close)


func _build_lore() -> void:
	_lore_panel = _panel(Vector2.ZERO, Vector2(320, 148))
	_lore_panel.anchor_left = 0.5
	_lore_panel.anchor_top = 0.5
	_lore_panel.anchor_right = 0.5
	_lore_panel.anchor_bottom = 0.5
	_lore_panel.offset_left = -160.0
	_lore_panel.offset_top = -74.0
	_lore_panel.offset_right = 160.0
	_lore_panel.offset_bottom = 74.0
	_lore_panel.visible = false
	_root.add_child(_lore_panel)

	var accent := ColorRect.new()
	accent.color = ACCENT
	accent.position = Vector2.ZERO
	accent.size = Vector2(320, 2)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lore_panel.add_child(accent)

	_lore_title = _pos_label("", 8, 10, 10, ACCENT)
	_lore_title.size = Vector2(300, 12)
	_lore_panel.add_child(_lore_title)

	_lore_panel.add_child(_pos_label("REGISTRO RECUPERADO", 5, 10, 25, DIM))

	var divider := ColorRect.new()
	divider.color = Color(0.40, 0.46, 0.38, 0.5)
	divider.position = Vector2(10, 35)
	divider.size = Vector2(300, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lore_panel.add_child(divider)

	_lore_body = _make_label("", 6, TEXT)
	_lore_body.position = Vector2(10, 42)
	_lore_body.size = Vector2(300, 88)
	_lore_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_panel.add_child(_lore_body)

	_lore_hint = _pos_label("[E] FECHAR REGISTRO", 5, 10, 132, DIM)
	_lore_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lore_hint.size = Vector2(300, 8)
	_lore_panel.add_child(_lore_hint)


func _build_stamina() -> void:
	_stamina_panel = _panel(Vector2(0, 0), Vector2(132, 16))
	_stamina_panel.anchor_left = 0.5
	_stamina_panel.anchor_right = 0.5
	_stamina_panel.anchor_top = 0.5
	_stamina_panel.anchor_bottom = 0.5
	_stamina_panel.offset_left = -66.0
	_stamina_panel.offset_right = 66.0
	_stamina_panel.offset_top = 18.0
	_stamina_panel.offset_bottom = 34.0
	_stamina_panel.visible = false
	_root.add_child(_stamina_panel)

	_stamina_label = _pos_label("FÔLEGO", 5, 6, 1, DIM)
	_stamina_panel.add_child(_stamina_label)

	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(6, 9)
	bar_bg.size = Vector2(120, 4)
	bar_bg.color = Color(0.08, 0.10, 0.08, 1.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_panel.add_child(bar_bg)

	_stamina_fill = ColorRect.new()
	_stamina_fill.position = Vector2(6, 9)
	_stamina_fill.size = Vector2(120, 4)
	_stamina_fill.color = Color(0.72, 0.72, 0.52, 0.95)
	_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_panel.add_child(_stamina_fill)


func _update_stamina() -> void:
	if world == null or world.player == null or _stamina_panel == null:
		return
	var p = world.player
	var stamina_v: float = float(p.stamina)
	var max_stamina: float = float(p.STAMINA_MAX)
	var ratio := clampf(stamina_v / maxf(1.0, max_stamina), 0.0, 1.0)
	var show_below: float = float(p.STAMINA_SHOW_BELOW)
	var exhausted := bool(p._stamina_exhausted)
	var tired := stamina_v <= show_below or exhausted
	_stamina_panel.visible = tired and menu != null and not menu.visible
	_stamina_fill.size.x = 120.0 * ratio
	_stamina_fill.color = DANGER if exhausted else (WARN if ratio < 0.35 else Color(0.72, 0.72, 0.52, 0.95))
	_stamina_label.text = "SEM FÔLEGO" if exhausted else "FÔLEGO"


func _build_damage_flash() -> void:
	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_flash.color = DANGER
	_damage_flash.modulate.a = 0.0
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_damage_flash)


func _panel(position_value: Vector2, size_value: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = position_value
	panel.size = size_value
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_LINE
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _pos_label(text: String, font_size: int, x: float, y: float, color: Color) -> Label:
	var label := _make_label(text, font_size, color)
	label.position = Vector2(x, y)
	return label


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.uppercase = true
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.02, 0.9))
	label.add_theme_constant_override("outline_size", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	return label


# --- atualizações ----------------------------------------------------------

func _process(_delta: float) -> void:
	_update_stamina()
	if world == null or state == null:
		return
	if _status_label != null:
		_status_label.text = status_text()
		_status_label.add_theme_color_override("font_color", status_color())


func status_text() -> String:
	if world == null:
		return "SEGURO"
	var danger := world.seeker_danger_level()
	if danger > 0.55:
		return "PERIGO"
	if danger > 0.15:
		return "ALERTA"
	return "SEGURO"


func status_color() -> Color:
	if world == null:
		return CYAN
	var danger := world.seeker_danger_level()
	if danger > 0.55:
		return DANGER
	if danger > 0.15:
		return WARN
	return CYAN


func true_position() -> Vector3:
	if world == null or world.player == null or not world.player.is_inside_tree():
		return Vector3.ZERO
	return world.player.global_position + world._origin_offset


func set_seed(_seed_value: int) -> void:
	pass


func set_health(value: float) -> void:
	var previous := _last_health
	_last_health = value
	var ratio := clampf(value / 100.0, 0.0, 1.0)
	_health_fill.size.x = (HEALTH_BAR_WIDTH - 2.0) * ratio
	if ratio < 0.3:
		_health_fill.color = DANGER
	elif ratio < 0.6:
		_health_fill.color = Color(0.85, 0.55, 0.25)
	else:
		_health_fill.color = ACCENT
	_health_label.text = "INTEGRIDADE"
	_health_value.text = "%d" % int(round(value))
	_health_value.add_theme_color_override("font_color", DANGER if ratio < 0.3 else ACCENT)
	if value < previous - 3.0:
		_flash_damage(clampf((previous - value) / 28.0, 0.16, 0.42))


func _flash_damage(strength: float) -> void:
	if _damage_flash == null:
		return
	if _damage_tween != null and _damage_tween.is_valid():
		_damage_tween.kill()
	_damage_flash.modulate.a = strength
	_damage_tween = create_tween()
	_damage_tween.tween_property(_damage_flash, "modulate:a", 0.0, 0.5)


func set_flashlight(on: bool) -> void:
	if not _flashlight_initialized:
		_flashlight_initialized = true
		_flashlight_state = on
		return
	if on == _flashlight_state:
		return
	_flashlight_state = on
	show_toast("LANTERNA %s" % ("LIGADA" if on else "DESLIGADA"))


func set_prompt(text: String) -> void:
	var has_prompt := text.strip_edges() != ""
	if nav != null:
		nav.set_focus(has_prompt)
	if not has_prompt:
		_prompt_panel.visible = false
		return
	_prompt_panel.visible = true
	var has_key := text.begins_with("[E]")
	_prompt_key_panel.visible = has_key
	var clean := text
	if has_key:
		clean = text.substr(3).strip_edges()
	_prompt_label.text = clean
	_prompt_label.position.x = 28.0 if has_key else 8.0
	_prompt_label.size.x = 180.0 if has_key else 200.0


func show_toast(text: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = text
	_toast_panel.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.7)


func toggle_inventory() -> void:
	_inventory_open = not _inventory_open
	_inventory_panel.visible = _inventory_open
	if nav != null and not nav.map_open:
		nav.visible = not _inventory_open
	if _inventory_open:
		_refresh_inventory()


func is_inventory_open() -> bool:
	return _inventory_open


func close_inventory() -> void:
	_inventory_open = false
	_inventory_panel.visible = false
	if nav != null and not nav.map_open:
		nav.visible = true


# --- lore ------------------------------------------------------------------

## Painel de leitura. A HUD só desenha; a leitura em si é registrada no
## WorldState e sobrevive ao save.
func show_lore(title: String, body: String) -> void:
	if _lore_panel == null:
		return
	_lore_open = true
	_lore_title.text = title
	_lore_body.text = body
	_lore_panel.visible = true
	_lore_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_lore_panel, "modulate:a", 1.0, 0.16)


func close_lore() -> void:
	_lore_open = false
	if _lore_panel != null:
		_lore_panel.visible = false
		_lore_panel.modulate.a = 1.0


func is_lore_open() -> bool:
	return _lore_open


func close_map() -> void:
	if nav != null:
		nav.map_open = false


func is_map_open() -> bool:
	return nav != null and nav.map_open


func _on_inventory_changed() -> void:
	if _scrap_label != null and state != null:
		_scrap_label.text = _load_line()
	if _inventory_open:
		_refresh_inventory()


## Linha compacta do painel. "CARGA" é a sucata acumulada; a munição só
## aparece depois que o jogador pega a pistola.
func _load_line() -> String:
	var text := "CARGA %d" % state.inventory.count("sucata")
	if state.has_weapon:
		text += " | MUNIÇÃO %d" % state.inventory.count("celula")
	return text


func _refresh_inventory() -> void:
	if _inventory_grid == null or state == null:
		return
	for child in _inventory_grid.get_children():
		_inventory_grid.remove_child(child)
		child.queue_free()
	var cells := state.inventory.count("celula")
	var scrap := state.inventory.count("sucata")
	var cores := state.inventory.count("nucleo")
	_inventory_summary.text = "MUNIÇÃO %d  ·  SUCATA %d  ·  NÚCLEOS %d/%d" % [
		cells, scrap, cores, state.total_cores]
	for index in state.inventory.slots.size():
		var slot = state.inventory.slots[index]
		_inventory_grid.add_child(_make_slot(index, slot))


func _make_slot(index: int, slot) -> Panel:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(61, 23)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	var filled: bool = not slot.is_empty()
	style.bg_color = Color(0.045, 0.058, 0.047, 0.95) if filled else Color(0.025, 0.033, 0.027, 0.72)
	style.border_color = Color(0.32, 0.37, 0.30) if filled else Color(0.14, 0.17, 0.14)
	style.set_border_width_all(1)
	if filled and str(slot["id"]) == "nucleo":
		style.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.75)
		style.border_width_left = 2
	panel.add_theme_stylebox_override("panel", style)

	var number := _pos_label("%02d" % (index + 1), 4, 3, 1, Color(0.40, 0.45, 0.38))
	panel.add_child(number)

	if not filled:
		var empty := _pos_label("LIVRE", 5, 3, 10, Color(0.30, 0.34, 0.29))
		panel.add_child(empty)
		return panel

	var item_id := str(slot["id"])
	var item_name := "SUCATA"
	if item_id == "nucleo":
		item_name = "NÚCLEO"
	elif item_id == "celula":
		item_name = "MUNIÇÃO"
	var item_label := _pos_label(item_name, 6, 3, 9, TEXT)
	panel.add_child(item_label)
	var count := _pos_label("x%d" % int(slot["count"]), 6, 40, 9, DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.size = Vector2(18, 8)
	panel.add_child(count)
	if item_id == "nucleo":
		item_label.add_theme_color_override("font_color", CYAN)
	return panel


# --- telas -----------------------------------------------------------------

## Linhas exibidas no painel de telemetria da pausa. A HUD de jogo evita
## mostrar tudo o tempo todo; estes dados ficam disponíveis quando o jogador
## interrompe a exploração.
func _telemetry() -> Array:
	var cycle := "—"
	if world != null and world.day_night != null:
		cycle = "%s  %s" % [world.day_night.phase(), world.day_night.clock_text()]
	var underground := world != null and world.is_player_underground()
	var cores := state.cores_collected if state != null else 0
	var total := state.total_cores if state != null else WorldState.DEFAULT_TOTAL_CORES
	var pos := true_position()
	return [
		{"label": "STATUS", "value": status_text(), "color": status_color()},
		{"label": "NÚCLEOS", "value": "%d/%d" % [cores, total],
			"color": CYAN if cores >= total else ACCENT},
		{"label": "CICLO", "value": cycle, "color": ACCENT},
		{"label": "CAMADA", "value": "SUBTERRÂNEO" if underground else "SUPERFÍCIE",
			"color": CYAN if underground else TEXT},
		{"label": "POSIÇÃO", "value": "X %+.0f  Z %+.0f  Y %+.0f" % [pos.x, pos.z, pos.y],
			"color": TEXT},
	]


func show_title(seed_value: int, has_save: bool, fullscreen_on: bool = false) -> void:
	close_inventory()
	close_map()
	close_lore()
	_set_gameplay_visible(false)
	var buttons := []
	if has_save:
		buttons.append({"id": "load", "label": "RETOMAR ÚLTIMO SAVE", "primary": true})
		buttons.append({"id": "seed_dialog", "label": "NOVA EXPEDIÇÃO (SEMENTE)"})
		buttons.append({"id": "start", "label": "CONTINUAR SESSÃO ATUAL"})
	else:
		buttons.append({"id": "start", "label": "INICIAR EXPEDIÇÃO", "primary": true})
		buttons.append({"id": "seed_dialog", "label": "ESCOLHER SEMENTE"})
	buttons.append({"id": "fullscreen",
		"label": "TELA CHEIA: %s" % ("LIGADA" if fullscreen_on else "DESLIGADA")})
	buttons.append({"id": "quit", "label": "SAIR"})
	menu.show_screen({
		"eyebrow": "TERMINAL DE BORDO // NÓMADE",
		"title_a": "THE LIVING",
		"title_b": "MACHINE",
		"subtitle": "EXPLORAÇÃO PROCEDURAL · MEGAESTRUTURA VIVA",
		"quote": "Ela ainda respira sob o concreto. Núcleos foram arrancados do coração da máquina. Alguns caíram na escuridão.",
		"objective": "ENCONTRE OS NÚCLEOS E REATIVE A MÁQUINA.",
		"buttons": buttons,
		"footer": "WASD MOVER · SHIFT CORRER · E INTERAGIR · F LUZ · CLIQUE ATURDIR · TAB CARGA · M MAPA · Q OBJETIVO · ESC PAUSA",
		"seed": seed_value,
		"accent": ACCENT,
	})
	menu.visible = true


func show_pause(has_save: bool, sound_on: bool = true, fullscreen_on: bool = false) -> void:
	close_inventory()
	close_map()
	close_lore()
	_set_gameplay_visible(false)
	var buttons := [{"id": "resume", "label": "RETOMAR", "primary": true}]
	buttons.append({"id": "save", "label": "SALVAR PROGRESSO"})
	if has_save:
		buttons.append({"id": "load", "label": "CARREGAR SAVE"})
	buttons.append({"id": "toggle_sound", "label": "SOM: %s" % ("LIGADO" if sound_on else "DESLIGADO")})
	buttons.append({"id": "fullscreen",
		"label": "TELA CHEIA: %s" % ("LIGADA" if fullscreen_on else "DESLIGADA")})
	buttons.append({"id": "title", "label": "VOLTAR AO TÍTULO"})
	buttons.append({"id": "quit", "label": "SAIR"})
	menu.show_screen({
		"eyebrow": "SISTEMA SUSPENSO // O MUNDO CONTINUA",
		"title_a": "PAUSA",
		"title_b": "",
		"subtitle": "A MÁQUINA AGUARDA SEU RETORNO.",
		"telemetry": _telemetry(),
		"buttons": buttons,
		"footer": "WASD MOVER · SHIFT CORRER · ESPAÇO PULAR · E INTERAGIR · F11 TELA CHEIA\nF LUZ · TAB CARGA · M MAPA · Q OBJETIVO · T HORA · F5 SALVAR · F9 CARREGAR · ESC RETOMAR",
		"seed": int(state.world_seed) if state != null else 0,
		"accent": ACCENT,
	})
	menu.visible = true


func show_death() -> void:
	close_inventory()
	close_map()
	close_lore()
	_set_gameplay_visible(false)
	menu.show_screen({
		"eyebrow": "AVARIA CRÍTICA // PROTOCOLO DE RETORNO",
		"title_a": "STATUS",
		"title_b": "MORTO",
		"title_b_size": 22,
		"subtitle": "O CORPO RETORNA À MÁQUINA. A CARGA PERMANECE.",
		"body": "A integridade chegou a zero. A expedição recomeça no núcleo central, mas tudo o que foi coletado continua com você.",
		"buttons": [
			{"id": "respawn", "label": "TENTAR DE NOVO", "primary": true},
			{"id": "title", "label": "VOLTAR AO TÍTULO"},
			{"id": "quit", "label": "SAIR"},
		],
		"footer": "A MORTE CUSTA TEMPO E DISTÂNCIA, NÃO PROGRESSO.",
		"seed": int(state.world_seed) if state != null else 0,
		"accent": DANGER,
	})
	menu.visible = true


func show_victory() -> void:
	close_inventory()
	close_map()
	close_lore()
	_set_gameplay_visible(false)
	menu.show_screen({
		"eyebrow": "MÁQUINA ONLINE // FIM DO PROTÓTIPO",
		"title_a": "A MÁQUINA",
		"title_b": "DESPERTA",
		"subtitle": "OS NÚCLEOS GIRAM. ALGO IMENSO SE MOVE SOB O CONCRETO.",
		"body": "O coração volta a pulsar e o céu noturno se inclina sobre a megaestrutura. A expedição está concluída.",
		"buttons": [
			{"id": "after_win", "label": "CONTINUAR EXPLORANDO", "primary": true},
			{"id": "seed_dialog", "label": "NOVA EXPEDIÇÃO (SEMENTE)"},
			{"id": "quit", "label": "SAIR"},
		],
		"footer": "OBRIGADO POR JOGAR  ·  O CICLO CONTINUA",
		"seed": int(state.world_seed) if state != null else 0,
		"accent": CYAN,
	})
	menu.visible = true


func hide_overlay() -> void:
	menu.hide_screen()
	_set_gameplay_visible(true)


func _set_gameplay_visible(value: bool) -> void:
	for child in _root.get_children():
		if child == menu:
			continue
		child.visible = value
	if value:
		_prompt_panel.visible = false
		_inventory_panel.visible = _inventory_open
		_lore_panel.visible = _lore_open
