extends Node3D
## Cena principal do Jardim do Colapso: monta ambiente, mundo, mago, poderes,
## pós-processamento e HUD; também centraliza estilhaços, crateras e efeitos de câmera.

var world: World
var fx: FX
var sfx: Sfx
var player: Player
var powers: Powers
var hud: HUD
var post: PostFX

var spawn_point := Vector3(0.6, 0.8, 13.0)
var shards: Array = []
var _shard_root: Node3D
var rng := RandomNumberGenerator.new()
var controls_locked := false
var demo_mode := false
var total_destructibles := 0
var _hitstop_until := 0
var _slowmo_base := 1.0
var _debris_meshes: Array[Mesh] = []
var _debris_mat: StandardMaterial3D
const MAX_SHARDS := 165


func _ready() -> void:
	Engine.time_scale = 1.0
	rng.seed = 918273
	_setup_input()
	_setup_environment()
	fx = FX.new()
	fx.name = "FX"
	add_child(fx)
	sfx = Sfx.new()
	sfx.name = "SFX"
	add_child(sfx)
	world = World.new()
	world.name = "Mundo"
	world.main = self
	add_child(world)
	_shard_root = Node3D.new()
	_shard_root.name = "Estilhaços"
	add_child(_shard_root)
	spawn_point = Vector3(0.6, Util.height(0.6, 13.0) + 0.2, 13.0)
	player = Player.new()
	player.name = "Mago"
	player.main = self
	add_child(player)
	player.teleport(spawn_point, 0.0, -0.15)
	powers = Powers.new()
	powers.name = "Poderes"
	add_child(powers)
	powers.setup(self)
	_setup_debris()
	post = PostFX.new()
	post.name = "PosFX"
	add_child(post)
	post.cam = player.cam
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	total_destructibles = get_tree().get_nodes_in_group("destructible").size()
	hud.setup(self)
	var args := OS.get_cmdline_user_args()
	var demo_kit := ""
	for a in args:
		if a == "--demo":
			demo_mode = true
		elif a.begins_with("--demo="):
			demo_mode = true
			demo_kit = a.substr(7)
	if OS.has_environment("JARDIM_DEMO"):
		demo_mode = true
	if demo_mode:
		if demo_kit != "" and demo_kit != "vazio" and Characters.ORDER.has(demo_kit):
			powers.set_character(demo_kit)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var dm := Demo.new()
		dm.main = self
		dm.name = "Demo"
		add_child(dm)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------ entrada

func _setup_input() -> void:
	var key_actions := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_V],
		"dash": [KEY_SPACE],
		"fly_up": [KEY_SHIFT],
		"fly_down": [KEY_CTRL],
		"power_1": [KEY_1],
		"power_2": [KEY_2],
		"power_3": [KEY_3],
		"power_4": [KEY_4],
		"power_5": [KEY_5],
		"switch_char": [KEY_TAB],
		"reset": [KEY_R],
	}
	for act in key_actions:
		if InputMap.has_action(act):
			InputMap.erase_action(act)
		InputMap.add_action(act, 0.3)
		for kc in key_actions[act]:
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			InputMap.action_add_event(act, ev)
	for mo in [["basic_attack", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		var act_name: String = mo[0]
		if InputMap.has_action(act_name):
			InputMap.erase_action(act_name)
		InputMap.add_action(act_name, 0.3)
		var mb := InputEventMouseButton.new()
		mb.button_index = mo[1]
		InputMap.action_add_event(act_name, mb)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset") and not demo_mode:
		Engine.time_scale = 1.0
		get_tree().call_deferred("reload_current_scene")
	elif event.is_action_pressed("switch_char") and not demo_mode:
		powers.switch_character()


# ------------------------------------------------------------------ ambiente

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.15, 0.26, 0.62)
	sm.sky_horizon_color = Color(0.98, 0.63, 0.47)
	sm.sky_curve = 0.11
	sm.sky_energy_multiplier = 1.05
	sm.ground_bottom_color = Color(0.12, 0.1, 0.2)
	sm.ground_horizon_color = Color(0.86, 0.56, 0.5)
	sm.ground_curve = 0.06
	sm.sun_angle_max = 18.0
	sm.sun_curve = 0.08
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.62, 0.78)
	env.fog_light_energy = 0.55
	env.fog_density = 0.002
	env.fog_sky_affect = 0.12
	env.fog_aerial_perspective = 0.4
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.name = "Ambiente"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-31.0, -40.0, 0.0)
	sun.light_color = Color(1.0, 0.82, 0.66)
	sun.light_energy = 1.6
	sun.light_angular_distance = 0.8
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "LuzFria"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_color = Color(0.55, 0.62, 1.0)
	fill.light_energy = 0.35
	fill.shadow_enabled = false
	add_child(fill)


func _setup_debris() -> void:
	_debris_mat = Util.make_mat(Color(0.14, 0.08, 0.06), 0.95, 0.0, Color(1.0, 0.36, 0.08), 1.3)
	_debris_meshes = [Util.sphere(0.5, 7, 4), Util.sphere(0.72, 8, 4), Util.sphere(0.9, 7, 3)]


# ------------------------------------------------------------------ crateras


func add_crater(x: float, z: float, radius: float, depth: float) -> void:
	if world != null:
		world.add_crater(x, z, radius, depth)


# ------------------------------------------------------------------ tempo / câmera

func set_slowmo(v: float) -> void:
	_slowmo_base = v
	if _hitstop_until == 0:
		Engine.time_scale = v


func hitstop(scale: float, real_dur: float) -> void:
	_hitstop_until = Time.get_ticks_msec() + int(maxf(real_dur, 0.01) * 1000.0)
	Engine.time_scale = scale


func _process(_delta: float) -> void:
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = _slowmo_base


func kick(aberration: float, blur: float) -> void:
	if post != null:
		post.kick(aberration, blur)


func flash(color: Color, strength: float) -> void:
	if post != null:
		post.flash(color, strength)


func post_flash(color: Color, strength: float) -> void:
	flash(color, strength)


func screen_shock(world_pos: Vector3, strength: float, width := 0.07, dur := 0.6) -> void:
	if post != null:
		post.shock_at(world_pos, strength, width, dur)


func shake_from(pos: Vector3, amount: float, max_dist := 45.0) -> void:
	if player == null:
		return
	var dist := player.cam.global_position.distance_to(pos)
	var k := clampf(1.0 - dist / max_dist, 0.0, 1.0)
	player.add_shake(amount * k * (0.5 + 0.5 * k))


# ------------------------------------------------------------------ estilhaços

func spawn_shard(mesh: Mesh, mat: Material, gt: Transform3D, blast_origin: Vector3, force: float, upward: float, extra_vel: Vector3, spin: float) -> RigidBody3D:
	var sc := gt.basis.get_scale()
	var rot := gt.basis.orthonormalized()
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 3
	rb.mass = clampf(sc.length() * 0.85, 0.4, 6.5)
	rb.linear_damp = 0.06
	rb.angular_damp = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.scale = sc
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var ab := mesh.get_aabb()
	box.size = Vector3(maxf(ab.size.x * sc.x, 0.08), maxf(ab.size.y * sc.y, 0.08), maxf(ab.size.z * sc.z, 0.08))
	cs.shape = box
	cs.position = ab.get_center() * sc
	rb.add_child(cs)
	rb.transform = Transform3D(rot, gt.origin)
	_shard_root.add_child(rb)
	var dir := gt.origin - blast_origin
	if dir.length() < 0.25:
		dir = Vector3(rng.randf_range(-1.0, 1.0), 0.6, rng.randf_range(-1.0, 1.0))
	dir = dir.normalized()
	var f := force * rng.randf_range(0.5, 0.85)
	var v := dir * f + Vector3.UP * upward * force * rng.randf_range(0.25, 0.5) + extra_vel + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.0, 1.0), rng.randf_range(-1.0, 1.0)) * 1.6
	if v.length() > 42.0:
		v = v.normalized() * 42.0
	rb.linear_velocity = v
	rb.angular_velocity = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * (2.2 + spin * 3.0) * rng.randf_range(0.5, 1.2)
	rb.set_meta("age", 0.0)
	rb.set_meta("ttl", rng.randf_range(8.0, 12.0))
	shards.append(rb)
	while shards.size() > MAX_SHARDS:
		var old = shards.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return rb


func spawn_rock_debris(center: Vector3, count: int, force: float) -> void:
	for i in count:
		var mesh: Mesh = _debris_meshes[i % _debris_meshes.size()]
		var s := rng.randf_range(0.7, 1.35)
		var rot := Basis.from_euler(Vector3(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU)))
		var pos := center + Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(-0.5, 2.5), rng.randf_range(-2.5, 2.5))
		var gt := Transform3D(rot.scaled(Vector3.ONE * s), pos)
		spawn_shard(mesh, _debris_mat, gt, center - Vector3(0, 2.5, 0), force * rng.randf_range(0.75, 1.15), 1.15, Vector3.ZERO, 1.8)


func destroy_in_sphere(center: Vector3, radius: float, force: float, upward := 0.6, extra_vel := Vector3.ZERO, spin := 1.0) -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(d) or not d.alive:
			continue
		var bp: Vector3 = d.get_blast_point()
		if bp.distance_to(center) <= radius:
			d.shatter(self, center, force, upward, extra_vel, spin)
			n += 1
	return n


func blast_shards(center: Vector3, radius: float, force: float, upward: float, extra_vel := Vector3.ZERO) -> void:
	var r2 := radius * radius
	for rb in shards:
		if not is_instance_valid(rb):
			continue
		var pos: Vector3 = rb.global_position
		if pos.distance_squared_to(center) > r2:
			continue
		var dir := pos - center
		if dir.length() < 0.2:
			dir = Vector3.UP
		dir = dir.normalized()
		rb.sleeping = false
		var v: Vector3 = rb.linear_velocity + dir * force * rng.randf_range(0.65, 1.05) + Vector3.UP * force * upward * 0.4 + extra_vel
		if v.length() > 46.0:
			v = v.normalized() * 46.0
		rb.linear_velocity = v


func pull_shards(center: Vector3, radius: float, strength: float, swirl: float, absorb_r: float, dt: float, color: Color) -> void:
	for i in range(shards.size() - 1, -1, -1):
		var rb = shards[i]
		if not is_instance_valid(rb):
			shards.remove_at(i)
			continue
		var pos: Vector3 = rb.global_position
		var to_c: Vector3 = center - pos
		var dist := to_c.length()
		if dist > radius:
			continue
		rb.sleeping = false
		var dir := to_c / maxf(dist, 0.001)
		var tangent := Vector3(-dir.z, 0.0, dir.x) * swirl * clampf(dist / 6.0, 0.2, 1.0)
		var speed := strength * (0.55 + 0.45 * (1.0 - dist / radius))
		var target_v := dir * speed + tangent + Vector3(0, 1.2, 0)
		rb.linear_velocity = rb.linear_velocity.lerp(target_v, clampf(dt * 4.5, 0.0, 1.0))
		if absorb_r > 0.0 and dist < absorb_r:
			fx.burst(pos, color, 4, 5.0, 0.22, 0.4, 0.0)
			rb.queue_free()
			shards.remove_at(i)


func absorb_shards(center: Vector3, radius: float, color: Color) -> void:
	var r2 := radius * radius
	for i in range(shards.size() - 1, -1, -1):
		var rb = shards[i]
		if not is_instance_valid(rb):
			shards.remove_at(i)
			continue
		var pos: Vector3 = rb.global_position
		if pos.distance_squared_to(center) <= r2:
			fx.burst(pos, color, 4, 6.0, 0.22, 0.4, 0.0)
			rb.queue_free()
			shards.remove_at(i)


func _physics_process(delta: float) -> void:
	for i in range(shards.size() - 1, -1, -1):
		var rb = shards[i]
		if not is_instance_valid(rb):
			shards.remove_at(i)
			continue
		var age: float = float(rb.get_meta("age", 0.0)) + delta
		rb.set_meta("age", age)
		var pos: Vector3 = rb.global_position
		if age > float(rb.get_meta("ttl", 10.0)) or pos.y < -30.0 or absf(pos.x) > 190.0 or absf(pos.z) > 190.0:
			rb.queue_free()
			shards.remove_at(i)
