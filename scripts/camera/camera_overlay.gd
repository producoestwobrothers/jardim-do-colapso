class_name CameraOverlay
extends Control
## Desenha a camada visual do modo câmera: prévia em JPEG com esqueleto das
## mãos e pontos do rosto, gesto reconhecido + slot, status do tracker e a guia
## de gestos (H). Vive num CanvasLayer (layer 21): acima do HUD e abaixo do menu.

const HAND_CONNECTIONS := [
	[0, 1], [1, 2], [2, 3], [3, 4],
	[0, 5], [5, 6], [6, 7], [7, 8],
	[5, 9], [9, 10], [10, 11], [11, 12],
	[9, 13], [13, 14], [14, 15], [15, 16],
	[13, 17], [17, 18], [18, 19], [19, 20],
	[0, 17],
]
const PREVIEW_SIZES := [Vector2(400, 300), Vector2(300, 225), Vector2(200, 150)]
const PREVIEW_NAMES := ["Grande", "Média", "Pequena"]
const GUIDE_LINES := [
	["1", "Duas mãos abertas lado a lado no peito · segure"],
	["2", "Punho fechado · segure → abra a mão para lançar"],
	["3", "Pinça (polegar + indicador)"],
	["4", "Palma aberta no peito → empurre para frente"],
	["5", "Palma aberta ao lado da cabeça → desça rápido (arremesso)"],
]
const SLOT_ORDER := [0, 1, 2, 3, 4]

var main: Node3D
var controls: CameraControls
var preview_size_idx := 1
var guide_on := true
var guide_manual := false
var _guide_auto := 14.0
var _last_state := -1
var _calib_flash := 0.0
var _was_calibrated := false


func setup(m: Node3D) -> void:
	main = m
	controls = m.camera_controls
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load("user://camera.cfg") == OK:
		preview_size_idx = clampi(int(cfg.get_value("camera", "preview_size", 1)), 0, PREVIEW_SIZES.size() - 1)


func _toggle_preview_size() -> void:
	preview_size_idx = (preview_size_idx + 1) % PREVIEW_SIZES.size()
	var cfg := ConfigFile.new()
	cfg.load("user://camera.cfg")
	cfg.set_value("camera", "preview_size", preview_size_idx)
	cfg.save("user://camera.cfg")


func _input(event: InputEvent) -> void:
	if controls == null or not controls.active:
		return
	if get_tree().paused or (main != null and main.menu_open):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_H:
			guide_on = not guide_on
			guide_manual = true
			get_viewport().set_input_as_handled()
		elif k == KEY_P:
			_toggle_preview_size()
			get_viewport().set_input_as_handled()
		elif k == KEY_C and controls.state == CameraControls.State.LIVE:
			controls.recalibrate_head()
			_calib_flash = 2.0
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if controls == null:
		return
	var show := controls.active
	visible = show
	if not show:
		return
	if controls.state != _last_state:
		_last_state = controls.state
		if controls.state == CameraControls.State.LIVE:
			guide_on = true
			guide_manual = false
			_guide_auto = 14.0
	if controls.state == CameraControls.State.LIVE:
		if not guide_manual and _guide_auto > 0.0:
			_guide_auto -= delta
			if _guide_auto <= 0.0:
				guide_on = false
		if controls.head.calibrated and not _was_calibrated:
			_calib_flash = 2.0
		_was_calibrated = controls.head.calibrated
		if _calib_flash > 0.0:
			_calib_flash -= delta
	queue_redraw()


func _text(pos: Vector2, text: String, fsize: int, color: Color, outline := true, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline_px := 6) -> void:
	var font := ThemeDB.fallback_font
	if outline:
		draw_string_outline(font, pos, text, align, width, fsize, outline_px, Color(0.02, 0.015, 0.06, 0.92))
	draw_string(font, pos, text, align, width, fsize, color)


func _draw() -> void:
	if controls == null or not controls.active:
		return
	var vs := size
	if vs.x < 10.0:
		vs = get_viewport_rect().size
	if controls.state == CameraControls.State.STARTING:
		_draw_starting(vs)
		return
	if controls.state != CameraControls.State.LIVE:
		return
	if main != null and (main.menu_open or (main.player != null and main.player.cinematic_active)):
		return
	_draw_preview(vs)
	_draw_status(vs)
	if guide_on:
		_draw_guide(vs)
	if not controls.head.calibrated or _calib_flash > 0.0:
		_draw_calibration(vs)


func _draw_starting(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.008, 0.03, 0.35))
	var w := 560.0
	var h := 120.0
	var r := Rect2(Vector2(vs.x * 0.5 - w * 0.5, vs.y * 0.5 - h * 0.5), Vector2(w, h))
	draw_rect(r, Color(0.04, 0.035, 0.09, 0.92))
	draw_rect(r, Color(1, 1, 1, 0.18), false, 1.5)
	_text(Vector2(r.position.x, r.position.y + 44), "Abrindo a câmera…", 28, Color(1.0, 0.9, 0.72), true, HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(Vector2(r.position.x, r.position.y + 78), "Carregando os modelos na primeira vez (~3 s).", 15, Color(0.82, 0.8, 0.98), true, HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(Vector2(r.position.x, r.position.y + 102), "Esc cancela depois de abrir; aguarde.", 13, Color(0.7, 0.68, 0.85), true, HORIZONTAL_ALIGNMENT_CENTER, w)


func _preview_rect(vs: Vector2) -> Rect2:
	var sz: Vector2 = PREVIEW_SIZES[clampi(preview_size_idx, 0, PREVIEW_SIZES.size() - 1)]
	return Rect2(Vector2(vs.x - 24.0 - sz.x, vs.y - 48.0 - sz.y), sz)


func _map_pt(rect: Rect2, x_asp: float, y: float) -> Vector2:
	var asp: float = 4.0 / 3.0
	if controls.client != null and controls.client.aspect > 0.1:
		asp = controls.client.aspect
	return rect.position + Vector2(x_asp / asp, y) * rect.size


func _draw_preview(vs: Vector2) -> void:
	var rect := _preview_rect(vs)
	draw_rect(rect, Color(0.03, 0.025, 0.07, 0.92))
	var tex: Texture2D = null
	if controls.client != null:
		tex = controls.client.preview_texture
	if tex != null:
		draw_texture_rect(tex, rect, false)
	else:
		# modo demo (sem câmera): fundo listrado para indicar prévia sintética
		draw_rect(rect, Color(0.06, 0.05, 0.13, 1.0))
		for i in 6:
			var y := rect.position.y + rect.size.y * (float(i) + 0.5) / 6.0
			draw_line(Vector2(rect.position.x + 8, y), Vector2(rect.end.x - 8, y), Color(1, 1, 1, 0.04), 1.0)
		_text(Vector2(rect.position.x + 8.0, rect.position.y + 16.0), "prévia sintética (demo)", 11, Color(0.7, 0.68, 0.9, 0.8), true, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 16.0, 2)

	var pulse := 0.0
	var since := Time.get_ticks_msec() - controls.engine.last_gesture_ms
	if since >= 0 and since < 450:
		pulse = 1.0 - float(since) / 450.0
	var border := Color(1, 1, 1, 0.28)
	if controls.engine.is_charging():
		border = Color(1.0, 0.78, 0.3, 0.9)
	elif pulse > 0.0:
		border = Color(0.55, 1.0, 0.65, 0.35 + 0.65 * pulse)
	draw_rect(rect, border, false, 2.0 + pulse * 2.0)

	# rosto: 5 pontos-chave
	var face: Dictionary = controls.latest_face
	if int(face.get("ok", 0)) == 1 and face.has("k"):
		var k: Array = face["k"]
		for p in k:
			var px := _map_pt(rect, float(p[0]), float(p[1]))
			draw_circle(px, 3.0, Color(0.55, 0.85, 1.0, 0.9))
	# mãos + esqueleto
	for h in controls.latest_hands:
		if not (h is Dictionary):
			continue
		var pts: Array = (h as Dictionary).get("p", [])
		if pts.size() < 63:
			continue
		var feat := HandFeatures.parse(h)
		var col := Color(0.92, 0.92, 1.0, 0.85)
		if feat.is_fist:
			col = Color(1.0, 0.8, 0.35, 0.95)
		elif feat.is_pinch:
			col = Color(0.55, 0.95, 1.0, 0.95)
		elif feat.is_open:
			col = Color(0.6, 1.0, 0.7, 0.95)
		for c in HAND_CONNECTIONS:
			var a := _map_pt(rect, float(pts[int(c[0]) * 3]), float(pts[int(c[0]) * 3 + 1]))
			var b := _map_pt(rect, float(pts[int(c[1]) * 3]), float(pts[int(c[1]) * 3 + 1]))
			draw_line(a, b, col, 2.0, true)
		for i in 21:
			var px := _map_pt(rect, float(pts[i * 3]), float(pts[i * 3 + 1]))
			var rad := 4.5 if i in [4, 8, 12, 16, 20] else 2.6
			draw_circle(px, rad, col)

	# rótulo do gesto reconhecido (acima da prévia)
	var eng := controls.engine
	if eng.label != "":
		var slot_t := "Slot %d" % (eng.label_slot + 1) if eng.label_slot >= 0 else ""
		var ltxt := ("%s  ·  %s" % [slot_t, eng.label]) if slot_t != "" else eng.label
		var ly := rect.position.y - 36.0
		var lleft := maxf(12.0, rect.position.x - 620.0)
		_text(Vector2(lleft, ly), ltxt, 19, Color(1.0, 0.93, 0.72), true, HORIZONTAL_ALIGNMENT_RIGHT, rect.end.x - lleft)
		if eng.label_progress >= 0.0:
			var bw := 220.0
			var bx := rect.end.x - bw
			var by := rect.position.y - 26.0
			draw_rect(Rect2(bx, by, bw, 7.0), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(bx, by, bw * clampf(eng.label_progress, 0.0, 1.0), 7.0), Color(1.0, 0.85, 0.42, 0.95))
	# flash de disparo / cancelamento (escondido enquanto está carregando um punho)
	var flash_ms := 1400
	if since >= 0 and since < flash_ms and eng.last_gesture != "" and not eng.is_charging():
		var is_abort := eng.last_gesture_type == "abort"
		var fslot := eng.last_gesture_slot
		var slot_t := ("Slot %d" % (fslot + 1)) if fslot >= 0 else ""
		var stxt := ""
		if is_abort:
			stxt = ("Cancelou · %s — %s" % [slot_t, eng.last_gesture]) if slot_t != "" else ("Cancelou: %s" % eng.last_gesture)
		else:
			stxt = ("%s — %s" % [slot_t, eng.last_gesture]) if slot_t != "" else eng.last_gesture
			var tname := _slot_name(fslot)
			if tname != "":
				stxt += "  → %s" % tname
		var fa := clampf(1.0 - float(since) / float(flash_ms), 0.0, 1.0)
		var fcol := Color(1.0, 0.72, 0.4, fa) if is_abort else Color(0.7, 1.0, 0.78, fa)
		var fleft := maxf(12.0, rect.position.x - 720.0)
		_text(Vector2(fleft, rect.position.y - 62.0), stxt, 26, fcol, true, HORIZONTAL_ALIGNMENT_RIGHT, rect.end.x - fleft)

	# histórico dos últimos 3 gestos reconhecidos (rodapé da prévia)
	if rect.size.x >= 260.0 and not eng.history.is_empty():
		var n := eng.history.size()
		var line_h := 15.0
		var base_y := rect.end.y - 8.0 - line_h * float(n - 1)
		var strip := Rect2(rect.position.x + 4.0, base_y - 11.0, rect.size.x - 8.0, line_h * float(n) + 10.0)
		draw_rect(strip, Color(0.02, 0.015, 0.06, 0.66))
		for hi in n:
			var h: Dictionary = eng.history[hi]
			var h_abort := String(h.get("type", "")) == "abort"
			var hs := "Slot %d · %s" % [int(h.get("slot", 0)) + 1, String(h.get("gesture", ""))]
			if h_abort:
				hs = "Cancelou " + hs
			var hcol := Color(1.0, 0.78, 0.5, 0.95) if h_abort else Color(0.82, 1.0, 0.86, 0.95)
			var age_steps := n - 1 - hi
			if age_steps >= 2:
				hcol.a *= 0.55
			elif age_steps == 1:
				hcol.a *= 0.8
			_text(Vector2(rect.position.x + 10.0, base_y + line_h * float(hi)), hs, 11, hcol, true, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20.0, 2)


func _draw_status(vs: Vector2) -> void:
	var rect := _preview_rect(vs)
	var y := vs.y - 14.0
	var info := ""
	if controls.demo_source:
		info = "Câmera (demo sintética)  ·  mãos: %d" % controls.latest_hands.size()
	else:
		info = "Câmera  %d fps  ·  mãos: %d" % [int(round(controls.fps)), controls.latest_hands.size()]
	if int(controls.latest_face.get("ok", 0)) == 1:
		if controls.head.calibrated:
			info += "  ·  cabeça: ok (%+.2f, %+.2f)" % [controls.head.yaw_norm, controls.head.pitch_norm]
		else:
			info += "  ·  cabeça: calibrando…"
	else:
		info += "  ·  cabeça: —"
	_text(Vector2(rect.position.x - 420.0, y), info, 12, Color(0.86, 0.85, 0.98, 0.85), true, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x + 420.0)


func _slot_name(slot: int) -> String:
	if main == null or main.powers == null:
		return ""
	var sl: Array = main.powers.kit.get("slots", [])
	if slot < 0 or slot >= sl.size():
		return ""
	var n := String((sl[slot] as Dictionary).get("name", ""))
	if n.length() > 18:
		n = n.substr(0, 17).strip_edges() + "."
	return n


func _draw_guide(vs: Vector2) -> void:
	var x := 22.0
	# logo abaixo do painel de ajuda do HUD (que tem 22 + 300 px no modo câmera)
	var y := 336.0
	if main != null and main.hud != null and main.hud.help_panel != null:
		y = maxf(336.0, main.hud.help_panel.position.y + main.hud.help_panel.size.y + 14.0)
	var w := 580.0
	var row_h := 38.0
	var h := 58.0 + row_h * float(GUIDE_LINES.size()) + 48.0
	var r := Rect2(x, y, w, h)
	draw_rect(r, Color(0.04, 0.035, 0.095, 0.82))
	draw_rect(r, Color(1, 1, 1, 0.14), false, 1.0)
	_text(Vector2(x + 16, y + 32), "MODO CÂMERA  ·  5 GESTOS = 5 TÉCNICAS", 18, Color(1.0, 0.9, 0.72))
	var ly := y + 58.0
	for i in GUIDE_LINES.size():
		var g: Array = GUIDE_LINES[i]
		var slot_i := int(SLOT_ORDER[i])
		var nm := _slot_name(slot_i)
		var txt := "%s  %s" % [String(g[0]), String(g[1])]
		_text(Vector2(x + 16, ly), txt, 14, Color(0.95, 0.93, 1.0))
		if nm != "":
			_text(Vector2(x + 30, ly + 15), "→ %s" % nm, 12, Color(0.72, 0.86, 1.0, 0.95))
		ly += row_h
	# rodapé
	_text(Vector2(x + 16, ly + 16), "Cabeça = mirar (C centraliza)  ·  Teclado 1–5 e mouse continuam", 12, Color(0.78, 0.76, 0.92))
	_text(Vector2(x + 16, ly + 33), "P tamanho da prévia  ·  H esconde/mostra esta guia  ·  Esc menu", 12, Color(0.78, 0.76, 0.92))


func _draw_calibration(vs: Vector2) -> void:
	var w := 520.0
	var x := vs.x * 0.5 - w * 0.5
	var y := 44.0
	if not controls.head.calibrated:
		var p := controls.head.calibration_progress()
		_text(Vector2(x, y), "Olhe para a frente para calibrar a cabeça…", 18, Color(1.0, 0.93, 0.72), true, HORIZONTAL_ALIGNMENT_CENTER, w)
		var bw := 240.0
		var bx := vs.x * 0.5 - bw * 0.5
		draw_rect(Rect2(bx, y + 10.0, bw, 6.0), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(bx, y + 10.0, bw * p, 6.0), Color(1.0, 0.85, 0.42, 0.95))
	elif _calib_flash > 0.0:
		var a := clampf(_calib_flash / 0.6, 0.0, 1.0)
		_text(Vector2(x, y), "Cabeça calibrada", 20, Color(0.72, 1.0, 0.8, a), true, HORIZONTAL_ALIGNMENT_CENTER, w)
