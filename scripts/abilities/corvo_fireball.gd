class_name CorvoFireball
extends Ability
## BOLA DE FOGO: segure para carregar, solte para lançar um projétil flamejante
## que explode em área ao atingir o alvo.

const CHARGE_TIME := 1.1

var charging := false
var charge := 0.0
var orbs: Array = []

var _orb: Node3D
var _orb_mat: ShaderMaterial
var _orb_light: OmniLight3D
var _orb_particles: CPUParticles3D
var _charge_hold_on := false


func _on_setup() -> void:
	var parts := make_energy_ball(
		1.0, Color(0.5, 0.1, 0.02), Color(1.0, 0.7, 0.25),
		Color(1.0, 0.9, 0.6), Color(1.0, 0.97, 0.85),
		Color(1.0, 0.55, 0.2), 0.0, 8.0
	)
	_orb = parts.node
	_orb_mat = parts.mat
	_orb_light = parts.light
	_orb.visible = false
	powers.add_child(_orb)
	_orb_particles = fx.converge(Color(1.0, 0.58, 0.24), 2.2, 64)
	_orb_particles.emitting = false
	_orb.add_child(_orb_particles)


func is_charging() -> bool:
	return charging


func charge_ratio() -> float:
	return charge


func is_busy() -> bool:
	return charging or not orbs.is_empty()


func debug_state() -> Dictionary:
	return {"active": is_busy(), "t": 0.0, "charging": charging, "charge": charge, "orbs": orbs.size()}


func hold_start() -> void:
	if charging or not can_use():
		return
	charging = true
	charge = 0.0
	_orb.visible = true
	_orb.scale = Vector3.ONE * 0.2
	_orb_light.light_energy = 1.0
	_orb_light.omni_range = 6.0
	_orb_particles.emitting = true
	_orb_particles.restart()
	sfx.play("charge", -3.0, 1.25)


func cancel_charge() -> void:
	if not charging:
		return
	charging = false
	charge = 0.0
	_orb.visible = false
	_orb_particles.emitting = false
	_orb_light.light_energy = 0.0
	if _charge_hold_on:
		main.post.clear_hold("charge")
		_charge_hold_on = false
	player.set_charge_fx(0.0)


func hold_end() -> void:
	if not charging:
		return
	charging = false
	_orb.visible = false
	_orb_particles.emitting = false
	_orb_light.light_energy = 0.0
	if _charge_hold_on:
		main.post.clear_hold("charge")
		_charge_hold_on = false
	var c := maxf(charge, 0.15)
	charge = 0.0
	player.set_charge_fx(0.0)
	_fire(c)


func cancel() -> void:
	cancel_charge()
	_cleanup_holds()
	for i in range(orbs.size() - 1, -1, -1):
		var node = orbs[i].get("node")
		if is_instance_valid(node):
			node.queue_free()
	orbs.clear()


func _tick(_delta: float, dt_r: float) -> void:
	if charging:
		charge = minf(charge + dt_r / CHARGE_TIME, 1.0)
		var c := charge
		var tip := player.staff_tip()
		var cam_fwd := -player.cam.global_transform.basis.z
		var pos := tip + cam_fwd * 0.7 + Vector3(0, 0.16, 0)
		_orb.global_position = pos
		var sc := 0.18 + c * 0.85 + 0.04 * sin(Time.get_ticks_msec() * 0.02) * c
		_orb.scale = Vector3.ONE * sc
		_orb_mat.set_shader_parameter("intensity", 2.0 + c * 2.4)
		_orb_mat.set_shader_parameter("spin", 2.6 + c * 4.0)
		_orb_mat.set_shader_parameter("turbulence", 2.6 + c * 1.6)
		_orb_light.light_energy = 1.0 + c * 7.5
		_orb_light.omni_range = 6.0 + c * 8.0
		player.set_charge_fx(c)
		player.add_shake(dt_r * c * 1.5)
		main.post.set_hold("charge", {
			"aberration": c * 0.42,
			"radial_blur": c * 0.36,
			"distort": c * 0.12 + c * c * 0.08,
			"vignette_add": c * 0.11,
			"tint": Color(1.05, 0.97, 0.9),
		})
		_charge_hold_on = true
	elif _charge_hold_on:
		main.post.clear_hold("charge")
		_charge_hold_on = false


func _fire(c: float) -> void:
	start_cooldown()
	var start := player.staff_tip()
	var aimp := player.aim_point(95.0)
	var dir := (aimp - start).normalized()
	var cfwd := -player.cam.global_transform.basis.z
	if dir.dot(cfwd) < 0.2:
		dir = cfwd
	start += dir * 1.1
	var speed := 32.0 + 22.0 * c
	var radius := 0.8 + 0.8 * c
	var force := 15.0 + 18.0 * c
	var blast_r := 5.5 + 3.2 * c
	var parts := make_energy_ball(
		radius, Color(0.42, 0.07, 0.02), Color(1.0, 0.6, 0.2),
		Color(1.0, 0.86, 0.55), Color(1.0, 0.96, 0.8),
		Color(1.0, 0.52, 0.2), 5.0 + 3.0 * c, 14.0 + 6.0 * c
	)
	var node: Node3D = parts.node
	node.position = start
	powers.add_child(node)
	var trail := fx.make_trail(Color(1.0, 0.52, 0.18), 1.1 + 0.4 * c, 100)
	node.add_child(trail)
	trail.emitting = true
	orbs.append({
		"node": node, "mat": parts.mat, "light": parts.light, "trail": trail,
		"vel": dir * speed, "radius": radius, "force": force, "blast_r": blast_r,
		"crater_r": 3.8 + 2.2 * c, "crater_d": 1.8 + 1.4 * c,
		"life": 3.0, "hit": {}, "charge": c,
	})
	sfx.play("fireball", 0.0, 0.95 + 0.12 * c)
	player.staff_flash()
	player.add_fov_kick(9.0 + 7.0 * c)
	player.add_shake(0.22 + 0.18 * c)
	main.post_flash(Color(1.0, 0.62, 0.3), 0.08 + 0.1 * c)
	main.kick(0.26 + 0.22 * c, 0.16 + 0.12 * c)
	if c > 0.75:
		main.hud.banner("BOLA DE FOGO", "Carga máxima", Color(1.0, 0.72, 0.35))


func _physics_tick(dt: float) -> void:
	for i in range(orbs.size() - 1, -1, -1):
		var o: Dictionary = orbs[i]
		var node: Node3D = o.node
		if not is_instance_valid(node):
			orbs.remove_at(i)
			continue
		var prev: Vector3 = node.global_position
		var vel: Vector3 = o.vel
		var next := prev + vel * dt
		node.global_position = next
		o.life = float(o.life) - dt
		var c: float = o.charge
		var radius: float = o.radius
		var force: float = o.force
		var gy := Util.height(next.x, next.z)
		var hit_ground := next.y < gy + radius * 0.4
		var dirv := vel.normalized()
		var extra := dirv * force * 0.28
		var hit_set: Dictionary = o.hit
		for d in powers.get_tree().get_nodes_in_group("destructible"):
			if not is_instance_valid(d) or not d.alive:
				continue
			var id := d.get_instance_id()
			if hit_set.has(id):
				continue
			var bp: Vector3 = d.get_blast_point()
			if seg_dist(bp, prev, next) <= radius + 2.6:
				hit_set[id] = true
				d.shatter(main, bp - dirv * 2.0, force, 0.4, extra, 1.15)
				fx.explosion(bp, 2.4 + 1.1 * c, Color(0.42, 0.08, 0.02), Color(1.0, 0.6, 0.2), gy)
				sfx.play("impact", -7.0, rng.randf_range(0.95, 1.2))
				main.shake_from(bp, 0.45 + 0.3 * c, 40.0)
				main.kick(0.35, 0.22)
		main.blast_shards(next, radius + 3.0, 12.0 + 8.0 * c, 0.3, extra)
		if hit_ground or float(o.life) <= 0.0 or Vector2(next.x, next.z).length() > 170.0 or next.y < -30.0:
			_fireball_impact(o, next)
			node.queue_free()
			orbs.remove_at(i)


func _fireball_impact(o: Dictionary, next: Vector3) -> void:
	var c: float = o.charge
	var gy := Util.height(next.x, next.z)
	var px := next.x
	var pz := next.z
	main.add_crater(px, pz, float(o.crater_r), float(o.crater_d))
	var center := Vector3(px, gy + 1.7, pz)
	var br: float = o.blast_r
	var force: float = o.force
	var dirv: Vector3 = (o.vel as Vector3).normalized()
	var np: int = main.destroy_in_sphere(center, br + 1.0, force, 0.78, dirv * force * 0.22, 1.2)
	print("[bola_fogo] impacto em %s destruiu %d" % [str(center.snappedf(0.1)), np])
	main.blast_shards(center, br + 3.5, 18.0 + 10.0 * c, 0.65, dirv * 6.0)
	fx.explosion(Vector3(px, gy + 2.0, pz), 4.2 + 1.6 * c, Color(0.42, 0.08, 0.02), Color(1.0, 0.62, 0.2), gy)
	fx.fireball(Vector3(px, gy + 2.6, pz), 2.0 + 0.8 * c, Color(0.55, 0.24, 0.07), Color(1.0, 0.86, 0.55), 0.36, 3.4, false)
	fx.shockwave(Vector3(px, gy + 0.4, pz), br * 2.2, Color(1.0, 0.68, 0.3), 0.8, 0.05)
	fx.dust(Vector3(px, gy + 1.0, pz), br * 0.42, 28, 1.9, Color(0.74, 0.66, 0.6), 1.9)
	fx.burst(Vector3(px, gy + 1.5, pz), Color(1.0, 0.62, 0.26), 46, 19.0, 0.4, 1.05, 8.0)
	sfx.play("explosion", -1.0, rng.randf_range(0.95, 1.08))
	var dist := player.cam.global_position.distance_to(Vector3(px, gy + 2.0, pz))
	var k := clampf(1.0 - dist / 75.0, 0.15, 1.0)
	player.add_shake((0.5 + 0.4 * c) * k)
	player.add_fov_kick(8.0 * k)
	main.post_flash(Color(1.0, 0.66, 0.32), 0.15 + 0.1 * c)
	main.kick(0.62 + 0.28 * c, 0.34)
	main.screen_shock(Vector3(px, gy + 2.4, pz), 0.9 + 0.32 * c, 0.07, 0.62)
