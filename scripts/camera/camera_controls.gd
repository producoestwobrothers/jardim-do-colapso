class_name CameraControls
extends Node
## Orquestra o modo câmera: liga o tracker, converte mãos em gestos (GestureEngine)
## e cabeça em mira (HeadPose), aplica nos poderes e na câmera do jogador.
## Fica suspenso (e cancela carga) quando o jogo pausa, entra em cinemática,
## trava controles ou abre menu.

signal state_changed

enum State { OFF, STARTING, LIVE, ERROR }

const SMOKE_FLAG := "--smoke-camera="

var main: Node3D
var client: TrackerClient = null
var head: HeadPose = null
var engine: GestureEngine = null

var state: int = State.OFF
var active := false
var demo_source := false
var error_code := ""
var error_msg := ""

var latest_hands: Array = []
var latest_face: Dictionary = {}
var frames_read := 0
var frames_with_hands := 0
var frames_with_face := 0
var fps := 0.0

var _fps_win := 0
var _fps_t0 := 0
var _last_proc_ms := 0
var _last_frame_ms := 0
var now_source: Callable = Callable()   # testes: relógio falso; em jogo usa Time.get_ticks_msec()

# teste automático (--smoke-camera=N): mostra status e encerra sozinho
var _smoke_seconds := 0.0
var _smoke_t := 0.0
var _smoke_announced := false


func setup(m: Node3D) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	client = TrackerClient.new()
	head = HeadPose.new()
	engine = GestureEngine.new()


func is_live() -> bool:
	return state == State.LIVE


func is_starting() -> bool:
	return state == State.STARTING


## Liga o modo câmera e inicia o tracker. state_changed avisa STARTING → LIVE/ERROR.
func activate() -> void:
	if demo_source:
		return
	active = true
	error_code = ""
	error_msg = ""
	latest_hands = []
	latest_face = {}
	frames_read = 0
	frames_with_hands = 0
	frames_with_face = 0
	fps = 0.0
	_fps_win = 0
	_fps_t0 = _now_ms()
	_last_proc_ms = _fps_t0
	_last_frame_ms = _fps_t0
	head.reset_calibration()
	engine.reset()
	state = State.STARTING
	client.start()
	if client.state == "error":
		_enter_error(client.error_code, client.error_msg)
		return
	state_changed.emit()


## Desliga o modo câmera e encerra o tracker.
func deactivate() -> void:
	var was_active := active or demo_source
	demo_source = false
	active = false
	if client != null:
		client.stop()
	if engine != null:
		if not engine.is_idle():
			engine.suspend()
			_dispatch(engine.take_events())
		engine.reset()
	latest_hands = []
	latest_face = {}
	error_code = ""
	error_msg = ""
	state = State.OFF
	if was_active:
		state_changed.emit()


func retry() -> void:
	activate()


## Fonte de quadros sintéticos (demo --demo=maos). Não abre câmera nem processo.
func enter_demo() -> void:
	demo_source = true
	active = true
	error_code = ""
	error_msg = ""
	latest_hands = []
	latest_face = {}
	frames_read = 0
	frames_with_hands = 0
	frames_with_face = 0
	fps = 0.0
	_last_proc_ms = _now_ms()
	_last_frame_ms = _last_proc_ms
	head.reset_calibration()
	engine.reset()
	state = State.LIVE
	state_changed.emit()


## Alimenta um quadro sintético no modo demo/teste (mesmo caminho do tracker).
func demo_step(hands_raw: Array, face: Dictionary, dt: float) -> void:
	if not demo_source:
		return
	frames_read += 1
	if not hands_raw.is_empty():
		frames_with_hands += 1
	if int(face.get("ok", 0)) == 1:
		frames_with_face += 1
	_apply_frame(hands_raw, face, dt)


## Recalibra a cabeça (tecla C): olhe para a frente.
func recalibrate_head() -> void:
	if head != null:
		head.reset_calibration()


func _exit_tree() -> void:
	if client != null:
		client.stop()


func _now_ms() -> int:
	if now_source.is_valid():
		return int(now_source.call())
	return Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if not active or demo_source:
		return
	var now := _now_ms()
	var wall_dt := clampf(float(now - _last_proc_ms) / 1000.0, 0.0, 0.1)
	_last_proc_ms = now
	if _smoke_seconds > 0.0:
		_smoke_t += wall_dt
	match state:
		State.STARTING:
			client.poll()
			if client.state == "ready":
				_enter_live()
			elif client.state == "error":
				_enter_error(client.error_code, client.error_msg)
		State.LIVE:
			client.poll()
			if client.state == "error":
				_enter_error(client.error_code, client.error_msg)
				return
			var f := client.take_frame()
			if not f.is_empty():
				# dt = tempo REAL desde o último quadro do tracker consumido, não o
				# intervalo entre quadros do jogo (o jogo roda a 100+ fps e o tracker a
				# ~30 Hz; usar o dt do jogo deixava gestos e cabeça ~3-5x mais lentos).
				var frame_dt := clampf(float(now - _last_frame_ms) / 1000.0, 0.0, 0.1)
				_last_frame_ms = now
				frames_read += 1
				if not (f.get("hands", []) as Array).is_empty():
					frames_with_hands += 1
				if int((f.get("face", {}) as Dictionary).get("ok", 0)) == 1:
					frames_with_face += 1
				_fps_win += 1
				if now - _fps_t0 >= 1000:
					fps = float(_fps_win) * 1000.0 / float(maxi(now - _fps_t0, 1))
					_fps_win = 0
					_fps_t0 = now
				_apply_frame(f.get("hands", []), f.get("face", {}), frame_dt)
			elif _is_suspended():
				_suspend_engine()
		_:
			pass
	_smoke_tick()


func _enter_live() -> void:
	print("[camera] tracker pronto: %s" % str(client.ready_info))
	state = State.LIVE
	error_code = ""
	error_msg = ""
	frames_read = 0
	frames_with_hands = 0
	frames_with_face = 0
	fps = 0.0
	_fps_win = 0
	_fps_t0 = _now_ms()
	_last_proc_ms = _fps_t0
	_last_frame_ms = _fps_t0
	engine.reset()
	head.reset_calibration()
	latest_hands = []
	latest_face = {}
	state_changed.emit()


func _enter_error(code: String, msg: String) -> void:
	print("[camera] erro: %s — %s" % [code, msg])
	error_code = code
	error_msg = msg
	state = State.ERROR
	if engine != null:
		if not engine.is_idle():
			engine.suspend()
			_dispatch(engine.take_events())
	if client != null:
		client.stop()
	latest_hands = []
	state_changed.emit()


func _is_suspended() -> bool:
	if main == null or not active:
		return true
	if get_tree().paused:
		return true
	if main.menu_open:
		return true
	if main.powers != null and main.powers.locked:
		return true
	if main.player != null and main.player.cinematic_active:
		return true
	return false


func _suspend_engine() -> void:
	if engine != null and not engine.is_idle():
		engine.suspend()
		_dispatch(engine.take_events())


func _apply_frame(hands: Array, face: Dictionary, dt: float) -> void:
	latest_hands = hands
	latest_face = face
	if _is_suspended():
		_suspend_engine()
		return
	var feats: Array = []
	for h in hands:
		if h is Dictionary:
			feats.append(HandFeatures.parse(h))
	engine.update(feats, face, dt)
	var evs := engine.take_events()
	if not evs.is_empty():
		_dispatch(evs)
	if int(face.get("ok", 0)) == 1:
		var d := head.update(face, dt)
		if d != Vector2.ZERO and main != null and main.player != null:
			main.player.add_camera_look(d.x, d.y)


func _dispatch(evs: Array) -> void:
	if main == null or main.powers == null:
		return
	for ev in evs:
		var slot := int(ev.get("slot", -1))
		var typ := String(ev.get("type", ""))
		print("[camera] gesto %s slot=%d (%s) t=%.1f" % [typ, slot + 1, String(ev.get("gesture", "")), Time.get_ticks_msec() * 0.001])
		match typ:
			"press":
				main.powers.press_slot(slot)
			"release":
				main.powers.release_slot(slot)
			"abort":
				main.powers.abort_slot(slot)


# ------------------------------------------------------------------ smoke test

func start_smoke(seconds: float) -> void:
	_smoke_seconds = seconds
	_smoke_t = 0.0
	_smoke_announced = false


func _smoke_tick() -> void:
	if _smoke_seconds <= 0.0:
		return
	if state == State.LIVE and not _smoke_announced:
		_smoke_announced = true
		print("[camera] smoke: LIVE em %.2fs" % _smoke_t)
	if _smoke_t >= _smoke_seconds:
		print("[camera] smoke: state=%s frames=%d fps=%.1f maos=%d rosto=%d calibrada=%s gatilhos=%s cancelamentos=%s" % [
			["OFF", "STARTING", "LIVE", "ERROR"][state], frames_read, fps, frames_with_hands, frames_with_face,
			str(head.calibrated), str(engine.trigger_count), str(engine.abort_count)])
		_smoke_seconds = 0.0
		if main != null and main.has_method("quit_smoke"):
			main.quit_smoke()
