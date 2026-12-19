class_name TrackerClient
extends RefCounted
## Conversa com o tracker local em Python (tracker/tracker.py) por UDP em
## 127.0.0.1: abre o processo, recebe landmarks (~30 Hz) e JPEG de prévia (~15 Hz).
## Nada sai da máquina.

const DATA_PORT := 47610
const PREVIEW_PORT := 47611
const START_TIMEOUT_MS := 13000
const SILENCE_TIMEOUT_MS := 4000

var state := "off"   # off | starting | ready | error
var error_code := ""
var error_msg := ""
var pid := -1
var aspect := 4.0 / 3.0
var preview_image: Image = null
var preview_texture: ImageTexture = null
var ready_info: Dictionary = {}
var last_data_ms := 0
var log_path := ""

var _start_ms := 0
var _udp_data: PacketPeerUDP = null
var _udp_preview: PacketPeerUDP = null
var _pending: Array = []
var _preview_bytes := PackedByteArray()
var _preview_got := false


static func tracker_dir() -> String:
	var base := ProjectSettings.globalize_path("res://")
	if OS.has_feature("template"):
		base = OS.get_executable_path().get_base_dir()
	return base.path_join("tracker")


## Inicia o processo do tracker. O resultado aparece em poll(): state vira
## "ready" ou "error" (com error_code/error_msg).
func start() -> void:
	stop()
	error_code = ""
	error_msg = ""
	ready_info = {}
	_pending.clear()
	log_path = ProjectSettings.globalize_path("user://tracker.log")
	var tdir := tracker_dir()
	var py := tdir.path_join(".venv/Scripts/python.exe")
	var script := tdir.path_join("tracker.py")
	if not FileAccess.file_exists(py) or not FileAccess.file_exists(script):
		_fail("tracker_ausente", "Rastreador local não encontrado em %s. Rode tracker/preparar.ps1 uma vez." % tdir)
		return
	for m in ["hand_landmarker.task", "face_landmarker.task"]:
		if not FileAccess.file_exists(tdir.path_join("models").path_join(m)):
			_fail("modelos_ausentes", "Modelo do MediaPipe ausente: tracker/models/%s. Rode tracker/preparar.ps1." % m)
			return
	_udp_data = PacketPeerUDP.new()
	if _udp_data.bind(DATA_PORT, "127.0.0.1") != OK:
		_udp_data = null
		_fail("porta_ocupada", "A porta UDP %d já está em uso (outro Jardim aberto?)." % DATA_PORT)
		return
	_udp_preview = PacketPeerUDP.new()
	if _udp_preview.bind(PREVIEW_PORT, "127.0.0.1") != OK:
		_close_sockets()
		_fail("porta_ocupada", "A porta UDP %d já está em uso (outro Jardim aberto?)." % PREVIEW_PORT)
		return
	preview_image = null
	preview_texture = null
	_preview_got = false
	var args := [
		"-u", script,
		"--data-port", str(DATA_PORT),
		"--preview-port", str(PREVIEW_PORT),
		"--log", log_path,
		"--parent-pid", str(OS.get_process_id()),
	]
	pid = OS.create_process(py, args)
	print("[camera] tracker: pid=%d py=%s" % [pid, py])
	if pid <= 0:
		pid = -1
		_close_sockets()
		_fail("nao_iniciou", "Não foi possível iniciar o Python do rastreador: %s" % py)
		return
	state = "starting"
	_start_ms = Time.get_ticks_msec()
	last_data_ms = _start_ms


func stop() -> void:
	_kill_process()
	_close_sockets()
	_pending.clear()
	_preview_got = false
	state = "off"


func _close_sockets() -> void:
	if _udp_data != null:
		_udp_data.close()
		_udp_data = null
	if _udp_preview != null:
		_udp_preview.close()
		_udp_preview = null


func _kill_process() -> void:
	if pid > 0:
		if OS.get_name() == "Windows":
			OS.execute("taskkill", ["/PID", str(pid), "/T", "/F"], [], false)
		elif OS.is_process_running(pid):
			OS.kill(pid)
		pid = -1


func _fail(code: String, msg: String) -> void:
	print("[camera] tracker falhou: %s — %s" % [code, msg])
	error_code = code
	error_msg = msg
	state = "error"
	_pending.clear()


## Lê os datagramas acumulados. Chame uma vez por quadro.
func poll() -> void:
	if state == "off" or state == "error":
		return
	var now := Time.get_ticks_msec()
	if _udp_data != null:
		var guard := 0
		while _udp_data.get_available_packet_count() > 0 and guard < 12:
			guard += 1
			var pkt := _udp_data.get_packet()
			if _udp_data.get_packet_error() != OK:
				break
			_handle_data_packet(pkt, now)
			if state == "error" or state == "off":
				return
	if _udp_preview != null:
		var guardp := 0
		while _udp_preview.get_available_packet_count() > 0 and guardp < 8:
			guardp += 1
			var ppkt := _udp_preview.get_packet()
			if _udp_preview.get_packet_error() != OK:
				break
			_preview_bytes = ppkt
			_preview_got = true
		if _preview_got:
			_preview_got = false
			_update_preview()
	if state == "starting":
		if now - _start_ms > START_TIMEOUT_MS:
			_kill_process()
			_close_sockets()
			_fail("timeout", "O rastreador não respondeu em %d s. Veja o log em %s" % [int(START_TIMEOUT_MS / 1000.0), log_path])
		elif pid > 0 and now - _start_ms > 1500 and not OS.is_process_running(pid):
			pid = -1
			_close_sockets()
			_fail("travou", "O rastreador fechou inesperadamente ao iniciar. Veja o log em %s" % log_path)
	elif state == "ready":
		if now - last_data_ms > SILENCE_TIMEOUT_MS:
			_kill_process()
			_close_sockets()
			_fail("sem_resposta", "O rastreador parou de responder. Veja o log em %s" % log_path)


func _handle_data_packet(pkt: PackedByteArray, now: int) -> void:
	var txt := pkt.get_string_from_utf8()
	if txt.is_empty():
		return
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	if d.has("err"):
		_kill_process()
		_close_sockets()
		_fail(String(d.get("err", "erro")), String(d.get("msg", "Falha na câmera.")))
		return
	if d.has("ready"):
		if state == "starting":
			state = "ready"
			ready_info = d
			last_data_ms = now
		return
	if d.has("h"):
		last_data_ms = now
		if d.has("asp"):
			aspect = float(d["asp"])
		_pending.clear()
		_pending.append({"hands": d.get("h", []), "face": d.get("f", {}), "t": d.get("t", 0)})


func _update_preview() -> void:
	if _preview_bytes.is_empty():
		return
	var img := Image.new()
	if img.load_jpg_from_buffer(_preview_bytes) != OK:
		return
	preview_image = img
	if preview_texture == null or preview_texture.get_width() != img.get_width() or preview_texture.get_height() != img.get_height():
		preview_texture = ImageTexture.create_from_image(img)
	else:
		preview_texture.update(img)


## Devolve o quadro de landmarks mais recente ainda não consumido (ou {}).
func take_frame() -> Dictionary:
	if _pending.is_empty():
		return {}
	var f: Dictionary = _pending[_pending.size() - 1]
	_pending.clear()
	return f
