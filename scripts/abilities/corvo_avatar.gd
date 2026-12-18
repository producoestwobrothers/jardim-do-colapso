class_name CorvoAvatar
extends Ability
## AVATAR COLOSSAL (ultimate do Corvo): constructo gigante translúcido ergue-se
## sobre o alvo, a lâmina desce e abre uma cratera de destruição em área.

const STRIKE_T := 1.62
const END_T := 2.75
const GHOST_SCALE := 8.6

var active := false
var t := 0.0
var _struck := false
var _phase := "rise"
var _cx := 0.0
var _cz := 0.0
var _gy := 0.0
var _node: Node3D
var _model_parts: Dictionary = {}
var _rings: Array = []
var _light: OmniLight3D
var _blade_root: Node3D
var _blade_light: OmniLight3D
var _blade_mat: StandardMaterial3D


func is_busy() -> bool:
	return active


func locks_controls() -> bool:
	return active


func debug_state() -> Dictionary:
	return {"active": active, "t": t, "phase": _phase, "struck": _struck}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 16.0, 60.0)
	_cx = pl.x + dirh.x * dist
	_cz = pl.z + dirh.z * dist
	var rfl := Vector2(_cx, _cz)
	if rfl.length() > 92.0:
		rfl = rfl.normalized() * 92.0
		_cx = rfl.x
		_cz = rfl.y
	_gy = Util.height(_cx, _cz)
	t = 0.0
	_struck = false
	_phase = "rise"

	# constructo colossal translúcido
	_node = Node3D.new()
	_node.position = Vector3(_cx, _gy - 0.35, _cz)
	powers.add_child(_node)
	var pal: Dictionary = powers.kit.palette
	_model_parts = MageModel.build(pal, 0.78)
	var model: Node3D = _model_parts.root
	model.position = Vector3.ZERO
	var to_pl := Vector3(pl.x - _cx, 0.0, pl.z - _cz)
	model.rotation.y = atan2(-to_pl.x, -to_pl.z) if to_pl.length() > 0.5 else 0.0
	model.scale = Vector3.ONE * 0.6
	_node.add_child(model)

	# anéis de energia finos orbitando o constructo (sem esfera que cubra o modelo)
	_rings.clear()
	var ring_mat := Util.make_emissive(Color(0.92, 0.12, 0.16), 2.4)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var rad := 9.4 if i == 0 else 7.6
		tm.inner_radius = rad
		tm.outer_radius = rad + 0.32
		tm.rings = 56
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = ring_mat
		ring.position = Vector3(0, 10.5 if i == 0 else 15.6, 0)
		ring.rotation = Vector3(0.22 if i == 0 else -0.3, 0.0, 0.16 if i == 0 else 0.34)
		ring.scale = Vector3(1.0, 0.22, 1.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_node.add_child(ring)
		_rings.append(ring)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.3, 0.26)
	_light.light_energy = 3.2
	_light.omni_range = 56.0
	_light.position = Vector3(0, 12.0, 0)
	_node.add_child(_light)

	var flock := fx.crow_flock(Color(0.055, 0.042, 0.065), 9.8, 90, 12.0, -0.8, 2.5)
	flock.scale_amount_min = 0.7
	flock.scale_amount_max = 1.45
	flock.position = Vector3(0, 10.0, 0)
	_node.add_child(flock)
	flock.emitting = true
	var embers := fx.swirl(Color(1.0, 0.3, 0.22), 8.0, 130, 10.0, -1.1, 2.0)
	embers.position = Vector3(0, 7.0, 0)
	_node.add_child(embers)
	embers.emitting = true

	# lâmina colossal (desce no alvo)
	_blade_root = Node3D.new()
	_blade_root.visible = false
	_blade_root.position = Vector3(_cx, _gy + 58.0, _cz)
	powers.add_child(_blade_root)
	var outer := Util.make_emissive(Color(0.86, 0.09, 0.13), 2.7)
	_blade_mat = outer
	Util.mi(_blade_root, Util.box(Vector3(4.8, 17.0, 1.25)), outer, Vector3(0, 0, 0))
	Util.mi(_blade_root, Util.cone(2.7, 8.0, 4), outer, Vector3(0, -12.2, 0), Vector3(PI, PI * 0.25, 0.0))
	var core_mat := Util.make_emissive(Color(1.0, 0.8, 0.7), 5.0)
	Util.mi(_blade_root, Util.box(Vector3(1.5, 16.2, 1.5)), core_mat, Vector3(0, 0.2, 0))
	Util.mi(_blade_root, Util.cone(0.95, 6.6, 4), core_mat, Vector3(0, -11.4, 0), Vector3(PI, PI * 0.25, 0.0))
	_blade_light = OmniLight3D.new()
	_blade_light.light_color = Color(1.0, 0.34, 0.28)
	_blade_light.light_energy = 13.0
	_blade_light.omni_range = 56.0
	_blade_light.position = Vector3(0, -11.0, 0)
	_blade_root.add_child(_blade_light)
	var trail := fx.make_trail(Color(1.0, 0.26, 0.2), 2.3, 120)
	trail.position = Vector3(0, -10.0, 0)
	_blade_root.add_child(trail)
	trail.emitting = true

	active = true
	var center := Vector3(_cx, _gy, _cz)
	main.controls_locked = true
	main.hud.set_letterbox(0.085)
	main.hud.set_cinematic(true)
	main.hud.banner("AVATAR COLOSSAL", "O Corvo desce sobre o jardim", Color(1.0, 0.46, 0.4))
	main.post.set_hold("avatar", {
		"aberration": 0.85, "radial_blur": 0.2, "distort": 0.68, "desat": 0.1,
		"tint": Color(1.1, 0.86, 0.88), "vignette_add": 0.28,
	})
	main.set_slowmo(0.24)
	sfx.play("avatar", 2.0, 0.95)
	main.post_flash(Color(0.9, 0.32, 0.28), 0.34)
	main.kick(0.9, 0.55)
	fx.light_flash(Vector3(_cx, _gy + 6.0, _cz), Color(1.0, 0.42, 0.34), 18.0, 64.0, 1.0)
	player.start_cinematic(center, 34.0, 9.5, -0.42, Vector3(0, 8.8, 0))
	print("[avatar] alvo=(%.1f, %.1f, %.1f) dist=%.1f" % [_cx, _gy, _cz, dist])


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	t += dt_r
	if _node != null and is_instance_valid(_node) and not _model_parts.is_empty():
		var model: Node3D = _model_parts.root
		var open_k := clampf(t / 0.75, 0.0, 1.0)
		var oe := 1.0 - pow(1.0 - open_k, 3.0)
		var base_s: float = 0.55 + GHOST_SCALE * oe
		var frac := 0.0
		if t >= STRIKE_T:
			frac = clampf((t - STRIKE_T) / 0.5, 0.0, 1.0)
			base_s *= 1.0 - 0.12 * frac
		model.scale = Vector3.ONE * base_s
		model.position.y = sin(t * 1.6) * 0.32
		var lift := clampf((t - 0.62) / 0.48, 0.0, 1.0)
		lift = lift * lift * (3.0 - 2.0 * lift)
		var slam := clampf((t - (STRIKE_T - 0.3)) / 0.3, 0.0, 1.0)
		var staff_raise := lift * (1.0 - slam) + slam * 0.35
		var sp: Node3D = _model_parts.staff_pivot
		sp.rotation.x = 0.15 - staff_raise * 1.35
		var la: Node3D = _model_parts.left_arm
		la.rotation.x = 0.15 + staff_raise * 1.2
		var cape: Node3D = _model_parts.cape
		cape.rotation.x = 0.16 + 0.26 * sin(t * 2.8) + 0.2 * frac
		for ri in _rings.size():
			var rn: Node3D = _rings[ri]
			if is_instance_valid(rn):
				rn.rotate_y(dt_r * (0.7 + 0.5 * float(ri)))
				rn.scale = Vector3(1.0, 0.22, 1.0) * (0.4 + 0.6 * oe) * (1.0 - 0.35 * frac)
		if _light != null:
			_light.light_energy = 3.0 + 0.9 * sin(t * 8.0) + 2.2 * (1.0 - open_k)

	# lâmina
	var fall_k := clampf((t - 1.26) / (STRIKE_T - 1.26), 0.0, 1.0)
	if _blade_root != null and is_instance_valid(_blade_root):
		if t >= 1.12:
			_blade_root.visible = true
			_blade_root.position.y = lerpf(_gy + 58.0, _gy + 16.0, fall_k * fall_k)
			if _blade_light != null:
				_blade_light.light_energy = 12.0 + 6.0 * fall_k
			if fall_k > 0.0 and fall_k < 1.0:
				player.add_shake(dt_r * (0.8 + 2.2 * fall_k))
		if _struck and t >= STRIKE_T + 0.34:
			_blade_root.visible = false

	if t >= STRIKE_T and not _struck:
		_phase = "strike"
		_strike()

	if t >= STRIKE_T + 0.34 and _phase == "strike":
		_phase = "after"
	if t >= END_T:
		_end()


func _strike() -> void:
	_struck = true
	var center := Vector3(_cx, _gy + 2.0, _cz)
	main.add_crater(_cx, _cz, 14.2, 4.8)
	for j in 2:
		var ang := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(9.0, 12.5)
		main.add_crater(_cx + cos(ang) * rr, _cz + sin(ang) * rr, 3.0, 1.15)
	var nd: int = main.destroy_in_sphere(center, 17.2, 30.0, 0.9, Vector3.ZERO, 1.35)
	print("[avatar] lamina em %s destruiu %d" % [str(center.snappedf(0.1)), nd])
	main.blast_shards(center, 23.0, 34.0, 0.75, Vector3.ZERO)
	fx.explosion(center, 8.6, Color(0.2, 0.02, 0.03), Color(1.0, 0.34, 0.27), _gy)
	fx.fireball(Vector3(_cx, _gy + 4.5, _cz), 5.2, Color(0.42, 0.05, 0.06), Color(1.0, 0.56, 0.46), 0.45, 3.8)
	fx.shockwave(Vector3(_cx, _gy + 0.4, _cz), 34.0, Color(1.0, 0.45, 0.38), 1.0, 0.055)
	fx.shockwave(Vector3(_cx, _gy + 0.55, _cz), 20.0, Color(1.0, 0.8, 0.72), 0.6, 0.04)
	fx.dust(Vector3(_cx, _gy + 1.5, _cz), 7.5, 80, 3.0, Color(0.55, 0.42, 0.42), 2.9)
	fx.feathers(Vector3(_cx, _gy + 2.5, _cz), 8.0, 100, Color(0.04, 0.032, 0.045), 3.0, 10.0)
	fx.feathers(Vector3(_cx, _gy + 2.5, _cz), 5.5, 36, Color(0.78, 0.1, 0.14), 2.8, 9.0)
	fx.crow_burst(Vector3(_cx, _gy + 2.2, _cz), Color(0.05, 0.04, 0.055), 44, 18.0, 1.2)
	fx.burst(Vector3(_cx, _gy + 2.0, _cz), Color(1.0, 0.42, 0.34), 110, 30.0, 0.5, 1.5, 12.0)
	fx.light_flash(Vector3(_cx, _gy + 5.0, _cz), Color(1.0, 0.42, 0.36), 16.0, 70.0, 0.7)
	sfx.play("avatar", 1.0, 0.95)
	sfx.play("impact", 2.0, 0.85)
	sfx.play("explosion", 0.0, 0.84)
	sfx.play("shock", 0.0, 1.0)
	sfx.play("crow", 0.0, 0.8)
	main.post_flash(Color(1.0, 0.76, 0.7), 0.5)
	main.kick(1.4, 0.85)
	main.screen_shock(Vector3(_cx, _gy + 3.0, _cz), 1.7, 0.075, 0.9)
	main.hitstop(0.32, 0.12)
	player.add_shake(1.3)
	player.add_fov_kick(20.0)


func _end() -> void:
	active = false
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("avatar")
	if _node != null and is_instance_valid(_node):
		_node.queue_free()
	if _blade_root != null and is_instance_valid(_blade_root):
		_blade_root.queue_free()
	_node = null
	_blade_root = null
	_model_parts = {}
	_rings.clear()
	_light = null
	_blade_light = null
	_blade_mat = null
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
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("avatar")
	if _node != null and is_instance_valid(_node):
		_node.queue_free()
	if _blade_root != null and is_instance_valid(_blade_root):
		_blade_root.queue_free()
	_node = null
	_blade_root = null
	_model_parts = {}
	_rings.clear()
	main.set_slowmo(1.0)
	main.controls_locked = false
	if player.cinematic_active:
		player.end_cinematic(0.05)
	main.hud.set_letterbox(0.0)
	main.hud.set_cinematic(false)
