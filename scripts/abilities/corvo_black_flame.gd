class_name CorvoBlackFlame
extends Ability
## CHAMA NEGRA: zona de fogo negro que pulsa e desintegra estruturas aos poucos,
## abrindo cratera ao final.

const DURATION := 3.4
const PULSE_EVERY := 0.4
const ZONE_R := 6.5

var active := false
var t := 0.0
var _pulse_t := 0.25
var _pulses := 0
var _destroyed := 0
var _cx := 0.0
var _cz := 0.0
var _gy := 0.0
var _node: Node3D
var _flames: Array = []
var _light: OmniLight3D


func is_busy() -> bool:
	return active


func debug_state() -> Dictionary:
	return {"active": active, "t": t, "pulses": _pulses, "destroyed": _destroyed}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 4.0, 50.0)
	_cx = pl.x + dirh.x * dist
	_cz = pl.z + dirh.z * dist
	var rfl := Vector2(_cx, _cz)
	if rfl.length() > 96.0:
		rfl = rfl.normalized() * 96.0
		_cx = rfl.x
		_cz = rfl.y
	_gy = Util.height(_cx, _cz)
	_node = Node3D.new()
	_node.position = Vector3(_cx, _gy, _cz)
	powers.add_child(_node)
	_flames.clear()
	_pulses = 0
	_destroyed = 0
	t = 0.0
	_pulse_t = 0.25

	# labaredas negras (esferas de energia escuras com borda carmesim)
	var specs := [
		[3.5, 0.55, Vector3(1.0, 0.3, 1.0), 2.4],
		[2.0, 1.45, Vector3(1.0, 0.85, 1.0), 2.8],
		[1.25, 2.25, Vector3(0.9, 1.1, 0.9), 3.2],
	]
	for sp in specs:
		var parts := make_energy_ball(
			float(sp[0]), Color(0.02, 0.006, 0.012), Color(0.62, 0.05, 0.1),
			Color(0.06, 0.015, 0.02), Color(0.96, 0.16, 0.2),
			Color(1.0, 0.2, 0.12), 5.5, 24.0
		)
		var fn: Node3D = parts.node
		fn.position = Vector3(0, float(sp[1]), 0)
		fn.scale = sp[2]
		_node.add_child(fn)
		_flames.append({"node": fn, "mat": parts.mat, "base_scale": sp[2], "phase": float(_flames.size()) * 1.7})
		if _light == null:
			_light = parts.light
			_light.light_energy = 6.0

	var ring := MeshInstance3D.new()
	ring.mesh = Util.torus(5.9, 6.4, 48, 8)
	ring.material_override = Util.make_emissive(Color(0.78, 0.07, 0.13), 2.6)
	ring.position = Vector3(0, 0.14, 0)
	ring.scale = Vector3(1.0, 0.2, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.add_child(ring)

	var flame_p := fx.swirl(Color(0.92, 0.12, 0.16), ZONE_R - 1.2, 170, 9.0, -0.8, 1.2)
	flame_p.position = Vector3(0, 1.1, 0)
	_node.add_child(flame_p)
	var flock := fx.crow_flock(Color(0.04, 0.03, 0.045), ZONE_R - 1.0, 36, 10.0, -0.5, 1.5)
	flock.position = Vector3(0, 3.2, 0)
	_node.add_child(flock)
	flock.emitting = true

	active = true
	hold_fx("black_flame", {"vignette_add": 0.1, "tint": Color(1.05, 0.92, 0.94)})
	sfx.play("blackflame", 0.0, 0.95)
	player.staff_flash()
	main.kick(0.4, 0.3)
	main.post_flash(Color(0.75, 0.12, 0.16), 0.1)
	main.hud.banner("CHAMA NEGRA", "Arde até não restar nada", Color(0.95, 0.28, 0.3))
	print("[chama_negra] zona em (%.1f, %.1f, %.1f)" % [_cx, _gy, _cz])


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	t += dt_r
	for f in _flames:
		var fn: Node3D = f.node
		var bs: Vector3 = f.base_scale
		var ph: float = f.phase
		var wob := 1.0 + 0.08 * sin(t * 11.0 + ph)
		fn.scale = Vector3(bs.x * wob, bs.y * (1.0 + 0.12 * sin(t * 13.0 + ph)), bs.z * wob)
		(f.mat as ShaderMaterial).set_shader_parameter("intensity", 2.4 + 0.9 * sin(t * 10.0 + ph))
	if _light != null and is_instance_valid(_light):
		_light.light_energy = 5.6 + 2.0 * sin(t * 13.0)
	_pulse_t -= dt_r
	if _pulse_t <= 0.0 and t < DURATION:
		_pulse_t += PULSE_EVERY
		_pulse()
	if t >= DURATION:
		_end()


func _pulse() -> void:
	_pulses += 1
	var center := Vector3(_cx, _gy + 1.5, _cz)
	fx.shockwave(Vector3(_cx, _gy + 0.35, _cz), 14.0, Color(0.85, 0.1, 0.16), 0.5, 0.05)
	fx.burst(center + Vector3(0, 1.0, 0), Color(0.92, 0.16, 0.2), 12, 9.0, 0.26, 0.5, 5.0)
	fx.feathers(center + Vector3(0, 1.5, 0), 2.4, 6, Color(0.04, 0.03, 0.045), 1.8, 4.0)
	if _pulses % 2 == 1:
		sfx.play("impact", -8.0, rng.randf_range(1.15, 1.35))
		sfx.play("crow", -10.0, rng.randf_range(0.85, 1.1))
	var cand: Array = []
	for d in powers.get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(d) or not d.alive:
			continue
		var bp: Vector3 = d.get_blast_point()
		if bp.distance_to(center) <= ZONE_R + 0.8:
			cand.append(d)
	if cand.is_empty():
		return
	var n := maxi(1, int(ceil(float(cand.size()) / 5.0)))
	for j in mini(n, cand.size()):
		var dd = cand[j]
		if not is_instance_valid(dd) or not dd.alive:
			continue
		var bp2: Vector3 = dd.get_blast_point()
		var outv := (bp2 - center)
		outv.y = 0.0
		if outv.length() < 0.2:
			outv = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
		outv = outv.normalized()
		dd.shatter(main, center, 15.0, 0.5, outv * 7.0 + Vector3.UP * 4.0, 1.2)
		fx.burst(bp2, Color(0.92, 0.16, 0.2), 8, 5.5, 0.25, 0.5, 4.0)
		_destroyed += 1


func _end() -> void:
	active = false
	_cleanup_holds()
	main.add_crater(_cx, _cz, 6.0, 2.4)
	var center := Vector3(_cx, _gy + 1.7, _cz)
	var nd: int = main.destroy_in_sphere(center, ZONE_R + 0.3, 20.0, 0.8, Vector3.ZERO, 1.2)
	_destroyed += nd
	print("[chama_negra] fim: %d pulsos, %d estruturas destruidas" % [_pulses, _destroyed])
	main.blast_shards(center, ZONE_R + 3.0, 20.0, 0.6, Vector3.ZERO)
	fx.explosion(center, 5.4, Color(0.14, 0.012, 0.02), Color(0.95, 0.2, 0.22), _gy)
	fx.shockwave(Vector3(_cx, _gy + 0.4, _cz), 16.0, Color(0.9, 0.18, 0.22), 0.65, 0.05)
	fx.dust(Vector3(_cx, _gy + 1.0, _cz), 4.4, 34, 2.0, Color(0.4, 0.32, 0.36), 2.0)
	fx.feathers(center, 3.8, 36, Color(0.04, 0.03, 0.045), 2.6, 6.0)
	sfx.play("explosion", -2.0, 1.1)
	sfx.play("crow", -2.0, 0.8)
	var dist := player.cam.global_position.distance_to(center)
	var k := clampf(1.0 - dist / 75.0, 0.15, 1.0)
	player.add_shake(0.6 * k)
	player.add_fov_kick(8.0 * k)
	main.post_flash(Color(0.9, 0.2, 0.22), 0.2)
	main.kick(0.75, 0.45)
	main.screen_shock(center, 0.8, 0.07, 0.55)
	if _node != null and is_instance_valid(_node):
		_node.queue_free()
	_node = null
	_flames.clear()
	_light = null


func cancel() -> void:
	if not active:
		return
	active = false
	_cleanup_holds()
	if _node != null and is_instance_valid(_node):
		_node.queue_free()
	_node = null
	_flames.clear()
	_light = null
