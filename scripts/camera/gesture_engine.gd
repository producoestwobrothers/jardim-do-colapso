class_name GestureEngine
extends RefCounted
## Máquina de estados dos 5 gestos canônicos de mão → 5 slots do kit atual.
## Lógica pura (sem nós): recebe as mãos já processadas (HandFeatures) a cada
## quadro e devolve eventos press/release/abort em `events`.
##
##   1  duas mãos abertas lado a lado à frente do peito, segurar 0,4 s -> slot 0 (toque)
##   2  punho fechado (segurar) -> abrir a mão                          -> slot 1 (hold; sumir cancela)
##   3  pinça (polegar+indicador) ~0,15 s                               -> slot 2 (toque)
##   4  palma aberta no peito, empurrão para frente                     -> slot 3 (toque)
##   5  palma aberta ao lado da cabeça + descer rápido (arremesso)     -> slot 4 (toque)
##
## "Toque" = press + release imediatos (habilidades mode "press").

const ASP := 4.0 / 3.0

const GESTURES := [
	{"slot": 0, "name": "Duas mãos abertas", "short": "Duas mãos", "icon": "🙌"},
	{"slot": 1, "name": "Punho → abrir", "short": "Punho", "icon": "✊"},
	{"slot": 2, "name": "Pinça", "short": "Pinça", "icon": "🤏"},
	{"slot": 3, "name": "Empurrão", "short": "Empurrão", "icon": "🖐"},
	{"slot": 4, "name": "Arremesso", "short": "Arremesso", "icon": "🖐↗"},
]

# --- rastreamento de mãos
const TRACK_MISS := 0.22
const MATCH_DIST := 0.30
const DWELL_ON := 0.04
const DWELL_OFF := 0.06

# --- zona do peito / cabeça
const CHEST_X0 := 0.20
const CHEST_X1 := 0.80
const CHEST_Y0 := 0.34
const CHEST_Y1 := 1.10
const SIDE_NEAR := 0.62     # múltiplos da largura do rosto
const SIDE_FAR := 2.80
const SIDE_UP := 1.20
const SIDE_DOWN := 1.25

# --- tempos e limiares por gesto
const FIST_ENGAGE := 0.10
const FIST_LOST_ABORT := 0.12
const FIST_RELAX_ABORT := 0.16
const HOLD_REST_OFF := 0.10
const PINCH_HOLD := 0.11        # + 0,04 s de dwell = ~0,15 s
const PINCH_FIST_SETTLE := 0.12 # pinça não conta logo depois de um punho (transição)
const PUSH_RATE := 1.05         # crescimento relativo da mão por segundo
const PUSH_TIME := 0.07
const PUSH_UNLATCH_RATE := 0.40
const PUSH_UNLATCH_TIME := 0.28
const THROW_VY := 0.55          # descida clara ao lado da cabeça (alturas/s)
const THROW_TIME := 0.06
const THROW_UNLATCH_TIME := 0.25
const BOTH_HOLD := 0.40
const BOTH_DIST_K := 2.60        # mãos lado a lado cabem até ~2,6 larguras de palma
const BOTH_UNLATCH_TIME := 0.18
const FIRE_LOCK := 0.30         # pausa curta após qualquer disparo/cancelamento
const GRACE := 0.35
const HISTORY_MAX := 3

var events: Array = []
var tracks: Array = []
var trigger_count: Array = [0, 0, 0, 0, 0]
var abort_count: Array = [0, 0, 0, 0, 0]

# estado do slot 2 (punho)
var hold_state := 0   # 0 livre, 1 carregando, 2 esperando a mão abrir de novo
var hold_id := -1
var hold_timer := 0.0
var hold_lost := 0.0
var hold_relax := 0.0

var _next_id := 1
var _face: Dictionary = {}
var _grace := 0.0
var _fire_lock := 0.0
var _fired_now := false
var _both_t := 0.0
var _both_latched := false
var _both_off := 0.0
var _push_latched := false
var _push_off := 0.0
var _throw_latched := false
var _throw_off := 0.0

# rótulo do gesto em andamento (para o HUD)
var label := ""
var label_slot := -1
var label_progress := -1.0
var label_prio := -1
var last_gesture := ""
var last_gesture_type := ""   # "press" ou "abort" (release não sobrescreve)
var last_gesture_slot := -1
var last_gesture_ms := 0
var history: Array = []       # últimos HISTORY_MAX gestos (slot, gesto, tipo, ms)


func reset() -> void:
	events.clear()
	tracks.clear()
	trigger_count = [0, 0, 0, 0, 0]
	abort_count = [0, 0, 0, 0, 0]
	hold_state = 0
	hold_id = -1
	hold_timer = 0.0
	hold_lost = 0.0
	hold_relax = 0.0
	_both_t = 0.0
	_both_latched = false
	_both_off = 0.0
	_push_latched = false
	_push_off = 0.0
	_throw_latched = false
	_throw_off = 0.0
	_grace = 0.0
	_fire_lock = 0.0
	_fired_now = false
	label = ""
	label_slot = -1
	label_progress = -1.0
	label_prio = -1
	last_gesture = ""
	last_gesture_type = ""
	last_gesture_slot = -1
	last_gesture_ms = 0
	history.clear()


## Suspende (pausa, cinematográfica, trava): cancela carga em andamento e
## exige um respiro (grace) antes de voltar a aceitar gestos.
func suspend() -> void:
	if hold_state == 1:
		_emit_abort(1, "Punho → abrir")
	hold_state = 0
	hold_id = -1
	hold_timer = 0.0
	hold_lost = 0.0
	hold_relax = 0.0
	tracks.clear()
	_both_t = 0.0
	_both_latched = false
	_both_off = 0.0
	_push_latched = false
	_push_off = 0.0
	_throw_latched = false
	_throw_off = 0.0
	_grace = GRACE
	_fired_now = false
	label = ""
	label_slot = -1
	label_progress = -1.0
	label_prio = -1


func is_charging() -> bool:
	return hold_state == 1


func is_idle() -> bool:
	return tracks.is_empty() and hold_state == 0 and not _push_latched and not _throw_latched and not _both_latched


func update(feats: Array, face: Dictionary, dt: float) -> Array:
	_face = face
	dt = clampf(dt, 0.0, 0.1)
	if dt <= 0.0:
		return events
	if _fire_lock > 0.0:
		_fire_lock = maxf(0.0, _fire_lock - dt)
	_update_tracks(feats, dt)
	_fired_now = false
	if _grace > 0.0:
		_grace -= dt
		label = ""
		label_slot = -1
		label_progress = -1.0
		label_prio = -1
		return events
	label = ""
	label_slot = -1
	label_progress = -1.0
	label_prio = -1
	# prioridade: punho > pinça > arremesso > empurrão > duas mãos;
	# no máximo UM gesto novo dispara por quadro.
	_eval_hold(dt)
	if not _fired_now:
		_eval_pinch(dt)
	if not _fired_now:
		_eval_throw(dt)
	if not _fired_now:
		_eval_push(dt)
	if not _fired_now:
		_eval_both(dt)
	return events


## Pode disparar um gesto novo agora? (trava curta, nada disparou neste quadro
## e nenhuma carga de punho em andamento/descanso)
func _can_fire() -> bool:
	return _fire_lock <= 0.0 and not _fired_now and hold_state == 0


func take_events() -> Array:
	var out := events.duplicate()
	events.clear()
	return out


# ------------------------------------------------------------------ trilha de mãos

func _new_track(feat: HandFeatures, dt: float) -> Dictionary:
	var tr := {
		"id": _next_id, "feat": feat, "center": feat.center, "scale": feat.palm_len,
		"vcenter": Vector2.ZERO, "scale_rate": 0.0, "missed": 0.0, "updated": true,
		"open": false, "fist": false, "pinch": false,
		"open_on": 0.0, "open_off": 0.0, "fist_on": 0.0, "fist_off": 1.0 if not feat.is_fist else 0.0,
		"pinch_on": 0.0, "pinch_off": 0.0,
		"push_t": 0.0, "throw_t": 0.0, "pinch_t": 0.0, "pinch_fired": false,
	}
	_hyst(tr, "open", feat.is_open, dt)
	_hyst(tr, "fist", feat.is_fist, dt)
	_hyst(tr, "pinch", feat.is_pinch, dt)
	return tr


func _update_tracks(feats: Array, dt: float) -> void:
	for tr in tracks:
		tr["updated"] = false
	for feat_v in feats:
		var feat: HandFeatures = feat_v as HandFeatures
		if feat == null:
			continue
		var best = null
		var best_d := MATCH_DIST
		for tr in tracks:
			if tr["updated"]:
				continue
			var d: float = (tr["center"] as Vector2).distance_to(feat.center)
			if d < best_d:
				best_d = d
				best = tr
		if best == null:
			_next_id += 1
			var nt := _new_track(feat, dt)
			tracks.append(nt)
			continue
		best["updated"] = true
		var prev_c: Vector2 = best["center"]
		var prev_s: float = best["scale"]
		var gap: float = float(best["missed"]) + dt
		if gap <= dt * 1.6:
			var inst_v: Vector2 = (feat.center - prev_c) / dt
			best["vcenter"] = (best["vcenter"] as Vector2).lerp(inst_v, 1.0 - exp(-dt * 14.0))
			var inst_r: float = ((feat.palm_len - prev_s) / maxf(prev_s, 0.04)) / dt
			best["scale_rate"] = lerpf(float(best["scale_rate"]), inst_r, 1.0 - exp(-dt * 16.0))
		else:
			best["vcenter"] = Vector2.ZERO
			best["scale_rate"] = 0.0
		best["feat"] = feat
		best["center"] = feat.center
		best["scale"] = feat.palm_len
		best["missed"] = 0.0
		_hyst(best, "open", feat.is_open, dt)
		_hyst(best, "fist", feat.is_fist, dt)
		_hyst(best, "pinch", feat.is_pinch, dt)
	for i in range(tracks.size() - 1, -1, -1):
		var tr = tracks[i]
		if tr["updated"]:
			continue
		tr["missed"] = float(tr["missed"]) + dt
		tr["vcenter"] = Vector2.ZERO
		tr["scale_rate"] = 0.0
		if float(tr["missed"]) > TRACK_MISS:
			tracks.remove_at(i)


func _hyst(tr: Dictionary, key: String, raw: bool, dt: float) -> void:
	if raw:
		tr[key + "_off"] = 0.0
		if not bool(tr[key]):
			tr[key + "_on"] = float(tr[key + "_on"]) + dt
			if float(tr[key + "_on"]) >= DWELL_ON:
				tr[key] = true
	else:
		tr[key + "_on"] = 0.0
		# `_off` = tempo desde que o valor cru ficou false (usado p/ pinça após punho)
		tr[key + "_off"] = float(tr[key + "_off"]) + dt
		if bool(tr[key]) and float(tr[key + "_off"]) >= DWELL_OFF:
			tr[key] = false


func _find_track(id: int) -> Dictionary:
	for tr in tracks:
		if int(tr["id"]) == id:
			return tr
	return {}


# ------------------------------------------------------------------ geometria

func _in_chest(c: Vector2) -> bool:
	return c.x > CHEST_X0 * ASP and c.x < CHEST_X1 * ASP and c.y > CHEST_Y0 and c.y < CHEST_Y1


func _head_info() -> Dictionary:
	var k = _face.get("k", [])
	if int(_face.get("ok", 0)) == 1 and k is Array and k.size() >= 5:
		var cx: float = (float(k[2][0]) + float(k[3][0])) * 0.5
		var cy: float = (float(k[0][1]) + float(k[1][1])) * 0.5
		var w: float = maxf(absf(float(k[2][0]) - float(k[3][0])), 0.06)
		return {"ok": true, "cx": cx, "cy": cy, "w": w}
	return {"ok": false, "cx": ASP * 0.5, "cy": 0.30, "w": 0.26}


func _in_side_zone(c: Vector2, head: Dictionary) -> bool:
	var dx: float = absf(c.x - float(head["cx"]))
	var w: float = float(head["w"])
	if dx < SIDE_NEAR * w or dx > SIDE_FAR * w:
		return false
	return c.y > float(head["cy"]) - SIDE_UP * w and c.y < float(head["cy"]) + SIDE_DOWN * w


func _pair_together() -> bool:
	if tracks.size() < 2:
		return false
	for i in tracks.size():
		var a = tracks[i]
		if not bool(a["open"]) or not _in_chest(a["center"]):
			continue
		for j in range(i + 1, tracks.size()):
			var b = tracks[j]
			if not bool(b["open"]) or not _in_chest(b["center"]):
				continue
			var dd: float = (a["center"] as Vector2).distance_to(b["center"])
			var sc: float = (float(a["scale"]) + float(b["scale"])) * 0.5
			if dd < BOTH_DIST_K * sc:
				return true
	return false


# ------------------------------------------------------------------ avaliação

func _offer(prio: int, slot: int, text: String, progress: float) -> void:
	if prio > label_prio:
		label_prio = prio
		label = text
		label_slot = slot
		label_progress = progress


func _eval_hold(dt: float) -> void:
	if hold_state == 0:
		var found := false
		for tr in tracks:
			if bool(tr["fist"]):
				found = true
				if hold_id != int(tr["id"]):
					hold_id = int(tr["id"])
					hold_timer = 0.0
				hold_timer += dt
				_offer(100, 1, "Punho fechado — segure", clampf(hold_timer / FIST_ENGAGE, 0.0, 1.0))
				if hold_timer >= FIST_ENGAGE and _can_fire():
					hold_state = 1
					hold_timer = 0.0
					hold_lost = 0.0
					hold_relax = 0.0
					_emit_press(1, "Punho → abrir")
				break
		if not found:
			hold_id = -1
			hold_timer = 0.0
	elif hold_state == 1:
		var tr := _find_track(hold_id)
		_offer(100, 1, "Punho — abra a mão para lançar", -1.0)
		if tr.is_empty():
			hold_lost += dt
			if hold_lost >= FIST_LOST_ABORT:
				_emit_abort(1, "Punho → abrir")
				hold_state = 2
				hold_lost = 0.0
				hold_relax = 0.0
		else:
			hold_lost = 0.0
			if bool(tr["open"]):
				_emit_release(1, "Punho → abrir")
				hold_state = 2
				hold_relax = 0.0
			elif not bool(tr["fist"]):
				hold_relax += dt
				if hold_relax >= FIST_RELAX_ABORT:
					_emit_abort(1, "Punho → abrir")
					hold_state = 0
					hold_id = -1
					hold_relax = 0.0
			else:
				hold_relax = 0.0
	elif hold_state == 2:
		var tr := _find_track(hold_id)
		if tr.is_empty():
			hold_state = 0
			hold_id = -1
		elif bool(tr["open"]):
			hold_relax = 0.0
		else:
			hold_relax += dt
			if hold_relax >= HOLD_REST_OFF:
				hold_state = 0
				hold_id = -1
				hold_relax = 0.0


func _eval_pinch(dt: float) -> void:
	var blocked := hold_state != 0 or _fire_lock > 0.0 or _fired_now
	for tr in tracks:
		if not bool(tr["pinch"]):
			tr["pinch_t"] = 0.0
			tr["pinch_fired"] = false
			continue
		# recém saiu de um punho (transição fechar/abrir) ou gesto em andamento: não conta
		if bool(tr["fist"]) or float(tr["fist_off"]) < PINCH_FIST_SETTLE or blocked:
			tr["pinch_t"] = 0.0
			continue
		if bool(tr["pinch_fired"]):
			continue
		tr["pinch_t"] = float(tr["pinch_t"]) + dt
		_offer(80, 2, "Pinça — segure", clampf(float(tr["pinch_t"]) / PINCH_HOLD, 0.0, 1.0))
		if float(tr["pinch_t"]) >= PINCH_HOLD and _can_fire():
			tr["pinch_fired"] = true
			tr["pinch_t"] = 0.0
			_emit_tap(2, "Pinça")


func _eval_push(dt: float) -> void:
	var blocked := hold_state != 0 or _fire_lock > 0.0 or _fired_now
	# Duas mãos abertas lado a lado no peito são o gesto 1: enquanto o par está
	# formado o empurrão fica suspenso (não rouba o disparo das duas mãos).
	if _pair_together():
		for tr in tracks:
			tr["push_t"] = 0.0
		return
	if not _push_latched:
		for tr in tracks:
			if bool(tr["open"]) and _in_chest(tr["center"]) and not blocked and float(tr["scale_rate"]) > PUSH_RATE:
				tr["push_t"] = float(tr["push_t"]) + dt
				_offer(60, 3, "Empurrão — empurre para frente", clampf(float(tr["push_t"]) / PUSH_TIME, 0.0, 1.0))
				if float(tr["push_t"]) >= PUSH_TIME and _can_fire():
					_push_latched = true
					_push_off = 0.0
					for t in tracks:
						t["push_t"] = 0.0
					_emit_tap(3, "Empurrão")
					break
			else:
				tr["push_t"] = 0.0
	else:
		var any_fast := false
		for tr in tracks:
			if bool(tr["open"]) and float(tr["scale_rate"]) > PUSH_UNLATCH_RATE:
				any_fast = true
				break
		if any_fast:
			_push_off = 0.0
		else:
			_push_off += dt
			if _push_off >= PUSH_UNLATCH_TIME:
				_push_latched = false
				_push_off = 0.0


func _eval_throw(dt: float) -> void:
	var head := _head_info()
	var blocked := hold_state != 0 or _fire_lock > 0.0 or _fired_now
	# com as duas mãos lado a lado no peito (gesto 1) o arremesso também fica suspenso
	if _pair_together():
		for tr in tracks:
			tr["throw_t"] = 0.0
		return
	if not _throw_latched:
		for tr in tracks:
			if not bool(tr["open"]):
				tr["throw_t"] = 0.0
				continue
			var c: Vector2 = tr["center"]
			if _in_side_zone(c, head):
				var v: Vector2 = tr["vcenter"]
				# só descida clara (crescimento da mão não dispara arremesso)
				if not blocked and v.y > THROW_VY:
					tr["throw_t"] = float(tr["throw_t"]) + dt
					_offer(70, 4, "Arremesso!", clampf(float(tr["throw_t"]) / THROW_TIME, 0.0, 1.0))
					if float(tr["throw_t"]) >= THROW_TIME and _can_fire():
						_throw_latched = true
						_throw_off = 0.0
						for t in tracks:
							t["throw_t"] = 0.0
						_emit_tap(4, "Arremesso")
						break
				else:
					tr["throw_t"] = 0.0
					if not blocked:
						_offer(35, 4, "Palma ao lado da cabeça — desça rápido para arremessar!", -1.0)
			else:
				tr["throw_t"] = 0.0
	else:
		var still_side := false
		for tr in tracks:
			if bool(tr["open"]) and _in_side_zone(tr["center"], head):
				still_side = true
				break
		if still_side:
			_throw_off = 0.0
		else:
			_throw_off += dt
			if _throw_off >= THROW_UNLATCH_TIME:
				_throw_latched = false
				_throw_off = 0.0


func _both_forming() -> bool:
	for tr in tracks:
		if bool(tr["open"]) and _in_chest(tr["center"]):
			return true
	return false


func _eval_both(dt: float) -> void:
	var blocked := hold_state != 0 or _fire_lock > 0.0 or _fired_now
	var ok := _pair_together()
	if not _both_latched:
		if ok and not blocked:
			_both_t += dt
			_offer(50, 0, "Duas mãos lado a lado — segure", clampf(_both_t / BOTH_HOLD, 0.0, 1.0))
			if _both_t >= BOTH_HOLD and _can_fire():
				_both_latched = true
				_both_off = 0.0
				_both_t = 0.0
				_emit_tap(0, "Duas mãos")
		else:
			_both_t = 0.0
			# feedback de descoberta: uma mão aberta no peito já está sendo vista
			if not blocked and not ok and _both_forming():
				_offer(20, 0, "Duas mãos: traga a outra mão aberta ao lado", -1.0)
	else:
		if ok:
			_both_off = 0.0
		else:
			_both_off += dt
			if _both_off >= BOTH_UNLATCH_TIME:
				_both_latched = false
				_both_off = 0.0


# ------------------------------------------------------------------ eventos

func _note_fire(type: String, slot: int, name: String) -> void:
	_fire_lock = FIRE_LOCK
	_fired_now = true
	last_gesture = name
	last_gesture_type = type
	last_gesture_slot = slot
	last_gesture_ms = Time.get_ticks_msec()
	history.append({"type": type, "slot": slot, "gesture": name, "ms": last_gesture_ms})
	while history.size() > HISTORY_MAX:
		history.pop_front()


func _emit_press(slot: int, name: String) -> void:
	events.append({"type": "press", "slot": slot, "gesture": name})
	trigger_count[slot] = int(trigger_count[slot]) + 1
	_note_fire("press", slot, name)


func _emit_release(slot: int, name: String) -> void:
	events.append({"type": "release", "slot": slot, "gesture": name})
	# soltar o punho é o momento do disparo: trava gestos novos por um instante
	_fire_lock = FIRE_LOCK
	_fired_now = true


func _emit_abort(slot: int, name: String) -> void:
	events.append({"type": "abort", "slot": slot, "gesture": name})
	abort_count[slot] = int(abort_count[slot]) + 1
	_note_fire("abort", slot, name)


func _emit_tap(slot: int, name: String) -> void:
	events.append({"type": "press", "slot": slot, "gesture": name})
	events.append({"type": "release", "slot": slot, "gesture": name})
	trigger_count[slot] = int(trigger_count[slot]) + 1
	_note_fire("press", slot, name)
