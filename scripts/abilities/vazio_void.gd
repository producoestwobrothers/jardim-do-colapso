class_name VazioVoid
extends Ability
## VAZIO (ultimate do Mago do Vazio): domínio que suga e despedaça tudo em volta.

var domain = null
var _dome_mesh: SphereMesh


func _on_setup() -> void:
	_dome_mesh = Util.sphere(1.0, 48, 24)


func is_busy() -> bool:
	return domain != null


func locks_controls() -> bool:
	return domain != null


func debug_state() -> Dictionary:
	if domain == null:
		return {"active": false, "t": 0.0}
	return {"active": true, "t": float(domain.t), "collapse": float(domain.collapse)}


func press() -> void:
	if not can_use():
		return
	var p2 = powers.ability(1)
	if p2 != null and p2.has_method("cancel_charge"):
		p2.cancel_charge()
	start_cooldown()
	main.hud.set_letterbox(0.085)
	main.hud.set_cinematic(true)
	main.hud.banner("VAZIO", "Domínio do colapso — tudo se curva ao centro", Color(0.84, 0.8, 1.0))
	var aim := player.aim_point(150.0)
	var pf := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var to := Vector3(aim.x, 0.0, aim.z) - pf
	var dirh := to.normalized() if to.length() > 0.5 else player.forward()
	var dist := clampf(to.length(), 15.0, 55.0)
	var cx := pf.x + dirh.x * dist
	var cz := pf.z + dirh.z * dist
	var rflat := Vector2(cx, cz)
	if rflat.length() > 86.0:
		rflat = rflat.normalized() * 86.0
		cx = rflat.x
		cz = rflat.y
	var gy := Util.height(cx, cz)
	var center := Vector3(cx, gy + 10.0, cz)

	var node := Node3D.new()
	node.position = center
	powers.add_child(node)

	# domo de grade hexagonal
	var dome := MeshInstance3D.new()
	dome.mesh = _dome_mesh
	var dome_mat := ShaderMaterial.new()
	dome_mat.shader = preload("res://shaders/void_dome.gdshader")
	dome_mat.set_shader_parameter("line_color", Color(0.8, 0.89, 1.0))
	dome_mat.set_shader_parameter("hex_scale", 4.2)
	dome_mat.set_shader_parameter("line_width", 0.048)
	dome_mat.set_shader_parameter("alpha", 1.0)
	dome_mat.set_shader_parameter("spin", 0.3)
	dome_mat.set_shader_parameter("appear", 0.0)
	dome.material_override = dome_mat
	dome.scale = Vector3.ONE * 0.6
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(dome)

	# núcleo negro
	var core := MeshInstance3D.new()
	core.mesh = ball_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.008, 0.004, 0.025)
	core.material_override = core_mat
	core.scale = Vector3.ONE * 3.2
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(core)
	# halo
	var halo := MeshInstance3D.new()
	halo.mesh = ball_mesh
	var hmat := ShaderMaterial.new()
	hmat.shader = ENERGY_SHADER
	hmat.set_shader_parameter("col_a", Color(0.05, 0.03, 0.22))
	hmat.set_shader_parameter("col_b", Color(0.62, 0.58, 1.0))
	hmat.set_shader_parameter("intensity", 2.4)
	hmat.set_shader_parameter("spin", 2.6)
	hmat.set_shader_parameter("turbulence", 3.0)
	hmat.set_shader_parameter("alpha", 0.8)
	halo.material_override = hmat
	halo.scale = Vector3.ONE * 3.65
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(halo)

	# anéis de acreção
	var rings: Array = []
	var r1 := MeshInstance3D.new()
	var tm1 := TorusMesh.new()
	tm1.inner_radius = 5.0
	tm1.outer_radius = 6.8
	tm1.rings = 56
	tm1.ring_segments = 10
	r1.mesh = tm1
	var rm1 := ShaderMaterial.new()
	rm1.shader = ENERGY_SHADER
	rm1.set_shader_parameter("col_a", Color(0.08, 0.05, 0.3))
	rm1.set_shader_parameter("col_b", Color(0.62, 0.78, 1.0))
	rm1.set_shader_parameter("intensity", 3.4)
	rm1.set_shader_parameter("turbulence", 1.3)
	rm1.set_shader_parameter("spin", 2.0)
	rm1.set_shader_parameter("rim_power", 1.4)
	r1.material_override = rm1
	r1.rotation = Vector3(1.02, 0.0, 0.25)
	r1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(r1)
	rings.append(r1)
	var r2 := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 7.9
	tm2.outer_radius = 8.25
	tm2.rings = 64
	tm2.ring_segments = 8
	r2.mesh = tm2
	var rm2 := ShaderMaterial.new()
	rm2.shader = ENERGY_SHADER
	rm2.set_shader_parameter("col_a", Color(0.12, 0.1, 0.45))
	rm2.set_shader_parameter("col_b", Color(0.88, 0.88, 1.0))
	rm2.set_shader_parameter("intensity", 3.8)
	rm2.set_shader_parameter("turbulence", 1.0)
	rm2.set_shader_parameter("spin", 2.6)
	rm2.set_shader_parameter("rim_power", 1.4)
	r2.material_override = rm2
	r2.rotation = Vector3(-0.5, 0.2, 0.55)
	r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(r2)
	rings.append(r2)

	var light := OmniLight3D.new()
	light.light_color = Color(0.56, 0.56, 1.0)
	light.light_energy = 9.0
	light.omni_range = 54.0
	node.add_child(light)

	var sw1 := fx.swirl(Color(0.6, 0.8, 1.0), 13.0, 280, 16.0, -3.2, 3.0)
	sw1.gravity = Vector3.ZERO
	node.add_child(sw1)
	var sw2 := fx.swirl(Color(0.82, 0.55, 1.0), 6.5, 200, 22.0, -5.0, 2.0)
	sw2.gravity = Vector3.ZERO
	node.add_child(sw2)

	domain = {
		"t": 0.0, "center": center, "cx": cx, "cz": cz, "ground_y": gy,
		"node": node, "dome": dome, "dome_mat": dome_mat, "core": core, "halo": halo,
		"rings": rings, "light": light, "next_rip": 0.45, "collapse": -1.0,
		"ring_speed": 1.0, "craters_done": 0,
	}

	main.controls_locked = true
	sfx.play("domain", 2.0, 1.0)
	main.set_slowmo(0.22)
	main.post.set_hold("domain", {
		"aberration": 1.0, "radial_blur": 0.22, "distort": 0.75, "desat": 0.12,
		"tint": Color(0.9, 0.89, 1.06), "vignette_add": 0.2,
	})
	main.post_flash(Color(0.72, 0.68, 1.0), 0.42)
	main.kick(1.0, 0.6)
	fx.light_flash(center, Color(0.7, 0.65, 1.0), 18.0, 60.0, 1.0)
	player.start_cinematic(center, 28.0, 8.5, -0.44, Vector3(0, 0.5, 0))
	print("[vazio] aim=%s dist=%.1f centro=%s gy=%.2f" % [str(aim), dist, str(center), gy])


func _physics_tick(delta: float) -> void:
	if domain != null:
		main.pull_shards(domain.center, 21.0, 15.0, 7.5, 2.7, delta, Color(0.66, 0.82, 1.0))


func _tick(_delta: float, dt_r: float) -> void:
	if domain != null:
		_process_domain(dt_r)


func _process_domain(dt_r: float) -> void:
	var d: Dictionary = domain
	d.t = float(d.t) + dt_r
	var t: float = d.t
	var collapsing := float(d.collapse) >= 0.0
	var ck := 0.0
	if collapsing:
		ck = clampf((t - float(d.collapse)) / 0.55, 0.0, 1.0)

	# abertura / colapso do domo
	var open_k := clampf(t / 0.6, 0.0, 1.0)
	var oe := 1.0 - pow(1.0 - open_k, 3.0)
	var dome: MeshInstance3D = d.dome
	var dome_mat: ShaderMaterial = d.dome_mat
	var target_scale := 16.0 * oe
	var appear := 0.25 + 0.75 * oe
	if collapsing:
		target_scale = 16.0 * (1.0 - ck * ck)
		appear = 1.0 - ck
		d.ring_speed = 1.0 + ck * 9.0
		player.add_shake(dt_r * (0.9 + ck * 2.4))
	dome.scale = Vector3.ONE * maxf(target_scale, 0.05)
	dome_mat.set_shader_parameter("appear", clampf(appear, 0.0, 1.0))

	# núcleo, halo e anéis
	var core: MeshInstance3D = d.core
	var halo: MeshInstance3D = d.halo
	var core_scale := 3.2 * (0.45 + 0.55 * oe) * (1.0 + 0.06 * sin(t * 9.0))
	if collapsing:
		core_scale *= 1.0 + ck * 0.35
	core.scale = Vector3.ONE * core_scale
	halo.scale = Vector3.ONE * (core_scale * (1.14 + 0.05 * sin(t * 7.0)))
	var rings: Array = d.rings
	var rs: float = d.ring_speed
	for i in rings.size():
		var r: Node3D = rings[i]
		r.rotate_y(dt_r * (1.6 + 0.8 * float(i)) * rs)
		var rsc := 1.0 + 0.05 * sin(t * 3.0 + float(i))
		rsc *= 0.35 + 0.65 * oe
		if collapsing:
			rsc *= 1.0 - ck * 0.8
		r.scale = Vector3.ONE * maxf(rsc, 0.02)
	var light: OmniLight3D = d.light
	var base_e := 8.0 + 3.0 * sin(t * 6.0)
	if collapsing:
		base_e *= maxf(0.15, 1.0 - ck) + ck * 1.6 * sin(ck * PI)
	light.light_energy = base_e

	# ondas de arranque (rasgam tudo dentro do domínio)
	if not collapsing and t >= float(d.next_rip):
		d.next_rip = float(d.next_rip) + 0.30
		var center: Vector3 = d.center
		var cand: Array = []
		for dd in powers.get_tree().get_nodes_in_group("destructible"):
			if not is_instance_valid(dd) or not dd.alive:
				continue
			var bp: Vector3 = dd.get_blast_point()
			var bd := bp.distance_to(center)
			if bd <= 20.5:
				cand.append([bd, dd])
		cand.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var n_rip := mini(3, cand.size())
		for j in n_rip:
			var dd2 = cand[j][1]
			if not is_instance_valid(dd2) or not dd2.alive:
				continue
			var bp2: Vector3 = dd2.get_blast_point()
			var to_c := center - bp2
			var dirn := to_c.normalized()
			dd2.shatter(main, bp2 - dirn * 3.0, 9.0, 0.3, dirn * 13.0 + Vector3.UP * 4.5, 1.4)
			fx.burst(bp2, Color(0.72, 0.85, 1.0), 12, 7.0, 0.24, 0.6, 0.0)
			sfx.play("shatter", -8.0, rng.randf_range(0.85, 1.1))

	# crateras progressivas
	if not collapsing and int(d.craters_done) < 4 and t >= 1.0 + 0.6 * float(int(d.craters_done)):
		var ci := int(d.craters_done)
		var ang2 := float(ci) * 1.7 + 0.4
		var rad2 := 0.0 if ci == 0 else rng.randf_range(4.0, 8.5)
		var cr := 9.5 if ci == 0 else rng.randf_range(4.5, 6.5)
		var cdep := 3.6 if ci == 0 else 2.0
		main.add_crater(float(d.cx) + cos(ang2) * rad2, float(d.cz) + sin(ang2) * rad2, cr, cdep)
		d.craters_done = ci + 1
		fx.dust(Vector3(float(d.cx), float(d.ground_y) + 1.0, float(d.cz)), 6.0, 22, 2.4, Color(0.74, 0.72, 0.84), 1.8)

	# colapso final
	if not collapsing and t >= 5.15:
		d.collapse = t
		main.post_flash(Color(0.8, 0.78, 1.0), 0.4)
		main.kick(0.8, 0.5)
	if collapsing and t >= float(d.collapse) + 0.6:
		_void_finish(d)


func _void_finish(d: Dictionary) -> void:
	var center: Vector3 = d.center
	var cx: float = d.cx
	var cz: float = d.cz
	var gy := Util.height(cx, cz)
	var gcenter := Vector3(cx, gy + 2.0, cz)
	var node: Node3D = d.node
	domain = null
	# cratera e destruição final
	main.add_crater(cx, cz, 15.0, 5.2)
	var nd: int = main.destroy_in_sphere(gcenter, 18.0, 28.0, 0.85, Vector3.ZERO, 1.35)
	print("[vazio] colapso em %s destruiu %d estruturas" % [str(gcenter), nd])
	main.blast_shards(center, 26.0, 36.0, 0.6, Vector3.ZERO)
	main.absorb_shards(center, 3.4, Color(0.75, 0.86, 1.0))
	if is_instance_valid(node):
		node.queue_free()
	fx.fireball(center, 11.0, Color(0.15, 0.09, 0.4), Color(0.74, 0.66, 1.0), 0.7, 3.2)
	fx.fireball(center, 3.6, Color(0.55, 0.5, 0.95), Color(0.92, 0.88, 1.0), 0.32, 3.6, false)
	fx.shockwave(Vector3(cx, gy + 0.5, cz), 40.0, Color(0.78, 0.75, 1.0), 1.05, 0.05)
	fx.shockwave(Vector3(cx, gy + 0.6, cz), 26.0, Color(0.6, 0.7, 1.0), 0.7, 0.045)
	fx.dust(Vector3(cx, gy + 1.5, cz), 9.0, 90, 3.2, Color(0.74, 0.72, 0.84), 2.6)
	fx.burst(center, Color(0.82, 0.86, 1.0), 130, 32.0, 0.5, 1.5, 3.0)
	fx.light_flash(center, Color(0.76, 0.74, 1.0), 15.0, 80.0, 0.7)
	sfx.play("impact", 2.0, 0.85)
	sfx.play("explosion", 0.0, 0.82)
	sfx.play("shock", 0.0, 1.05)
	# estado / câmera
	main.post_flash(Color(0.9, 0.88, 1.0), 0.62)
	main.kick(1.5, 0.9)
	main.screen_shock(Vector3(cx, gy + 3.0, cz), 1.7, 0.07, 0.9)
	main.post.clear_hold("domain")
	player.add_shake(1.25)
	player.add_fov_kick(16.0)
	main.set_slowmo(1.0)
	main.controls_locked = false
	player.end_cinematic(0.75)
	main.hud.set_letterbox(0.0)
	main.hud.set_cinematic(false)


func cancel() -> void:
	if domain == null:
		return
	var node: Node3D = domain.node
	if is_instance_valid(node):
		node.queue_free()
	domain = null
	_cleanup_holds()
	if main.post != null:
		main.post.clear_hold("domain")
	main.set_slowmo(1.0)
	main.controls_locked = false
	if player.cinematic_active:
		player.end_cinematic(0.05)
	main.hud.set_letterbox(0.0)
	main.hud.set_cinematic(false)
