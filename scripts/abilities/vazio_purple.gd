class_name VazioPurple
extends Ability
## COLAPSO PÚRPURA: segure para carregar, solte para disparar o orbe que
## escava trincheiras e explode em área.

const CHARGE_TIME := 1.45

var charging := false
var charge := 0.0
var orbs: Array = []

var _orb: MeshInstance3D
var _orb_core: MeshInstance3D
var _orb_mat: ShaderMaterial
var _orb_light: OmniLight3D
var _orb_particles: CPUParticles3D
var _charge_hold_on := false


func _on_setup() -> void:
	_build_charge_orb()


func is_charging() -> bool:
	return charging


func charge_ratio() -> float:
	return charge


func debug_state() -> Dictionary:
	return {"active": charging, "t": 0.0, "charging": charging, "charge": charge, "orbs": orbs.size()}


func _build_charge_orb() -> void:
	_orb = MeshInstance3D.new()
	_orb.mesh = ball_mesh
	_orb_mat = ShaderMaterial.new()
	_orb_mat.shader = ENERGY_SHADER
	_orb_mat.set_shader_parameter("col_a", Color(0.16, 0.02, 0.36))
	_orb_mat.set_shader_parameter("col_b", Color(0.74, 0.3, 1.0))
	_orb_mat.set_shader_parameter("intensity", 2.0)
	_orb_mat.set_shader_parameter("spin", 2.0)
	_orb_mat.set_shader_parameter("turbulence", 2.8)
	_orb.material_override = _orb_mat
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb.visible = false
	powers.add_child(_orb)
	_orb_core = MeshInstance3D.new()
	_orb_core.mesh = ball_mesh
	var cmat := ShaderMaterial.new()
	cmat.shader = ENERGY_SHADER
	cmat.set_shader_parameter("col_a", Color(0.82, 0.66, 1.0))
	cmat.set_shader_parameter("col_b", Color(0.9, 0.62, 1.0))
	cmat.set_shader_parameter("intensity", 3.2)
	cmat.set_shader_parameter("turbulence", 3.0)
	_orb_core.material_override = cmat
	_orb_core.scale = Vector3.ONE * 0.5
	_orb.add_child(_orb_core)
	_orb_light = OmniLight3D.new()
	_orb_light.light_color = Color(0.85, 0.5, 1.0)
	_orb_light.light_energy = 0.0
	_orb_light.omni_range = 8.0
	powers.add_child(_orb_light)
	_orb_particles = fx.converge(Color(0.95, 0.55, 1.0), 2.4, 80)
	_orb_particles.emitting = false
	_orb.add_child(_orb_particles)


func _tick(_delta: float, dt_r: float) -> void:
	if charging:
		charge = minf(charge + dt_r / CHARGE_TIME, 1.0)
		var c := charge
		var tip := player.staff_tip()
		var cam_fwd := -player.cam.global_transform.basis.z
		var pos := tip + cam_fwd * 0.6 + Vector3(0, 0.12, 0)
		_orb.global_position = pos
		_orb_light.global_position = pos
		var sc := 0.15 + c * 0.8 + 0.03 * sin(dt_r * 0.0 + Time.get_ticks_msec() * 0.022) * c
		_orb.scale = Vector3.ONE * sc
		_orb_mat.set_shader_parameter("intensity", 1.7 + c * 1.9)
		_orb_mat.set_shader_parameter("spin", 1.6 + c * 3.2)
		_orb_light.light_energy = 1.0 + c * 7.0
		_orb_light.omni_range = 6.0 + c * 7.0
		player.set_charge_fx(c)
		player.add_shake(dt_r * c * 1.7)
		main.post.set_hold("charge", {
			"aberration": c * 0.55,
			"radial_blur": c * 0.5,
			"distort": c * 0.16 + c * c * 0.12,
			"vignette_add": c * 0.14,
		})
		_charge_hold_on = true
	elif _charge_hold_on:
		main.post.clear_hold("charge")
		_charge_hold_on = false


func _physics_tick(dt: float) -> void:
	_update_purple(dt)


func hold_start() -> void:
	if charging or powers.locked:
		return
	if cd_left > 0.05:
		return
	charging = true
	charge = 0.0
	_orb.visible = true
	_orb_light.light_energy = 1.0
	_orb_light.omni_range = 6.0
	_orb_light.visible = true
	_orb_particles.emitting = true
	_orb_particles.restart()
	sfx.play("charge", -2.0, 1.0)


func cancel_charge() -> void:
	if not charging:
		return
	charging = false
	_orb.visible = false
	_orb_particles.emitting = false
	_orb_light.light_energy = 0.0
	main.post.clear_hold("charge")
	_charge_hold_on = false
	charge = 0.0
	player.set_charge_fx(0.0)


func hold_end() -> void:
	if not charging:
		return
	charging = false
	_orb.visible = false
	_orb_particles.emitting = false
	_orb_light.light_energy = 0.0
	main.post.clear_hold("charge")
	_charge_hold_on = false
	var c := charge
	charge = 0.0
	player.set_charge_fx(0.0)
	_fire_purple(c)


func cancel() -> void:
	cancel_charge()
	_cleanup_holds()
	for i in range(orbs.size() - 1, -1, -1):
		var node = orbs[i].get("node")
		if is_instance_valid(node):
			node.queue_free()
	orbs.clear()


func _fire_purple(c: float) -> void:
	start_cooldown()
	var start := player.staff_tip()
	var aimp := player.aim_point(95.0)
	var dir := (aimp - start).normalized()
	var cfwd := -player.cam.global_transform.basis.z
	if dir.dot(cfwd) < 0.2:
		dir = cfwd
	start += dir * 1.1
	var speed := 34.0 + 24.0 * c
	var radius := 0.95 + 0.95 * c
	var force := 17.0 + 20.0 * c
	var blast_r := 8.5 + 4.5 * c
	var node := Node3D.new()
	node.position = start
	powers.add_child(node)
	var mi := MeshInstance3D.new()
	mi.mesh = ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = ENERGY_SHADER
	mat.set_shader_parameter("col_a", Color(0.2, 0.02, 0.38))
	mat.set_shader_parameter("col_b", Color(0.76, 0.3, 1.0))
	mat.set_shader_parameter("intensity", 2.3)
	mat.set_shader_parameter("spin", 3.2)
	mat.set_shader_parameter("turbulence", 2.8)
	mat.set_shader_parameter("alpha", 1.0)
	mi.material_override = mat
	mi.scale = Vector3.ONE * radius
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	var core := MeshInstance3D.new()
	core.mesh = ball_mesh
	var cmat := ShaderMaterial.new()
	cmat.shader = ENERGY_SHADER
	cmat.set_shader_parameter("col_a", Color(0.84, 0.68, 1.0))
	cmat.set_shader_parameter("col_b", Color(0.9, 0.64, 1.0))
	cmat.set_shader_parameter("intensity", 2.7)
	cmat.set_shader_parameter("turbulence", 3.4)
	core.material_override = cmat
	core.scale = Vector3.ONE * radius * 0.45
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(core)
	var light := OmniLight3D.new()
	light.light_color = Color(0.82, 0.46, 1.0)
	light.light_energy = 4.0 + 3.0 * c
	light.omni_range = 14.0 + 6.0 * c
	node.add_child(light)
	var trail := fx.make_trail(Color(0.72, 0.34, 1.0), 0.8 + c * 0.3, 90)
	node.add_child(trail)
	trail.emitting = true
	orbs.append({
		"node": node, "mat": mat, "core": core, "light": light, "trail": trail,
		"vel": dir * speed, "radius": radius, "force": force, "blast_r": blast_r,
		"crater_r": 5.6 + 3.2 * c, "crater_d": 2.5 + 2.2 * c,
		"life": 3.4, "dig": 0.0, "hit": {}, "charge": c,
	})
	sfx.play("blast", 0.0, 0.95 + c * 0.12)
	player.staff_flash()
	player.add_fov_kick(10.0 + 8.0 * c)
	player.add_shake(0.25 + 0.2 * c)
	main.post_flash(Color(0.86, 0.6, 1.0), 0.10 + 0.10 * c)
	main.kick(0.3 + 0.25 * c, 0.18 + 0.14 * c)
	if c > 0.6:
		main.hud.banner("COLAPSO PÚRPURA", "Carga máxima", Color(1.0, 0.64, 0.95))


func _update_purple(dt: float) -> void:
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
		var hit_ground := next.y < gy + radius * 0.35
		var dirv := vel.normalized()
		var extra := dirv * force * 0.32
		var hit_set: Dictionary = o.hit
		for d in powers.get_tree().get_nodes_in_group("destructible"):
			if not is_instance_valid(d) or not d.alive:
				continue
			var id := d.get_instance_id()
			if hit_set.has(id):
				continue
			var bp: Vector3 = d.get_blast_point()
			if seg_dist(bp, prev, next) <= radius + 2.9:
				hit_set[id] = true
				d.shatter(main, bp - dirv * 2.0, force, 0.35, extra, 1.15)
				fx.explosion(bp, 3.3 + 1.4 * c, Color(0.16, 0.03, 0.34), Color(0.9, 0.45, 1.0), gy)
				sfx.play("impact", -7.0, rng.randf_range(0.95, 1.2))
				main.shake_from(bp, 0.55 + 0.35 * c, 42.0)
				main.kick(0.4, 0.25)
		main.blast_shards(next, radius + 3.0, 14.0 + 10.0 * c, 0.3, extra)
		# trincheira cavada pela passagem
		if next.y - gy < 7.0:
			o.dig = float(o.dig) + vel.length() * dt
			if float(o.dig) >= 4.4:
				o.dig = 0.0
				main.add_crater(next.x, next.z, 2.4 + 1.4 * c, 1.0 + 0.6 * c)
				fx.dust(Vector3(next.x, gy + 0.4, next.z), 1.6, 6, 1.3, Color(0.8, 0.7, 0.8), 1.1)
		if hit_ground or float(o.life) <= 0.0 or Vector2(next.x, next.z).length() > 170.0 or next.y < -30.0:
			_purple_impact(o, next)
			node.queue_free()
			orbs.remove_at(i)


func _purple_impact(o: Dictionary, next: Vector3) -> void:
	var c: float = o.charge
	var gy := Util.height(next.x, next.z)
	var px := next.x
	var pz := next.z
	main.add_crater(px, pz, float(o.crater_r), float(o.crater_d))
	var center := Vector3(px, gy + 1.8, pz)
	var br: float = o.blast_r
	var force: float = o.force
	var dirv: Vector3 = (o.vel as Vector3).normalized()
	var np: int = main.destroy_in_sphere(center, br + 1.2, force * 0.9, 0.75, dirv * force * 0.22, 1.2)
	print("[colapso] impacto em %s destruiu %d" % [str(center.snappedf(0.1)), np])
	main.blast_shards(center, br + 4.0, 20.0 + 12.0 * c, 0.6, dirv * 6.0)
	fx.explosion(Vector3(px, gy + 2.2, pz), 5.0 + 1.8 * c, Color(0.15, 0.03, 0.36), Color(0.72, 0.32, 1.0), gy)
	fx.shockwave(Vector3(px, gy + 0.4, pz), br * 2.3, Color(0.78, 0.44, 1.0), 0.85, 0.05)
	fx.dust(Vector3(px, gy + 1.0, pz), br * 0.45, 34, 2.0, Color(0.8, 0.72, 0.78), 2.0)
	fx.burst(Vector3(px, gy + 1.5, pz), Color(0.8, 0.48, 1.0), 50, 20.0, 0.4, 1.1, 9.0)
	sfx.play("explosion", -1.0, rng.randf_range(0.92, 1.05))
	var dist := player.cam.global_position.distance_to(Vector3(px, gy + 2.0, pz))
	var k := clampf(1.0 - dist / 75.0, 0.15, 1.0)
	player.add_shake((0.55 + 0.45 * c) * k)
	player.add_fov_kick(8.0 * k)
	main.post_flash(Color(0.82, 0.56, 1.0), 0.16 + 0.10 * c)
	main.kick(0.65 + 0.3 * c, 0.36)
	main.screen_shock(Vector3(px, gy + 2.5, pz), 0.95 + 0.35 * c, 0.07, 0.65)
