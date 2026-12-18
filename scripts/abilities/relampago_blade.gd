class_name RelampagoBlade
extends Ability
## LÂMINA RELÂMPAGO: corte instantâneo em linha na direção da mira, rasgando
## o chão e partindo tudo num corredor estreito.

const DUR := 0.46
const RANGE := 55.0
const HALF_W := 3.4

var active := false
var t := 0.0
var _dist := 0.0
var _hits := 0


func is_busy() -> bool:
	return active


func debug_state() -> Dictionary:
	return {"active": active, "t": t, "dist": _dist, "hits": _hits}


func press() -> void:
	if active or not can_use():
		return
	start_cooldown()
	var pl := player.global_position
	var aim := player.aim_point(150.0)
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), 8.0, RANGE)
	var ex := pl.x + dirh.x * dist
	var ez := pl.z + dirh.z * dist
	var rf := Vector2(ex, ez)
	if rf.length() > 94.0:
		rf = rf.normalized() * 94.0
		dirh = Vector3(rf.x - pl.x, 0.0, rf.y - pl.z).normalized()
		ex = rf.x
		ez = rf.y
		dist = Vector2(ex - pl.x, ez - pl.z).length()
	var gy := Util.height(ex, ez)
	var a := Vector3(pl.x + dirh.x * 1.1, Util.height(pl.x, pl.z) + 1.25, pl.z + dirh.z * 1.1)
	var b := Vector3(ex, gy + 1.1, ez)

	# corte: raios retos (feixe grosso + fio branco)
	fx.lightning(a, b, Color(1.0, 0.86, 0.34), 0.46, 0.36, 0.2)
	fx.lightning(a + Vector3(0, 0.16, 0), b + Vector3(0, 0.16, 0), Color(1.0, 0.98, 0.84), 0.2, 0.3, 0.46)
	fx.lightning(Vector3(a.x, a.y + 4.0, a.z), b, Color(0.9, 0.95, 1.0), 0.12, 0.24, 0.75)

	# chão rasgado ao longo da linha
	var craters := 4
	for i in craters:
		var k := (float(i) + 0.5) / float(craters)
		var px := lerpf(pl.x, ex, k)
		var pz := lerpf(pl.z, ez, k)
		var pgy := Util.height(px, pz)
		main.add_crater(px, pz, 2.0, 0.9)
		fx.dust(Vector3(px, pgy + 0.5, pz), 1.8, 14, 1.3, Color(0.72, 0.68, 0.58), 1.2)
		if i % 2 == 0:
			fx.shockwave(Vector3(px, pgy + 0.3, pz), 4.6, Color(1.0, 0.9, 0.45), 0.38, 0.045)
		fx.burst(Vector3(px, pgy + 0.8, pz), Color(1.0, 0.9, 0.48), 16, 12.0, 0.22, 0.5, 5.0)

	# destrói o que estiver no corredor
	var hits := 0
	for d in powers.get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(d) or not d.alive:
			continue
		var bp: Vector3 = d.get_blast_point()
		if seg_dist(bp, a, b) <= HALF_W:
			d.shatter(main, bp - dirh * 2.0, 21.0, 0.55, dirh * 11.0 + Vector3.UP * 3.2, 1.25)
			hits += 1
	main.blast_shards(b, 9.0, 16.0, 0.6, dirh * 4.0)
	main.blast_shards(Vector3(pl.x, pl.y + 1.0, pl.z) + dirh * dist * 0.5, 5.0, 10.0, 0.5, dirh * 3.0)

	fx.light_flash(a.lerp(b, 0.5), Color(1.0, 0.9, 0.45), 8.0, maxf(dist * 0.85, 16.0), 0.3)
	fx.light_flash(b, Color(1.0, 0.95, 0.7), 6.0, 18.0, 0.28)
	sfx.play("zap", 0.0, 0.95)
	sfx.play("dash", -3.0, 1.15)
	sfx.play("impact", -4.0, 1.1)
	main.post_flash(Color(1.0, 0.94, 0.6), 0.2)
	main.kick(0.5, 0.3)
	main.screen_shock(a.lerp(b, 0.5), 0.7, 0.06, 0.42)
	main.hitstop(0.08, 0.045)
	player.staff_flash()
	player.add_shake(0.3)
	player.add_fov_kick(7.0)
	print("[lamina_relampago] corte de %s a %s dist=%.1f destruiu %d" % [str(a.snappedf(0.1)), str(b.snappedf(0.1)), dist, hits])

	_dist = dist
	_hits = hits
	active = true
	t = 0.0


func _tick(_delta: float, dt_r: float) -> void:
	if not active:
		return
	t += dt_r
	if t >= DUR:
		active = false


func cancel() -> void:
	active = false
	_cleanup_holds()
