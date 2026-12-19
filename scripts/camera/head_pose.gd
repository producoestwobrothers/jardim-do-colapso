class_name HeadPose
extends RefCounted
## Converte os 5 pontos-chave do rosto (MediaPipe FaceLandmarker) em giro de
## câmera: cabeça = mira. Neutro calibrado automaticamente na entrada do modo
## câmera (ou com a tecla C): nariz deslocado para a direita → câmera gira para
## a direita, como o mouse. Sem rosto, não mexe na câmera.

const CALIB_TIME := 0.45
# Eixo horizontal bem mais contido que o vertical: pequenos ajustes de olhar
# para o lado não podem girar a câmera (só uma virada de cabeça de verdade).
const DEAD_YAW := 0.032
const DEAD_PITCH := 0.020
const RANGE_YAW := 0.170
const RANGE_PITCH := 0.120
const YAW_RATE_MAX := 1.30   # rad/s com a cabeça totalmente virada
const PITCH_RATE_MAX := 1.30
const CURVE_EXPO := 1.0      # linear (sem segurar o início do movimento)
const SMOOTH := 16.0

var yaw0 := 0.0
var pitch0 := 0.0
var calibrated := false
var calib_time := 0.0
var calib_n := 0
var calib_sum_yaw := 0.0
var calib_sum_pitch := 0.0
var yaw_norm := 0.0     # último valor normalizado [-1, 1] (para HUD)
var pitch_norm := 0.0
var _yaw_s := 0.0
var _pitch_s := 0.0


func reset_calibration() -> void:
	calibrated = false
	calib_time = 0.0
	calib_n = 0
	calib_sum_yaw = 0.0
	calib_sum_pitch = 0.0
	yaw_norm = 0.0
	pitch_norm = 0.0
	_yaw_s = 0.0
	_pitch_s = 0.0


func calibration_progress() -> float:
	if calibrated:
		return 1.0
	return clampf(calib_time / CALIB_TIME, 0.0, 1.0)


## Lê os 5 pontos-chave do rosto. Devolve {} se não houver rosto válido.
static func proxies(face: Dictionary) -> Dictionary:
	if int(face.get("ok", 0)) != 1:
		return {}
	var k = face.get("k", [])
	if not (k is Array) or k.size() < 5:
		return {}
	var fx: float = float(k[0][0])
	var fy: float = float(k[0][1])
	var cx: float = float(k[1][0])
	var cy: float = float(k[1][1])
	var ax: float = float(k[2][0])
	var bx: float = float(k[3][0])
	var nx: float = float(k[4][0])
	var ny: float = float(k[4][1])
	var face_w: float = absf(bx - ax)
	var face_h: float = cy - fy
	if face_w < 0.03 or absf(face_h) < 0.03:
		return {}
	var mid_x: float = (ax + bx) * 0.5
	var yaw_p: float = (nx - mid_x) / face_w
	# 0 = nariz na linha da testa; ~0,57 = neutro; cresce quando a cabeça baixa
	var pitch_p: float = (ny - fy) / face_h
	return {"yaw": yaw_p, "pitch": pitch_p}


## Atualiza e devolve o giro a aplicar na câmera neste quadro (dyaw, dpitch).
func update(face: Dictionary, dt: float) -> Vector2:
	dt = clampf(dt, 0.0, 0.1)
	var p := proxies(face)
	if p.is_empty():
		var decay := 1.0 - exp(-dt * 14.0)
		_yaw_s = lerpf(_yaw_s, 0.0, decay)
		_pitch_s = lerpf(_pitch_s, 0.0, decay)
		yaw_norm = _yaw_s
		pitch_norm = _pitch_s
		return Vector2.ZERO
	var yaw_p: float = float(p["yaw"])
	var pitch_p: float = float(p["pitch"])
	if not calibrated:
		calib_sum_yaw += yaw_p
		calib_sum_pitch += pitch_p
		calib_n += 1
		calib_time += dt
		if calib_time >= CALIB_TIME:
			yaw0 = calib_sum_yaw / float(maxi(calib_n, 1))
			pitch0 = calib_sum_pitch / float(maxi(calib_n, 1))
			calibrated = true
			_yaw_s = 0.0
			_pitch_s = 0.0
		return Vector2.ZERO
	var ny := _norm(yaw_p - yaw0, DEAD_YAW, RANGE_YAW)
	var np := _norm(pitch_p - pitch0, DEAD_PITCH, RANGE_PITCH)
	var cy := signf(ny) * pow(absf(ny), CURVE_EXPO)
	var cp := signf(np) * pow(absf(np), CURVE_EXPO)
	var k := 1.0 - exp(-dt * SMOOTH)
	_yaw_s = lerpf(_yaw_s, cy, k)
	_pitch_s = lerpf(_pitch_s, cp, k)
	yaw_norm = _yaw_s
	pitch_norm = _pitch_s
	# cabeça para a direita (ny > 0) → yaw diminui (gira para a direita), como o mouse
	# cabeça para cima (np < 0) → pitch aumenta (olha para cima), como o mouse
	return Vector2(-_yaw_s * YAW_RATE_MAX * dt, -_pitch_s * PITCH_RATE_MAX * dt)


func _norm(v: float, dead: float, span: float) -> float:
	var a: float = absf(v)
	if a <= dead:
		return 0.0
	var n: float = (a - dead) / maxf(span, 0.0001)
	n = clampf(n, 0.0, 1.0)
	return signf(v) * n
