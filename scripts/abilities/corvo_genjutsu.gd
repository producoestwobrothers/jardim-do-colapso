class_name CorvoGenjutsu
extends Ability
## GENJUTSU DOS CORVOS: marca o ponto mirado, prende a visão em um hold de tela
## e solta uma revoada que rasga a área marcada.

const HOLD_TIME := 1.15
const TOTAL_TIME := 1.95

var active := false
var t := 0.0
var _burst_done := false
var _cx := 0.0
var _cz := 0.0
var _gy := 0.0
var _marker: Node3D
var _marker_mat: ShaderMaterial
var _flock: CPUParticles3D
var _swirl: CPUParticles3D
var _mark_ring: MeshInstance3D


func is_busy() -> bool:
	return active


func debug_state() -> Dictionary:
	return {"active": active, "t": t, "burst": _burst_done}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 5.0, 55.0)
	_cx = pl.x + dirh.x * dist
	_cz = pl.z + dirh.z * dist
	var rfl := Vector2(_cx, _cz)
	if rfl.length() > 96.0:
		rfl = rfl.normalized() * 96.0
		_cx = rfl.x
		_cz = rfl.y
	_gy = Util.height(_cx, _cz)
	var center := Vector3(_cx, _gy, _cz)

	# marcador no alvo
	_marker = Node3D.new()
	_marker.position = center + Vector3(0, 0.05, 0)
	powers.add_child(_marker)
	_mark_ring = MeshInstance3D.new()
	_mark_ring.mesh = Util.quad(Vector2(19.0, 19.0))
	_marker_mat = ShaderMaterial.new()
	_marker_mat.shader = preload("res://shaders/ring.gdshader")
	_marker_mat.set_shader_parameter("col", Color(0.95, 0.22, 0.32))
	_marker_mat.set_shader_parameter("progress", 0.35)
	_marker_mat.set_shader_parameter("thickness", 0.035)
	_marker_mat.set_shader_parameter("alpha", 0.9)
	_mark_ring.material_override = _marker_mat
	_mark_ring.rotation.x = deg_to_rad(-90.0)
	_mark_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(_mark_ring)
	var ring := MeshInstance3D.new()
	ring.mesh = Util.torus(1.05, 1.3, 32, 6)
	ring.material_override = Util.make_emissive(Color(0.95, 0.18, 0.26), 3.4)
	ring.position = Vector3(0, 0.12, 0)
	ring.scale = Vector3(1.0, 0.28, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 0.25, 0.3)
	light.light_energy = 4.0
	light.omni_range = 15.0
	light.position = Vector3(0, 1.2, 0)
	_marker.add_child(light)

	# revoada em espiral
	_flock = fx.crow_flock(Color(0.07, 0.055, 0.085), 5.2, 84, 18.0, -1.4, 1.7)
	_flock.position = center + Vector3(0, 2.4, 0)
	powers.add_child(_flock)
	_flock.emitting = true
	_swirl = fx.swirl(Color(0.78, 0.12, 0.22), 4.6, 110, 14.0, -1.6, 1.4)
	_swirl.position = center + Vector3(0, 1.6, 0)
	powers.add_child(_swirl)
	_swirl.emitting = true

	active = true
	t = 0.0
	_burst_done = false
	hold_fx("genjutsu", {
		"aberration": 0.75, "radial_blur": 0.34, "distort": 0.5,
		"desat": 0.42, "tint": Color(1.12, 0.87, 0.9), "vignette_add": 0.3,
	})
	sfx.play("crow", 0.0, 0.9)
	sfx.play("implode", -6.0, 0.7)
	player.staff_flash()
	player.add_shake(0.15)
	main.kick(0.5, 0.3)
	main.hud.banner("GENJUTSU DOS CORVOS", "A revoada marca a presa", Color(0.95, 0.36, 0.42))
	print("[genjutsu] alvo=(%.1f, %.1f, %.1f)" % [_cx, _gy, _cz])


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	t += dt_r
	if _marker != null and is_instance_valid(_marker):
		_marker.rotation.y += dt_r * 1.6
		if _marker_mat != null:
			_marker_mat.set_shader_parameter("progress", clampf(0.3 + t * 0.55, 0.0, 0.95))
	if not _burst_done and t >= HOLD_TIME:
		_burst()
	if t >= TOTAL_TIME:
		_end()


func _burst() -> void:
	_burst_done = true
	var center := Vector3(_cx, _gy + 1.7, _cz)
	if _flock != null and is_instance_valid(_flock):
		_flock.emitting = false
	if _swirl != null and is_instance_valid(_swirl):
		_swirl.emitting = false
	if _mark_ring != null and is_instance_valid(_mark_ring):
		_mark_ring.visible = false
	if _marker != null and is_instance_valid(_marker):
		_marker.scale = Vector3.ONE * 0.001
	main.add_crater(_cx, _cz, 3.0, 1.3)
	var nd: int = main.destroy_in_sphere(center, 9.0, 22.0, 0.85, Vector3.ZERO, 1.4)
	print("[genjutsu] rasgo em %s destruiu %d" % [str(center.snappedf(0.1)), nd])
	main.blast_shards(center, 11.0, 20.0, 0.6, Vector3.ZERO)
	fx.crow_burst(center, Color(0.06, 0.05, 0.075), 26, 14.0, 0.85)
	fx.feathers(center, 5.0, 64, Color(0.05, 0.04, 0.06), 2.8, 7.0)
	fx.feathers(center, 4.0, 28, Color(0.78, 0.12, 0.2), 2.6, 7.0)
	fx.burst(center, Color(0.9, 0.2, 0.28), 56, 22.0, 0.4, 0.9, 8.0)
	fx.shockwave(Vector3(_cx, _gy + 0.4, _cz), 18.0, Color(0.86, 0.24, 0.32), 0.6, 0.05)
	fx.dust(Vector3(_cx, _gy + 0.8, _cz), 3.2, 22, 1.8, Color(0.5, 0.42, 0.48), 1.8)
	sfx.play("crow", 1.5, 1.15)
	sfx.play("explosion", -3.0, 1.2)
	player.add_shake(0.55)
	player.add_fov_kick(10.0)
	main.post_flash(Color(0.9, 0.3, 0.36), 0.28)
	main.kick(0.8, 0.45)
	main.screen_shock(center, 0.95, 0.07, 0.6)
	if main.post != null:
		main.post.set_hold("genjutsu", {
			"aberration": 0.95, "radial_blur": 0.28, "distort": 0.62,
			"desat": 0.3, "tint": Color(1.16, 0.82, 0.86), "vignette_add": 0.34,
		})


func _end() -> void:
	active = false
	_cleanup_holds()
	for n in [_marker, _flock, _swirl]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_marker = null
	_flock = null
	_swirl = null
	_marker_mat = null
	_mark_ring = null


func cancel() -> void:
	if not active:
		return
	_end()
