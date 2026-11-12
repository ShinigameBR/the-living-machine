class_name NavHUD
extends Control
## Indicador de objetivo e mapa. Durante o jogo nada ocupa a tela: a seta e a
## distância só aparecem enquanto o jogador segura a tecla de objetivo. O mapa
## completo continua disponível em [M].

const TEXT := Color(0.82, 0.83, 0.78)
const ACCENT := Color(0.90, 0.72, 0.38)
const CYAN := Color(0.55, 0.90, 0.84)
const DIM := Color(0.46, 0.51, 0.46)
const DANGER := Color(0.86, 0.36, 0.26)
const YELLOW := Color(0.88, 0.80, 0.42)
const BG := Color(0.018, 0.026, 0.022, 0.86)
const GRID := Color(0.32, 0.38, 0.31, 0.30)

const MAP_TEX_RES := 108
const MAP_SNAP := 32.0
const MAP_SPANS: Array[float] = [300.0, 450.0, 650.0, 850.0, 1000.0]
const RETICLE := Color(0.88, 0.88, 0.80)
const RETICLE_DARK := Color(0.008, 0.012, 0.009, 0.78)

var world: GameWorld
var state: WorldState
var map_open := false
## Usado apenas pelos screenshots automatizados para registrar a mira com a
## leitura de objetivo aberta.
var force_peek := false

var _font: Font
var _focus := false
var _targets: Array[Dictionary] = []
var _player_true := Vector3.ZERO
var _heading := 0.0
var _objective_peek := false

var _map_texture: ImageTexture
var _map_seed := -1
var _map_span := 0.0
var _map_center := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func bind(game_world: GameWorld) -> void:
	world = game_world
	state = game_world.state


func toggle_map() -> void:
	map_open = not map_open


func set_focus(focused: bool) -> void:
	_focus = focused


func _process(_delta: float) -> void:
	if world == null or world.player == null or not world.player.is_inside_tree():
		_objective_peek = false
		return
	_player_true = world.player.global_position + world._origin_offset
	var yaw := world.player.rotation.y
	_heading = fposmod(-rad_to_deg(yaw), 360.0)
	_targets = world.navigation_targets()
	_objective_peek = not map_open and (force_peek or Input.is_action_pressed("peek"))
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	if map_open:
		_draw_map()
		return
	if reticle_visible():
		_draw_reticle()
	if _objective_peek:
		_draw_objective_compass()
		_draw_objective_readout()


## A mira só aparece quando o jogador está armado e mirando algo interativo, ou
## abrindo a leitura de objetivo com Q. Sem arma em punho, um retículo
## permanente sugere uma ação que não existe.
func reticle_visible() -> bool:
	var playing := world != null and world.player != null and world.player.input_enabled \
		and world.player.has_weapon()
	return playing or _focus or _objective_peek


# --- mira central ----------------------------------------------------------

## Mira compacta de quatro cantoneiras: pequena o suficiente para não cobrir o
## mundo, mas com contraste próprio para sobreviver ao upscale em tela cheia.
func _draw_reticle() -> void:
	var center := _reticle_center()
	var color := ACCENT if _focus else RETICLE
	var alpha := 0.96 if _focus else 0.78
	var ink := Color(color.r, color.g, color.b, alpha)
	var spread := 2.0 if _focus else 0.0

	draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), RETICLE_DARK)
	draw_rect(Rect2(center - Vector2(1, 1), Vector2(2, 2)), ink)

	var radius := 7.0 + spread
	var arm := 3.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := center + Vector2(sx * radius, sy * radius)
			draw_line(corner, corner + Vector2(-sx * arm, 0.0), ink, 1.0)
			draw_line(corner, corner + Vector2(0.0, -sy * arm), ink, 1.0)

	draw_arc(center, radius + 2.5, 0.0, TAU, 24,
		Color(color.r, color.g, color.b, 0.16 if _focus else 0.09), 1.0)


# --- bússola de objetivo ---------------------------------------------------

func _draw_objective_compass() -> void:
	var nearest := _nearest_target()
	if nearest.is_empty():
		return
	var np: Vector3 = nearest["position"]
	var d := Vector2(np.x - _player_true.x, np.z - _player_true.z)
	if d.length() < 4.0:
		return
	var bearing := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)
	var rel := _relative_angle(bearing - _heading)
	var rad := deg_to_rad(rel)
	var center := _reticle_center()
	var radius := 25.0
	var dir := Vector2(sin(rad), -cos(rad))
	var side := Vector2(-dir.y, dir.x)
	var color := _target_color(nearest)

	draw_arc(center, radius, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.20), 1.0)
	for index in 8:
		var angle := TAU * float(index) / 8.0
		var tick_dir := Vector2(sin(angle), -cos(angle))
		var inner := center + tick_dir * (radius - 2.0)
		var outer := center + tick_dir * (radius + 1.5)
		draw_line(inner, outer, Color(color.r, color.g, color.b, 0.34), 1.0)

	var base := center + dir * (radius + 3.0)
	var tip := center + dir * (radius + 8.0)
	var arrow := PackedVector2Array([tip, base + side * 4.0, base - side * 4.0])
	draw_colored_polygon(arrow, Color(color.r, color.g, color.b, 0.95))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]),
		Color(0.01, 0.015, 0.01, 0.55), 1.0)


# --- leitura de objetivo ---------------------------------------------------

func _draw_objective_readout() -> void:
	var nearest := _nearest_target()
	if nearest.is_empty():
		return
	var np: Vector3 = nearest["position"]
	var dist := _player_true.distance_to(np)
	var label := str(nearest.get("short", "OBJETIVO"))
	var distance := "AQUI" if dist < 4.0 else "%d M" % int(round(dist))
	var text := "%s  ·  %s" % [label, distance]
	var font_size := 6
	var text_w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pill_w := text_w + 30.0
	var pill_h := 13.0
	var center := _reticle_center()
	var pill := Rect2(center.x - pill_w * 0.5, center.y + 36.0, pill_w, pill_h)
	var color := _target_color(nearest)
	draw_rect(pill, BG, true)
	draw_rect(pill, Color(color.r, color.g, color.b, 0.34), false, 1.0)
	draw_rect(Rect2(pill.position.x, pill.position.y, 2.0, pill_h), color, true)
	_draw_marker(Vector2(pill.position.x + 8.0, pill.position.y + pill_h * 0.5),
		str(nearest["kind"]), color, 2.6, true)
	draw_string(_font, Vector2(pill.position.x + 15.0, pill.position.y + 9.0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT)


func _reticle_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5)


# --- mapa ------------------------------------------------------------------

func _draw_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.010, 0.016, 0.013, 0.965), true)
	var font := _font
	var margin := 10.0

	draw_string(font, Vector2(margin, 15.0), "CARTOGRAFIA DO SETOR  //  [M ou Esc] FECHAR",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ACCENT)
	var seed_text := "SEMENTE %d" % state.world_seed
	var seed_w := font.get_string_size(seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, Vector2(size.x - margin - seed_w, 15.0), seed_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 7, DIM)

	var content_top := 22.0
	var content_bottom := size.y - 24.0
	var map_size := minf(size.x * 0.60, content_bottom - content_top)
	var map_rect := Rect2(margin, content_top, map_size, map_size)
	var panel_rect := Rect2(map_rect.end.x + 8.0, content_top,
		size.x - map_rect.end.x - 18.0, content_bottom - content_top)

	# Escala: o mapa acompanha o jogador (snap de 32 m para não regenerar a
	# textura a cada passo) e cresce em faixas até cobrir os objetivos.
	var origin := map_origin_for(_player_true)
	var span := map_span_for(origin)
	var center := map_rect.position + map_rect.size * 0.5
	var scale := (map_size * 0.5 - 4.0) / span

	_ensure_map_texture(origin, span)
	draw_rect(map_rect, Color(0.03, 0.045, 0.036, 0.92), true)
	if _map_texture != null:
		draw_texture_rect(_map_texture, map_rect.grow(-4.0), false, Color(0.82, 0.90, 0.82, 1.0))
	draw_rect(map_rect, Color(0.40, 0.47, 0.39, 0.65), false, 1.0)

	# Grade de 50 m ancorada nas coordenadas globais.
	var step := 50.0
	var start_x := ceilf((origin.x - span) / step) * step
	var start_z := ceilf((origin.y - span) / step) * step
	var gx := start_x
	while gx <= origin.x + span:
		var x := center.x + (gx - origin.x) * scale
		if x >= map_rect.position.x and x <= map_rect.end.x:
			draw_line(Vector2(x, map_rect.position.y + 1.0), Vector2(x, map_rect.end.y - 1.0), GRID, 1.0)
		gx += step
	var gz := start_z
	while gz <= origin.y + span:
		var y := center.y + (gz - origin.y) * scale
		if y >= map_rect.position.y and y <= map_rect.end.y:
			draw_line(Vector2(map_rect.position.x + 1.0, y), Vector2(map_rect.end.x - 1.0, y), GRID, 1.0)
		gz += step

	# Norte.
	var north := Vector2(map_rect.end.x - 12.0, map_rect.position.y + 11.0)
	draw_line(north + Vector2(0, 4), north + Vector2(0, -4), ACCENT, 1.0)
	draw_colored_polygon(PackedVector2Array([
		north + Vector2(0, -7), north + Vector2(3, -3), north + Vector2(-3, -3)
	]), ACCENT)
	draw_string(font, north + Vector2(-2.5, 12), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, ACCENT)

	# Cruz do centro do setor.
	draw_line(center + Vector2(-4, 0), center + Vector2(4, 0), Color(0.5, 0.54, 0.45, 0.35), 1.0)
	draw_line(center + Vector2(0, -4), center + Vector2(0, 4), Color(0.5, 0.54, 0.45, 0.35), 1.0)

	# Alvos.
	for target in _targets:
		var p: Vector3 = target["position"]
		var at := center + Vector2(p.x - origin.x, p.z - origin.y) * scale
		if not map_rect.grow(-5.0).has_point(at):
			continue
		var kind := str(target["kind"])
		var color := _target_color(target)
		_draw_marker(at, kind, color, 4.6, false)
		var label := str(target.get("short", ""))
		draw_string(font, at + Vector2(8.0, 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, color)

	# Jogador.
	var player_at := center + Vector2(_player_true.x - origin.x, _player_true.z - origin.y) * scale
	if map_rect.grow(-2.0).has_point(player_at):
		var heading_rad := deg_to_rad(_heading)
		var fwd := Vector2(sin(heading_rad), -cos(heading_rad))
		var right := Vector2(-fwd.y, fwd.x)
		draw_colored_polygon(PackedVector2Array([
			player_at + fwd * 7.0, player_at - fwd * 3.0 + right * 4.0,
			player_at - fwd * 1.0, player_at - fwd * 3.0 - right * 4.0,
		]), TEXT)
		draw_arc(player_at, 9.0, 0.0, TAU, 18, Color(0.82, 0.83, 0.78, 0.35), 1.0)
	else:
		var dir := (player_at - center).normalized()
		var edge := center + dir * (map_size * 0.5 - 8.0)
		draw_colored_polygon(PackedVector2Array([
			edge + dir * 5.0, edge + Vector2(-dir.y, dir.x) * 4.0,
			edge - Vector2(-dir.y, dir.x) * 4.0,
		]), TEXT)

	# Barra de escala.
	var bar_m := 25.0
	for candidate in [25.0, 50.0, 100.0, 200.0, 400.0]:
		if candidate * scale <= map_size * 0.42:
			bar_m = candidate
	var bar_px := bar_m * scale
	var bar_start := Vector2(map_rect.position.x + 8.0, map_rect.end.y - 10.0)
	draw_line(bar_start, bar_start + Vector2(bar_px, 0), TEXT, 1.0)
	draw_line(bar_start + Vector2(0, -3), bar_start + Vector2(0, 3), TEXT, 1.0)
	draw_line(bar_start + Vector2(bar_px, -3), bar_start + Vector2(bar_px, 3), TEXT, 1.0)
	draw_string(font, bar_start + Vector2(0, -5), "%d M" % int(bar_m),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 6, TEXT)

	# Painel de alvos.
	draw_rect(panel_rect, Color(0.022, 0.031, 0.025, 0.92), true)
	draw_rect(panel_rect, Color(0.34, 0.40, 0.33, 0.55), false, 1.0)
	draw_rect(Rect2(panel_rect.position.x, panel_rect.position.y, 2.0, panel_rect.size.y), ACCENT, true)
	draw_string(font, panel_rect.position + Vector2(10, 13), "ALVOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ACCENT)
	var count_text := "%d ATIVOS" % _targets.size()
	var count_w := font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
	draw_string(font, Vector2(panel_rect.end.x - 8.0 - count_w, panel_rect.position.y + 13),
		count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, DIM)
	draw_line(panel_rect.position + Vector2(10, 19), Vector2(panel_rect.end.x - 10, panel_rect.position.y + 19), GRID, 1.0)

	var row_y := panel_rect.position.y + 27.0
	var nearest := _nearest_target()
	for target in _targets:
		if row_y + 16.0 > panel_rect.end.y - 8.0:
			break
		var kind := str(target["kind"])
		var color := _target_color(target)
		var p: Vector3 = target["position"]
		var dist := _player_true.distance_to(p)
		var is_nearest := not nearest.is_empty() and str(nearest.get("id", "")) == str(target.get("id", ""))
		if is_nearest:
			draw_rect(Rect2(panel_rect.position.x + 3.0, row_y - 9.0,
				panel_rect.size.x - 6.0, 16.0), Color(color.r, color.g, color.b, 0.10), true)
		_draw_marker(Vector2(panel_rect.position.x + 12.0, row_y), kind, color, 3.6, false)
		var label := str(target.get("short", ""))
		var label_color := TEXT if is_nearest else Color(TEXT.r, TEXT.g, TEXT.b, 0.82)
		draw_string(font, Vector2(panel_rect.position.x + 21.0, row_y + 3.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 7, label_color)
		var dist_text := "%d M" % int(round(dist))
		var dist_w := font.get_string_size(dist_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
		draw_string(font, Vector2(panel_rect.end.x - 8.0 - dist_w, row_y + 3.0), dist_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 6, color)
		if str(target.get("underground", false)):
			draw_circle(Vector2(panel_rect.end.x - 8.0 - dist_w - 6.0, row_y - 1.0), 1.5,
				Color(YELLOW.r, YELLOW.g, YELLOW.b, 0.65))
		row_y += 18.0

	# Rodapé.
	var status_y := size.y - 9.0
	var where := "SUBTERRÂNEO" if world.is_player_underground() else "SUPERFÍCIE"
	draw_string(font, Vector2(margin, status_y), "X %+.0f   Z %+.0f   Y %+.0f" % [
		_player_true.x, _player_true.z, _player_true.y
	], HORIZONTAL_ALIGNMENT_LEFT, -1, 7, TEXT)
	var right := "%s  ·  %s  ·  %s" % [where, world.day_night.phase(), world.day_night.clock_text()]
	var right_w := font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, Vector2(size.x - margin - right_w, status_y), right,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 7, CYAN if world.is_player_underground() else DIM)


## Origem do mapa: acompanha o jogador, arredondada em passos de 32 m para a
## textura de elevação não ser regerada a cada frame.
func map_origin_for(true_pos: Vector3, snap: float = MAP_SNAP) -> Vector2:
	return Vector2(roundf(true_pos.x / snap) * snap, roundf(true_pos.z / snap) * snap)


## Faixa de escala que ainda contém todos os alvos ao redor da origem.
func map_span_for(origin: Vector2) -> float:
	var needed := 300.0
	for target in _targets:
		var p: Vector3 = target["position"]
		needed = maxf(needed, Vector2(p.x - origin.x, p.z - origin.y).length() + 70.0)
	for candidate in MAP_SPANS:
		if candidate >= needed:
			return candidate
	return MAP_SPANS[MAP_SPANS.size() - 1]


func _ensure_map_texture(map_center: Vector2, span: float) -> void:
	if _map_texture != null and _map_seed == state.world_seed \
			and absf(_map_span - span) <= 2.0 and _map_center.distance_squared_to(map_center) < 1.0:
		return
	var res := MAP_TEX_RES
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	for j in res:
		var z := map_center.y + (float(j) / float(res - 1) * 2.0 - 1.0) * span
		for i in res:
			var x := map_center.x + (float(i) / float(res - 1) * 2.0 - 1.0) * span
			heights[j * res + i] = world.field.height_norm(x, z)

	var image := Image.create(res, res, false, Image.FORMAT_RGBA8)
	for j in res:
		var z := map_center.y + (float(j) / float(res - 1) * 2.0 - 1.0) * span
		for i in res:
			var x := map_center.x + (float(i) / float(res - 1) * 2.0 - 1.0) * span
			var h := heights[j * res + i]
			var color := world.field.band_color(world.field.band_for_norm(h), x, z)
			var hl := heights[j * res + maxi(i - 1, 0)]
			var hr := heights[j * res + mini(i + 1, res - 1)]
			var hu := heights[maxi(j - 1, 0) * res + i]
			var hd := heights[mini(j + 1, res - 1) * res + i]
			var shade := clampf(1.0 + (hl - hr) * 6.0 + (hu - hd) * 4.0, 0.58, 1.38)
			image.set_pixel(i, j, Color(
				clampf(color.r * shade, 0.0, 1.0),
				clampf(color.g * shade, 0.0, 1.0),
				clampf(color.b * shade, 0.0, 1.0),
				1.0
			))

	_map_texture = ImageTexture.create_from_image(image)
	_map_span = span
	_map_seed = state.world_seed
	_map_center = map_center


# --- utilidades ------------------------------------------------------------

func _draw_marker(at: Vector2, kind: String, color: Color, radius: float, filled: bool) -> void:
	match kind:
		"machine":
			draw_rect(Rect2(at - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)),
				color, filled)
			if not filled:
				draw_rect(Rect2(at - Vector2(radius * 0.34, radius * 0.34),
					Vector2(radius * 0.68, radius * 0.68)), color, true)
		"cave":
			var points := PackedVector2Array([
				at + Vector2(0.0, -radius - 1.0),
				at + Vector2(radius + 0.5, radius),
				at + Vector2(-radius - 0.5, radius),
			])
			draw_colored_polygon(points, color)
			if not filled:
				draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]),
					Color(color.r, color.g, color.b, 0.55), 1.0)
		_:
			var diamond := PackedVector2Array([
				at + Vector2(0.0, -radius - 1.0),
				at + Vector2(radius + 0.5, 0.0),
				at + Vector2(0.0, radius + 1.0),
				at + Vector2(-radius - 0.5, 0.0),
			])
			draw_colored_polygon(diamond, color)
			draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]),
				Color(color.r, color.g, color.b, 0.95), 1.0)


func _target_color(target: Dictionary) -> Color:
	match str(target.get("kind", "")):
		"machine":
			return ACCENT
		"cave":
			return YELLOW
		_:
			return CYAN


func _relative_angle(value: float) -> float:
	return wrapf(value, -180.0, 180.0)


func _nearest_target() -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 1e20
	for target in _targets:
		var pos: Vector3 = target["position"]
		var d := _player_true.distance_to(pos)
		# Prioriza a máquina apenas quando já há núcleos suficientes.
		if str(target["kind"]) == "machine" and state != null and state.cores_collected < WorldState.TOTAL_CORES:
			d += 40.0
		if d < best_dist:
			best_dist = d
			best = target
	return best
