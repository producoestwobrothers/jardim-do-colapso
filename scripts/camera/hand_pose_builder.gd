class_name HandPoseBuilder
extends RefCounted
## Gera 21 pontos de mão sintéticos (mesma topologia do MediaPipe HandLandmarker)
## para testes determinísticos dos gestos e para a demo --demo=maos.
## Coordenadas em unidades de altura da imagem (x em 0..4/3, y em 0..1).

const PALM_CENTER := Vector2(0.012, -0.728)

const MCP := {
	5: Vector2(-0.34, -0.92),  # indicador
	9: Vector2(-0.10, -0.98),  # médio
	13: Vector2(0.14, -0.94),  # anelar
	17: Vector2(0.36, -0.80),  # mínimo
}
const FINGER_DEFS := [
	{"mcp": 5, "ids": [5, 6, 7, 8], "splay": deg_to_rad(-9.0), "lens": [0.40, 0.27, 0.22]},
	{"mcp": 9, "ids": [9, 10, 11, 12], "splay": deg_to_rad(-2.0), "lens": [0.44, 0.30, 0.23]},
	{"mcp": 13, "ids": [13, 14, 15, 16], "splay": deg_to_rad(5.0), "lens": [0.40, 0.27, 0.21]},
	{"mcp": 17, "ids": [17, 18, 19, 20], "splay": deg_to_rad(13.0), "lens": [0.31, 0.21, 0.19]},
]
const THUMB_OPEN := [Vector2(-0.34, -0.22), Vector2(-0.60, -0.40), Vector2(-0.80, -0.62), Vector2(-0.98, -0.82)]
const THUMB_FIST := [Vector2(-0.30, -0.22), Vector2(-0.18, -0.42), Vector2(-0.02, -0.52), Vector2(0.12, -0.48)]

const BEND_PIP := 1.55
const BEND_DIP := 1.25


static func _dir(angle: float) -> Vector2:
	return Vector2(sin(angle), -cos(angle))


## Devolve os 21 pontos locais (sem escala/rotação) de uma pose:
## "open", "fist", "pinch" ou "relaxed" (mão solta, dedos semifechados).
static func local_pose(pose: String) -> Array:
	var pts: Array = []
	pts.resize(21)
	pts[0] = Vector2(0.0, 0.0)  # pulso
	for i in 4:
		var fd: Dictionary = FINGER_DEFS[i]
		var ids: Array = fd.ids
		pts[int(ids[0])] = MCP[int(ids[0])]
	var curls := [0.0, 0.0, 0.0, 0.0]
	match pose:
		"fist":
			curls = [1.0, 1.0, 1.0, 1.0]
		"pinch":
			curls = [0.62, 0.0, 0.0, 0.0]
		"relaxed":
			curls = [0.8, 0.8, 0.8, 0.8]
		_:
			curls = [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var fd: Dictionary = FINGER_DEFS[i]
		var ids: Array = fd.ids
		var splay: float = fd.splay
		var lens: Array = fd.lens
		var c: float = curls[i]
		var p0: Vector2 = pts[int(ids[0])]
		var p1: Vector2 = p0 + _dir(splay) * float(lens[0])
		var p2: Vector2 = p1 + _dir(splay + c * BEND_PIP) * float(lens[1])
		var p3: Vector2 = p2 + _dir(splay + c * (BEND_PIP + BEND_DIP)) * float(lens[2])
		pts[int(ids[1])] = p1
		pts[int(ids[2])] = p2
		pts[int(ids[3])] = p3
	# polegar
	pts[1] = THUMB_OPEN[0]
	if pose == "fist":
		pts[2] = THUMB_FIST[1]
		pts[3] = THUMB_FIST[2]
		pts[4] = THUMB_FIST[3]
	elif pose == "pinch":
		var idx_tip: Vector2 = pts[8]
		pts[2] = Vector2(-0.50, -0.50)
		pts[3] = (pts[2] as Vector2).lerp(idx_tip, 0.55) + Vector2(-0.06, -0.03)
		pts[4] = idx_tip
	else:
		pts[2] = THUMB_OPEN[1]
		pts[3] = THUMB_OPEN[2]
		pts[4] = THUMB_OPEN[3]
	return pts


## 21 pontos finais (Vector2) posicionados na imagem.
static func build(pose: String, center: Vector2, scale: float, angle := 0.0, mirror := false) -> Array:
	var local := local_pose(pose)
	var out: Array = []
	for p in local:
		var v: Vector2 = (p as Vector2) - PALM_CENTER
		if mirror:
			v.x = -v.x
		v = v.rotated(angle) * scale
		out.append(center + v)
	return out


## Converte 21 Vector2 em dicionário de mão no formato do tracker (UDP/JSON).
static func to_tracker(pts: Array, handedness := "R", score := 0.99) -> Dictionary:
	var flat: Array = []
	for p in pts:
		var v: Vector2 = p
		flat.append(snappedf(v.x, 0.0001))
		flat.append(snappedf(v.y, 0.0001))
		flat.append(0.0)
	return {"l": handedness, "s": score, "p": flat}


## Interpolação linear entre duas poses (mesma quantidade de pontos).
static func blend(a: Array, b: Array, t: float) -> Array:
	var out: Array = []
	var k := clampf(t, 0.0, 1.0)
	for i in a.size():
		out.append((a[i] as Vector2).lerp(b[i] as Vector2, k))
	return out
