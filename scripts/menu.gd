class_name GameMenu
extends CanvasLayer
## Menu do jogo: escolha inicial de modo (sem câmera / com câmera), pausa no Esc
## e painel de erro de câmera com "Tentar de novo" / "Jogar sem câmera".
## Funciona também com a árvore pausada (process_mode ALWAYS).

signal mode_chosen(camera: bool)
signal resume_requested()
signal retry_requested()
signal quit_requested()

enum View { HIDDEN, INITIAL, PAUSE, ERROR }

const VERSION_TAG := "v0.4.0-teste.1"

var main: Node3D
var view: int = View.HIDDEN
var root: Control
var panel: PanelContainer
var vb: VBoxContainer
var title_lbl: Label
var sub_lbl: Label
var msg_lbl: Label
var hint_lbl: Label
var button_box: VBoxContainer
var buttons: Array[Button] = []


func setup(m: Node3D) -> void:
	main = m
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func _build() -> void:
	root = Control.new()
	root.name = "Root"
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.012, 0.045, 0.68)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.048, 0.12, 0.96)
	sb.border_color = Color(1.0, 0.86, 0.52, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 18
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 30
	sb.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.72))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.25, 0.95))
	title_lbl.add_theme_constant_override("outline_size", 12)
	vb.add_child(title_lbl)

	sub_lbl = Label.new()
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 17)
	sub_lbl.add_theme_color_override("font_color", Color(0.72, 0.82, 1.0))
	vb.add_child(sub_lbl)

	msg_lbl = Label.new()
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_lbl.custom_minimum_size = Vector2(620, 0)
	msg_lbl.add_theme_font_size_override("font_size", 16)
	msg_lbl.add_theme_color_override("font_color", Color(0.9, 0.88, 0.98))
	vb.add_child(msg_lbl)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	vb.add_child(gap)

	button_box = VBoxContainer.new()
	button_box.add_theme_constant_override("separation", 10)
	vb.add_child(button_box)

	hint_lbl = Label.new()
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.custom_minimum_size = Vector2(620, 0)
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.add_theme_color_override("font_color", Color(0.72, 0.7, 0.88))
	vb.add_child(hint_lbl)


func _make_button(text: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(600, 56)
	b.add_theme_font_size_override("font_size", 21)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base_col := Color(0.16, 0.12, 0.34, 0.95)
	var hover_col := Color(0.24, 0.18, 0.48, 0.98)
	var border_col := Color(0.6, 0.52, 0.95, 0.65)
	var text_col := Color(0.95, 0.94, 1.0)
	if primary:
		base_col = Color(0.36, 0.26, 0.1, 0.96)
		hover_col = Color(0.52, 0.38, 0.14, 0.98)
		border_col = Color(1.0, 0.82, 0.42, 0.85)
		text_col = Color(1.0, 0.95, 0.82)
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = base_col
	sb_n.border_color = border_col
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(12)
	sb_n.content_margin_left = 18
	sb_n.content_margin_right = 18
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = hover_col
	sb_h.border_color = Color(1.0, 0.9, 0.6, 0.95)
	var sb_f := sb_h.duplicate() as StyleBoxFlat
	sb_f.set_border_width_all(3)
	sb_f.border_color = Color(1.0, 0.92, 0.62, 1.0)
	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("focus", sb_f)
	b.add_theme_stylebox_override("pressed", sb_f)
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.pressed.connect(callback)
	button_box.add_child(b)
	buttons.append(b)
	return b


func _clear_buttons() -> void:
	for b in buttons:
		if is_instance_valid(b):
			b.queue_free()
	buttons.clear()


func _show(view_id: int) -> void:
	view = view_id
	visible = true
	if not is_inside_tree():
		return
	_focus_first.call_deferred()


func _focus_first() -> void:
	if buttons.is_empty():
		return
	var idx := 0
	for i in buttons.size():
		if buttons[i].has_meta("default"):
			idx = i
			break
	if is_instance_valid(buttons[idx]):
		buttons[idx].grab_focus()


func open_initial(last_mode: String) -> void:
	_clear_buttons()
	title_lbl.text = "JARDIM DO COLAPSO"
	title_lbl.visible = true
	sub_lbl.text = "%s  ·  magia colossal e destrutível" % VERSION_TAG
	sub_lbl.visible = true
	msg_lbl.text = "Escolha como jogar. Dá para trocar de modo a qualquer momento com Esc."
	hint_lbl.text = "Sem câmera: WASD + mouse, teclas 1–5 para as técnicas.\nCom câmera: 5 gestos de mão = 5 técnicas e a cabeça mira; teclado e mouse continuam funcionando."
	var b_sem := _make_button("Jogar sem câmera   ·   teclado e mouse", func() -> void: mode_chosen.emit(false), last_mode != "camera")
	if last_mode != "camera":
		b_sem.set_meta("default", true)
	var b_cam := _make_button("Jogar com câmera   ·   mãos + cabeça", func() -> void: mode_chosen.emit(true), last_mode == "camera")
	if last_mode == "camera":
		b_cam.set_meta("default", true)
	var b_quit := _make_button("Sair", func() -> void: quit_requested.emit(), false)
	b_quit.custom_minimum_size = Vector2(600, 46)
	b_quit.add_theme_font_size_override("font_size", 17)
	_show(View.INITIAL)


func open_pause(current_camera: bool) -> void:
	_clear_buttons()
	title_lbl.text = "PAUSA"
	sub_lbl.text = "O jogo retoma de onde parou."
	msg_lbl.text = "Modo atual: %s" % ("com câmera (mãos + cabeça)" if current_camera else "sem câmera (teclado e mouse)")
	hint_lbl.text = "Esc continua o jogo."
	var b_cont := _make_button("Continuar", func() -> void: resume_requested.emit(), true)
	b_cont.set_meta("default", true)
	_make_button("Jogar sem câmera" + ("   (atual)" if not current_camera else ""), func() -> void: mode_chosen.emit(false), false)
	_make_button("Jogar com câmera   ·   mãos + cabeça" + ("   (atual)" if current_camera else ""), func() -> void: mode_chosen.emit(true), false)
	var b_quit := _make_button("Sair", func() -> void: quit_requested.emit(), false)
	b_quit.custom_minimum_size = Vector2(600, 46)
	b_quit.add_theme_font_size_override("font_size", 17)
	_show(View.PAUSE)


func open_error(detail: String) -> void:
	_clear_buttons()
	title_lbl.text = "Câmera indisponível"
	sub_lbl.text = "O rastreador local não conseguiu usar a câmera."
	msg_lbl.text = detail
	hint_lbl.text = "Dica: feche outros programas que usam a câmera (Teams, OBS, Câmera…) e tente de novo.\nO jogo funciona normalmente sem câmera."
	var b_retry := _make_button("Tentar de novo", func() -> void: retry_requested.emit(), true)
	b_retry.set_meta("default", true)
	_make_button("Jogar sem câmera", func() -> void: mode_chosen.emit(false), false)
	_show(View.ERROR)


func hide_menu() -> void:
	view = View.HIDDEN
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if view == View.PAUSE:
		get_viewport().set_input_as_handled()
		resume_requested.emit()
	elif view == View.ERROR:
		get_viewport().set_input_as_handled()
		mode_chosen.emit(false)
	elif view == View.HIDDEN:
		var k := event as InputEventKey
		if main != null and main.has_method("request_pause") and not (k != null and k.echo):
			get_viewport().set_input_as_handled()
			main.request_pause()
