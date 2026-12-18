class_name VazioMeteor
extends Ability
## METEORO: rocha em chamas cai do céu no ponto mirado e abre cratera colossal.

var meteors: Array = []


func is_busy() -> bool:
	return not meteors.is_empty()


func debug_state() -> Dictionary:
	if meteors.is_empty():
		return {"active": false, "t": 0.0}
	return {"active": true, "t": float(meteors[0].t)}


func _physics_tick(dt: float) -> void:
	_update_meteors(dt)


func cancel() -> void:
	for i in range(meteors.size() - 1, -1, -1):
		var m: Dictionary = meteors[i]
		for k in ["node", "marker"]:
			var n = m.get(k)
			if is_instance_valid(n):
				n.queue_free()
	meteors.clear()


func press() -> void:
	if not can_use():
		return
	start_cooldown()
	var p := player.aim_point(150.0)
	var pl := player.global_position
	var flat := Vector2(p.x - pl.x, p.z - pl.z)
	var dirh := Vector3(flat.x, 0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 12.0, 75.0)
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
	powers.add_child(rock)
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
	shell.mesh = ball_mesh
	var smat := ShaderMaterial.new()
	smat.shader = ENERGY_SHADER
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
	powers.add_child(marker)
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
