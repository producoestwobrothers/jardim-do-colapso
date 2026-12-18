class_name CorvoClones
extends Ability
## CLONES DE CORVOS: tres clones espectrais avançam em leque até o alvo e
## explodem em penas e corvos, destruindo em área cada um.

const BLAST_R := 4.6

var active := false
var clones: Array = []
var _hold_on := false


func is_busy() -> bool:
	return active


func debug_state() -> Dictionary:
	var alive := 0
	var tmin := 0.0
	for c in clones:
		if not bool(c.exploded):
			alive += 1
		tmin = maxf(tmin, float(c.t))
	return {"active": active, "t": tmin, "clones": clones.size(), "vivos": alive}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 4.0, 50.0)
	var tx := pl.x + dirh.x * dist
	var tz := pl.z + dirh.z * dist
	var rfl := Vector2(tx, tz)
	if rfl.length() > 94.0:
		rfl = rfl.normalized() * 94.0
		dirh = Vector3(rfl.x - pl.x, 0.0, rfl.y - pl.z).normalized()
		tx = rfl.x
		tz = rfl.y
		dist = Vector2(tx - pl.x, tz - pl.z).length()
	var side := Vector3(-dirh.z, 0.0, dirh.x)
	var pal: Dictionary = powers.kit.palette

	clones.clear()
	for i in 3:
		var lane := float(i - 1)
		var tgt_xz := Vector3(tx, 0.0, tz) + side * lane * 5.4 - dirh * absf(lane) * 1.8
		tgt_xz.x = clampf(tgt_xz.x, -96.0, 96.0)
		tgt_xz.z = clampf(tgt_xz.z, -96.0, 96.0)
		var gy := Util.height(tgt_xz.x, tgt_xz.z)
		var target := Vector3(tgt_xz.x, gy + 1.55, tgt_xz.z)
		var start := pl + Vector3(0, 1.15, 0) + side * lane * 1.7 - dirh * (0.4 + absf(lane) * 0.4)
		start.y = Util.height(start.x, start.z) + 1.15
		var node := Node3D.new()
		node.position = start
		powers.add_child(node)
		var parts := MageModel.build(pal, 0.78)
		var model: Node3D = parts.root
		model.scale = Vector3.ONE * 1.02
		node.add_child(model)
		var ring := MeshInstance3D.new()
		ring.mesh = Util.torus(0.62, 0.74, 28, 5)
		ring.material_override = Util.make_emissive(Color(1.0, 0.4, 0.5), 2.6)
		ring.position = Vector3(0, 0.12, 0)
		ring.scale = Vector3(1.0, 0.25, 1.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(ring)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.36, 0.46)
		light.light_energy = 2.6
		light.omni_range = 8.0
		light.position = Vector3(0, 1.3, 0)
		node.add_child(light)
		var trail := fx.make_trail(Color(0.62, 0.2, 0.4), 0.9, 56)
		trail.position = Vector3(0, 1.0, 0)
		node.add_child(trail)
		trail.emitting = true
		clones.append({
			"node": node, "model": model, "parts": parts, "light": light, "trail": trail,
			"start": start, "target": target, "tx": tgt_xz.x, "ty": gy, "tz": tgt_xz.z,
			"t": 0.0, "travel": 0.58 + 0.09 * float(abs(lane)) + 0.05 * float(i),
			"exploded": false, "lane": lane,
		})

	active = true
	if not _hold_on:
		main.post.set_hold("clones", {
			"aberration": 0.34, "radial_blur": 0.12,
			"tint": Color(1.06, 0.92, 0.95), "vignette_add": 0.08,
		})
		_hold_on = true
	sfx.play("crow", 0.0, 1.05)
	sfx.play("zap", -6.0, 0.8)
	player.staff_flash()
	player.add_shake(0.22)
	main.kick(0.32, 0.22)
	main.hud.banner("CLONES DE CORVOS", "Três sombras avançam", Color(0.92, 0.46, 0.72))
	print("[clones_corvos] alvo=(%.1f, %.1f, %.1f) dist=%.1f" % [tx, Util.height(tx, tz), tz, dist])


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	var any_alive := false
	for c in clones:
		if bool(c.exploded):
			continue
		any_alive = true
		c.t = float(c.t) + dt_r
		var k := clampf(float(c.t) / float(c.travel), 0.0, 1.0)
		var ke := k * k * (3.0 - 2.0 * k)
		var start: Vector3 = c.start
		var target: Vector3 = c.target
		var pos := start.lerp(target, ke)
		pos.y += sin(k * PI) * 2.1 + 0.12 * sin(float(c.t) * 16.0)
		var node: Node3D = c.node
		if is_instance_valid(node):
			node.global_position = pos
			var dirv := target - start
			dirv.y = 0.0
			if dirv.length() > 0.1:
				node.rotation.y = atan2(-dirv.x, -dirv.z)
			var parts: Dictionary = c.parts
			var model: Node3D = parts.root
			model.rotation.x = -0.28 - 0.3 * k
			var cape: Node3D = parts.cape
			cape.rotation.x = 0.35 + 0.5 * k + 0.1 * sin(float(c.t) * 13.0)
			var sp: Node3D = parts.staff_pivot
			sp.rotation.x = 0.15 - 0.85 * k
			var lt: OmniLight3D = c.light
			lt.light_energy = 2.2 + 1.6 * k
		if k >= 1.0:
			c.exploded = true
			_clone_burst(c)
	if not any_alive and active:
		_finish()


func _clone_burst(c: Dictionary) -> void:
	var tx: float = c.tx
	var ty: float = c.ty
	var tz: float = c.tz
	var center := Vector3(tx, ty + 1.5, tz)
	var node: Node3D = c.node
	if is_instance_valid(node):
		node.queue_free()
	main.add_crater(tx, tz, 2.5, 1.15)
	var nd: int = main.destroy_in_sphere(center, BLAST_R + 0.5, 20.0, 0.7, Vector3.ZERO, 1.25)
	print("[clones_corvos] clone em (%.1f, %.1f, %.1f) destruiu %d" % [tx, ty, tz, nd])
	main.blast_shards(center, BLAST_R + 2.0, 16.0, 0.5, Vector3.ZERO)
	fx.crow_burst(center, Color(0.055, 0.042, 0.065), 18, 11.0, 0.8)
	fx.feathers(center, 3.4, 30, Color(0.05, 0.04, 0.06), 2.4, 6.5)
	fx.feathers(center, 2.6, 12, Color(0.74, 0.16, 0.28), 2.3, 6.0)
	fx.burst(center, Color(0.95, 0.34, 0.44), 28, 16.0, 0.34, 0.75, 7.5)
	fx.shockwave(Vector3(tx, ty + 0.35, tz), BLAST_R * 2.2, Color(0.92, 0.34, 0.46), 0.5, 0.05)
	fx.dust(Vector3(tx, ty + 0.8, tz), 2.2, 12, 1.4, Color(0.48, 0.38, 0.44), 1.4)
	sfx.play("crow", -2.0, rng.randf_range(0.9, 1.12))
	sfx.play("impact", -5.0, rng.randf_range(1.05, 1.25))
	var dist := player.cam.global_position.distance_to(center)
	var k := clampf(1.0 - dist / 70.0, 0.15, 1.0)
	player.add_shake(0.42 * k)
	player.add_fov_kick(5.0 * k)
	main.post_flash(Color(0.9, 0.42, 0.52), 0.13)
	main.kick(0.5, 0.3)
	main.screen_shock(center, 0.55, 0.06, 0.45)


func _finish() -> void:
	active = false
	_cleanup_holds()
	if _hold_on:
		main.post.clear_hold("clones")
		_hold_on = false
	clones.clear()


func cancel() -> void:
	active = false
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("clones")
	_hold_on = false
	for c in clones:
		var node: Node3D = c.node
		if is_instance_valid(node):
			node.queue_free()
	clones.clear()
