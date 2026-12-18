extends Node3D
## Ataque básico (botão esquerdo): cada personagem tem o seu disparo.
## Vazio: orbe púrpura médio. Corvo: pena sombria veloz. Relâmpago: faísca instantânea.

const ENERGY_SHADER := preload("res://shaders/energy.gdshader")
const CFG := {
	"vazio": {
		"interval": 0.34, "speed": 42.0, "life": 1.8, "radius": 0.30,
		"blast_r": 1.9, "force": 11.0, "shard_r": 3.2, "shard_force": 9.0,
		"trail": Color(0.74, 0.42, 1.0), "trail_scale": 0.85, "trail_amount": 46,
		"burst": Color(0.86, 0.6, 1.0), "flash": Color(0.82, 0.56, 1.0),
		"col_a": Color(0.18, 0.04, 0.4), "col_b": Color(0.78, 0.36, 1.0),
		"mesh": Vector3(0.3, 0.3, 0.3), "light_energy": 1.6, "light_range": 5.0,
		"sfx": "fireball", "sfx_db": -14.0, "pitch": 1.3, "fov_kick": 1.4, "shake": 0.05,
	},
	"corvo": {
		"interval": 0.27, "speed": 48.0, "life": 1.5, "radius": 0.24,
		"blast_r": 1.7, "force": 9.5, "shard_r": 2.8, "shard_force": 8.0,
		"trail": Color(0.95, 0.22, 0.18), "trail_scale": 0.7, "trail_amount": 36,
		"burst": Color(1.0, 0.4, 0.28), "flash": Color(1.0, 0.34, 0.26),
		"col_a": Color(0.16, 0.02, 0.03), "col_b": Color(0.95, 0.22, 0.16),
		"mesh": Vector3(0.28, 0.28, 0.95), "light_energy": 1.3, "light_range": 4.5,
		"sfx": "dash", "sfx_db": -13.0, "pitch": 1.25, "fov_kick": 1.4, "shake": 0.05,
	},
	"relampago": {
		"interval": 0.17, "range": 40.0,
		"blast_r": 1.6, "force": 9.0, "shard_r": 2.6, "shard_force": 7.5,
		"burst": Color(1.0, 0.9, 0.42), "flash": Color(1.0, 0.9, 0.45),
		"sfx": "zap", "sfx_db": -11.0, "pitch": 1.28, "fov_kick": 0.9, "shake": 0.035,
	},
}

var powers: Powers = null
var main: Node3D = null
var fx: FX = null
var sfx: Sfx = null
var player: Player = null
var rng := RandomNumberGenerator.new()

var character := "vazio"
var held := false
var cd_left := 0.0
var shots_fired := 0
var orbs: Array = []
var _ball_mesh: SphereMesh


func setup(p: Powers, m: Node3D) -> void:
	powers = p
	main = m
	fx = m.fx
	sfx = m.sfx
	player = m.player
	rng.seed = 5150
	_ball_mesh = Util.sphere(1.0, 18, 10)


func set_character(id: String) -> void:
	character = id if CFG.has(id) else "vazio"
	held = false
	cd_left = 0.0
	_cancel_orbs()


func press() -> void:
	if not _can_fire():
		return
	held = true
	if cd_left <= 0.0:
		_fire()


func release() -> void:
	held = false


func debug_state() -> Dictionary:
	return {"character": character, "held": held, "cd": cd_left, "projectiles": orbs.size(), "shots": shots_fired}


func _can_fire() -> bool:
	return powers != null and main != null and player != null and not powers.locked and not main.controls_locked and not player.cinematic_active


func _cancel_orbs() -> void:
	for o in orbs:
		var node = o.get("node")
		if is_instance_valid(node):
			node.queue_free()
	orbs.clear()


func _process(delta: float) -> void:
	if main == null or player == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var dt_r := clampf(real, 0.0, 0.2)
	if cd_left > 0.0:
		cd_left = maxf(cd_left - dt_r, 0.0)
	if held and cd_left <= 0.0 and _can_fire():
		_fire()


func _fire() -> void:
	var cfg: Dictionary = CFG.get(character, CFG["vazio"])
	cd_left = float(cfg["interval"])
	shots_fired += 1
	var cfwd := -player.cam.global_transform.basis.z
	var aimp := player.aim_point(80.0)
	var probe := player.muzzle_pos(cfwd)
	var dir := (aimp - probe).normalized()
	if dir.length() < 0.01 or dir.dot(cfwd) < 0.3:
		dir = cfwd.normalized()
	var from := player.muzzle_pos(dir)
	if character == "relampago":
		_fire_spark(cfg, from, dir)
	else:
		_fire_projectile(cfg, from, dir)
	_fire_feedback(cfg, from)


func _fire_feedback(cfg: Dictionary, from: Vector3) -> void:
	var col: Color = cfg["flash"]
	player.staff_flash()
	player.add_fov_kick(float(cfg["fov_kick"]))
	player.add_shake(float(cfg["shake"]))
	if main.post != null:
		main.post_flash(col, 0.02)
	fx.burst(from, cfg["burst"], 4, 4.0, 0.13, 0.22, 1.0)
	sfx.play(String(cfg["sfx"]), float(cfg["sfx_db"]), float(cfg["pitch"]) * rng.randf_range(0.95, 1.06))


func _fire_projectile(cfg: Dictionary, from: Vector3, dir: Vector3) -> void:
	var node := Node3D.new()
	var up := Vector3.UP
	if absf(dir.dot(Vector3.UP)) > 0.97:
		up = Vector3.FORWARD
	node.transform = Transform3D(Basis.looking_at(dir, up), from)
	powers.add_child(node)
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = ENERGY_SHADER
	mat.set_shader_parameter("col_a", cfg["col_a"])
	mat.set_shader_parameter("col_b", cfg["col_b"])
	mat.set_shader_parameter("intensity", 2.5 if character == "vazio" else 2.2)
	mat.set_shader_parameter("spin", 3.6)
	mat.set_shader_parameter("turbulence", 2.7)
	mat.set_shader_parameter("alpha", 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = cfg["mesh"]
	node.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = cfg["flash"]
	light.light_energy = float(cfg["light_energy"])
	light.omni_range = float(cfg["light_range"])
	node.add_child(light)
	var trail := fx.make_trail(cfg["trail"], float(cfg["trail_scale"]), int(cfg["trail_amount"]))
	node.add_child(trail)
	trail.emitting = true
	orbs.append({
		"node": node, "vel": dir.normalized() * float(cfg["speed"]), "life": float(cfg["life"]),
		"radius": float(cfg["radius"]), "cfg": cfg, "kind": character,
	})


func _fire_spark(cfg: Dictionary, from: Vector3, dir: Vector3) -> void:
	var reach := float(cfg["range"])
	var endp := from + dir * reach
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, endp, 1)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		endp = hit.position
	fx.lightning(from, endp, Color(1.0, 0.88, 0.34), 0.12, 0.14, 0.38)
	fx.burst(endp, cfg["burst"], 8, 7.5, 0.14, 0.3, 3.0)
	_spark_impact(cfg, endp, dir)


func _spark_impact(cfg: Dictionary, pos: Vector3, dirv: Vector3) -> void:
	var gy := Util.height(pos.x, pos.z)
	var blast_r := float(cfg["blast_r"])
	var force := float(cfg["force"])
	main.destroy_in_sphere(pos, blast_r, force, 0.4, dirv * force * 0.2, 1.1)
	main.blast_shards(pos, float(cfg["shard_r"]), float(cfg["shard_force"]), 0.3, dirv * 1.4)
	if pos.y <= gy + 1.0:
		fx.shockwave(Vector3(pos.x, gy + 0.16, pos.z), 1.7, Color(1.0, 0.9, 0.42), 0.22, 0.03)
	sfx.play("impact", -18.0, rng.randf_range(1.1, 1.3))
	var k := clampf(1.0 - player.cam.global_position.distance_to(pos) / 45.0, 0.0, 1.0)
	if k > 0.0:
		player.add_shake(0.045 * k)
		player.add_fov_kick(0.7 * k)


func _physics_process(delta: float) -> void:
	if orbs.is_empty():
		return
	var dt := minf(delta, 0.05)
	for i in range(orbs.size() - 1, -1, -1):
		var o: Dictionary = orbs[i]
		var node: Node3D = o.node
		if not is_instance_valid(node):
			orbs.remove_at(i)
			continue
		var prev := node.global_position
		var vel: Vector3 = o.vel
		var next := prev + vel * dt
		node.global_position = next
		o.life = float(o.life) - dt
		var dirv := vel.normalized()
		var radius: float = o.radius
		var hit_node := false
		for d in get_tree().get_nodes_in_group("destructible"):
			if not is_instance_valid(d) or not d.alive:
				continue
			var bp: Vector3 = d.get_blast_point()
			if _seg_dist(bp, prev, next) <= radius + 1.05:
				_impact(o, bp, dirv)
				hit_node = true
				break
		var gy := Util.height(next.x, next.z)
		var done := hit_node or next.y < gy + radius * 0.35 or float(o.life) <= 0.0 or Vector2(next.x, next.z).length() > 175.0 or next.y < -30.0
		if done:
			if not hit_node:
				_impact(o, next, dirv)
			node.queue_free()
			orbs.remove_at(i)


func _impact(o: Dictionary, pos: Vector3, dirv: Vector3) -> void:
	var cfg: Dictionary = o.cfg
	var kind: String = o.kind
	var px := pos.x
	var pz := pos.z
	var gy := Util.height(px, pz)
	var cy := maxf(pos.y, gy + 0.45)
	var center := Vector3(px, cy + 0.5, pz)
	var blast_r := float(cfg["blast_r"])
	var force := float(cfg["force"])
	main.destroy_in_sphere(center, blast_r, force, 0.45, dirv * force * 0.2, 1.1)
	main.blast_shards(center, float(cfg["shard_r"]), float(cfg["shard_force"]), 0.35, dirv * 1.6)
	if kind == "vazio":
		fx.explosion(Vector3(px, gy + 1.2, pz), 1.6, Color(0.2, 0.05, 0.4), Color(0.86, 0.52, 1.0), gy)
		fx.shockwave(Vector3(px, gy + 0.22, pz), 2.3, Color(0.82, 0.55, 1.0), 0.32, 0.035)
		fx.burst(Vector3(px, cy + 0.2, pz), Color(0.86, 0.6, 1.0), 12, 8.0, 0.16, 0.4, 5.0)
	else:
		fx.feathers(Vector3(px, cy, pz), 0.8, 8, Color(0.06, 0.05, 0.08), 1.1, 4.2)
		fx.crow_burst(Vector3(px, cy, pz), Color(0.08, 0.06, 0.1), 4, 5.5, 0.55)
		fx.burst(Vector3(px, cy, pz), Color(1.0, 0.38, 0.28), 9, 7.5, 0.15, 0.36, 4.5)
		fx.shockwave(Vector3(px, gy + 0.22, pz), 2.0, Color(1.0, 0.32, 0.24), 0.28, 0.03)
	sfx.play("impact", -18.0, rng.randf_range(0.95, 1.2))
	var k := clampf(1.0 - player.cam.global_position.distance_to(center) / 45.0, 0.0, 1.0)
	if k > 0.0:
		player.add_shake(0.045 * k)


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
