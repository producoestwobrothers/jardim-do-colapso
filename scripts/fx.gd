class_name FX
extends Node3D
## Fábrica de efeitos visuais: partículas, ondas de choque, explosões, flashes.

var _spark_mesh: SphereMesh
var _ball_mesh: SphereMesh
var _trail_mesh: SphereMesh
var _soft_mat: StandardMaterial3D


func _ready() -> void:
	var spark_mat := Util.make_billboard(Color(1, 1, 1), 0.0)
	spark_mat.albedo_color = Color(1, 1, 1, 1)
	_spark_mesh = Util.sphere(0.5, 6, 3)
	_spark_mesh.material = spark_mat
	_trail_mesh = Util.sphere(0.5, 6, 3)
	_trail_mesh.material = spark_mat
	_ball_mesh = Util.sphere(1.0, 24, 12)
	_soft_mat = StandardMaterial3D.new()
	_soft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_soft_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_soft_mat.billboard_keep_scale = true
	_soft_mat.vertex_color_use_as_albedo = true
	_soft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_soft_mat.albedo_color = Color(1, 1, 1, 1)
	_soft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func _free_later(node: Node, t: float) -> void:
	var timer := get_tree().create_timer(t, true, false, true)
	timer.timeout.connect(func():
		if is_instance_valid(node):
			node.queue_free())


# ---------------------------------------------------------------- partículas

func burst(pos: Vector3, color: Color, amount := 18, speed := 6.0, size := 0.25, life := 0.7, gravity := 8.0) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.randomness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size * 1.3
	p.color = color
	p.mesh = _spark_mesh
	p.material_override = _spark_mesh.material
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	add_child(p)
	p.emitting = true
	_free_later(p, life + 0.9)


func dust(pos: Vector3, radius := 2.0, amount := 14, size := 1.2, color := Color(0.82, 0.78, 0.68), life := 1.3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.82
	p.randomness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = maxf(radius, 0.25)
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, 1.1, 0)
	p.damping_min = 1.2
	p.damping_max = 2.4
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	p.scale_amount_min = size * 1.6
	p.scale_amount_max = size * 2.8
	var grad := Gradient.new()
	var c_in := Color(color.r, color.g, color.b, 0.0)
	var c_mid := Color(color.r, color.g, color.b, 0.5)
	var c_out := Color(color.r, color.g, color.b, 0.0)
	grad.colors = PackedColorArray([c_in, c_mid, c_out])
	grad.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	p.color_ramp = grad
	p.mesh = _spark_mesh
	p.material_override = _soft_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	add_child(p)
	p.emitting = true
	_free_later(p, life + 0.9)


func swirl(color: Color, radius: float, amount := 120, tangential := 14.0, radial := -1.0, life := 2.2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = 1.1
	p.randomness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 1.4
	p.tangential_accel_min = tangential * 0.5
	p.tangential_accel_max = tangential
	p.radial_accel_min = radial * 0.4
	p.radial_accel_max = radial
	p.gravity = Vector3(0, 0.15, 0)
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.6
	p.color = color
	p.mesh = _spark_mesh
	p.material_override = _spark_mesh.material
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func converge(color: Color, radius: float, amount := 60) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.0
	p.preprocess = 0.5
	p.randomness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.3
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -18.0
	p.radial_accel_max = -24.0
	p.scale_amount_min = 0.16
	p.scale_amount_max = 0.5
	p.color = color
	p.mesh = _spark_mesh
	p.material_override = _spark_mesh.material
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------------------------------------------------------------- rastros GPU

func make_trail(color: Color, scale_mult := 1.0, amount := 80) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.30
	p.randomness = 0.3
	p.local_coords = false
	p.explosiveness = 0.0
	p.visibility_aabb = AABB(Vector3(-260, -160, -260), Vector3(520, 320, 520))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3 * scale_mult
	pm.direction = Vector3(0, 0, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.32 * scale_mult
	pm.scale_max = 0.8 * scale_mult
	pm.color = color
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(color.r, color.g, color.b, 0.7), Color(color.r, color.g, color.b, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	p.draw_pass_1 = _trail_mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------------------------------------------------------------- efeitos de tela

func shockwave(pos: Vector3, radius: float, color: Color, duration := 0.6, thickness := 0.075) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Util.quad(Vector2(radius * 2.0, radius * 2.0))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ring.gdshader")
	mat.set_shader_parameter("col", color)
	mat.set_shader_parameter("progress", 0.02)
	mat.set_shader_parameter("thickness", thickness)
	mat.set_shader_parameter("alpha", 1.0)
	mi.material_override = mat
	mi.rotation.x = deg_to_rad(-90)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v): mat.set_shader_parameter("progress", v), 0.02, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): mat.set_shader_parameter("alpha", v), 1.0, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(Callable(mi, "queue_free"))


func fireball(pos: Vector3, radius: float, col_a: Color, col_b: Color, duration := 0.45, intensity := 3.0, with_light := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/energy.gdshader")
	mat.set_shader_parameter("col_a", col_a)
	mat.set_shader_parameter("col_b", col_b)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("spin", 2.0)
	mat.set_shader_parameter("turbulence", 2.4)
	mat.set_shader_parameter("alpha", 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * radius * 0.18
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, duration * 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): mat.set_shader_parameter("alpha", v), 1.0, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(Callable(mi, "queue_free"))
	if with_light:
		light_flash(pos, col_b, 10.0, radius * 4.0, duration)


func light_flash(pos: Vector3, color: Color, energy: float, rng: float, dur: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Callable(l, "queue_free"))


func explosion(pos: Vector3, radius: float, col_a: Color, col_b: Color, ground_y := NAN) -> void:
	fireball(pos, radius, col_a, col_b, 0.55, 3.6)
	fireball(pos, radius * 0.45, Color(col_a.r * 0.25, col_a.g * 0.25, col_a.b * 0.25), Color(1, 1, 1), 0.3, 4.6, false)
	var gy := Util.height(pos.x, pos.z) + 0.35
	if not is_nan(ground_y):
		gy = ground_y
	shockwave(Vector3(pos.x, gy, pos.z), radius * 1.6, col_b, 0.75)
	burst(pos, col_b, 36, maxf(radius * 1.4, 8.0), 0.36, 1.1, 10.0)
	dust(Vector3(pos.x, gy + 1.0, pos.z), radius * 0.4, 26, radius * 0.22, Color(0.72, 0.66, 0.6), 1.9)
	light_flash(pos + Vector3(0, 3, 0), col_b, 18.0, radius * 4.5, 0.7)
