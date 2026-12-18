class_name RelampagoKunai
extends Ability
## KUNAI DA MARCA: segure para escolher a distância e solte para arremessar.
## O kunai crava no solo e deixa uma marca de relâmpago que o Teletransporte
## (slot 3) pode alcançar.

const CHARGE_TIME := 1.1
const FLIGHT_MIN := 0.34
const FLIGHT_MAX := 0.62
const MARK_LIFE := 16.0
const MIN_DIST := 10.0
const MAX_DIST := 46.0

var charging := false
var charge := 0.0
var orbs: Array = []
var mark = null

var _hold_on := false
var _ring_shader: Shader = preload("res://shaders/ring.gdshader")


func is_busy() -> bool:
	return charging or not orbs.is_empty()


func is_charging() -> bool:
	return charging


func charge_ratio() -> float:
	return charge


func debug_state() -> Dictionary:
	var mt := 0.0
	if mark != null:
		mt = float(mark.t)
	return {
		"active": charging or not orbs.is_empty(), "t": mt,
		"charging": charging, "charge": charge, "orbs": orbs.size(),
		"mark": mark != null,
	}


func has_mark() -> bool:
	return mark != null


func mark_pos() -> Vector3:
	if mark == null:
		return Vector3.ZERO
	return Vector3(float(mark.x), float(mark.y), float(mark.z))


func consume_mark() -> Vector3:
	var p := mark_pos()
	_clear_mark()
	return p


func hold_start() -> void:
	if charging or not can_use():
		return
	charging = true
	charge = 0.0
	sfx.play("charge", -4.0, 1.35)


func hold_end() -> void:
	if not charging:
		return
	charging = false
	var c := maxf(charge, 0.12)
	charge = 0.0
	player.set_charge_fx(0.0)
	if _hold_on:
		main.post.clear_hold("charge")
		_hold_on = false
	_throw(c)


func cancel() -> void:
	if charging:
		charging = false
		charge = 0.0
		player.set_charge_fx(0.0)
		if _hold_on:
			main.post.clear_hold("charge")
			_hold_on = false
	_cleanup_holds()
	for i in range(orbs.size() - 1, -1, -1):
		var node = orbs[i].get("node")
		if is_instance_valid(node):
			node.queue_free()
	orbs.clear()
	_clear_mark()


func _tick(_delta: float, dt_r: float) -> void:
	if charging:
		charge = minf(charge + dt_r / CHARGE_TIME, 1.0)
		var c := charge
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

	# marca viva: anel pulsando, faíscas e luz
	if mark != null:
		var m: Dictionary = mark
		m.t = float(m.t) + dt_r
		var mt: float = m.t
		var mnode: Node3D = m.node
		if mt >= MARK_LIFE or not is_instance_valid(mnode):
			_clear_mark()
		else:
			var ring: MeshInstance3D = m.ring
			if is_instance_valid(ring):
				ring.rotate_y(dt_r * 2.9)
			var mat: ShaderMaterial = m.mat
			mat.set_shader_parameter("alpha", 0.72 + 0.22 * sin(mt * 7.0))
			mat.set_shader_parameter("progress", 0.72 + 0.035 * sin(mt * 3.4))
			var light: OmniLight3D = m.light
			light.light_energy = 2.6 + 1.0 * sin(mt * 8.0)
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


func _throw(c: float) -> void:
	start_cooldown()
	var start := player.staff_tip()
	var aimp := player.aim_point(95.0)
	var pl := player.global_position
	var flat := Vector2(aimp.x - pl.x, aimp.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var want := lerpf(MIN_DIST, MAX_DIST, c)
	var dist := clampf(flat.length(), 5.0, want)
	var tx := pl.x + dirh.x * dist
	var tz := pl.z + dirh.z * dist
	var rfl := Vector2(tx, tz)
	if rfl.length() > 94.0:
		rfl = rfl.normalized() * 94.0
		dirh = Vector3(rfl.x - pl.x, 0.0, rfl.y - pl.z).normalized()
		tx = rfl.x
		tz = rfl.y
		dist = Vector2(tx - pl.x, tz - pl.z).length()
	var gy := Util.height(tx, tz)
	var end := Vector3(tx, gy + 0.05, tz)

	var node := Node3D.new()
	node.position = start
	node.rotation.y = atan2(-dirh.x, -dirh.z)
	var mesh_root := _make_kunai(Color(0.8, 0.9, 1.0))
	mesh_root.scale = Vector3.ONE * (1.15 + 0.35 * c)
	node.add_child(mesh_root)
	var trail := fx.make_trail(Color(0.78, 0.88, 1.0), 0.55, 40)
	trail.position = Vector3(0, 0, 0.3)
	node.add_child(trail)
	trail.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.88, 0.44)
	light.light_energy = 2.2
	light.omni_range = 7.5
	node.add_child(light)
	powers.add_child(node)

	orbs.append({
		"node": node, "start": start, "end": end, "t": 0.0,
		"dur": lerpf(FLIGHT_MIN, FLIGHT_MAX, c), "arc": 2.2 + 1.1 * c, "dist": dist,
	})
	sfx.play("dash", -3.0, 1.25 + 0.15 * c)
	sfx.play("zap", -6.0, 1.3)
	player.staff_flash()
	player.recoil(0.7 + 0.5 * c)
	main.kick(0.22 + 0.14 * c, 0.16)
	print("[kunai_marca] lancou dist=%.1f carga=%.2f" % [dist, c])


func _land(f: Dictionary) -> void:
	var end: Vector3 = f.end
	var tx := end.x
	var tz := end.z
	var gy := Util.height(tx, tz)
	_clear_mark()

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

	mark = {
		"node": node, "t": 0.0, "life": MARK_LIFE, "x": tx, "y": gy, "z": tz,
		"mat": mat, "ring": ring, "light": light, "spark_t": 0.0,
	}

	# impacto da marca
	main.add_crater(tx, tz, 1.15, 0.34)
	fx.lightning(Vector3(tx, gy + 16.0, tz), Vector3(tx, gy + 0.3, tz), Color(1.0, 0.88, 0.42), 0.12, 0.24, 0.5)
	fx.shockwave(Vector3(tx, gy + 0.25, tz), 3.2, Color(1.0, 0.88, 0.42), 0.4, 0.05)
	fx.burst(Vector3(tx, gy + 0.5, tz), Color(1.0, 0.9, 0.46), 18, 9.0, 0.2, 0.5, 5.0)
	fx.dust(Vector3(tx, gy + 0.3, tz), 1.1, 8, 0.9, Color(0.7, 0.66, 0.56), 0.9)
	fx.light_flash(Vector3(tx, gy + 1.0, tz), Color(1.0, 0.9, 0.46), 5.0, 13.0, 0.25)
	sfx.play("zap", -2.0, 1.15)
	sfx.play("impact", -5.0, 1.28)
	main.post_flash(Color(1.0, 0.9, 0.5), 0.08)
	main.kick(0.16, 0.12)
	player.add_shake(0.14)
	print("[kunai_marca] cravou em (%.1f, %.1f, %.1f)" % [tx, gy, tz])


func _clear_mark() -> void:
	if mark == null:
		return
	var node: Node3D = mark.node
	if is_instance_valid(node):
		node.queue_free()
	mark = null
