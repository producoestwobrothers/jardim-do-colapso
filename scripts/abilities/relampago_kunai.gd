class_name RelampagoKunai
extends Ability
## KUNAI DA MARCA: segure para carregar de 1 a 5 kunais e solte para
## arremessar todos num único disparo num leque aberto em direção ao ponto mirado.
## Cada kunai crava no solo e deixa uma marca de relâmpago (até 5 ao mesmo
## tempo) que o Teletransporte (slot 3) pode alcançar.

const CHARGE_TIME := 1.4
const FLIGHT_MIN := 0.34
const FLIGHT_MAX := 0.62
const MIN_DIST := 10.0
const MAX_DIST := 70.0
const MAX_MARKS := 5
# Leque aberto: ~20,6° entre kunais vizinhas (com 5 kunais, ~82° de abertura total).
const FAN_STEP := 0.36
# Cada kunai fora do centro fica um pouco mais perto, para o leque cobrir também a profundidade.
const FAN_NEAR := 0.09

var charging := false
var charge := 0.0
var orbs: Array = []
var marks: Array = []
var _shown_count := 1

var _hold_on := false
var _ring_shader: Shader = preload("res://shaders/ring.gdshader")


func is_busy() -> bool:
	return charging or not orbs.is_empty()


func is_charging() -> bool:
	return charging


func charge_ratio() -> float:
	return charge


## Quantidade de kunais carregados (1 a 5) conforme o tempo segurando.
func charge_count() -> int:
	return clampi(1 + int(floor(charge * float(MAX_MARKS - 1) + 0.0001)), 1, MAX_MARKS)


func charge_text() -> String:
	return "%d/%d" % [charge_count(), MAX_MARKS]


func debug_state() -> Dictionary:
	var mt := 0.0
	if not marks.is_empty():
		mt = float(marks[0].t)
	return {
		"active": charging or not orbs.is_empty(), "t": mt,
		"charging": charging, "charge": charge, "count": charge_count() if charging else 0,
		"orbs": orbs.size(), "mark": not marks.is_empty(), "marks": marks.size(),
	}


func has_mark() -> bool:
	return not marks.is_empty()


func mark_count() -> int:
	return marks.size()


func mark_pos() -> Vector3:
	if marks.is_empty():
		return Vector3.ZERO
	return _mark_vec(marks[marks.size() - 1])


## Posições das marcas cravadas (da mais antiga para a mais nova).
func mark_positions() -> Array:
	var out: Array = []
	for m in marks:
		out.append(_mark_vec(m))
	return out


## Índice da marca mais próxima de `target` no plano horizontal (-1 se não há).
func nearest_mark_index(target: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in marks.size():
		var m: Dictionary = marks[i]
		var dx := float(m.x) - target.x
		var dz := float(m.z) - target.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d:
			best_d = d2
			best = i
	return best


## Consome (remove) a marca mais próxima de `target` e devolve a posição dela.
func consume_nearest_mark(target: Vector3) -> Vector3:
	var i := nearest_mark_index(target)
	if i < 0:
		return Vector3.ZERO
	var p := _mark_vec(marks[i])
	_remove_mark(i)
	return p


func _mark_vec(m: Dictionary) -> Vector3:
	return Vector3(float(m.x), float(m.y), float(m.z))


func _remove_mark(i: int) -> void:
	if i < 0 or i >= marks.size():
		return
	var m: Dictionary = marks[i]
	marks.remove_at(i)
	var node: Node3D = m.node
	if is_instance_valid(node):
		node.queue_free()


func _clear_marks() -> void:
	for i in range(marks.size() - 1, -1, -1):
		_remove_mark(i)


func hold_start() -> void:
	if charging or not can_use():
		return
	charging = true
	charge = 0.0
	_shown_count = 1
	sfx.play("charge", -4.0, 1.35)


func hold_end() -> void:
	if not charging:
		return
	charging = false
	var n := charge_count()
	charge = 0.0
	player.set_charge_fx(0.0)
	if _hold_on:
		main.post.clear_hold("charge")
		_hold_on = false
	_throw(n)


func cancel() -> void:
	if charging:
		charging = false
		charge = 0.0
		player.set_charge_fx(0.0)
		if _hold_on:
			main.post.clear_hold("charge")
			_hold_on = false
	_shown_count = 1
	_cleanup_holds()
	for i in range(orbs.size() - 1, -1, -1):
		var node = orbs[i].get("node")
		if is_instance_valid(node):
			node.queue_free()
	orbs.clear()
	_clear_marks()


func _tick(_delta: float, dt_r: float) -> void:
	if charging:
		charge = minf(charge + dt_r / CHARGE_TIME, 1.0)
		var c := charge
		var n_now := charge_count()
		if n_now != _shown_count:
			_shown_count = n_now
			fx.burst(player.staff_tip(), Color(1.0, 0.9, 0.46), 5, 3.0, 0.14, 0.28, 1.0)
			sfx.play("charge", -12.0, 1.22 + 0.07 * float(n_now))
		player.set_charge_fx(c)
		player.add_shake(dt_r * c * 0.9)
		main.post.set_hold("charge", {
			"aberration": c * 0.26,
			"radial_blur": c * 0.14,
			"distort": c * 0.08,
			"vignette_add": c * 0.07,
			"tint": Color(1.03, 1.01, 0.92),
		})
		_hold_on = true
	elif _hold_on:
		main.post.clear_hold("charge")
		_hold_on = false

	# kunais em voo (arco parabólico até o alvo)
	for i in range(orbs.size() - 1, -1, -1):
		var f: Dictionary = orbs[i]
		f.t = float(f.t) + dt_r
		var k := clampf(float(f.t) / float(f.dur), 0.0, 1.0)
		var start: Vector3 = f.start
		var end: Vector3 = f.end
		var pos := start.lerp(end, k)
		pos.y += sin(k * PI) * float(f.arc)
		var node: Node3D = f.node
		if is_instance_valid(node):
			node.global_position = pos
			node.rotate_object_local(Vector3(0, 0, 1), dt_r * 16.0)
		if k >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			orbs.remove_at(i)
			_land(f)

	# marcas vivas (até MAX_MARKS): ficam para sempre até serem usadas pelo
	# Teletransporte ou substituídas pela mais antiga ao lançar o 6º kunai
	for i in range(marks.size() - 1, -1, -1):
		var m: Dictionary = marks[i]
		m.t = float(m.t) + dt_r
		var mt: float = m.t
		var mnode: Node3D = m.node
		if not is_instance_valid(mnode):
			_remove_mark(i)
			continue
		var ring: MeshInstance3D = m.ring
		if is_instance_valid(ring):
			ring.rotate_y(dt_r * 2.9)
		var ph := float(m.phase)
		var mat: ShaderMaterial = m.mat
		mat.set_shader_parameter("alpha", 0.72 + 0.22 * sin(mt * 7.0 + ph))
		mat.set_shader_parameter("progress", 0.72 + 0.035 * sin(mt * 3.4 + ph))
		var light: OmniLight3D = m.light
		light.light_energy = 2.6 + 1.0 * sin(mt * 8.0 + ph)
		m.spark_t = float(m.spark_t) - dt_r
		if float(m.spark_t) <= 0.0:
			m.spark_t = 0.32
			var mx: float = m.x
			var my: float = m.y
			var mz: float = m.z
			var ang := rng.randf_range(0.0, TAU)
			fx.burst(Vector3(mx + cos(ang) * 1.45, my + 0.3, mz + sin(ang) * 1.45), Color(1.0, 0.9, 0.46), 3, 5.5, 0.12, 0.32, -2.0)


func _make_kunai(blade_col: Color) -> Node3D:
	var root := Node3D.new()
	var blade_mat := Util.make_emissive(blade_col, 2.4)
	var hilt_mat := Util.make_emissive(Color(0.96, 0.78, 0.32), 1.6)
	var dark_mat := Util.make_emissive(Color(0.1, 0.12, 0.2), 0.7)
	# ponta da lâmina apontando para -Z
	var tip := MeshInstance3D.new()
	tip.mesh = Util.cone(0.11, 0.7, 4)
	tip.material_override = blade_mat
	tip.rotation.x = deg_to_rad(-90.0)
	tip.position = Vector3(0, 0, -0.35)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tip)
	var body := MeshInstance3D.new()
	body.mesh = Util.cyl(0.06, 0.06, 0.55, 6)
	body.material_override = dark_mat
	body.rotation.x = deg_to_rad(90.0)
	body.position = Vector3(0, 0, 0.2)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	var hilt := MeshInstance3D.new()
	hilt.mesh = Util.cyl(0.08, 0.08, 0.2, 6)
	hilt.material_override = hilt_mat
	hilt.rotation.x = deg_to_rad(90.0)
	hilt.position = Vector3(0, 0, 0.5)
	hilt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hilt)
	var loop := MeshInstance3D.new()
	loop.mesh = Util.torus(0.13, 0.19, 14, 5)
	loop.material_override = hilt_mat
	loop.rotation.y = deg_to_rad(90.0)
	loop.position = Vector3(0, 0, 0.7)
	loop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(loop)
	return root


func _throw(n: int) -> void:
	n = clampi(n, 1, MAX_MARKS)
	start_cooldown()
	var start := player.staff_tip()
	var aimp := player.aim_point(150.0)
	var pl := player.global_position
	var flat := Vector2(aimp.x - pl.x, aimp.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var base_ang := atan2(dirh.x, dirh.z)
	var base_dist := clampf(flat.length(), 5.0, MAX_DIST) if flat.length() > 0.5 else MIN_DIST
	var mid := float(n - 1) * 0.5
	var size_scale := 1.15 + 0.05 * float(n - 1)
	var light_energy := 2.2 if n == 1 else 1.5
	for i in n:
		var off := float(i) - mid
		var ang := base_ang + off * FAN_STEP
		var dir_i := Vector3(sin(ang), 0.0, cos(ang))
		var dist := clampf(base_dist * (1.06 - FAN_NEAR * absf(off)), 5.0, MAX_DIST)
		var tx := pl.x + dir_i.x * dist
		var tz := pl.z + dir_i.z * dist
		var rfl := Vector2(tx, tz)
		if rfl.length() > 94.0:
			rfl = rfl.normalized() * 94.0
			tx = rfl.x
			tz = rfl.y
			dir_i = Vector3(tx - pl.x, 0.0, tz - pl.z).normalized()
			dist = Vector2(tx - pl.x, tz - pl.z).length()
		var gy := Util.height(tx, tz)
		var end := Vector3(tx, gy + 0.05, tz)
		var dr := clampf((dist - 5.0) / (MAX_DIST - 5.0), 0.0, 1.0)
		var dur := lerpf(FLIGHT_MIN, FLIGHT_MAX, dr) + 0.035 * absf(off)

		var node := Node3D.new()
		node.position = start
		node.rotation.y = atan2(-dir_i.x, -dir_i.z)
		var mesh_root := _make_kunai(Color(0.8, 0.9, 1.0))
		mesh_root.scale = Vector3.ONE * size_scale
		node.add_child(mesh_root)
		var trail := fx.make_trail(Color(0.78, 0.88, 1.0), 0.55, 40)
		trail.position = Vector3(0, 0, 0.3)
		node.add_child(trail)
		trail.emitting = true
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.88, 0.44)
		light.light_energy = light_energy
		light.omni_range = 7.5
		node.add_child(light)
		powers.add_child(node)

		orbs.append({
			"node": node, "start": start, "end": end, "t": 0.0, "dur": dur,
			"arc": 2.2 + 1.3 * dr, "dist": dist, "total": n, "idx": i,
		})
	sfx.play("dash", -3.0, 1.25 + 0.03 * float(n))
	sfx.play("zap", -6.0, 1.3)
	player.staff_flash()
	player.recoil(0.55 + 0.16 * float(n))
	main.kick(0.16 + 0.05 * float(n), 0.16)
	print("[kunai_marca] lancou %d kunai(s) dist=%.1f" % [n, base_dist])


func _land(f: Dictionary) -> void:
	var end: Vector3 = f.end
	var tx := end.x
	var tz := end.z
	var gy := Util.height(tx, tz)
	var total: int = maxi(int(f.get("total", 1)), 1)
	var s := 1.0 / sqrt(float(total))
	var soft := -8.0 * clampf(float(total - 1) / float(MAX_MARKS - 1), 0.0, 1.0)
	# Mantém no máximo MAX_MARKS kunais: com 5 na cena, a marca mais antiga sai.
	while marks.size() >= MAX_MARKS:
		_remove_mark(0)

	var node := Node3D.new()
	node.position = Vector3(tx, gy + 0.05, tz)
	powers.add_child(node)

	var quad := MeshInstance3D.new()
	quad.mesh = Util.quad(Vector2(4.8, 4.8))
	var mat := ShaderMaterial.new()
	mat.shader = _ring_shader
	mat.set_shader_parameter("col", Color(1.0, 0.86, 0.38))
	mat.set_shader_parameter("progress", 0.72)
	mat.set_shader_parameter("thickness", 0.07)
	mat.set_shader_parameter("alpha", 0.85)
	quad.material_override = mat
	quad.rotation.x = deg_to_rad(-90.0)
	quad.position.y = 0.03
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(quad)

	var ring := MeshInstance3D.new()
	ring.mesh = Util.torus(1.3, 1.46, 36, 6)
	ring.material_override = Util.make_emissive(Color(1.0, 0.86, 0.38), 2.8)
	ring.position = Vector3(0, 0.12, 0)
	ring.scale = Vector3(1.0, 0.3, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)

	# kunai cravado na vertical no centro da marca
	var kr := _make_kunai(Color(0.82, 0.9, 1.0))
	kr.position = Vector3(0, 0.95, 0)
	kr.rotation.x = deg_to_rad(-90.0)
	kr.scale = Vector3.ONE * 1.05
	node.add_child(kr)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.88, 0.44)
	light.light_energy = 3.2
	light.omni_range = 11.0
	light.position = Vector3(0, 1.2, 0)
	node.add_child(light)

	marks.append({
		"node": node, "t": 0.0, "x": tx, "y": gy, "z": tz,
		"mat": mat, "ring": ring, "light": light, "spark_t": 0.0,
		"phase": float(marks.size()) * 1.3,
	})

	# impacto da marca
	main.add_crater(tx, tz, 1.15, 0.34)
	fx.lightning(Vector3(tx, gy + 16.0, tz), Vector3(tx, gy + 0.3, tz), Color(1.0, 0.88, 0.42), 0.12, 0.24, 0.5)
	fx.shockwave(Vector3(tx, gy + 0.25, tz), 3.2, Color(1.0, 0.88, 0.42), 0.4, 0.05)
	fx.burst(Vector3(tx, gy + 0.5, tz), Color(1.0, 0.9, 0.46), 18, 9.0, 0.2, 0.5, 5.0)
	fx.dust(Vector3(tx, gy + 0.3, tz), 1.1, 8, 0.9, Color(0.7, 0.66, 0.56), 0.9)
	fx.light_flash(Vector3(tx, gy + 1.0, tz), Color(1.0, 0.9, 0.46), 5.0, 13.0, 0.25)
	sfx.play("zap", -2.0 + soft, 1.15)
	sfx.play("impact", -5.0 + soft, 1.28)
	main.post_flash(Color(1.0, 0.9, 0.5), 0.08 * s)
	main.kick(0.16 * s, 0.12 * s)
	player.add_shake(0.14 * s)
	print("[kunai_marca] cravou em (%.1f, %.1f, %.1f) marcas=%d/%d" % [tx, gy, tz, marks.size(), MAX_MARKS])
