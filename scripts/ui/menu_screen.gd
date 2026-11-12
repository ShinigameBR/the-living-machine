class_name MenuScreen
extends Control
## Telas de título, pausa, morte e vitória. Substitui a overlay de texto
## simples por um terminal de bordo com botões, hierarquia e identidade.

signal action(id: String)
signal seed_confirmed(seed: int)

const TEXT := Color(0.82, 0.83, 0.78)
const ACCENT := Color(0.90, 0.72, 0.38)
const CYAN := Color(0.55, 0.90, 0.84)
const DIM := Color(0.64, 0.67, 0.60)
const DANGER := Color(0.86, 0.36, 0.26)

var _accent := ACCENT
var _title_a: Label
var _title_b: Label
var _eyebrow: Label
var _subtitle: Label
var _quote: Label
var _body: Label
var _seed: Label
var _footer: Label
var _objective_panel: PanelContainer
var _objective_label: Label
var _telemetry_panel: PanelContainer
var _telemetry_title: Label
var _telemetry_grid: GridContainer
var _menu_panel: PanelContainer
var _buttons_box: VBoxContainer
var _buttons: Array[Button] = []
var _seed_backdrop: ColorRect
var _seed_dialog: PanelContainer
var _seed_input: LineEdit
var _seed_error: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	_eyebrow = _label("TERMINAL DE BORDO // THE LIVING MACHINE", 7, ACCENT)
	_eyebrow.position = Vector2(18, 11)
	add_child(_eyebrow)

	_seed = _label("SEMENTE 000000", 7, DIM)
	_seed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_seed.anchor_left = 1.0
	_seed.anchor_right = 1.0
	_seed.offset_left = -160.0
	_seed.offset_right = -18.0
	_seed.offset_top = 11.0
	add_child(_seed)

	_title_a = _label("THE LIVING", 24, TEXT)
	_title_a.position = Vector2(18, 34)
	add_child(_title_a)

	_title_b = _label("MACHINE", 33, ACCENT)
	_title_b.position = Vector2(16, 56)
	add_child(_title_b)

	_subtitle = _label("EXPLORAÇÃO PROCEDURAL · MEGAESTRUTURA VIVA", 7, DIM)
	_subtitle.position = Vector2(18, 96)
	add_child(_subtitle)

	_quote = _label("", 8, TEXT)
	_quote.position = Vector2(18, 110)
	_quote.size = Vector2(196, 42)
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_quote)

	_body = _label("", 8, TEXT)
	_body.position = Vector2(18, 110)
	_body.size = Vector2(196, 54)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.visible = false
	add_child(_body)

	_objective_panel = PanelContainer.new()
	_objective_panel.position = Vector2(18, 158)
	_objective_panel.size = Vector2(196, 42)
	var obj_style := StyleBoxFlat.new()
	obj_style.bg_color = Color(0.055, 0.070, 0.058, 0.92)
	obj_style.border_color = Color(0.50, 0.55, 0.44, 0.55)
	obj_style.set_border_width_all(1)
	obj_style.border_width_left = 2
	obj_style.content_margin_left = 8.0
	obj_style.content_margin_top = 4.0
	obj_style.content_margin_bottom = 4.0
	_objective_panel.add_theme_stylebox_override("panel", obj_style)
	add_child(_objective_panel)
	_objective_label = _label("", 7, TEXT)
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_panel.add_child(_objective_label)

	_telemetry_panel = PanelContainer.new()
	_telemetry_panel.position = Vector2(18, 106)
	_telemetry_panel.size = Vector2(196, 96)
	var tel_style := StyleBoxFlat.new()
	tel_style.bg_color = Color(0.055, 0.070, 0.058, 0.92)
	tel_style.border_color = Color(0.50, 0.55, 0.44, 0.55)
	tel_style.set_border_width_all(1)
	tel_style.border_width_left = 2
	tel_style.content_margin_left = 8.0
	tel_style.content_margin_right = 8.0
	tel_style.content_margin_top = 5.0
	tel_style.content_margin_bottom = 5.0
	_telemetry_panel.add_theme_stylebox_override("panel", tel_style)
	_telemetry_panel.visible = false
	add_child(_telemetry_panel)
	var tel_box := VBoxContainer.new()
	tel_box.add_theme_constant_override("separation", 3)
	_telemetry_panel.add_child(tel_box)
	_telemetry_title = _label("TELEMETRIA // NÓMADE", 7, ACCENT)
	tel_box.add_child(_telemetry_title)
	var tel_line := ColorRect.new()
	tel_line.color = Color(0.42, 0.47, 0.39, 0.45)
	tel_line.custom_minimum_size = Vector2(0, 1)
	tel_box.add_child(tel_line)
	_telemetry_grid = GridContainer.new()
	_telemetry_grid.columns = 2
	_telemetry_grid.add_theme_constant_override("h_separation", 6)
	_telemetry_grid.add_theme_constant_override("v_separation", 2)
	tel_box.add_child(_telemetry_grid)

	_menu_panel = PanelContainer.new()
	_menu_panel.anchor_left = 1.0
	_menu_panel.anchor_right = 1.0
	_menu_panel.offset_left = -196.0
	_menu_panel.offset_right = -16.0
	_menu_panel.offset_top = 22.0
	_menu_panel.offset_bottom = 216.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.047, 0.039, 0.94)
	panel_style.border_color = Color(0.42, 0.47, 0.39, 0.65)
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 9.0
	panel_style.content_margin_right = 9.0
	panel_style.content_margin_top = 7.0
	panel_style.content_margin_bottom = 7.0
	_menu_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_menu_panel)

	_buttons_box = VBoxContainer.new()
	_buttons_box.add_theme_constant_override("separation", 3)
	_menu_panel.add_child(_buttons_box)

	var header := _label("AÇÕES DISPONÍVEIS", 7, DIM)
	_buttons_box.add_child(header)
	var line := ColorRect.new()
	line.color = Color(0.42, 0.47, 0.39, 0.45)
	line.custom_minimum_size = Vector2(0, 1)
	_buttons_box.add_child(line)

	_footer = _label("", 7, DIM)
	_footer.position = Vector2(18, 217)
	_footer.size = Vector2(390, 22)
	add_child(_footer)

	_build_seed_dialog()


func _build_seed_dialog() -> void:
	_seed_backdrop = ColorRect.new()
	_seed_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed_backdrop.color = Color(0.006, 0.010, 0.008, 0.76)
	_seed_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_seed_backdrop.visible = false
	add_child(_seed_backdrop)

	_seed_dialog = PanelContainer.new()
	_seed_dialog.anchor_left = 0.5
	_seed_dialog.anchor_top = 0.5
	_seed_dialog.anchor_right = 0.5
	_seed_dialog.anchor_bottom = 0.5
	_seed_dialog.offset_left = -136.0
	_seed_dialog.offset_right = 136.0
	_seed_dialog.offset_top = -70.0
	_seed_dialog.offset_bottom = 70.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.030, 0.041, 0.034, 0.985)
	style.border_color = Color(0.55, 0.60, 0.48, 0.85)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_seed_dialog.add_theme_stylebox_override("panel", style)
	_seed_dialog.visible = false
	add_child(_seed_dialog)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_seed_dialog.add_child(box)

	box.add_child(_label("NOVA EXPEDIÇÃO", 12, ACCENT))
	box.add_child(_label("DIGITE A SEMENTE DO MUNDO (1–99999999)", 6, DIM))

	_seed_input = LineEdit.new()
	_seed_input.placeholder_text = "ex.: 20251107"
	_seed_input.max_length = 8
	_seed_input.custom_minimum_size = Vector2(0, 21)
	_seed_input.add_theme_font_size_override("font_size", 12)
	_seed_input.add_theme_color_override("font_color", TEXT)
	_seed_input.add_theme_color_override("font_placeholder_color", Color(DIM.r, DIM.g, DIM.b, 0.62))
	_seed_input.add_theme_color_override("caret_color", ACCENT)
	_seed_input.add_theme_color_override("selection_color", Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.28))
	var input_style := StyleBoxFlat.new()
	input_style.bg_color = Color(0.012, 0.018, 0.014, 0.95)
	input_style.border_color = Color(0.40, 0.46, 0.37, 0.75)
	input_style.set_border_width_all(1)
	input_style.content_margin_left = 6.0
	input_style.content_margin_right = 6.0
	_seed_input.add_theme_stylebox_override("normal", input_style)
	var focus_style := input_style.duplicate() as StyleBoxFlat
	focus_style.border_color = ACCENT
	focus_style.border_width_bottom = 2
	_seed_input.add_theme_stylebox_override("focus", focus_style)
	_seed_input.text_changed.connect(_on_seed_text_changed)
	_seed_input.text_submitted.connect(func(_text: String) -> void: _confirm_seed())
	box.add_child(_seed_input)

	_seed_error = _label("", 6, DANGER)
	box.add_child(_seed_error)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	box.add_child(row)

	var go := _make_button({"label": "GERAR MUNDO", "primary": true}, ACCENT, false)
	go.pressed.connect(_confirm_seed)
	row.add_child(go)
	var random_button := _make_button({"label": "ALEATÓRIA"}, ACCENT, false)
	random_button.pressed.connect(_random_seed)
	row.add_child(random_button)
	var cancel := _make_button({"label": "CANCELAR"}, ACCENT, false)
	cancel.pressed.connect(_close_seed_dialog)
	row.add_child(cancel)
	for button in [go, random_button, cancel]:
		button.custom_minimum_size = Vector2(0, 19)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func open_seed_dialog(suggestion: int) -> void:
	_seed_backdrop.visible = true
	_seed_dialog.visible = true
	_seed_dialog.move_to_front()
	_seed_input.text = str(clampi(suggestion, 1, 99999999))
	_seed_error.text = ""
	_seed_input.grab_focus()
	_seed_input.select_all()
	AudioDirector.play("ui_select", -18.0)


func is_seed_dialog_open() -> bool:
	return _seed_dialog != null and _seed_dialog.visible


func _on_seed_text_changed(new_text: String) -> void:
	var digits := ""
	for i in new_text.length():
		var code := new_text.unicode_at(i)
		if code >= 48 and code <= 57:
			digits += char(code)
	if digits.length() > 8:
		digits = digits.substr(0, 8)
	if digits != new_text:
		_seed_input.set_text(digits)
		_seed_input.caret_column = digits.length()


func _confirm_seed() -> void:
	var text := _seed_input.text.strip_edges()
	if not text.is_valid_int():
		_seed_error.text = "DIGITE APENAS NÚMEROS"
		AudioDirector.play("ui_deny", -16.0)
		return
	var value := int(text)
	if value <= 0 or value > 99999999:
		_seed_error.text = "USE UM VALOR ENTRE 1 E 99999999"
		AudioDirector.play("ui_deny", -16.0)
		return
	_seed_error.text = ""
	_seed_backdrop.visible = false
	_seed_dialog.visible = false
	seed_confirmed.emit(value)


func _random_seed() -> void:
	_seed_input.text = str(randi_range(1, 99999999))
	_confirm_seed()


func _close_seed_dialog() -> void:
	if _seed_dialog == null:
		return
	_seed_dialog.visible = false
	_seed_backdrop.visible = false
	if not _buttons.is_empty() and is_instance_valid(_buttons[0]):
		_buttons[0].grab_focus()


func _input(event: InputEvent) -> void:
	if _seed_dialog == null or not _seed_dialog.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close_seed_dialog()
		get_viewport().set_input_as_handled()


func show_screen(config: Dictionary) -> void:
	visible = true
	if _seed_dialog != null:
		_seed_backdrop.visible = false
		_seed_dialog.visible = false
	_accent = config.get("accent", ACCENT)
	_eyebrow.text = str(config.get("eyebrow", "TERMINAL DE BORDO"))
	_eyebrow.add_theme_color_override("font_color", _accent)
	_title_a.text = str(config.get("title_a", "THE LIVING"))
	_title_b.text = str(config.get("title_b", "MACHINE"))
	_title_b.add_theme_color_override("font_color", _accent)
	_subtitle.text = str(config.get("subtitle", ""))
	_seed.text = "SEMENTE %d" % int(config.get("seed", 0))

	var quote := str(config.get("quote", ""))
	_quote.text = quote
	_quote.visible = quote != ""
	var body := str(config.get("body", ""))
	_body.text = body
	_body.visible = body != "" and quote == ""
	if body != "" and quote != "":
		_quote.text = quote + "\n\n" + body

	var telemetry: Array = config.get("telemetry", [])
	_telemetry_panel.visible = not telemetry.is_empty()
	if _telemetry_panel.visible:
		_telemetry_title.add_theme_color_override("font_color", _accent)
		_populate_telemetry(telemetry)
		_quote.visible = false
		_body.visible = false

	var objective := str(config.get("objective", ""))
	_objective_panel.visible = objective != "" and not _telemetry_panel.visible
	_objective_label.text = "OBJETIVO\n" + objective
	if _objective_panel.visible:
		var style: StyleBoxFlat = _objective_panel.get_theme_stylebox("panel")
		style.border_color = Color(_accent.r, _accent.g, _accent.b, 0.6)
		style.border_width_left = 2
		_objective_label.add_theme_color_override("font_color", TEXT)

	_footer.text = str(config.get("footer", ""))

	for child in _buttons_box.get_children():
		if child is Button:
			_buttons_box.remove_child(child)
			child.queue_free()
	_buttons.clear()

	var focus_button: Button = null
	var buttons: Array = config.get("buttons", [])
	for entry in buttons:
		var button := _make_button(entry, _accent)
		_buttons_box.add_child(button)
		_buttons.append(button)
		if focus_button == null and bool(entry.get("primary", false)):
			focus_button = button
	if focus_button == null and not _buttons.is_empty():
		focus_button = _buttons[0]
	if focus_button != null:
		focus_button.grab_focus()

	modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	queue_redraw()


func _populate_telemetry(rows: Array) -> void:
	for child in _telemetry_grid.get_children():
		_telemetry_grid.remove_child(child)
		child.queue_free()
	for entry in rows:
		var row: Dictionary = entry
		_telemetry_grid.add_child(_label(str(row.get("label", "")), 7, DIM))
		var value := _label(str(row.get("value", "")), 7, row.get("color", TEXT))
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size = Vector2(118, 0)
		_telemetry_grid.add_child(value)


func hide_screen() -> void:
	visible = false
	if _seed_dialog != null:
		_seed_backdrop.visible = false
		_seed_dialog.visible = false


func _make_button(entry: Dictionary, accent: Color, emits_action: bool = true) -> Button:
	var button := Button.new()
	button.text = str(entry.get("label", "AÇÃO"))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 20)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 9)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_color_override("font_focus_color", accent)
	button.add_theme_color_override("font_pressed_color", Color(0.05, 0.06, 0.05))
	button.add_theme_constant_override("outline_size", 0)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.068, 0.056, 0.92)
	normal.border_color = Color(0.34, 0.38, 0.31, 0.65)
	normal.set_border_width_all(1)
	normal.border_width_left = 2
	normal.content_margin_left = 8.0
	normal.content_margin_right = 5.0
	normal.content_margin_top = 2.0
	normal.content_margin_bottom = 2.0

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.10, 0.12, 0.095, 0.95)
	hover.border_color = accent
	hover.border_width_left = 3

	var focus := hover.duplicate() as StyleBoxFlat
	focus.bg_color = Color(0.12, 0.14, 0.105, 0.98)
	focus.border_color = accent

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.15)
	pressed.border_color = accent

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("pressed", pressed)

	var id := str(entry.get("id", ""))
	button.focus_entered.connect(func() -> void: AudioDirector.play("ui_move", -21.0))
	button.pressed.connect(func() -> void: AudioDirector.play("ui_select", -14.0))
	if emits_action:
		button.pressed.connect(func() -> void: action.emit(id))
	return button


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.uppercase = true
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.015, 0.01, 0.9))
	label.add_theme_constant_override("outline_size", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _draw() -> void:
	# Fundo e grafismos de terminal: linhas, hachura e cantoneiras.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.026, 0.021, 0.96), true)
	var grid := Color(0.25, 0.30, 0.24, 0.13)
	var x := 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 1.0)
		x += 32.0
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.25, 0.30, 0.24, 0.055), 1.0)
		y += 32.0

	draw_line(Vector2(0, 26), Vector2(size.x, 26), Color(_accent.r, _accent.g, _accent.b, 0.45), 1.0)
	draw_line(Vector2(0, size.y - 21), Vector2(size.x, size.y - 21), Color(_accent.r, _accent.g, _accent.b, 0.30), 1.0)

	# Hachura diagonal atrás do painel de ações.
	var hx := size.x - 212.0
	while hx < size.x:
		draw_line(Vector2(hx, 24), Vector2(hx + 60, size.y - 24), Color(0.28, 0.33, 0.26, 0.10), 1.0)
		hx += 9.0

	# Cantoneiras.
	var corner := Color(_accent.r, _accent.g, _accent.b, 0.55)
	draw_line(Vector2(12, 22), Vector2(12, 38), corner, 1.0)
	draw_line(Vector2(12, 22), Vector2(28, 22), corner, 1.0)
	draw_line(Vector2(size.x - 12, 22), Vector2(size.x - 12, 38), corner, 1.0)
	draw_line(Vector2(size.x - 12, 22), Vector2(size.x - 28, 22), corner, 1.0)
	draw_line(Vector2(12, size.y - 26), Vector2(12, size.y - 40), corner, 1.0)
	draw_line(Vector2(12, size.y - 26), Vector2(28, size.y - 26), corner, 1.0)

	# Arco de escala no canto inferior esquerdo.
	draw_arc(Vector2(0, size.y), 78.0, -PI * 0.5, 0.0, 28, Color(0.40, 0.46, 0.37, 0.25), 1.0)
	draw_arc(Vector2(0, size.y), 96.0, -PI * 0.5, 0.0, 32, Color(0.40, 0.46, 0.37, 0.16), 1.0)
