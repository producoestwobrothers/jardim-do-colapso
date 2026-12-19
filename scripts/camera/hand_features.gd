class_name HandFeatures
extends RefCounted
## Extrai características geométricas de uma mão a partir dos 21 pontos do
## MediaPipe (HandLandmarker). Coordenadas já chegam com x/z multiplicados pelo
## aspecto da câmera (x e y na mesma unidade: altura da imagem).
## Tudo em 2D (x,y): os gestos não dependem de z, que varia muito entre pessoas.

const WRIST := 0
const THUMB_TIP := 4
const INDEX_TIP := 8
const FINGER_CHAINS := [
	[5, 6, 7, 8],    # indicador
	[9, 10, 11, 12], # médio
	[13, 14, 15, 16],# anelar
	[17, 18, 19, 20],# mínimo
]
const MCP_IDX := [5, 9, 13, 17]

# Limiares (ajustados na calibração ao vivo; ver tests/test_gestures.gd)
const EXTENDED_CURL := 0.30   # dedo esticado: curl abaixo disso
const CURLED_CURL := 0.42     # dedo fechado: curl acima disso
const OPEN_THUMB_OUT := 0.80  # polegar aberto: ponta longe do centro da palma (em palmas)
const FIST_THUMB_OUT := 0.92  # punho: polegar recolhido (ponta perto da palma)
const PINCH_DIST := 0.34      # polegares+indicador se tocando (em palmas)
const PINCH_INDEX_MAX_CURL := 0.42 # na pinça o indicador não está fechado como no punho

var handedness := "?"
var score := 0.0
var points: Array[Vector2] = []
var palm_len := 0.2
var center := Vector2.ZERO
var finger_curl: Array[float] = [0.0, 0.0, 0.0, 0.0]
var thumb_out := 0.0
var pinch_dist := 1.0
var extended_count := 0
var is_open := false
var is_fist := false
var is_pinch := false


## Constrói a partir do dicionário que vem do tracker: {"l","s","p":[x,y,z ...]}.
static func parse(hand: Dictionary) -> HandFeatures:
	var f := HandFeatures.new()
	f.handedness = String(hand.get("l", "?"))
	f.score = float(hand.get("s", 0.0))
	var raw: Array = hand.get("p", [])
	f.points.clear()
	var n := mini(int(raw.size()) / 3, 21)
	for i in n:
		f.points.append(Vector2(float(raw[i * 3]), float(raw[i * 3 + 1])))
	while f.points.size() < 21:
		f.points.append(Vector2.ZERO)
	f._compute()
	return f


## Constrói a partir de 21 Vector2 já em unidades de altura (usado em testes/demos).
static func from_points(pts: Array, p_handedness := "R", p_score := 0.99) -> HandFeatures:
	var f := HandFeatures.new()
	f.handedness = p_handedness
	f.score = p_score
	f.points.clear()
	for p in pts:
		f.points.append(p as Vector2)
	f._compute()
	return f


func _compute() -> void:
	palm_len = maxf(points[WRIST].distance_to(points[9]), 0.02)
	center = (points[0] + points[5] + points[9] + points[13] + points[17]) / 5.0
	extended_count = 0
	for i in 4:
		var ch: Array = FINGER_CHAINS[i]
		var mcp := points[int(ch[0])]
		var pip := points[int(ch[1])]
		var dip := points[int(ch[2])]
		var tip := points[int(ch[3])]
		var chain := mcp.distance_to(pip) + pip.distance_to(dip) + dip.distance_to(tip)
		var chord := mcp.distance_to(tip)
		var ratio := chord / maxf(chain, 0.0001)
		var curl := clampf(1.0 - ratio, 0.0, 1.0)
		finger_curl[i] = curl
		if curl < EXTENDED_CURL:
			extended_count += 1
	thumb_out = points[THUMB_TIP].distance_to(center) / palm_len
	pinch_dist = points[THUMB_TIP].distance_to(points[INDEX_TIP]) / palm_len
	var thumb_ok_open := thumb_out > OPEN_THUMB_OUT and pinch_dist > 0.48
	is_open = extended_count == 4 and thumb_ok_open
	is_fist = extended_count == 0 and thumb_out < FIST_THUMB_OUT
	is_pinch = pinch_dist < PINCH_DIST and finger_curl[0] < PINCH_INDEX_MAX_CURL
	# Punho nunca é pinça (indicador fechado), pinça nunca é mão aberta.
	if is_pinch:
		is_open = false
	if is_fist:
		is_pinch = false


func max_curl() -> float:
	return maxf(maxf(finger_curl[0], finger_curl[1]), maxf(finger_curl[2], finger_curl[3]))


func min_curl() -> float:
	return minf(minf(finger_curl[0], finger_curl[1]), minf(finger_curl[2], finger_curl[3]))
