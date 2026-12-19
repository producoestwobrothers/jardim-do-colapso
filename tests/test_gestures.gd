extends SceneTree
## Testes headless do modo câmera (lógica pura: features, gestos, cabeça).
## Rodar:
##   tools\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_gestures.gd

const DT := 1.0 / 30.0

var _fails := 0
var _checks := 0
var _current := ""


func _init() -> void:
	_test_features()
	_test_pinch()
	_test_both()
	_test_push()
	_test_throw()
	_test_hold()
	_test_suspend_and_grace()
	_test_fire_lock()
	_test_priority_one_per_frame()
	_test_hold_blocks_taps()
	_test_throw_needs_descent()
	_test_pinch_after_fist()
	_test_both_easier_and_push_conflict()
	_test_throw_easier()
	_test_head_pose()
	_test_builder_roundtrip()
	print("[test] %s: %d checagens, %d falhas" % ["OK" if _fails == 0 else "FALHOU", _checks, _fails])
	quit(1 if _fails > 0 else 0)


func _begin(name: String) -> void:
	_current = name
	print("[test] -- %s" % name)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("[test] FALHA (%s): %s" % [_current, msg])


# ------------------------------------------------------------------ utilidades

func _hand_raw(pose: String, center: Vector2, scale: float, angle := 0.0, mirror := false) -> Dictionary:
	var pts := HandPoseBuilder.build(pose, center, scale, angle, mirror)
	return HandPoseBuilder.to_tracker(pts)


func _face(yaw_p := 0.0, pitch_p := 0.53) -> Dictionary:
	var fw := 0.24
	var fh := 0.34
	var mx := 0.6667
	var fy := 0.18
	var cy := fy + fh
	var chy := (fy + cy) * 0.5
	var nx := mx + yaw_p * fw
	var ny := fy + pitch_p * fh
	return {
		"ok": 1,
		"k": [
			[mx, fy],
			[mx, cy],
			[mx - fw * 0.5, chy],
			[mx + fw * 0.5, chy],
			[nx, ny],
		],
	}


func _feats(hands_raw: Array) -> Array:
	var out: Array = []
	for h in hands_raw:
		out.append(HandFeatures.parse(h))
	return out


func _feed(engine: GestureEngine, frames: int, producer: Callable, face: Dictionary = {}) -> Array:
	var got: Array = []
	for i in frames:
		var hands_raw: Array = producer.call(i)
		engine.update(_feats(hands_raw), face, DT)
		got.append_array(engine.take_events())
	return got


func _count(events: Array, type: String, slot: int) -> int:
	var n := 0
	for e in events:
		if String(e.get("type", "")) == type and int(e.get("slot", -1)) == slot:
			n += 1
	return n


# ------------------------------------------------------------------ testes

func _test_features() -> void:
	_begin("features")
	var c := Vector2(0.66, 0.60)
	var open := HandFeatures.parse(_hand_raw("open", c, 0.22))
	_check(open.is_open and open.extended_count == 4, "open deve ser is_open (ext=%d curl=%s thumb=%.2f pinch=%.2f)" % [open.extended_count, str(open.finger_curl), open.thumb_out, open.pinch_dist])
	_check(not open.is_fist and not open.is_pinch, "open não pode ser punho/pinça")
	var fist := HandFeatures.parse(_hand_raw("fist", c, 0.22))
	_check(fist.is_fist and not fist.is_open and not fist.is_pinch, "fist deve ser is_fist (ext=%d curl=%s thumb=%.2f)" % [fist.extended_count, str(fist.finger_curl), fist.thumb_out])
	var pinch := HandFeatures.parse(_hand_raw("pinch", c, 0.22))
	_check(pinch.is_pinch and not pinch.is_open and not pinch.is_fist, "pinch deve ser is_pinch (pinch=%.2f curl0=%.2f ext=%d)" % [pinch.pinch_dist, pinch.finger_curl[0], pinch.extended_count])
	var relaxed := HandFeatures.parse(_hand_raw("relaxed", c, 0.22))
	_check(not relaxed.is_open and not relaxed.is_fist and not relaxed.is_pinch, "relaxed deve ser neutra (ext=%d curls=%s thumb=%.2f)" % [relaxed.extended_count, str(relaxed.finger_curl), relaxed.thumb_out])
	# mão espelhada não muda a classificação
	var open_m := HandFeatures.parse(_hand_raw("open", c, 0.22, 0.25, true))
	_check(open_m.is_open, "open espelhada/rotacionada continua aberta")


func _test_pinch() -> void:
	_begin("pinça → slot 3 (índice 2)")
	var eng := GestureEngine.new()
	var face := _face()
	var a := _feed(eng, 20, func(_i: int) -> Array: return [_hand_raw("pinch", Vector2(0.66, 0.60), 0.22)], face)
	_check(_count(a, "press", 2) == 1 and _count(a, "release", 2) == 1, "pinça deve gerar 1 tap no slot 2 (veio %s)" % str(a))
	_check(eng.trigger_count[2] == 1, "trigger_count[2] == 1")
	# segurar a pinça não redispara
	var b := _feed(eng, 40, func(_i: int) -> Array: return [_hand_raw("pinch", Vector2(0.66, 0.60), 0.22)], face)
	_check(eng.trigger_count[2] == 1 and b.is_empty(), "pinça contínua não redispara (eventos=%s)" % str(b))
	# soltar e repetir dispara de novo
	_feed(eng, 8, func(_i: int) -> Array: return [_hand_raw("relaxed", Vector2(0.66, 0.60), 0.22)], face)
	_feed(eng, 20, func(_i: int) -> Array: return [_hand_raw("pinch", Vector2(0.66, 0.60), 0.22)], face)
	_check(eng.trigger_count[2] == 2, "segunda pinça dispara (count=%d)" % eng.trigger_count[2])


func _test_both() -> void:
	_begin("duas mãos → slot 1 (índice 0)")
	var eng := GestureEngine.new()
	var face := _face()
	var both := func(_i: int) -> Array:
		return [
			_hand_raw("open", Vector2(0.50, 0.60), 0.23, 0.12),
			_hand_raw("open", Vector2(0.81, 0.60), 0.23, -0.12),
		]
	var a := _feed(eng, 45, both, face)
	_check(_count(a, "press", 0) == 1 and _count(a, "release", 0) == 1, "duas mãos devem gerar 1 tap no slot 0 (veio %s)" % str(a))
	_check(eng.trigger_count[0] == 1, "trigger_count[0] == 1")
	var b := _feed(eng, 40, both, face)
	_check(b.is_empty() and eng.trigger_count[0] == 1, "segurar as duas mãos não redispara (eventos=%s)" % str(b))
	# soltar (mãos somem) e repetir
	_feed(eng, 12, func(_i: int) -> Array: return [], face)
	_feed(eng, 45, both, face)
	_check(eng.trigger_count[0] == 2, "segunda vez dispara (count=%d)" % eng.trigger_count[0])
	# uma mão só não dispara o slot 0
	var eng2 := GestureEngine.new()
	var c := _feed(eng2, 45, func(_i: int) -> Array: return [_hand_raw("open", Vector2(0.66, 0.60), 0.23)], face)
	_check(_count(c, "press", 0) == 0, "uma mão só não dispara duas mãos")


func _test_push() -> void:
	_begin("empurrão → slot 4 (índice 3)")
	var eng := GestureEngine.new()
	var face := _face()
	var grow := func(i: int) -> Array:
		var t := float(i) * DT
		var sc := 0.20 * exp(1.45 * t)
		return [_hand_raw("open", Vector2(0.6667, 0.62), sc)]
	var a := _feed(eng, 14, grow, face)
	_check(_count(a, "press", 3) == 1 and _count(a, "release", 3) == 1, "empurrão (crescimento) deve gerar 1 tap no slot 3 (veio %s)" % str(a))
	_check(eng.trigger_count[3] == 1, "trigger_count[3] == 1")
	# mão para de crescer (fica parada) → solta o latch, mas não redispara
	var a2 := _feed(eng, 30, func(_i: int) -> Array: return [_hand_raw("open", Vector2(0.6667, 0.62), 0.395)], face)
	_check(_count(a2, "press", 3) == 0 and eng.trigger_count[3] == 1, "mão parada não redispara (eventos=%s)" % str(a2))
	# novo empurrão
	var grow2 := func(i: int) -> Array:
		var t := float(i) * DT
		var sc := 0.26 * exp(1.5 * t)
		return [_hand_raw("open", Vector2(0.6667, 0.62), sc)]
	var a3 := _feed(eng, 16, grow2, face)
	_check(_count(a3, "press", 3) == 1 and eng.trigger_count[3] == 2, "segundo empurrão dispara (count=%d, eventos=%s)" % [eng.trigger_count[3], str(a3)])
	# mão aberta fora do peito (baixa) crescendo não dispara
	var eng2 := GestureEngine.new()
	var low := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", Vector2(0.6667, 1.22), 0.20 * exp(1.6 * t))]
	var b := _feed(eng2, 20, low, face)
	_check(_count(b, "press", 3) == 0, "empurrão fora da zona do peito não dispara")


func _test_throw() -> void:
	_begin("arremesso → slot 5 (índice 4)")
	var eng := GestureEngine.new()
	var face := _face()
	var throw1 := func(i: int) -> Array:
		var y := 0.16 + 1.25 * float(i) * DT
		return [_hand_raw("open", Vector2(0.30, y), 0.22)]
	var a := _feed(eng, 30, throw1, face)
	_check(_count(a, "press", 4) == 1 and _count(a, "release", 4) == 1, "arremesso deve gerar 1 tap no slot 4 (veio %s)" % str(a))
	_check(eng.trigger_count[4] == 1, "trigger_count[4] == 1")
	# mão parada ao lado da cabeça não dispara
	var still := func(_i: int) -> Array: return [_hand_raw("open", Vector2(0.30, 0.30), 0.22)]
	var b := _feed(eng, 40, still, face)
	_check(_count(b, "press", 4) == 0, "mão parada ao lado da cabeça não dispara (eventos=%s)" % str(b))
	# fora da zona lateral (à frente do rosto) descendo rápido não dispara
	var eng2 := GestureEngine.new()
	var front := func(i: int) -> Array:
		var y := 0.10 + 1.4 * float(i) * DT
		return [_hand_raw("open", Vector2(0.6667, y), 0.22)]
	var c := _feed(eng2, 24, front, face)
	_check(_count(c, "press", 4) == 0, "movimento no centro (frente do rosto) não dispara arremesso")
	# segundo arremesso depois de sair da zona e voltar
	_feed(eng, 20, func(_i: int) -> Array: return [], face)
	var a2 := _feed(eng, 30, throw1, face)
	_check(_count(a2, "press", 4) == 1 and eng.trigger_count[4] == 2, "segundo arremesso dispara (count=%d, eventos=%s)" % [eng.trigger_count[4], str(a2)])


func _test_hold() -> void:
	_begin("punho → abrir (slot 2 / índice 1) + abortar")
	var face := _face()
	var c := Vector2(0.66, 0.60)
	var eng := GestureEngine.new()

	# (a) punho carrega, mão some → abort (sem release)
	var a := _feed(eng, 12, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(a, "press", 1) == 1 and _count(a, "release", 1) == 0, "punho carrega: 1 press sem release (veio %s)" % str(a))
	_check(eng.is_charging() and eng.hold_state == 1, "eng.charging true após press")
	var b := _feed(eng, 25, func(_i: int) -> Array: return [], face)
	_check(_count(b, "abort", 1) == 1 and _count(b, "release", 1) == 0, "mão sumiu → abort sem release (veio %s)" % str(b))
	_check(not eng.is_charging() and eng.trigger_count[1] == 1 and eng.abort_count[1] == 1, "estado limpo após abortar")

	# (b) pausa curta (< TRACK_MISS) não cancela; abrir a mão depois → release
	_feed(eng, 6, func(_i: int) -> Array: return [_hand_raw("relaxed", c, 0.22)], face)
	_feed(eng, 10, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(eng.is_charging(), "novo punho carrega")
	_feed(eng, 3, func(_i: int) -> Array: return [], face)
	_check(eng.is_charging(), "sumiço curto (0,1 s) não cancela")
	var c2 := _feed(eng, 12, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(c2, "abort", 1) == 0 and eng.is_charging(), "punho volta e continua carregando")
	var d := _feed(eng, 12, func(_i: int) -> Array: return [_hand_raw("open", c, 0.22)], face)
	_check(_count(d, "release", 1) == 1 and _count(d, "abort", 1) == 0, "abrir a mão → release (veio %s)" % str(d))
	_check(eng.hold_state == 2 and not eng.is_charging(), "após lançar fica esperando descanso (state 2)")

	# (c) mão aberta parada não redispara; descanso (pose neutra) libera
	var e := _feed(eng, 20, func(_i: int) -> Array: return [_hand_raw("open", c, 0.22)], face)
	_check(e.is_empty() and eng.trigger_count[1] == 2, "mão aberta contínua não redispara (eventos=%s)" % str(e))
	_feed(eng, 8, func(_i: int) -> Array: return [_hand_raw("relaxed", c, 0.22)], face)
	_check(eng.hold_state == 0, "pose neutra libera latch (state=%d)" % eng.hold_state)

	# (d) punho → pose neutra (não abre) por 0,16 s → abort
	var f := _feed(eng, 10, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(f, "press", 1) == 1 and eng.is_charging(), "terceiro punho carrega")
	var g := _feed(eng, 12, func(_i: int) -> Array: return [_hand_raw("relaxed", c, 0.22)], face)
	_check(_count(g, "abort", 1) == 1 and _count(g, "release", 1) == 0, "pose quebrada → abort (veio %s)" % str(g))
	_check(eng.trigger_count[1] == 3 and eng.abort_count[1] == 2, "contadores finais hold: trig=%d abort=%d" % [eng.trigger_count[1], eng.abort_count[1]])


func _test_suspend_and_grace() -> void:
	_begin("suspend cancela carga + grace")
	var face := _face()
	var c := Vector2(0.66, 0.60)
	var eng := GestureEngine.new()
	_feed(eng, 10, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(eng.is_charging(), "carregando antes de suspender")
	eng.suspend()
	var ev := eng.take_events()
	_check(_count(ev, "abort", 1) == 1, "suspend emite abort (eventos=%s)" % str(ev))
	_check(not eng.is_charging() and eng.hold_state == 0, "suspend limpa estado")
	# durante o grace (0,35 s) punho não dispara
	var a := _feed(eng, 8, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(a, "press", 1) == 0, "durante grace não dispara (eventos=%s)" % str(a))
	# depois do grace, punho contínuo volta a carregar
	var b := _feed(eng, 25, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(b, "press", 1) == 1, "após grace volta a carregar (eventos=%s)" % str(b))


func _test_fire_lock() -> void:
	_begin("trava curta após disparo (não emenda gesto)")
	var eng := GestureEngine.new()
	var face := _face()
	var pinch := func(_i: int) -> Array: return [_hand_raw("pinch", Vector2(0.66, 0.60), 0.22)]
	var a := _feed(eng, 6, pinch, face)
	_check(_count(a, "press", 2) == 1, "pinça disparou (eventos=%s)" % str(a))
	# troca para mão aberta no peito crescendo rápido (empurrão) dentro da trava (0,3 s)
	var grow0 := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", Vector2(0.6667, 0.62), 0.20 * exp(1.8 * t))]
	var b := _feed(eng, 4, grow0, face)
	_check(_count(b, "press", 3) == 0 and eng.trigger_count[3] == 0, "empurrão não dispara dentro da trava (eventos=%s)" % str(b))
	# depois da trava, continuando o crescimento, o empurrão dispara uma vez
	var grow1 := func(i: int) -> Array:
		var t := 4.0 * DT + float(i) * DT
		return [_hand_raw("open", Vector2(0.6667, 0.62), 0.20 * exp(1.8 * t))]
	var c := _feed(eng, 24, grow1, face)
	_check(_count(c, "press", 3) == 1 and eng.trigger_count[3] == 1, "após a trava o empurrão dispara 1 vez (eventos=%s, count=%d)" % [str(c), eng.trigger_count[3]])


func _test_priority_one_per_frame() -> void:
	_begin("um gesto por quadro (prioridade pinça > empurrão)")
	var eng := GestureEngine.new()
	var face := _face()
	var double_frames: Array = []
	for i in 10:
		var t := float(i) * DT
		var hands := [
			_hand_raw("pinch", Vector2(0.90, 0.72), 0.22),
			_hand_raw("open", Vector2(0.50, 0.60), 0.20 * exp(1.6 * t)),
		]
		eng.update(_feats(hands), face, DT)
		var evs := eng.take_events()
		var slots := {}
		for e in evs:
			if String(e["type"]) == "press":
				slots[int(e["slot"])] = true
		if slots.size() > 1:
			double_frames.append(i)
	_check(double_frames.is_empty(), "nunca dois presses no mesmo quadro (quadros=%s)" % str(double_frames))
	_check(eng.trigger_count[2] == 1, "pinça disparou 1 vez (count=%d)" % eng.trigger_count[2])
	_check(eng.trigger_count[3] == 0, "empurrão não disparou junto (count=%d)" % eng.trigger_count[3])


func _test_hold_blocks_taps() -> void:
	_begin("punho carregando bloqueia outros gestos")
	var eng := GestureEngine.new()
	var face := _face()
	var c := Vector2(0.66, 0.62)
	var a := _feed(eng, 8, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(a, "press", 1) == 1 and eng.is_charging(), "punho carregou (eventos=%s)" % str(a))
	# abre a mão e já cresce no peito: lança, mas não emenda empurrão/pinça/arremesso/duas mãos
	var grow := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", c, 0.22 * exp(1.8 * t))]
	var b := _feed(eng, 10, grow, face)
	_check(_count(b, "release", 1) == 1, "abrir lançou (eventos=%s)" % str(b))
	_check(_count(b, "press", 3) == 0 and _count(b, "press", 2) == 0 and _count(b, "press", 4) == 0, "sem gestos emendados depois de abrir (eventos=%s)" % str(b))
	_check(eng.trigger_count[3] == 0 and eng.trigger_count[0] == 0, "contadores limpos (trig=%s)" % str(eng.trigger_count))


func _test_throw_needs_descent() -> void:
	_begin("arremesso exige descida ao lado da cabeça")
	var face := _face()
	# crescer ao lado da cabeça (sem descer) não é arremesso
	var eng := GestureEngine.new()
	var grow_side := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", Vector2(0.30, 0.30), 0.20 * exp(1.6 * t))]
	var a := _feed(eng, 16, grow_side, face)
	_check(_count(a, "press", 4) == 0 and eng.trigger_count[4] == 0, "crescer ao lado da cabeça não é arremesso (eventos=%s)" % str(a))
	# descer claro ao lado da cabeça dispara
	var eng2 := GestureEngine.new()
	var down := func(i: int) -> Array:
		var y := 0.10 + 1.20 * float(i) * DT
		return [_hand_raw("open", Vector2(0.30, y), 0.22)]
	var b := _feed(eng2, 20, down, face)
	_check(_count(b, "press", 4) == 1 and eng2.trigger_count[4] == 1, "descer rápido ao lado dispara (eventos=%s)" % str(b))


func _test_pinch_after_fist() -> void:
	_begin("pinça não conta no meio da transição do punho")
	var eng := GestureEngine.new()
	var face := _face()
	var c := Vector2(0.66, 0.60)
	var a := _feed(eng, 8, func(_i: int) -> Array: return [_hand_raw("fist", c, 0.22)], face)
	_check(_count(a, "press", 1) == 1, "punho carregou (eventos=%s)" % str(a))
	var p1 := _feed(eng, 12, func(_i: int) -> Array: return [_hand_raw("pinch", c, 0.22)], face)
	_check(_count(p1, "abort", 1) == 1 and _count(p1, "release", 1) == 0, "pose quebrada cancela a carga (eventos=%s)" % str(p1))
	_check(_count(p1, "press", 2) == 0, "pinça não dispara na transição (eventos=%s)" % str(p1))
	var p2 := _feed(eng, 16, func(_i: int) -> Array: return [_hand_raw("pinch", c, 0.22)], face)
	_check(_count(p2, "press", 2) == 1, "pinça firme depois dispara (eventos=%s)" % str(p2))


func _test_both_easier_and_push_conflict() -> void:
	_begin("duas mãos lado a lado (mais fácil) e sem empurrão roubando")
	var face := _face()
	# mãos mais afastadas: scale 0,15 e distância 0,34 ≈ 2,3 larguras de palma (antes 1,65 não pegava)
	var spaced := func(_i: int) -> Array:
		return [
			_hand_raw("open", Vector2(0.50, 0.62), 0.15, 0.1),
			_hand_raw("open", Vector2(0.84, 0.62), 0.15, -0.1),
		]
	var eng := GestureEngine.new()
	var a := _feed(eng, 45, spaced, face)
	_check(_count(a, "press", 0) == 1, "duas mãos lado a lado mais afastadas disparam slot 1 (eventos=%s)" % str(a))
	# duas mãos no peito crescendo (vindo para a câmera) não podem virar empurrão
	var eng2 := GestureEngine.new()
	var both_grow := func(i: int) -> Array:
		var t := float(i) * DT
		var sc := 0.15 * exp(1.8 * t)
		return [
			_hand_raw("open", Vector2(0.50, 0.62), sc, 0.1),
			_hand_raw("open", Vector2(0.84, 0.62), sc, -0.1),
		]
	var b := _feed(eng2, 18, both_grow, face)
	_check(_count(b, "press", 3) == 0 and eng2.trigger_count[3] == 0, "crescimento das duas mãos juntas não dispara empurrão (eventos=%s)" % str(b))
	_check(_count(b, "press", 0) == 1 and eng2.trigger_count[0] == 1, "as duas mãos disparam o slot 1 uma vez (eventos=%s, trig=%s)" % [str(b), str(eng2.trigger_count)])
	# uma mão só no peito mostra a dica de trazer a outra
	var eng3 := GestureEngine.new()
	_feed(eng3, 4, func(_i: int) -> Array: return [_hand_raw("open", Vector2(0.66, 0.62), 0.22)], face)
	_check(eng3.label.find("outra mão") >= 0, "uma mão no peito mostra dica de trazer a outra (label='%s')" % eng3.label)
	# as duas mãos juntas descendo não viram arremesso
	var eng4 := GestureEngine.new()
	var both_down := func(i: int) -> Array:
		var y := 0.55 + 0.90 * float(i) * DT
		return [
			_hand_raw("open", Vector2(0.50, y), 0.15, 0.1),
			_hand_raw("open", Vector2(0.84, y), 0.15, -0.1),
		]
	var d := _feed(eng4, 10, both_down, face)
	_check(_count(d, "press", 4) == 0 and eng4.trigger_count[4] == 0, "duas mãos lado a lado descendo não disparam arremesso (eventos=%s)" % str(d))


func _test_throw_easier() -> void:
	_begin("arremesso mais alcançável (descida moderada ao lado da cabeça)")
	var face := _face()
	# descida moderada (0,65 alturas/s) na zona lateral dispara
	var eng := GestureEngine.new()
	var moderate := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", Vector2(0.30, 0.22 + 0.65 * t), 0.22)]
	var a := _feed(eng, 24, moderate, face)
	_check(_count(a, "press", 4) == 1 and eng.trigger_count[4] == 1, "descida moderada (0,65) ao lado da cabeça dispara arremesso (eventos=%s)" % str(a))
	# descida que começa na altura da orelha/ombro (mais embaixo) também dispara
	var eng2 := GestureEngine.new()
	var lower := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", Vector2(0.30, 0.50 + 0.70 * t), 0.22)]
	var b := _feed(eng2, 16, lower, face)
	_check(_count(b, "press", 4) == 1 and eng2.trigger_count[4] == 1, "descida começando mais baixa ao lado da cabeça dispara (eventos=%s)" % str(b))
	# descida lenta demais (0,30) não dispara e mostra a dica
	var eng3 := GestureEngine.new()
	var slow := func(i: int) -> Array:
		var t := float(i) * DT
		return [_hand_raw("open", Vector2(0.30, 0.18 + 0.30 * t), 0.22)]
	var c := _feed(eng3, 24, slow, face)
	_check(_count(c, "press", 4) == 0 and eng3.trigger_count[4] == 0, "descida lenta não dispara arremesso (eventos=%s)" % str(c))
	_check(eng3.label.find("desça rápido") >= 0, "mão parada/lenta ao lado da cabeça mostra a dica (label='%s')" % eng3.label)


func _test_head_pose() -> void:
	_begin("cabeça = mira (HeadPose)")
	var hp := HeadPose.new()
	# calibração com rosto neutro
	var neutral := _face(0.0, 0.53)
	for i in 20:
		var d := hp.update(neutral, DT)
		if i <= 13:
			_check(d == Vector2.ZERO, "durante calibração não gira (i=%d d=%s)" % [i, str(d)])
	_check(hp.calibrated, "calibra após ~0,45 s")
	# sem rosto → não gira
	_check(hp.update({"ok": 0}, DT) == Vector2.ZERO, "sem rosto não gira")
	# cabeça para a direita (nariz para a direita) → dyaw negativo (como mouse para a direita)
	hp.reset_calibration()
	for i in 16:
		hp.update(neutral, DT)
	_check(hp.calibrated, "recalibrou")
	var right := _face(0.15, 0.53)
	var sum_yaw := 0.0
	for i in 30:
		sum_yaw += hp.update(right, DT).x
	_check(sum_yaw < -0.55 and sum_yaw > -1.20, "cabeça p/ direita gira contido em ~1 s (soma dyaw=%.3f)" % sum_yaw)
	# esquerda → dyaw positivo
	hp.reset_calibration()
	for i in 16:
		hp.update(neutral, DT)
	var left := _face(-0.15, 0.53)
	var sum_yaw_l := 0.0
	for i in 30:
		sum_yaw_l += hp.update(left, DT).x
	_check(sum_yaw_l > 0.55 and sum_yaw_l < 1.20, "cabeça p/ esquerda gira contido (soma dyaw=%.3f)" % sum_yaw_l)
	# olhar para cima (pitch proxy menor) → dpitch positivo
	hp.reset_calibration()
	for i in 16:
		hp.update(neutral, DT)
	var up := _face(0.0, 0.53 - 0.22)
	var sum_pitch := 0.0
	for i in 30:
		sum_pitch += hp.update(up, DT).y
	_check(sum_pitch > 0.8, "cabeça p/ cima olha para cima (soma dpitch=%.3f)" % sum_pitch)
	# zona morta: desvio pequeno não gira (yaw até 0,032, pitch até 0,020)
	hp.reset_calibration()
	for i in 16:
		hp.update(neutral, DT)
	var tiny := _face(0.025, 0.53 + 0.016)
	var sum_tiny := Vector2.ZERO
	for i in 30:
		sum_tiny += hp.update(tiny, DT)
	_check(absf(sum_tiny.x) < 0.002 and absf(sum_tiny.y) < 0.002, "dentro da zona morta não gira (soma=%s)" % str(sum_tiny))
	# pouco além da zona morta já responde devagar (sem segurar o início com curva)
	hp.reset_calibration()
	for i in 16:
		hp.update(neutral, DT)
	var small := _face(0.06, 0.53)
	var sum_small := 0.0
	for i in 10:
		sum_small += hp.update(small, DT).x
	_check(sum_small < -0.02 and sum_small > -0.12, "virada pequena (0,06) gira suave em ~0,33 s (soma dyaw=%.3f)" % sum_small)
	# olhada leve para o lado (0,08) por 1 s não pode dar "muitas voltas"
	hp.reset_calibration()
	for i in 16:
		hp.update(neutral, DT)
	var glance := _face(0.08, 0.53)
	var sum_glance := 0.0
	for i in 30:
		sum_glance += hp.update(glance, DT).x
	_check(sum_glance < -0.10 and sum_glance > -0.55, "olhada lateral leve (0,08) em 1 s gira pouco (soma dyaw=%.3f)" % sum_glance)
	# rosto inválido (tamanho zero) não gera NaN
	var bad := {"ok": 1, "k": [[0.5, 0.2], [0.5, 0.2], [0.5, 0.2], [0.5, 0.2], [0.5, 0.2]]}
	var d_bad := hp.update(bad, DT)
	_check(not is_nan(d_bad.x) and not is_nan(d_bad.y), "rosto degenerado não gera NaN")
	# proxies
	_check(HeadPose.proxies({"ok": 0}).is_empty(), "proxies sem rosto = {}")
	_check(not HeadPose.proxies(_face(0.1, 0.5)).is_empty(), "proxies com rosto ok")


func _test_builder_roundtrip() -> void:
	_begin("HandPoseBuilder")
	var pts := HandPoseBuilder.build("open", Vector2(0.5, 0.5), 0.2)
	_check(pts.size() == 21, "21 pontos")
	var raw := HandPoseBuilder.to_tracker(pts)
	_check((raw["p"] as Array).size() == 63, "63 floats no pacote")
	var f := HandFeatures.parse(raw)
	_check(absf(f.center.x - 0.5) < 0.002 and absf(f.center.y - 0.5) < 0.002, "centro da mão = centro pedido (%s)" % str(f.center))
	_check(absf(f.palm_len - 0.197) < 0.01, "palm_len ≈ 0.197 (veio %.3f)" % f.palm_len)
	var blend := HandPoseBuilder.blend(HandPoseBuilder.local_pose("open"), HandPoseBuilder.local_pose("fist"), 0.5)
	_check(blend.size() == 21, "blend devolve 21 pontos")
