class_name Powers
extends Node3D
## Técnicas do mago: Vazio (ultimate de domínio), Colapso Púrpura (carga + disparo),
## Atração (implosão), Repulsão (onda de choque) e Meteoro (impacto colossal).

const CD_VOID := 15.0
const CD_PURPLE := 2.6
const CD_ATTRACT := 7.0
const CD_REPEL := 5.0
const CD_METEOR := 10.0
const CHARGE_TIME := 1.45

var main: Node3D
var fx: FX
var sfx: Sfx
var player: Player
var rng := RandomNumberGenerator.new()

var cd := {"void": 0.0, "purple": 0.0, "attract": 0.0, "repel": 0.0, "meteor": 0.0}
var charging := false
var charge := 0.0
var locked := false

var purple_orbs: Array = []
var attract_orbs: Array = []
var meteors: Array = []
var domain = null

var _orb: MeshInstance3D
var _orb_core: MeshInstance3D
var _orb_mat: ShaderMaterial
var _orb_light: OmniLight3D
var _orb_particles: CPUParticles3D
var _charge_hold_on := false
var _attract_hold_on := false
var _ball_mesh: SphereMesh
var _dome_mesh: SphereMesh
var _torch_mesh: SphereMesh
var _charge_shader: Shader


func setup(m: Node3D) -> void:
	main = m
	fx = m.fx
	sfx = m.sfx
	player = m.player
	rng.seed = 1337
	_ball_mesh = Util.sphere(1.0, 28, 14)
	_dome_mesh = Util.sphere(1.0, 48, 24)
	_charge_shader = preload("res://shaders/energy.gdshader")
	_build_charge_orb()


func _build_charge_orb() -> void:
	_orb = MeshInstance3D.new()
	_orb.mesh = _ball_mesh
	_orb_mat = ShaderMaterial.new()
	_orb_mat.shader = _charge_shader
	_orb_mat.set_shader_parameter("col_a", Color(0.16, 0.02, 0.36))
	_orb_mat.set_shader_parameter("col_b", Color(0.74, 0.3, 1.0))
	_orb_mat.set_shader_parameter("intensity", 2.0)
	_orb_mat.set_shader_parameter("spin", 2.0)
	_orb_mat.set_shader_parameter("turbulence", 2.8)
	_orb.material_override = _orb_mat
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb.visible = false
	add_child(_orb)
	_orb_core = MeshInstance3D.new()
	_orb_core.mesh = _ball_mesh
	var cmat := ShaderMaterial.new()
	cmat.shader = _charge_shader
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
	add_child(_orb_light)
	_orb_particles = fx.converge(Color(0.95, 0.55, 1.0), 2.4, 80)
	_orb_particles.emitting = false
	_orb.add_child(_orb_particles)


func _can(id: String) -> bool:
	return not locked and float(cd[id]) <= 0.05


func _ray_point(max_dist := 90.0, mask := 1) -> Vector3:
	var cam := player.cam
	var from := cam.global_position
	var d := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + d * max_dist, mask)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return from + d * max_dist
	return hit.position


func _goal_point(max_dist := 90.0, mask := 1) -> Vector3:
	## Ponto de mira preferindo terreno/estruturas; cai para o raio puro.
	var p := _ray_point(max_dist, 1)
	if mask == 2:
		var from := player.cam.global_position
		var d := -player.cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(from, from + d * max_dist, 2)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return hit.position
	return p


# ------------------------------------------------------------------ processo principal

func _process(delta: float) -> void:
	if main == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var dt_r := clampf(real, 0.0, 0.5)
	for k in cd:
		if float(cd[k]) > 0.0:
			cd[k] = maxf(float(cd[k]) - dt_r, 0.0)

	# carga do Colapso Púrpura
	if charging:
		charge = minf(charge + dt_r / CHARGE_TIME, 1.0)
		var c := charge
		var tip := player.staff_tip()
		var cam_fwd := -player.cam.global_transform.basis.z
		var pos := tip + cam_fwd * 0.6 + Vector3(0, 0.12, 0)
		_orb.global_position = pos
		_orb_light.global_position = pos
		var sc := 0.15 + c * 0.8 + 0.03 * sin(real * 22.0) * c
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

	# pós-processamento da atração
	var pulling := false
	for a in attract_orbs:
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

	if domain != null:
		_process_domain(delta, dt_r)


# ------------------------------------------------------------------ física dos efeitos

func _physics_process(delta: float) -> void:
	if main == null:
		return
	_update_purple(delta)
	_update_attract(delta)
	_update_meteors(delta)
	if domain != null:
		main.pull_shards(domain.center, 21.0, 15.0, 7.5, 2.7, delta, Color(0.66, 0.82, 1.0))


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ------------------------------------------------------------------ COLAPSO PÚRPURA

func start_charge() -> void:
	if charging or locked:
		return
	if float(cd["purple"]) > 0.05:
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


func end_charge() -> void:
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


func _fire_purple(c: float) -> void:
	cd["purple"] = CD_PURPLE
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
	add_child(node)
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = _charge_shader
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
	core.mesh = _ball_mesh
	var cmat := ShaderMaterial.new()
	cmat.shader = _charge_shader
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
	purple_orbs.append({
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
	for i in range(purple_orbs.size() - 1, -1, -1):
		var o: Dictionary = purple_orbs[i]
		var node: Node3D = o.node
		if not is_instance_valid(node):
			purple_orbs.remove_at(i)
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
		for d in get_tree().get_nodes_in_group("destructible"):
			if not is_instance_valid(d) or not d.alive:
				continue
			var id := d.get_instance_id()
			if hit_set.has(id):
				continue
			var bp: Vector3 = d.get_blast_point()
			if _seg_dist(bp, prev, next) <= radius + 2.9:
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
			purple_orbs.remove_at(i)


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


# ------------------------------------------------------------------ ATRAÇÃO

func try_attract() -> void:
	if not _can("attract"):
		return
	cd["attract"] = CD_ATTRACT
	var start := player.staff_tip()
	var aimp := player.aim_point(80.0)
	var d0 := (aimp - start).normalized()
	var cfwd := -player.cam.global_transform.basis.z
	if d0.dot(cfwd) < 0.2:
		d0 = cfwd
	var dist := clampf((aimp - start).length(), 7.0, 24.0)
	var travel := 0.62
	start += d0 * 0.6
	var node := Node3D.new()
	node.position = start
	add_child(node)
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = _charge_shader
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
	core.mesh = _ball_mesh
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
	rmat1.shader = _charge_shader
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
	rmat2.shader = _charge_shader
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
	attract_orbs.append({
		"node": node, "mat": mat, "rings": rings, "light": light, "trail": trail,
		"swirl": swirl, "core": core, "vel": d0 * (dist / travel), "t": 0.0,
		"travel": travel, "phase": "travel",
	})
	sfx.play("shock", -5.0, 0.65)
	player.staff_flash()
	player.add_fov_kick(8.0)
	main.kick(0.4, 0.25)
	main.hud.banner("ATRAÇÃO", "O vazio puxa tudo para si", Color(0.5, 0.82, 1.0))
	print("[atracao] aim=%s dist=%.1f" % [str(aimp), dist])


func _update_attract(dt: float) -> void:
	for i in range(attract_orbs.size() - 1, -1, -1):
		var a: Dictionary = attract_orbs[i]
		var node: Node3D = a.node
		if not is_instance_valid(node):
			attract_orbs.remove_at(i)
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
			for d in get_tree().get_nodes_in_group("destructible"):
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
				attract_orbs.remove_at(i)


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
	for d in get_tree().get_nodes_in_group("destructible"):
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


# ------------------------------------------------------------------ REPULSÃO

func try_repel() -> void:
	if not _can("repel"):
		return
	cd["repel"] = CD_REPEL
	var fwd := player.forward()
	var origin := player.global_position + fwd * 2.6 + Vector3(0, 0.8, 0)
	var gy := Util.height(origin.x, origin.z)
	var ground := Vector3(origin.x, gy, origin.z)
	var R := 13.5
	main.add_crater(origin.x, origin.z, 4.6, 1.6)
	main.destroy_in_sphere(ground + Vector3(0, 1.8, 0), R + 1.2, 24.0, 0.95, Vector3.ZERO, 1.25)
	main.blast_shards(origin, R + 2.5, 22.0, 0.7, Vector3.ZERO)
	fx.light_flash(origin, Color(0.84, 0.6, 1.0), 18.0, 44.0, 0.55)
	fx.shockwave(ground + Vector3(0, 0.3, 0), R * 2.25, Color(0.86, 0.66, 1.0), 0.68, 0.055)
	fx.shockwave(ground + Vector3(0, 0.42, 0), R * 1.35, Color(1, 1, 1), 0.42, 0.035)
	fx.dust(ground + Vector3(0, 0.5, 0), R * 0.45, 40, 1.6, Color(0.85, 0.8, 0.74), 1.6)
	fx.burst(origin, Color(0.85, 0.62, 1.0), 46, 17.0, 0.3, 0.8, 2.0)
	player.velocity += -fwd * 6.5 + Vector3(0, 2.2, 0)
	player.staff_flash()
	player.add_shake(0.85)
	player.add_fov_kick(16.0)
	player.recoil(0.08)
	sfx.play("blast", 0.0, 1.15)
	sfx.play("shock", -2.0, 0.9)
	main.post_flash(Color(0.85, 0.7, 1.0), 0.16)
	main.kick(0.8, 0.5)
	main.screen_shock(origin, 0.9, 0.06, 0.6)
	main.hud.banner("REPULSÃO", "Nada fica de pé", Color(0.84, 0.68, 1.0))


# ------------------------------------------------------------------ METEORO

func try_meteor() -> void:
	if not _can("meteor"):
		return
	cd["meteor"] = CD_METEOR
	var p := player.aim_point(90.0)
	var pl := player.global_position
	var flat := Vector2(p.x - pl.x, p.z - pl.z)
	var dirh := Vector3(flat.x, 0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 12.0, 64.0)
	var tx := pl.x + dirh.x * dist
	var tz := pl.z + dirh.z * dist
	var rflat := Vector2(tx, tz)
	if rflat.length() > 100.0:
		rflat = rflat.normalized() * 100.0
		tx = rflat.x
		tz = rflat.y
	var gy := Util.height(tx, tz)
	var target := Vector3(tx, gy, tz)
	var fall := 1.35
	var start := target + Vector3(rng.randf_range(8.0, 16.0), 58.0, rng.randf_range(10.0, 20.0))

	var rock := Node3D.new()
	rock.position = start
	add_child(rock)
	var rmesh := MeshInstance3D.new()
	rmesh.mesh = Util.sphere(1.0, 18, 10)
	var rmat := ShaderMaterial.new()
	rmat.shader = preload("res://shaders/rock.gdshader")
	rmat.set_shader_parameter("heat", 1.8)
	rmesh.material_override = rmat
	rmesh.scale = Vector3(2.9, 2.55, 2.95)
	rmesh.rotation = Vector3(0.4, 0.2, 0.1)
	rock.add_child(rmesh)
	var shell := MeshInstance3D.new()
	shell.mesh = _ball_mesh
	var smat := ShaderMaterial.new()
	smat.shader = _charge_shader
	smat.set_shader_parameter("col_a", Color(0.9, 0.2, 0.03))
	smat.set_shader_parameter("col_b", Color(1.0, 0.78, 0.3))
	smat.set_shader_parameter("intensity", 3.8)
	smat.set_shader_parameter("spin", 2.6)
	smat.set_shader_parameter("turbulence", 2.2)
	smat.set_shader_parameter("alpha", 0.92)
	shell.material_override = smat
	shell.scale = Vector3.ONE * 3.9
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rock.add_child(shell)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 12.0
	light.omni_range = 48.0
	rock.add_child(light)
	var trail1 := fx.make_trail(Color(1.0, 0.5, 0.14), 1.9, 140)
	rock.add_child(trail1)
	trail1.emitting = true
	var trail2 := fx.make_trail(Color(0.55, 0.22, 0.07), 2.4, 80)
	rock.add_child(trail2)
	trail2.emitting = true
	print("[meteoro] alvo=%s dist=%.1f" % [str(target), dist])

	# marcador no alvo
	var marker := Node3D.new()
	marker.position = Vector3(tx, gy + 0.45, tz)
	add_child(marker)
	var quad := MeshInstance3D.new()
	quad.mesh = Util.quad(Vector2(32, 32))
	var mmat := ShaderMaterial.new()
	mmat.shader = preload("res://shaders/ring.gdshader")
	mmat.set_shader_parameter("col", Color(1.0, 0.55, 0.2))
	mmat.set_shader_parameter("progress", 0.15)
	mmat.set_shader_parameter("alpha", 0.85)
	mmat.set_shader_parameter("thickness", 0.035)
	quad.material_override = mmat
	quad.rotation.x = deg_to_rad(-90.0)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(quad)

	meteors.append({
		"node": rock, "marker": marker, "marker_mat": mmat, "mat": rmat,
		"start": start, "target": target, "t": 0.0, "fall": fall,
	})
	sfx.play("meteor_fall", 0.0, 0.9)
	player.staff_flash()
	player.add_shake(0.12)
	main.hud.banner("METEORO", "O céu cai sobre o jardim", Color(1.0, 0.68, 0.36))


func _update_meteors(dt: float) -> void:
	for i in range(meteors.size() - 1, -1, -1):
		var m: Dictionary = meteors[i]
		var node: Node3D = m.node
		if not is_instance_valid(node):
			meteors.remove_at(i)
			continue
		m.t = float(m.t) + dt
		var k := clampf(float(m.t) / float(m.fall), 0.0, 1.0)
		var kp := pow(k, 1.75)
		var pos: Vector3 = (m.start as Vector3).lerp(m.target, kp)
		node.global_position = pos
		node.rotate_x(dt * 3.2)
		node.rotate_z(dt * 2.1)
		var mmat: ShaderMaterial = m.marker_mat
		mmat.set_shader_parameter("progress", 0.15 + 0.68 * k)
		mmat.set_shader_parameter("alpha", 0.55 + 0.4 * absf(sin(float(m.t) * 7.0)))
		if float(m.t) >= float(m.fall):
			_meteor_impact(m)
			meteors.remove_at(i)


func _meteor_impact(m: Dictionary) -> void:
	var target: Vector3 = m.target
	var gx := target.x
	var gz := target.z
	var gy := Util.height(gx, gz)
	var center := Vector3(gx, gy + 2.0, gz)
	var node: Node3D = m.node
	var marker: Node3D = m.marker
	# cratera principal + satélites
	main.add_crater(gx, gz, 13.0, 4.9)
	for j in 3:
		var ang := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(8.5, 11.5)
		main.add_crater(gx + cos(ang) * rr, gz + sin(ang) * rr, 3.2, 1.2)
	var nd: int = main.destroy_in_sphere(center, 17.0, 36.0, 1.05, Vector3.ZERO, 1.45)
	print("[meteoro] impacto em %s destruiu %d" % [str(center), nd])
	main.blast_shards(center, 22.0, 34.0, 0.9, Vector3.ZERO)
	main.spawn_rock_debris(center, 16, 30.0)
	fx.explosion(Vector3(gx, gy + 2.6, gz), 10.0, Color(0.34, 0.07, 0.02), Color(1.0, 0.5, 0.14), gy)
	fx.fireball(Vector3(gx, gy + 3.5, gz), 4.4, Color(0.55, 0.26, 0.08), Color(1.0, 0.82, 0.52), 0.38, 3.6, false)
	fx.shockwave(Vector3(gx, gy + 0.4, gz), 32.0, Color(1.0, 0.7, 0.34), 0.95, 0.05)
	fx.shockwave(Vector3(gx, gy + 0.55, gz), 19.0, Color(1.0, 0.9, 0.72), 0.55, 0.04)
	fx.dust(Vector3(gx, gy + 1.5, gz), 7.0, 70, 3.0, Color(0.72, 0.64, 0.56), 2.8)
	fx.burst(Vector3(gx, gy + 2.0, gz), Color(1.0, 0.66, 0.3), 90, 26.0, 0.5, 1.4, 12.0)
	fx.light_flash(Vector3(gx, gy + 5.0, gz), Color(1.0, 0.6, 0.25), 13.0, 55.0, 0.65)
	sfx.play("impact", 2.0, 0.9)
	sfx.play("explosion", 0.0, 0.85)
	sfx.play("shock", 0.0, 0.95)
	var dist := player.cam.global_position.distance_to(center)
	var k := clampf(1.0 - dist / 95.0, 0.2, 1.0)
	player.add_shake(1.35 * k)
	player.add_fov_kick(22.0 * k)
	player.recoil(0.08 * k)
	main.post_flash(Color(0.98, 0.8, 0.52), 0.38)
	main.kick(1.2, 0.7)
	main.screen_shock(Vector3(gx, gy + 3.0, gz), 1.55, 0.075, 0.85)
	main.hitstop(0.3, 0.13)
	if is_instance_valid(node):
		node.queue_free()
	if is_instance_valid(marker):
		marker.queue_free()


# ------------------------------------------------------------------ VAZIO (ultimate)

func try_void() -> void:
	if not _can("void"):
		return
	if charging:
		cancel_charge()
	locked = true
	cd["void"] = CD_VOID
	main.hud.set_letterbox(0.085)
	main.hud.set_cinematic(true)
	main.hud.banner("VAZIO", "Domínio do colapso — tudo se curva ao centro", Color(0.84, 0.8, 1.0))
	var aim := player.aim_point(90.0)
	var pf := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var to := Vector3(aim.x, 0.0, aim.z) - pf
	var dirh := to.normalized() if to.length() > 0.5 else player.forward()
	var dist := clampf(to.length(), 15.0, 24.0)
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
	add_child(node)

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
	core.mesh = _ball_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.008, 0.004, 0.025)
	core.material_override = core_mat
	core.scale = Vector3.ONE * 3.2
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(core)
	# halo
	var halo := MeshInstance3D.new()
	halo.mesh = _ball_mesh
	var hmat := ShaderMaterial.new()
	hmat.shader = _charge_shader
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
	rm1.shader = _charge_shader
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
	rm2.shader = _charge_shader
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


func _process_domain(_delta: float, dt_r: float) -> void:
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
		for dd in get_tree().get_nodes_in_group("destructible"):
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
	locked = false
