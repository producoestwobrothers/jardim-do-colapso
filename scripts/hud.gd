class_name HUD
extends CanvasLayer
## Interface: mira com carregamento, barra de técnicas do kit atual com cooldown,
## instruções do personagem, faixa de título (banner), letterbox e contador de destruição.

class Crosshair extends Control:
	var charge := 0.0
	var charging := false
	var aim := 0.0
	var charge_color := Color(1.0, 0.52, 0.92)

	func _draw() -> void:
		var c := size * 0.5
		var a := clampf(aim, 0.0, 1.0)
		var wcol := Color(1, 1, 1, 0.55 + 0.35 * a)
		draw_arc(c, lerpf(11.0, 7.0, a), 0.0, TAU, 40, wcol, 1.5 + 0.4 * a, true)
		draw_circle(c, 2.3 - 0.4 * a, Color(1, 1, 1, 0.92))
		for i in 4:
			var ang := float(i) * PI * 0.5 + PI * 0.25
			var d := Vector2(cos(ang), sin(ang))
			draw_line(c + d * lerpf(15.0, 11.5, a), c + d * lerpf(20.0, 16.0, a), Color(1, 1, 1, 0.5 + 0.35 * a), 1.5, true)
		if a > 0.02:
			draw_arc(c, lerpf(27.0, 19.0, a), 0.0, TAU, 48, Color(1, 1, 1, 0.22 * a), 1.2, true)
		if charging:
			var cc := Color(charge_color.r, charge_color.g, charge_color.b, 0.96)
			draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU, 48, Color(0.08, 0.04, 0.14, 0.55), 5.5, true)
			draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge, 0.0, 1.0), 48, cc, 4.0, true)
			if charge >= 0.985:
				draw_arc(c, 29.5, 0.0, TAU, 44, Color(1.0, 0.86, 1.0, 0.9), 2.0, true)


var main: Node3D
var powers: Powers = null
var root: Control
var crosshair: Crosshair
var bar: HBoxContainer
var slots: Array = []
var _kit: Dictionary = {}
var help_panel: Panel
var help_vb: VBoxContainer
var bar_top: ColorRect
var bar_bottom: ColorRect
var banner_box: VBoxContainer
var banner_title: Label
var banner_sub: Label
var banner_alpha := 0.0
var banner_timer := 0.0
var stats_label: Label
var letter_target := 0.0
var letter_now := 0.0
var _stats_timer := 0.0
var _structures_alive := 0


func _ready() -> void:
	layer = 20
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# letterbox
	bar_top = ColorRect.new()
	bar_top.color = Color(0, 0, 0, 1)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_top)
	bar_top.anchor_left = 0.0
	bar_top.anchor_right = 1.0
	bar_top.anchor_top = 0.0
	bar_top.anchor_bottom = 0.0
	bar_top.offset_left = 0
	bar_top.offset_right = 0
	bar_top.offset_top = 0
	bar_top.offset_bottom = 0
	bar_bottom = ColorRect.new()
	bar_bottom.color = Color(0, 0, 0, 1)
	bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_bottom)
	bar_bottom.anchor_left = 0.0
	bar_bottom.anchor_right = 1.0
	bar_bottom.anchor_top = 1.0
	bar_bottom.anchor_bottom = 1.0
	bar_bottom.offset_left = 0
	bar_bottom.offset_right = 0
	bar_bottom.offset_top = 0
	bar_bottom.offset_bottom = 0

	# mira
	crosshair = Crosshair.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	crosshair.anchor_left = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.offset_left = -80
	crosshair.offset_right = 80
	crosshair.offset_top = -80
	crosshair.offset_bottom = 80

	# painel de instruções
	_build_help()
	# barra de técnicas
	_build_bar()
	# banner
	_build_banner()
	# estatísticas
	stats_label = Label.new()
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats_label)
	stats_label.anchor_left = 1.0
	stats_label.anchor_right = 1.0
	stats_label.anchor_top = 0.0
	stats_label.anchor_bottom = 0.0
	stats_label.offset_left = -430
	stats_label.offset_right = -26
	stats_label.offset_top = 24
	stats_label.offset_bottom = 52
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stats_label.add_theme_font_size_override("font_size", 15)
	stats_label.add_theme_color_override("font_color", Color(0.94, 0.92, 1.0))
	stats_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.08, 0.9))
	stats_label.add_theme_constant_override("outline_size", 6)
	stats_label.text = ""
	_set_kit(Characters.get_character("vazio"))


func setup(m: Node3D) -> void:
	main = m
	powers = m.powers
	if powers != null:
		_structures_alive = main.total_destructibles
		set_kit(powers.kit)
	_refresh_stats()


func set_kit(kit: Dictionary) -> void:
	if kit.is_empty():
		return
	_set_kit(kit)


func _set_kit(kit: Dictionary) -> void:
	_kit = kit
	var pal: Dictionary = kit.get("palette", {})
	crosshair.charge_color = pal.get("charge_ui", Color(1.0, 0.52, 0.92))
	_populate_bar(kit.get("slots", []))
	_refresh_help()


func _mini_label(text: String, fsize: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_help() -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	help_panel = panel
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 22
	panel.offset_right = 22 + 580
	panel.offset_top = 22
	panel.offset_bottom = 22 + 248
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.035, 0.095, 0.66)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	help_vb = VBoxContainer.new()
	help_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(help_vb)
	help_vb.anchor_right = 1.0
	help_vb.anchor_bottom = 1.0
	help_vb.offset_left = 18
	help_vb.offset_right = -14
	help_vb.offset_top = 12
	help_vb.offset_bottom = -10
	help_vb.add_theme_constant_override("separation", 3)


func _refresh_help() -> void:
	if help_vb == null:
		return
	var cam_help: bool = main != null and main.camera_mode
	if help_panel != null:
		help_panel.offset_bottom = 22.0 + (300.0 if cam_help else 248.0)
	for ch in help_vb.get_children():
		help_vb.remove_child(ch)
		ch.queue_free()
	var title := _mini_label("JARDIM DO COLAPSO", 24, Color(1.0, 0.9, 0.72))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.25, 0.95))
	title.add_theme_constant_override("outline_size", 8)
	help_vb.add_child(title)
	var sub := _mini_label("fatia jogável · Godot 4.8 · magia colossal e destrutível", 12, Color(0.74, 0.7, 0.92))
	help_vb.add_child(sub)
	var short_name: String = String(_kit.get("short", "VAZIO"))
	var th: Dictionary = _kit.get("palette", {})
	var trim_col: Color = th.get("trim", Color(0.85, 0.75, 1.0))
	var hero := _mini_label("Herói: %s   ·   Tab  troca personagem" % short_name, 14, trim_col)
	hero.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.1, 0.95))
	hero.add_theme_constant_override("outline_size", 5)
	help_vb.add_child(hero)
	var lines: Array = []
	lines.append("WASD mover  ·  Mouse câmera  ·  V pulo duplo  ·  Espaço dash")
	lines.append("Shift voa (sobe)  ·  Ctrl desce  ·  R restaurar mundo")
	var sl: Array = _kit.get("slots", [])
	if sl.size() >= 5:
		var n0 := _short_slot(String(sl[0].name))
		var n1 := _short_slot(String(sl[1].name))
		var n2 := _short_slot(String(sl[2].name))
		var n3 := _short_slot(String(sl[3].name))
		var n4 := _short_slot(String(sl[4].name))
		lines.append("1  %s   ·   2  %s   ·   3  %s" % [n0, n1, n2])
		lines.append("4  %s   ·   5  %s" % [n3, n4])
	lines.append("Botão esquerdo  ataque básico  ·  Segure botão direito  mirar em 1ª pessoa")
	if cam_help:
		lines.append("Câmera: cabeça mira · 5 gestos = técnicas (H guia) · C centraliza cabeça")
		lines.append("P tamanho da prévia  ·  Esc pausa / troca de modo (câmera ↔ sem câmera)")
	else:
		lines.append("Esc  menu / pausa (troca de modo com ou sem câmera)")
	for ln in lines:
		help_vb.add_child(_mini_label(String(ln), 13, Color(0.9, 0.88, 0.98)))


## Força o redesenho do painel de ajuda (usado ao trocar de modo).
func refresh_help() -> void:
	_refresh_help()


func _short_slot(sname: String) -> String:
	if sname.length() > 16:
		return sname.substr(0, 15).strip_edges() + "."
	return sname


func _build_bar() -> void:
	bar = HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -410
	bar.offset_right = 410
	bar.offset_top = -116
	bar.offset_bottom = -28
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)


func _populate_bar(defs: Array) -> void:
	if bar == null:
		return
	for ch in bar.get_children():
		bar.remove_child(ch)
		ch.queue_free()
	slots.clear()
	for i in defs.size():
		var def: Dictionary = defs[i]
		var c: Color = def.color
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(150, 88)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.055, 0.045, 0.11, 0.8)
		sb.border_color = c
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 4
		panel.add_theme_stylebox_override("panel", sb)
		bar.add_child(panel)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(vb)
		vb.anchor_right = 1.0
		vb.anchor_bottom = 1.0
		vb.offset_left = 10
		vb.offset_right = -8
		vb.offset_top = 6
		vb.offset_bottom = -6
		vb.add_theme_constant_override("separation", 1)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top)
		var key := _mini_label("[%d]" % (i + 1), 13, c)
		top.add_child(key)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(spacer)
		var cd_label := _mini_label("", 13, Color(1.0, 0.88, 0.78))
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(cd_label)
		var sname := String(def.name)
		var fs := 20
		if sname.length() > 14:
			fs = 12
		elif sname.length() > 10:
			fs = 15
		var name_label := _mini_label(sname, fs, Color(0.98, 0.97, 1.0))
		name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.12, 0.95))
		name_label.add_theme_constant_override("outline_size", 6)
		name_label.clip_text = true
		vb.add_child(name_label)
		var hint := _mini_label(String(def.hint), 10, Color(0.74, 0.72, 0.88))
		vb.add_child(hint)
		slots.append({"idx": i, "def": def, "panel": panel, "sb": sb, "vb": vb, "cd": cd_label, "name": name_label, "hint": hint, "cooling": false, "color": c})


func _build_banner() -> void:
	banner_box = VBoxContainer.new()
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)
	banner_box.anchor_left = 0.5
	banner_box.anchor_right = 0.5
	banner_box.anchor_top = 0.0
	banner_box.anchor_bottom = 0.0
	banner_box.offset_left = -480
	banner_box.offset_right = 480
	banner_box.offset_top = 120
	banner_box.offset_bottom = 260
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", -2)
	banner_title = Label.new()
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_title.add_theme_font_size_override("font_size", 68)
	banner_title.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.1, 0.96))
	banner_title.add_theme_constant_override("outline_size", 18)
	banner_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	banner_title.add_theme_constant_override("shadow_offset_x", 0)
	banner_title.add_theme_constant_override("shadow_offset_y", 5)
	banner_box.add_child(banner_title)
	banner_sub = Label.new()
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_sub.add_theme_font_size_override("font_size", 21)
	banner_sub.add_theme_color_override("font_color", Color(0.96, 0.94, 1.0))
	banner_sub.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.1, 0.95))
	banner_sub.add_theme_constant_override("outline_size", 9)
	banner_box.add_child(banner_sub)
	banner_box.modulate = Color(1, 1, 1, 0)


func banner(title: String, subtitle: String, color: Color) -> void:
	if banner_title == null:
		return
	banner_title.text = title
	var fs := 68
	if title.length() > 13:
		fs = 48
	if title.length() > 20:
		fs = 38
	banner_title.add_theme_font_size_override("font_size", fs)
	banner_title.add_theme_color_override("font_color", color)
	banner_sub.text = subtitle
	banner_alpha = 1.0
	banner_timer = 1.9
	banner_box.modulate = Color(1, 1, 1, 1)


func set_letterbox(ratio: float) -> void:
	letter_target = ratio


func set_cinematic(on: bool) -> void:
	## Esconde painel de ajuda e contador durante cenas cinematográficas (letterbox).
	if help_panel != null:
		help_panel.visible = not on
	if stats_label != null:
		stats_label.visible = not on


func _refresh_stats() -> void:
	if main == null or stats_label == null:
		return
	var total := maxi(int(main.total_destructibles), 1)
	var frac := 1.0 - float(_structures_alive) / float(total)
	stats_label.text = "Destruição %d%%   ·   %d de %d estruturas de pé" % [int(round(frac * 100.0)), _structures_alive, total]


func _process(delta: float) -> void:
	if root == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var dt := clampf(real, 0.0, 0.25)

	# banner
	if banner_timer > 0.0:
		banner_timer -= dt
	elif banner_alpha > 0.0:
		banner_alpha = maxf(banner_alpha - dt * 2.0, 0.0)
		banner_box.modulate = Color(1, 1, 1, banner_alpha)

	# letterbox
	letter_now = lerpf(letter_now, letter_target, 1.0 - exp(-dt * 6.0))
	var vs := get_viewport().get_visible_rect().size
	var h := roundf(letter_now * vs.y)
	bar_top.offset_bottom = h
	bar_bottom.offset_top = -h
	bar_top.visible = h > 0.5
	bar_bottom.visible = h > 0.5

	# mira e técnicas
	if powers != null:
		crosshair.charge = powers.charge
		crosshair.charging = powers.charging
		if main != null and main.player != null:
			crosshair.aim = float(main.player.aim_blend)
		else:
			crosshair.aim = 0.0
		crosshair.queue_redraw()
		crosshair.visible = letter_now < 0.02 and not powers.locked
		var cs := powers.charging_slot()
		for s in slots:
			var def: Dictionary = s.def
			var id: String = def.id
			var cd_left: float = float(powers.cooldown_of(id))
			var cooling := cd_left > 0.05
			var cd_label: Label = s.cd
			var active_charge := cs == int(s.idx)
			if active_charge:
				cd_label.text = powers.charging_text()
			elif cooling:
				cd_label.text = "%.1fs" % cd_left
			else:
				cd_label.text = powers.status_text_of(id)
			if cooling != bool(s.cooling):
				s.cooling = cooling
				var sb: StyleBoxFlat = s.sb
				var c: Color = s.color
				if cooling:
					sb.border_color = Color(c.r, c.g, c.b, 0.35)
					sb.bg_color = Color(0.045, 0.04, 0.085, 0.72)
				else:
					sb.border_color = c
					sb.bg_color = Color(0.055, 0.045, 0.11, 0.8)
			var vb: VBoxContainer = s.vb
			if active_charge:
				vb.modulate = Color(1.0, 0.86, 1.0, 1.0)
			elif cooling:
				vb.modulate = Color(0.6, 0.6, 0.72, 0.85)
			else:
				vb.modulate = Color(1, 1, 1, 1)

	# estatísticas
	_stats_timer -= dt
	if _stats_timer <= 0.0 and main != null:
		_stats_timer = 0.3
		var alive := 0
		for d in get_tree().get_nodes_in_group("destructible"):
			if is_instance_valid(d) and d.alive:
				alive += 1
		if alive != _structures_alive:
			_structures_alive = alive
		_refresh_stats()
