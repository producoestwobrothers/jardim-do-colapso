extends SceneTree
## Teste headless do tempo REAL do modo câmera ao vivo (CameraControls):
## o tracker entrega quadros a ~30 Hz, mas o jogo renderiza a 100+ fps. Os
## gestos e a cabeça precisam avançar pelo tempo decorrido desde o último
## quadro consumido (~1/30 s), não pelo intervalo entre quadros do jogo (~6 ms).
## Rodar:
##   tools\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_timing.gd

const TICK_MS := 6
const FRAME_EVERY := 5   # 5 chamadas de _process por quadro do tracker = 30 ms

var _fails := 0
var _checks := 0


class FakeClient extends TrackerClient:
	var next_frame: Dictionary = {}

	func poll() -> void:
		pass

	func take_frame() -> Dictionary:
		var f := next_frame
		next_frame = {}
		return f


class FakePowers extends RefCounted:
	var locked := false
	var events: Array = []

	func press_slot(slot: int) -> void:
		events.append(["press", slot])

	func release_slot(slot: int) -> void:
		events.append(["release", slot])

	func abort_slot(slot: int) -> void:
		events.append(["abort", slot])


class FakePlayer extends Node3D:
	var cinematic_active := false
	var look := Vector2.ZERO

	func add_camera_look(dyaw: float, dpitch: float) -> void:
		look += Vector2(dyaw, dpitch)


class FakeMain extends Node3D:
	var menu_open := false
	var powers: FakePowers
	var player: FakePlayer

	func _init() -> void:
		powers = FakePowers.new()
		player = FakePlayer.new()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("[test] FALHA (timing): %s" % msg)


func _face(yaw_p := 0.0, pitch_p := 0.53) -> Dictionary:
	var fw := 0.24
	var fh := 0.34
	var mx := 0.6667
	var fy := 0.18
	var cy := fy + fh
	var chy := (fy + cy) * 0.5
	return {
		"ok": 1,
		"k": [
			[mx, fy],
			[mx, cy],
			[mx - fw * 0.5, chy],
			[mx + fw * 0.5, chy],
			[mx + yaw_p * fw, fy + pitch_p * fh],
		],
	}


func _make() -> Array:
	var main := FakeMain.new()
	var cc := CameraControls.new()
	root.add_child(cc)
	cc.set_process(false)   # chamamos _process na mão com relógio falso
	cc.setup(main)
	var fake := FakeClient.new()
	fake.state = "ready"
	cc.client = fake
	var clock := {"ms": 1000}
	cc.now_source = func() -> int: return int(clock["ms"])
	cc.active = true
	cc._enter_live()
	return [cc, fake, clock, main]


func _run_frames(cc: CameraControls, fake: FakeClient, clock: Dictionary, n_frames: int, make_frame: Callable) -> void:
	for f in n_frames:
		for i in FRAME_EVERY:
			clock["ms"] = int(clock["ms"]) + TICK_MS
			if i == FRAME_EVERY - 1:
				fake.next_frame = make_frame.call(f)
			cc._process(0.0)


func _initialize() -> void:
	await _run()
	quit(1 if _fails > 0 else 0)


func _run() -> void:
	var parts := _make()
	await process_frame
	var cc: CameraControls = parts[0]
	var fake: FakeClient = parts[1]
	var clock: Dictionary = parts[2]
	var main: FakeMain = parts[3]
	var neutral := _face(0.0, 0.53)

	print("[test] -- calibração da cabeça com o jogo a ~165 fps e tracker a ~33 Hz")
	_run_frames(cc, fake, clock, 16, func(_f: int) -> Dictionary: return {"hands": [], "face": neutral})
	_check(cc.frames_read == 16, "16 quadros consumidos (veio %d)" % cc.frames_read)
	_check(cc.head.calibrated, "cabeça calibrada em ~0,45 s (não em ~2,5 s)")

	print("[test] -- gesto (pinça) em tempo real")
	var pinch_raw := HandPoseBuilder.to_tracker(HandPoseBuilder.build("pinch", Vector2(0.66, 0.60), 0.22))
	_run_frames(cc, fake, clock, 6, func(_f: int) -> Dictionary: return {"hands": [pinch_raw], "face": neutral})
	_check(cc.engine.trigger_count[2] == 1, "pinça dispara em ~0,2 s reais (disparos=%d)" % cc.engine.trigger_count[2])
	_check(main.powers.events.has(["press", 2]) and main.powers.events.has(["release", 2]), "press/release do slot 3 chegaram ao jogo (eventos=%s)" % str(main.powers.events))

	print("[test] -- cabeça = mira em tempo real")
	main.player.look = Vector2.ZERO
	var right := _face(0.15, 0.53)
	_run_frames(cc, fake, clock, 30, func(_f: int) -> Dictionary: return {"hands": [], "face": right})
	_check(main.player.look.x < -0.45 and main.player.look.x > -1.20, "cabeça p/ direita por 0,9 s gira contido (~0,4–0,9 rad; veio %.2f)" % main.player.look.x)
	_check(absf(main.player.look.y) < 0.01, "sem giro vertical espúrio (veio %.3f)" % main.player.look.y)

	print("[test] -- pausa longa sem quadros não gera salto (dt limitado a 0,1 s)")
	# pular 2 s sem quadros e entregar 1 quadro com rosto virado: no máximo ~0,1 s de giro
	main.player.look = Vector2.ZERO
	clock["ms"] = int(clock["ms"]) + 2000
	fake.next_frame = {"hands": [], "face": right}
	cc._process(0.0)
	_check(absf(main.player.look.x) <= 0.30, "quadro após 2 s de silêncio gira <= 0,30 rad (veio %.3f)" % main.player.look.x)

	print("[test] %s: %d checagens, %d falhas" % ["OK" if _fails == 0 else "FALHOU", _checks, _fails])
	cc.queue_free()
	main.player.free()
	main.free()
	await process_frame
