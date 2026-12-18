class_name VazioAttract
extends Ability
## ATRAÇÃO: orbe viaja até o alvo, cria um campo que puxa estruturas e estilhaços
## e implode em área.

var orbs: Array = []
var _attract_hold_on := false


func is_busy() -> bool:
	return not orbs.is_empty()


func debug_state() -> Dictionary:
	if orbs.is_empty():
		return {"active": false, "t": 0.0}
	return {"active": true, "t": float(orbs[0].t), "phase": String(orbs[0].phase)}


func _tick(_delta: float, _dt_r: float) -> void:
	var pulling := false
	for a in orbs:
		if String(a.phase) == "pull":
			pulling = true
	if pulling:
		if not _attract_hold_on:
			main.post.set_hold("attract", {
				"aberration": 0.55, "radial_blur": 0.4, "distort": 0.6,
				"desat": 0.14, "tint": Color(0.86, 0.93, 1.08), "vignette_add": 0.12,
			})
			_attract_hold_on = true
	elif _attract_hold_on:
		main.post.clear_hold("attract")
		_attract_hold_on = false


func _physics_tick(dt: float) -> void:
	_update_attract(dt)


func cancel() -> void:
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("attract")
	_attract_hold_on = false
	for i in range(orbs.size() - 1, -1, -1):
		var node = orbs[i].get("node")
		if is_instance_valid(node):
			node.queue_free()
	orbs.clear()


func press() -> void:
	if not can_use():
		return
	start_cooldown()
	var start := player.staff_tip()
	var aimp := player.aim_point(150.0)
	var pl := player.global_position
	var flat := Vector2(aimp.x - pl.x, aimp.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 7.0, 50.0)
	var tx := pl.x + dirh.x * dist
	var tz := pl.z + dirh.z * dist
	var rfl := Vector2(tx, tz)
	if rfl.length() > 96.0:
		rfl = rfl.normalized() * 96.0
		tx = rfl.x
		tz = rfl.y
		dist = Vector2(tx - pl.x, tz - pl.z).length()
	var gy := Util.height(tx, tz)
	var target := Vector3(tx, gy + 2.3, tz)
	var to_target := target - start
	var dist3 := maxf(to_target.length(), 0.1)
	var d0 := to_target / dist3
	var travel := 0.62
	start += d0 * 0.6
	var node := Node3D.new()
	node.position = start
	powers.add_child(node)
	var mi := MeshInstance3D.new()
	mi.mesh = ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = ENERGY_SHADER
	mat.set_shader_parameter("col_a", Color(0.02, 0.05, 0.22))
	mat.set_shader_parameter("col_b", Color(0.25, 0.68, 1.0))
	mat.set_shader_parameter("intensity", 3.4)
	mat.set_shader_parameter("spin", 3.2)
	mat.set_shader_parameter("turbulence", 3.0)
	mat.set_shader_parameter("alpha", 1.0)
	mi.material_override = mat
	mi.scale = Vector3.ONE * 1.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	# núcleo escuro
	var core := MeshInstance3D.new()
	core.mesh = ball_mesh
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(0.01, 0.015, 0.05)
	core.material_override = cmat
	core.scale = Vector3.ONE * 0.45
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(core)
	# anéis
	var rings: Array = []
	var r1 := MeshInstance3D.new()
	var tm1 := TorusMesh.new()
	tm1.inner_radius = 1.25
	tm1.outer_radius = 1.44
	tm1.rings = 36
	tm1.ring_segments = 8
	r1.mesh = tm1
	var rmat1 := ShaderMaterial.new()
	rmat1.shader = ENERGY_SHADER
	rmat1.set_shader_parameter("col_a", Color(0.06, 0.22, 0.55))
	rmat1.set_shader_parameter("col_b", Color(0.55, 0.88, 1.0))
	rmat1.set_shader_parameter("intensity", 3.2)
	rmat1.set_shader_parameter("turbulence", 1.6)
	rmat1.set_shader_parameter("spin", 2.4)
	r1.material_override = rmat1
	r1.rotation = Vector3(1.15, 0.0, 0.35)
	r1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(r1)
	rings.append(r1)
	var r2 := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 1.7
	tm2.outer_radius = 1.8
	tm2.rings = 44
	tm2.ring_segments = 6
	r2.mesh = tm2
	var rmat2 := ShaderMaterial.new()
	rmat2.shader = ENERGY_SHADER
	rmat2.set_shader_parameter("col_a", Color(0.1, 0.3, 0.7))
	rmat2.set_shader_parameter("col_b", Color(0.85, 0.95, 1.0))
	rmat2.set_shader_parameter("intensity", 3.6)
	rmat2.set_shader_parameter("turbulence", 1.2)
	rmat2.set_shader_parameter("spin", 3.0)
	r2.material_override = rmat2
	r2.rotation = Vector3(-0.6, 0.0, 0.9)
	r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(r2)
	rings.append(r2)
	var light := OmniLight3D.new()
	light.light_color = Color(0.36, 0.7, 1.0)
	light.light_energy = 5.0
	light.omni_range = 16.0
	node.add_child(light)
	var trail := fx.make_trail(Color(0.36, 0.72, 1.0), 0.8, 80)
	node.add_child(trail)
	trail.emitting = true
	var swirl := fx.swirl(Color(0.45, 0.78, 1.0), 8.5, 230, 12.0, -10.0, 1.6)
	swirl.emitting = false
	node.add_child(swirl)
	orbs.append({
		"node": node, "mat": mat, "rings": rings, "light": light, "trail": trail,
		"swirl": swirl, "core": core, "vel": d0 * (maxf(dist3 - 0.6, 0.1) / travel), "t": 0.0,
		"travel": travel, "phase": "travel",
	})
	sfx.play("shock", -5.0, 0.65)
	player.staff_flash()
	player.add_fov_kick(8.0)
	main.kick(0.4, 0.25)
	main.hud.banner("ATRAÇÃO", "O vazio puxa tudo para si", Color(0.5, 0.82, 1.0))
	print("[atracao] alvo=%s dist=%.1f" % [str(target), dist])


func _update_attract(dt: float) -> void:
	for i in range(orbs.size() - 1, -1, -1):
		var a: Dictionary = orbs[i]
		var node: Node3D = a.node
		if not is_instance_valid(node):
			orbs.remove_at(i)
			continue
		a.t = float(a.t) + dt
		var rings: Array = a.rings
		for j in rings.size():
			var r: Node3D = rings[j]
			r.rotate_y(dt * (2.2 + 1.4 * float(j)))
		if String(a.phase) == "travel":
			node.global_position += (a.vel as Vector3) * dt
			var gy := Util.height(node.global_position.x, node.global_position.z)
			if float(a.t) >= float(a.travel) or node.global_position.y < gy + 1.4:
				node.global_position.y = maxf(node.global_position.y, gy + 2.3)
				a.phase = "pull"
				a.t = 0.0
				var tr: GPUParticles3D = a.trail
				tr.emitting = false
				var sw: CPUParticles3D = a.swirl
				sw.emitting = true
				sw.restart()
				sfx.play("implode", 0.0, 0.8)
				fx.shockwave(Vector3(node.global_position.x, gy + 0.3, node.global_position.z), 14.0, Color(0.4, 0.75, 1.0), 0.6, 0.05)
		elif String(a.phase) == "pull":
			var t := float(a.t)
			var grow := 0.85 + 0.3 * clampf(t / 0.4, 0.0, 1.0) + 0.07 * sin(t * 9.0)
			node.scale = Vector3.ONE * grow
			(a.mat as ShaderMaterial).set_shader_parameter("intensity", 3.4 + 1.2 * sin(t * 8.0))
			var center: Vector3 = node.global_position
			var R := 17.0
			# arranca estruturas (acumulador por objeto)
			for d in powers.get_tree().get_nodes_in_group("destructible"):
				if not is_instance_valid(d) or not d.alive:
					continue
				var bp: Vector3 = d.get_blast_point()
				var dist := bp.distance_to(center)
				if dist > R + 1.5:
					continue
				var acc := float(d.get_meta("pull_acc", 0.0)) + dt * (0.7 + 1.25 * (1.0 - clampf(dist / (R + 1.5), 0.0, 1.0)))
				d.set_meta("pull_acc", acc)
				if acc > 0.22 and Engine.get_physics_frames() % 5 == 0:
					fx.burst(bp + Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)), Color(0.5, 0.8, 1.0), 2, 4.0, 0.2, 0.4, 0.0)
				if acc >= 1.0:
					var to_c := center - bp
					var dirn := to_c.normalized()
					d.shatter(main, bp - dirn * 3.2, 12.0, 0.18, dirn * 12.0 + Vector3.UP * 3.0, 1.3)
					sfx.play("shatter", -9.0, rng.randf_range(0.9, 1.15))
			player.add_shake(dt * 0.55)
			if t >= 1.65:
				_attract_collapse(a)
				orbs.remove_at(i)


func _attract_collapse(a: Dictionary) -> void:
	var node: Node3D = a.node
	if not is_instance_valid(node):
		return
	var center: Vector3 = node.global_position
	var gx := center.x
	var gz := center.z
	var gy := Util.height(gx, gz)
	main.add_crater(gx, gz, 6.8, 3.2)
	var gcenter := Vector3(gx, gy + 1.6, gz)
	for d in powers.get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(d) or not d.alive:
			continue
		var bp: Vector3 = d.get_blast_point()
		if bp.distance_to(gcenter) <= 11.5:
			var dirn := (gcenter - bp).normalized()
			d.shatter(main, bp - dirn * 3.0, 14.0, 0.3, dirn * 9.0, 1.2)
	main.absorb_shards(center, 5.0, Color(0.6, 0.85, 1.0))
	fx.explosion(Vector3(gx, gy + 2.0, gz), 6.2, Color(0.02, 0.07, 0.26), Color(0.32, 0.7, 1.0), gy)
	fx.shockwave(Vector3(gx, gy + 0.4, gz), 26.0, Color(0.5, 0.82, 1.0), 0.75, 0.05)
	fx.burst(center, Color(0.6, 0.86, 1.0), 70, 22.0, 0.4, 1.1, 6.0)
	fx.dust(Vector3(gx, gy + 1.0, gz), 5.0, 40, 2.2, Color(0.75, 0.8, 0.88), 2.1)
	sfx.play("explosion", -2.0, 0.85)
	sfx.play("shock", -3.0, 1.1)
	var dist := player.cam.global_position.distance_to(center)
	var k := clampf(1.0 - dist / 75.0, 0.15, 1.0)
	player.add_shake(0.8 * k)
	player.add_fov_kick(12.0 * k)
	main.post_flash(Color(0.55, 0.82, 1.0), 0.26)
	main.kick(0.9, 0.6)
	main.screen_shock(Vector3(gx, gy + 2.2, gz), 1.1, 0.07, 0.65)
	node.queue_free()
