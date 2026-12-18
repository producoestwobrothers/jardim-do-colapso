class_name RelampagoClones
extends Ability
## CLONES RELÂMPAGO: três clones espectrais atravessam o alvo em direções
## diferentes, um corte após o outro, cada um rasgando e explodindo em área.

const CUT_TRAVEL := 0.3
const CUT_STAGGER := 0.36
const CUT_FIRST_DELAY := 0.1
const RADIUS := 10.5
const HALF_W := 3.2
const BLAST_R := 4.6

var active := false
var t := 0.0
var clones: Array = []

var _hold_on := false


func is_busy() -> bool:
	return active


func debug_state() -> Dictionary:
	var alive := 0
	for c in clones:
		if not bool(c.done):
			alive += 1
	return {"active": active, "t": t, "clones": clones.size(), "vivos": alive}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var to := clampf(flat.length(), 9.0, 55.0)
	var tx := pl.x + dirh.x * to
	var tz := pl.z + dirh.z * to
	var rf := Vector2(tx, tz)
	if rf.length() > 92.0:
		rf = rf.normalized() * 92.0
		tx = rf.x
		tz = rf.y
	var gy := Util.height(tx, tz)
	var pal: Dictionary = powers.kit.palette
	var base_ang := atan2(dirh.z, dirh.x)

	clones.clear()
	for i in 3:
		var ang := base_ang + float(i) * TAU / 3.0
		var dv := Vector3(cos(ang), 0.0, sin(ang))
		var sx := clampf(tx + dv.x * RADIUS, -96.0, 96.0)
		var sz := clampf(tz + dv.z * RADIUS, -96.0, 96.0)
		var ex := clampf(tx - dv.x * RADIUS, -96.0, 96.0)
		var ez := clampf(tz - dv.z * RADIUS, -96.0, 96.0)
		var start := Vector3(sx, Util.height(sx, sz) + 1.35, sz)
		var end := Vector3(ex, Util.height(ex, ez) + 1.35, ez)
		var node := Node3D.new()
		node.position = start
		powers.add_child(node)
		var parts := MageModel.build(pal, 0.78)
		var model: Node3D = parts.root
		model.scale = Vector3.ONE * 1.06
		node.add_child(model)
		node.rotation.y = atan2(-dv.x, -dv.z)
		var ring := MeshInstance3D.new()
		ring.mesh = Util.torus(0.62, 0.76, 28, 5)
		ring.material_override = Util.make_emissive(Color(1.0, 0.88, 0.4), 2.8)
		ring.position = Vector3(0, -1.15, 0)
		ring.scale = Vector3(1.0, 0.25, 1.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(ring)
		var trail := fx.make_trail(Color(1.0, 0.9, 0.45), 1.1, 64)
		trail.position = Vector3(0, 0.9, 0)
		node.add_child(trail)
		trail.emitting = true
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.9, 0.48)
		light.light_energy = 3.0
		light.omni_range = 10.0
		light.position = Vector3(0, 1.0, 0)
		node.add_child(light)
		clones.append({
			"node": node, "model": model, "trail": trail, "light": light,
			"start": start, "end": end, "dir": dv,
			"t": 0.0, "delay": CUT_FIRST_DELAY + float(i) * CUT_STAGGER,
			"travel": CUT_TRAVEL, "done": false,
			"tx": tx, "ty": gy, "tz": tz, "ex": ex, "ez": ez,
		})

	active = true
	t = 0.0
	if not _hold_on:
		main.post.set_hold("clones_l", {
			"aberration": 0.3, "radial_blur": 0.1,
			"tint": Color(1.05, 1.0, 0.9), "vignette_add": 0.08,
		})
		_hold_on = true
	sfx.play("zap", -2.0, 1.12)
	sfx.play("charge", -6.0, 1.4)
	player.staff_flash()
	main.kick(0.3, 0.2)
	main.hud.banner("CLONES RELÂMPAGO", "Três cortes em sequência", Color(1.0, 0.88, 0.42))
	print("[clones_relampago] alvo=(%.1f, %.1f, %.1f) dist=%.1f" % [tx, gy, tz, to])


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	t += dt_r
	var alive := 0
	for c in clones:
		if bool(c.done):
			continue
		alive += 1
		c.t = float(c.t) + dt_r
		var tt: float = float(c.t) - float(c.delay)
		var node: Node3D = c.node
		if tt < 0.0:
			if is_instance_valid(node):
				var s: Vector3 = c.start
				node.position = Vector3(s.x, s.y + 0.12 * sin(t * 9.0 + float(c.delay) * 10.0), s.z)
			continue
		var k := clampf(tt / float(c.travel), 0.0, 1.0)
		var s2: Vector3 = c.start
		var e2: Vector3 = c.end
		var pos := s2.lerp(e2, k)
		pos.y += sin(k * PI) * 0.35
		if is_instance_valid(node):
			node.global_position = pos
			var model: Node3D = c.model
			model.rotation.x = -0.42
			var light: OmniLight3D = c.light
			light.light_energy = 3.0 + 2.2 * k
		if k >= 1.0:
			c.done = true
			_cut(c)
	if alive == 0:
		_finish()


func _cut(c: Dictionary) -> void:
	var start: Vector3 = c.start
	var end: Vector3 = c.end
	var dirv: Vector3 = c.dir
	var tx: float = c.tx
	var tz: float = c.tz
	var gy: float = c.ty
	var ex: float = c.ex
	var ez: float = c.ez
	var node: Node3D = c.node
	if is_instance_valid(node):
		node.queue_free()

	# raio ao longo do corte
	fx.lightning(start + Vector3(0, 0.4, 0), end + Vector3(0, 0.4, 0), Color(1.0, 0.88, 0.4), 0.3, 0.34, 0.55)
	fx.lightning(start, end, Color(1.0, 0.98, 0.85), 0.14, 0.3, 0.85)
	fx.lightning(Vector3(ex, gy + 7.0, ez), end, Color(0.9, 0.95, 1.0), 0.16, 0.24, 0.7)

	# chão rasgado e destruição no corredor do corte
	main.add_crater(tx, tz, 3.0, 1.3)
	main.add_crater(ex, ez, 2.0, 0.9)
	var hits := 0
	var a := start
	var b := end
	for d in powers.get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(d) or not d.alive:
			continue
		var bp: Vector3 = d.get_blast_point()
		if seg_dist(bp, a, b) <= HALF_W:
			d.shatter(main, bp - dirv * 2.0, 19.0, 0.6, dirv * 9.0 + Vector3.UP * 3.0, 1.2)
			hits += 1
	var center := Vector3(tx, gy + 1.5, tz)
	main.blast_shards(center, BLAST_R + 2.5, 16.0, 0.55, dirv * 4.0)
	fx.shockwave(Vector3(tx, gy + 0.32, tz), BLAST_R * 2.1, Color(1.0, 0.9, 0.45), 0.45, 0.05)
	fx.dust(Vector3(tx, gy + 0.7, tz), 2.6, 22, 1.6, Color(0.72, 0.68, 0.58), 1.4)
	fx.burst(center, Color(1.0, 0.9, 0.45), 30, 16.0, 0.26, 0.6, 6.0)
	fx.fireball(center, 1.9, Color(0.42, 0.3, 0.06), Color(1.0, 0.9, 0.5), 0.3, 3.2, false)
	fx.light_flash(center, Color(1.0, 0.9, 0.48), 8.0, 22.0, 0.3)
	sfx.play("zap", 0.0, rng.randf_range(0.95, 1.12))
	sfx.play("impact", -4.0, rng.randf_range(1.08, 1.25))
	var dist := player.cam.global_position.distance_to(center)
	var fx_k := clampf(1.0 - dist / 70.0, 0.15, 1.0)
	player.add_shake(0.34 * fx_k)
	player.add_fov_kick(5.0 * fx_k)
	main.post_flash(Color(1.0, 0.93, 0.58), 0.14)
	main.kick(0.46, 0.28)
	main.screen_shock(center, 0.6, 0.06, 0.42)
	print("[clones_relampago] corte em (%.1f, %.1f, %.1f) destruiu %d" % [tx, gy, tz, hits])


func _finish() -> void:
	active = false
	if _hold_on:
		main.post.clear_hold("clones_l")
		_hold_on = false
	_cleanup_holds()
	clones.clear()


func cancel() -> void:
	active = false
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("clones_l")
	_hold_on = false
	for c in clones:
		var node: Node3D = c.node
		if is_instance_valid(node):
			node.queue_free()
	clones.clear()
