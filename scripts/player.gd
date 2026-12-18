class_name Player
extends CharacterBody3D
## Mago jogável em 3ª pessoa: movimentação, pulo duplo, impulso (dash),
## câmera sobre o ombro com colisão, FOV kick, shake e câmera cinematográfica.

const WALK := 7.6
const ACCEL := 52.0
const AIR_ACCEL := 18.0
const JUMP_V := 9.4
const GRAV := 27.0
const DASH_SPEED := 27.0
const DASH_TIME := 0.18
const DASH_CD := 0.75
const BASE_FOV := 74.0
const SENS := 0.0021
const ORB_BASE := Color(0.45, 0.85, 1.0)
const ORB_CHARGE := Color(0.95, 0.42, 1.0)

var main: Node3D
var yaw := 0.0
var pitch := -0.16

var model: Node3D
var pivot: Node3D
var arm: SpringArm3D
var cam: Camera3D
var cape: Node3D
var left_arm: Node3D
var staff_pivot: Node3D
var staff_orb: MeshInstance3D
var staff_orb_mat: StandardMaterial3D
var staff_light: OmniLight3D
var dash_trail: GPUParticles3D

var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector3.ZERO
var jumps_used := 0
var fov_kick := 0.0
var shake := 0.0
var recoil_amt := 0.0
var charge_fx := 0.0
var staff_raise := 0.0
var _target_staff_raise := 0.0
var walk_phase := 0.0
var _bob := 0.0

# câmera cinematográfica
var cinematic_active := false
var _cine_center := Vector3.ZERO
var _cine_radius := 26.0
var _cine_height := 9.0
var _cine_speed := -0.42
var _cine_look_offset := Vector3(0, 1.0, 0)
var _cine_angle := 0.0
var _cine_t := 0.0
var _cine_blend := 0.0
var _cine_from := Transform3D.IDENTITY
var _cine_exiting := false
var _cine_exit_from := Transform3D.IDENTITY
var _cine_exit_t := 0.0
var _cine_exit_dur := 0.6


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.45
	max_slides = 6
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.9
	cs.shape = cap
	cs.position = Vector3(0, 0.95, 0)
	add_child(cs)
	_build_model()
	pivot = Node3D.new()
	pivot.name = "CamPivot"
	pivot.position = Vector3(0.42, 1.72, 0.0)
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.name = "BracoCamera"
	arm.spring_length = 5.4
	arm.margin = 0.25
	arm.collision_mask = 1
	var sph := SphereShape3D.new()
	sph.radius = 0.28
	arm.shape = sph
	pivot.add_child(arm)
	arm.add_excluded_object(get_rid())
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = BASE_FOV
	cam.near = 0.08
	cam.far = 800.0
	cam.current = true
	arm.add_child(cam)
	if main != null and main.fx != null:
		dash_trail = main.fx.make_trail(Color(0.62, 0.5, 1.0), 0.45, 48)
		dash_trail.position = Vector3(0, 1.0, 0)
		dash_trail.emitting = false
		add_child(dash_trail)


func _build_model() -> void:
	model = Node3D.new()
	model.name = "Modelo"
	add_child(model)
	var robe := Util.make_mat(Color(0.17, 0.13, 0.36), 0.8)
	var robe_dark := Util.make_mat(Color(0.1, 0.08, 0.22), 0.85)
	var robe_accent := Util.make_mat(Color(0.3, 0.12, 0.52), 0.8, 0.0, Color(0.35, 0.15, 0.6), 0.25)
	var trim := Util.make_emissive(Color(0.6, 0.42, 1.0), 2.2)
	var skin := Util.make_mat(Color(0.93, 0.74, 0.6), 0.7)
	var dark := Util.make_mat(Color(0.05, 0.045, 0.09), 0.85)
	var gold := Util.make_mat(Color(0.96, 0.78, 0.32), 0.35, 0.6, Color(0.9, 0.65, 0.2), 0.4)
	var wood := Util.make_mat(Color(0.24, 0.15, 0.1), 0.8)
	# manto
	Util.mi(model, Util.cyl(0.27, 0.62, 1.25, 14), robe, Vector3(0, 0.68, 0))
	Util.mi(model, Util.torus(0.56, 0.68, 20, 6), trim, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.55, 1))
	# torso e ombros
	Util.mi(model, Util.cyl(0.3, 0.28, 0.52, 12), robe, Vector3(0, 1.42, 0))
	Util.mi(model, Util.sphere(0.35, 14, 8), robe_dark, Vector3(0, 1.62, 0), Vector3.ZERO, Vector3(1.18, 0.62, 0.86))
	Util.mi(model, Util.torus(0.27, 0.32, 18, 6), gold, Vector3(0, 1.27, 0), Vector3.ZERO, Vector3(1, 0.55, 0.82))
	Util.mi(model, Util.torus(0.2, 0.3, 16, 6), robe_accent, Vector3(0, 1.72, 0), Vector3.ZERO, Vector3(1, 0.6, 0.9))
	for sx: float in [-1.0, 1.0]:
		Util.mi(model, Util.sphere(0.17, 10, 6), robe_dark, Vector3(sx * 0.36, 1.64, 0), Vector3.ZERO, Vector3(1.15, 0.8, 1.0))
	# cabeça encapuzada
	Util.mi(model, Util.sphere(0.24, 16, 10), skin, Vector3(0, 1.88, -0.05))
	Util.mi(model, Util.sphere(0.31, 16, 10), robe_dark, Vector3(0, 1.95, 0.1), Vector3.ZERO, Vector3(1.08, 1.08, 1.02))
	Util.mi(model, Util.cone(0.14, 0.42, 8), robe_accent, Vector3(0, 2.25, 0.2), Vector3(0.45, 0, 0))
	var eye_mat := Util.make_emissive(Color(0.55, 0.92, 1.0), 4.0)
	Util.mi(model, Util.sphere(0.036, 8, 4), eye_mat, Vector3(0.085, 1.89, -0.275))
	Util.mi(model, Util.sphere(0.036, 8, 4), eye_mat, Vector3(-0.085, 1.89, -0.275))
	# pés
	Util.mi(model, Util.box(Vector3(0.19, 0.17, 0.32)), dark, Vector3(0.17, 0.085, -0.04))
	Util.mi(model, Util.box(Vector3(0.19, 0.17, 0.32)), dark, Vector3(-0.17, 0.085, -0.04))
	# braço direito (segura o cajado)
	Util.mi(model, Util.cyl(0.08, 0.1, 0.6, 8), robe, Vector3(0.44, 1.34, -0.05), Vector3(0.35, 0, 0.28))
	Util.mi(model, Util.sphere(0.085, 8, 5), skin, Vector3(0.52, 1.08, -0.14))
	# braço esquerdo articulado
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.38, 1.62, 0.0)
	left_arm.rotation = Vector3(0.15, 0, -0.2)
	model.add_child(left_arm)
	Util.mi(left_arm, Util.cyl(0.08, 0.1, 0.6, 8), robe, Vector3(0, -0.3, 0))
	Util.mi(left_arm, Util.sphere(0.09, 8, 5), skin, Vector3(0, -0.64, 0))
	# capa
	cape = Node3D.new()
	cape.position = Vector3(0, 1.66, 0.2)
	model.add_child(cape)
	Util.mi(cape, Util.prism(Vector3(0.98, 1.4, 0.08)), robe_accent, Vector3(0, -0.7, 0.03))
	Util.mi(cape, Util.box(Vector3(0.9, 0.06, 0.1)), trim, Vector3(0, -1.37, 0.03))
	# cajado
	staff_pivot = Node3D.new()
	staff_pivot.position = Vector3(0.52, 1.5, -0.08)
	staff_pivot.rotation = Vector3(0.15, 0, -0.1)
	model.add_child(staff_pivot)
	Util.mi(staff_pivot, Util.cyl(0.032, 0.045, 2.15, 8), wood, Vector3(0, 0.25, 0))
	Util.mi(staff_pivot, Util.torus(0.13, 0.19, 16, 6), gold, Vector3(0, 1.32, 0))
	staff_orb_mat = Util.make_emissive(ORB_BASE, 3.0)
	staff_orb = Util.mi(staff_pivot, Util.sphere(0.13, 14, 8), staff_orb_mat, Vector3(0, 1.4, 0))
	staff_light = OmniLight3D.new()
	staff_light.light_color = ORB_BASE
	staff_light.light_energy = 1.1
	staff_light.omni_range = 6.0
	staff_light.position = Vector3(0, 1.4, 0)
	staff_pivot.add_child(staff_light)


func _input_locked() -> bool:
	return main != null and (main.controls_locked or cinematic_active)


func _unhandled_input(event: InputEvent) -> void:
	if main != null and main.demo_mode:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _input_locked():
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * SENS
		pitch = clampf(pitch - mm.relative.y * SENS, -1.1, 0.55)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _input_locked():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if main == null:
		return
	var locked: bool = main.controls_locked or cinematic_active
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var iv := Vector2.ZERO
	if not locked and captured:
		iv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := global_transform.basis * Vector3(iv.x, 0.0, iv.y)
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()

	var pw = main.powers
	if not locked and captured and pw != null:
		if Input.is_action_just_pressed("power_void"):
			pw.try_void()
		if Input.is_action_just_pressed("power_purple"):
			pw.start_charge()
		if Input.is_action_just_released("power_purple"):
			pw.end_charge()
		if Input.is_action_just_pressed("power_attract"):
			pw.try_attract()
		if Input.is_action_just_pressed("power_repel"):
			pw.try_repel()
		if Input.is_action_just_pressed("power_meteor"):
			pw.try_meteor()

	if dash_cd > 0.0:
		dash_cd = maxf(dash_cd - delta, 0.0)
	if not locked and captured and Input.is_action_just_pressed("dash") and dash_cd <= 0.0:
		dash_dir = dir.normalized() if dir.length() > 0.1 else -global_transform.basis.z
		dash_dir.y = 0.0
		dash_dir = dash_dir.normalized()
		dash_t = DASH_TIME
		dash_cd = DASH_CD
		if main.sfx != null:
			main.sfx.play("dash", -2.0, randf_range(0.95, 1.08))
		add_fov_kick(12.0)
		if main.fx != null:
			main.fx.burst(global_position + Vector3(0, 0.9, 0), Color(0.68, 0.58, 1.0), 14, 3.5, 0.22, 0.45, 0.4)
		if dash_trail != null:
			dash_trail.emitting = true

	var on_floor := is_on_floor()
	if on_floor:
		jumps_used = 0
	if not locked and captured and Input.is_action_just_pressed("jump"):
		if on_floor or jumps_used < 2:
			velocity.y = JUMP_V
			jumps_used += 1
			if main.fx != null:
				main.fx.burst(global_position + Vector3(0, 0.15, 0), Color(0.75, 0.7, 1.0), 8, 2.6, 0.2, 0.35, 0.2)

	var charging: bool = pw != null and pw.charging
	var speed_mult := 0.42 if charging else 1.0
	if dash_t > 0.0:
		dash_t -= delta
		velocity.x = dash_dir.x * DASH_SPEED
		velocity.z = dash_dir.z * DASH_SPEED
		velocity.y = maxf(velocity.y, -1.5)
		if dash_t <= 0.0 and dash_trail != null:
			dash_trail.emitting = false
	else:
		var target := dir * WALK * speed_mult
		var acc := ACCEL if on_floor else AIR_ACCEL
		velocity.x = move_toward(velocity.x, target.x, acc * delta)
		velocity.z = move_toward(velocity.z, target.z, acc * delta)
		velocity.y -= GRAV * delta
		if on_floor and velocity.y < 0.0:
			velocity.y = -0.5

	move_and_slide()

	# limites do mundo
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > 110.0:
		flat = flat.normalized() * 110.0
		global_position.x = flat.x
		global_position.z = flat.y
		velocity.x *= 0.2
		velocity.z *= 0.2
	if global_position.y < -25.0:
		global_position = main.spawn_point
		velocity = Vector3.ZERO


func teleport(pos: Vector3, new_yaw: float, new_pitch: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	yaw = new_yaw
	pitch = new_pitch
	rotation.y = yaw
	jumps_used = 0


# ------------------------------------------------------------------ estado / efeitos

func add_fov_kick(v: float) -> void:
	fov_kick = clampf(fov_kick + v, -10.0, 34.0)


func add_shake(v: float) -> void:
	shake = minf(shake + v, 2.6)


func recoil(v: float) -> void:
	recoil_amt = clampf(recoil_amt + v, -0.1, 0.24)


func set_charge_fx(v: float) -> void:
	charge_fx = clampf(v, 0.0, 1.0)
	_target_staff_raise = 1.0 if charge_fx > 0.01 else 0.0
	var c := ORB_BASE.lerp(ORB_CHARGE, charge_fx)
	staff_orb_mat.emission = c
	staff_orb_mat.albedo_color = c
	staff_orb_mat.emission_energy_multiplier = 2.8 + charge_fx * 7.0
	staff_light.light_color = c
	staff_light.light_energy = 1.1 + charge_fx * 7.5
	staff_light.omni_range = 6.0 + charge_fx * 6.0


func staff_flash() -> void:
	recoil(0.05)
	staff_orb_mat.emission_energy_multiplier = 11.0


func staff_tip() -> Vector3:
	return staff_orb.global_position


func forward() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func aim_point(max_dist := 90.0) -> Vector3:
	var from := cam.global_position
	var d := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + d * max_dist, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return from + d * max_dist
	return hit.position


func aim_dir(from: Vector3, max_dist := 90.0) -> Vector3:
	var p := aim_point(max_dist)
	var d := p - from
	if d.length() < 1.2:
		d = -cam.global_transform.basis.z
	d = d.normalized()
	if d.dot(-cam.global_transform.basis.z) < 0.15:
		d = -cam.global_transform.basis.z
	return d


# ------------------------------------------------------------------ câmera cinematográfica

func start_cinematic(center: Vector3, radius: float, height: float, speed: float, look_offset := Vector3(0, 1.0, 0)) -> void:
	_cine_center = center
	_cine_radius = radius
	_cine_height = height
	_cine_speed = speed
	_cine_look_offset = look_offset
	if cinematic_active:
		cam.top_level = false
		cam.transform = Transform3D.IDENTITY
	_cine_from = cam.global_transform
	_cine_blend = 0.0
	_cine_t = 0.0
	_cine_exiting = false
	var rel := _cine_from.origin - center
	_cine_angle = atan2(rel.z, rel.x)
	cinematic_active = true
	cam.top_level = true


func end_cinematic(blend := 0.6) -> void:
	if not cinematic_active:
		return
	_cine_exiting = true
	_cine_exit_from = cam.global_transform
	_cine_exit_t = 0.0
	_cine_exit_dur = maxf(blend, 0.02)


func _blend_xf(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var qa := a.basis.get_rotation_quaternion()
	var qb := b.basis.get_rotation_quaternion()
	return Transform3D(Basis(qa.slerp(qb, k)), a.origin.lerp(b.origin, k))


func _orbit_xf(real_dt: float) -> Transform3D:
	_cine_t += real_dt
	_cine_angle += _cine_speed * real_dt
	var p := _cine_center + Vector3(cos(_cine_angle) * _cine_radius, _cine_height + sin(_cine_t * 0.7) * 0.8, sin(_cine_angle) * _cine_radius)
	var tgt := _cine_center + _cine_look_offset
	return Transform3D(Basis.IDENTITY, p).looking_at(tgt, Vector3.UP)


func _update_cinematic(real_dt: float) -> void:
	if _cine_exiting:
		_cine_exit_t += real_dt
		var k := clampf(_cine_exit_t / _cine_exit_dur, 0.0, 1.0)
		var ke := k * k * (3.0 - 2.0 * k)
		cam.global_transform = _blend_xf(_cine_exit_from, arm.global_transform, ke)
		if k >= 1.0:
			cinematic_active = false
			_cine_exiting = false
			cam.top_level = false
			cam.transform = Transform3D.IDENTITY
	else:
		_cine_blend = minf(_cine_blend + real_dt / 0.85, 1.0)
		var kb := _cine_blend * _cine_blend * (3.0 - 2.0 * _cine_blend)
		var desired := _orbit_xf(real_dt)
		cam.global_transform = _blend_xf(_cine_from, desired, kb)


# ------------------------------------------------------------------ processo visual

func _process(delta: float) -> void:
	if main == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	rotation.y = yaw

	# decaimentos
	fov_kick = lerpf(fov_kick, 0.0, 1.0 - exp(-delta * 5.5))
	recoil_amt = lerpf(recoil_amt, 0.0, 1.0 - exp(-delta * 7.0))
	shake = lerpf(shake, 0.0, 1.0 - exp(-delta * 3.0))

	# animação do mago
	var local_v := global_transform.basis.inverse() * velocity
	var speed2d := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and dash_t <= 0.0 and speed2d > 0.4:
		walk_phase += delta * (4.0 + speed2d * 1.25)
		_bob = lerpf(_bob, sin(walk_phase) * 0.05 * clampf(speed2d / WALK, 0.0, 1.1), 1.0 - exp(-delta * 14.0))
	else:
		_bob = lerpf(_bob, 0.0, 1.0 - exp(-delta * 8.0))
	model.position.y = _bob
	model.rotation.z = lerpf(model.rotation.z, clampf(-local_v.x * 0.012, -0.16, 0.16), 1.0 - exp(-delta * 8.0))
	model.rotation.x = lerpf(model.rotation.x, clampf(local_v.z * 0.012, -0.14, 0.14), 1.0 - exp(-delta * 8.0))
	staff_raise = lerpf(staff_raise, _target_staff_raise, 1.0 - exp(-delta * 11.0))
	staff_pivot.rotation.x = 0.15 - staff_raise * 1.15
	left_arm.rotation.x = 0.15 + staff_raise * 1.15
	var cape_target := 0.14 + clampf(speed2d / 12.0, 0.0, 1.0) * 0.8 + sin(Time.get_ticks_msec() * 0.004) * 0.04 + (0.25 if dash_t > 0.0 else 0.0)
	cape.rotation.x = lerpf(cape.rotation.x, cape_target, 1.0 - exp(-delta * 9.0))

	# câmera
	pivot.position = Vector3(0.42, 1.72 + _bob * 0.6, 0.0)
	pivot.rotation.x = pitch + recoil_amt
	var target_fov := BASE_FOV - charge_fx * 11.0 + fov_kick + clampf(speed2d - 7.0, 0.0, 9.0) * 0.55
	cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-delta * 9.0))

	if cinematic_active:
		_update_cinematic(real)

	var tms := Time.get_ticks_msec() * 0.001
	var sh := shake * shake
	var hoff := (sin(tms * 47.0) + sin(tms * 71.3 + 1.2) * 0.6) * 0.085 * sh
	var voff := (cos(tms * 53.0) + sin(tms * 67.1 + 0.7) * 0.6) * 0.075 * sh
	var roll := (sin(tms * 41.0 + 0.5) * 0.6 + sin(tms * 59.0) * 0.4) * 0.022 * sh
	if cinematic_active:
		cam.rotate_object_local(Vector3(0, 0, 1), roll)
	else:
		cam.rotation.z = roll
	cam.h_offset = hoff
	cam.v_offset = voff
