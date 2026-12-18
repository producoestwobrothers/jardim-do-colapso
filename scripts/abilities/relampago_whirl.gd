class_name RelampagoWhirl
extends Ability
## REDEMOINHO RELÂMPAGO (ultimate do Relâmpago): quatro cortes relâmpago em
## sequência ao redor do alvo, com afterimages, e trovão central que abre cratera.

const STRIKE_START := 0.6
const STRIKE_STEP := 0.42
const STRIKE_COUNT := 4
const STRIKE_DUR := 0.2
const FINAL_T := 2.38
const END_T := 3.25

var active := false
var t := 0.0
var _phase := "prep"
var _final_done := false
var _strikes_done := 0
var _cx := 0.0
var _cz := 0.0
var _gy := 0.0
var _marker: Node3D
var _marker_mat: ShaderMaterial
var _marker_ring: Node3D
var _strike_nodes: Array = []
var _spark_t := 0.0


func is_busy() -> bool:
	return active


func locks_controls() -> bool:
	return active


func debug_state() -> Dictionary:
	return {"active": active, "t": t, "strikes": _strikes_done, "final": _final_done, "phase": _phase}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 12.0, 55.0)
	_cx = pl.x + dirh.x * dist
	_cz = pl.z + dirh.z * dist
	var rfl := Vector2(_cx, _cz)
	if rfl.length() > 94.0:
		rfl = rfl.normalized() * 94.0
		_cx = rfl.x
		_cz = rfl.y
	_gy = Util.height(_cx, _cz)
	t = 0.0
	_phase = "prep"
	_final_done = false
	_strikes_done = 0
	_strike_nodes.clear()
	_spark_t = 0.0

	# marcador circular no alvo
	_marker = Node3D.new()
	_marker.position = Vector3(_cx, _gy + 0.07, _cz)
	powers.add_child(_marker)
	var quad := MeshInstance3D.new()
	quad.mesh = Util.quad(Vector2(20.0, 20.0))
	_marker_mat = ShaderMaterial.new()
	_marker_mat.shader = preload("res://shaders/ring.gdshader")
	_marker_mat.set_shader_parameter("col", Color(1.0, 0.88, 0.42))
	_marker_mat.set_shader_parameter("progress", 0.2)
	_marker_mat.set_shader_parameter("thickness", 0.045)
	_marker_mat.set_shader_parameter("alpha", 0.8)
	quad.material_override = _marker_mat
	quad.rotation.x = deg_to_rad(-90.0)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(quad)
	_marker_ring = Node3D.new()
	_marker_ring.position = Vector3(0, 0.35, 0)
	_marker.add_child(_marker_ring)
	var e1 := Util.make_emissive(Color(1.0, 0.86, 0.38), 3.2)
	var e2 := Util.make_emissive(Color(0.86, 0.94, 1.0), 2.8)
	Util.mi(_marker_ring, Util.torus(3.0, 3.18, 36, 6), e1, Vector3(0, 0.3, 0), Vector3(0.35, 0, 0.2))
	Util.mi(_marker_ring, Util.torus(4.2, 4.38, 40, 6), e2, Vector3(0, 0.9, 0), Vector3(-0.3, 0.5, 0.42))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.9, 0.45)
	light.light_energy = 6.0
	light.omni_range = 22.0
	light.position = Vector3(0, 2.0, 0)
	_marker.add_child(light)

	active = true
	var center := Vector3(_cx, _gy, _cz)
	main.controls_locked = true
	main.hud.set_letterbox(0.085)
	main.hud.set_cinematic(true)
	main.hud.banner("REDEMOINHO RELÂMPAGO", "Quatro cortes antes do trovão", Color(1.0, 0.9, 0.46))
	hold_fx("whirl", {
		"aberration": 0.85, "radial_blur": 0.2, "distort": 0.46, "desat": 0.06,
		"tint": Color(1.1, 1.05, 0.86), "vignette_add": 0.26,
	})
	main.set_slowmo(0.24)
	sfx.play("charge", 0.0, 1.35)
	main.post_flash(Color(1.0, 0.92, 0.55), 0.3)
	main.kick(0.85, 0.5)
	fx.light_flash(Vector3(_cx, _gy + 4.0, _cz), Color(1.0, 0.9, 0.45), 15.0, 55.0, 1.0)
	player.start_cinematic(center, 29.0, 8.5, -0.48, Vector3(0, 3.4, 0))
	print("[redemoinho] alvo=(%.1f, %.1f, %.1f) dist=%.1f" % [_cx, _gy, _cz, dist])


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	t += dt_r

	if _marker != null and is_instance_valid(_marker):
		_marker.rotation.y += dt_r * 2.2
		if _marker_ring != null:
			_marker_ring.rotation.y -= dt_r * 4.0
		if _marker_mat != null:
			if t < FINAL_T:
				_marker_mat.set_shader_parameter("progress", clampf(0.15 + 0.75 * t / FINAL_T, 0.0, 0.95))
				_marker_mat.set_shader_parameter("alpha", 0.55 + 0.35 * absf(sin(t * 11.0)))
			else:
				_marker_mat.set_shader_parameter("alpha", maxf(0.0, 0.8 - (t - FINAL_T) * 3.5))
		# faíscas subindo enquanto prepara
		if t < FINAL_T:
			_spark_t -= dt_r
			if _spark_t <= 0.0:
				_spark_t = 0.07
				var r := rng.randf_range(2.0, 6.0)
				var a := rng.randf_range(0.0, TAU)
				fx.burst(Vector3(_cx + cos(a) * r, _gy + 0.3, _cz + sin(a) * r), Color(1.0, 0.9, 0.45), 2, 4.5, 0.15, 0.3, -1.5)

	# golpes em sequência
	while _strikes_done < STRIKE_COUNT and t >= STRIKE_START + float(_strikes_done) * STRIKE_STEP:
		_spawn_strike(_strikes_done)
		_strikes_done += 1

	# afterimages correndo pelo alvo
	for i in range(_strike_nodes.size() - 1, -1, -1):
		var s: Dictionary = _strike_nodes[i]
		s.t = float(s.t) + dt_r
		var k := clampf(float(s.t) / STRIKE_DUR, 0.0, 1.0)
		var ke := k * k * (3.0 - 2.0 * k)
		var node: Node3D = s.node
		if is_instance_valid(node):
			node.global_position = (s.start as Vector3).lerp(s.end as Vector3, ke)
		if k >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			_strike_nodes.remove_at(i)

	if t >= FINAL_T and not _final_done:
		_final_thunder()
	if t >= END_T:
		_end()


func _spawn_strike(idx: int) -> void:
	var ang := 0.65 + float(idx) * PI * 0.5
	var dirv := Vector3(cos(ang), 0.0, sin(ang))
	var mid := Vector3(_cx, _gy + 1.2, _cz)
	var start := mid + dirv * 8.2 + Vector3(0, 0.15, 0)
	var end := mid - dirv * 8.0
	var node := Node3D.new()
	node.position = start
	powers.add_child(node)
	var parts := MageModel.build(powers.kit.palette, 0.5)
	var model: Node3D = parts.root
	node.add_child(model)
	var mv := end - start
	mv.y = 0.0
	if mv.length() > 0.1:
		node.rotation.y = atan2(-mv.x, -mv.z)
	model.rotation.x = -0.52
	var trail := fx.make_trail(Color(1.0, 0.9, 0.45), 1.25, 72)
	trail.position = Vector3(0, 1.0, 0)
	node.add_child(trail)
	trail.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.92, 0.5)
	light.light_energy = 4.5
	light.omni_range = 12.0
	light.position = Vector3(0, 1.2, 0)
	node.add_child(light)
	_strike_nodes.append({"node": node, "start": start, "end": end, "t": 0.0})

	fx.lightning(start + Vector3(0, 0.1, 0), end + Vector3(0, 0.1, 0), Color(1.0, 0.9, 0.45), 0.27, 0.34, 0.95)
	fx.lightning(start + Vector3(0, 0.55, 0), end + Vector3(0, -0.15, 0), Color(0.86, 0.94, 1.0), 0.14, 0.28, 1.25)

	var sc := Vector3(_cx, _gy + 1.6, _cz) + dirv * 2.5
	var sgy := Util.height(sc.x, sc.z)
	main.add_crater(sc.x, sc.z, 2.0, 0.85)
	var nd: int = main.destroy_in_sphere(sc, 6.2, 24.0, 0.8, -dirv * 8.0, 1.3)
	print("[redemoinho] golpe %d em %s destruiu %d" % [idx + 1, str(Vector3(sc.x, sgy, sc.z).snappedf(0.1)), nd])
	main.blast_shards(Vector3(sc.x, sgy + 1.4, sc.z), 8.0, 14.0, 0.5, -dirv * 4.0)
	fx.burst(Vector3(sc.x, sgy + 1.4, sc.z), Color(1.0, 0.92, 0.45), 34, 20.0, 0.3, 0.65, 6.0)
	fx.shockwave(Vector3(sc.x, sgy + 0.32, sc.z), 9.5, Color(1.0, 0.9, 0.45), 0.45, 0.045)
	fx.light_flash(Vector3(sc.x, sgy + 2.0, sc.z), Color(1.0, 0.92, 0.48), 10.0, 22.0, 0.35)
	sfx.play("zap", 0.0, rng.randf_range(0.95, 1.12))
	sfx.play("impact", -4.0, rng.randf_range(1.15, 1.32))
	main.post_flash(Color(1.0, 0.94, 0.62), 0.16)
	main.kick(0.55, 0.38)
	main.screen_shock(Vector3(sc.x, sgy + 1.6, sc.z), 0.55, 0.06, 0.38)
	player.add_shake(0.28)


func _final_thunder() -> void:
	_final_done = true
	_phase = "thunder"
	var center := Vector3(_cx, _gy + 2.2, _cz)
	main.add_crater(_cx, _cz, 10.2, 3.7)
	for j in 3:
		var a := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(6.2, 9.0)
		main.add_crater(_cx + cos(a) * rr, _cz + sin(a) * rr, 2.2, 0.9)
	var nd: int = main.destroy_in_sphere(center, 11.2, 30.0, 0.9, Vector3.ZERO, 1.4)
	print("[redemoinho] trovao central em %s destruiu %d" % [str(Vector3(_cx, _gy, _cz).snappedf(0.1)), nd])
	main.blast_shards(center, 16.0, 28.0, 0.7, Vector3.ZERO)
	# raios descendo do céu
	for j in 4:
		var ox := rng.randf_range(-3.6, 3.6)
		var oz := rng.randf_range(-3.6, 3.6)
		fx.lightning(
			Vector3(_cx + ox, _gy + 44.0, _cz + oz),
			Vector3(_cx + rng.randf_range(-2.0, 2.0), _gy + 1.2, _cz + rng.randf_range(-2.0, 2.0)),
			Color(1.0, 0.92, 0.5) if j == 0 else Color(0.92, 0.96, 1.0),
			0.36 if j == 0 else 0.17, 0.42, 2.2
		)
	# raios radiais rasgando o chão
	for j in 5:
		var ang := float(j) * TAU / 5.0 + rng.randf_range(-0.25, 0.25)
		fx.lightning(
			Vector3(_cx, _gy + 1.2, _cz),
			Vector3(_cx + cos(ang) * 10.5, _gy + 0.6, _cz + sin(ang) * 10.5),
			Color(0.9, 0.95, 1.0), 0.16, 0.3, 1.3
		)
	fx.explosion(center, 6.4, Color(0.2, 0.16, 0.03), Color(1.0, 0.9, 0.45), _gy)
	fx.shockwave(Vector3(_cx, _gy + 0.4, _cz), 28.0, Color(1.0, 0.9, 0.48), 0.85, 0.055)
	fx.shockwave(Vector3(_cx, _gy + 0.52, _cz), 16.0, Color(1.0, 0.98, 0.85), 0.5, 0.04)
	fx.dust(Vector3(_cx, _gy + 1.4, _cz), 6.5, 60, 2.6, Color(0.62, 0.58, 0.5), 2.4)
	fx.burst(center, Color(1.0, 0.9, 0.45), 90, 28.0, 0.45, 1.3, 11.0)
	fx.light_flash(Vector3(_cx, _gy + 6.0, _cz), Color(1.0, 0.94, 0.6), 17.0, 70.0, 0.7)
	sfx.play("thunder", 2.0, 0.95)
	sfx.play("explosion", -1.0, 0.95)
	sfx.play("impact", 1.0, 0.85)
	sfx.play("zap", -2.0, 0.75)
	main.post_flash(Color(1.0, 0.96, 0.74), 0.42)
	main.kick(1.3, 0.8)
	main.screen_shock(Vector3(_cx, _gy + 3.0, _cz), 1.35, 0.07, 0.8)
	main.hitstop(0.26, 0.1)
	player.add_shake(1.05)
	player.add_fov_kick(16.0)


func _cleanup_scene() -> void:
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("whirl")
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	_marker_mat = null
	_marker_ring = null
	for s in _strike_nodes:
		var node: Node3D = s.node
		if is_instance_valid(node):
			node.queue_free()
	_strike_nodes.clear()


func _end() -> void:
	active = false
	_phase = "done"
	_cleanup_scene()
	main.set_slowmo(1.0)
	main.controls_locked = false
	if player.cinematic_active:
		player.end_cinematic(0.75)
	main.hud.set_letterbox(0.0)
	main.hud.set_cinematic(false)


func cancel() -> void:
	if not active:
		return
	active = false
	_cleanup_scene()
	main.set_slowmo(1.0)
	main.controls_locked = false
	if player.cinematic_active:
		player.end_cinematic(0.05)
	main.hud.set_letterbox(0.0)
	main.hud.set_cinematic(false)
