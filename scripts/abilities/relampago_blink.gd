class_name RelampagoBlink
extends Ability
## TELETRANSPORTE: salta instantaneamente até a marca de kunai mais próxima
## do ponto mirado pela mira, deixando um rastro de relâmpago, um afterimage
## e um impacto em área. São 5 usos com recarga curta (1 s); depois do 5º
## uso, uma recarga longa (10 s) restaura os 5 usos.

const ACTIVE_T := 0.42
const BLAST_R := 4.4
const MAX_USES := 5
const SHORT_CD := 1.0
const LONG_CD := 10.0

var active := false
var t := 0.0
var uses_left := MAX_USES

var _ghost: Node3D = null
var _ghost_parts: Dictionary = {}


func is_busy() -> bool:
	return active


func debug_state() -> Dictionary:
	return {"active": active, "t": t, "uses": uses_left, "cd": cd_left}


func status_text() -> String:
	return "%d/%d" % [uses_left, MAX_USES]


func press() -> void:
	if active or not can_use():
		return
	var k = powers.ability(1)
	if k == null or not k.has_method("has_mark") or not k.has_mark():
		cd_left = 0.5
		main.hud.banner("SEM MARCA", "Lance kunais primeiro (slot 2)", Color(0.74, 0.84, 1.0))
		sfx.play("blast", -14.0, 1.6)
		return
	# 5 usos: recarga curta entre eles; o 5º dispara a recarga longa.
	uses_left = maxi(uses_left - 1, 0)
	cd_left = LONG_CD if uses_left <= 0 else SHORT_CD
	# A mira escolhe o destino: a marca mais próxima do ponto que a câmera aponta.
	var aim := player.aim_point(150.0)
	var mpos: Vector3 = k.consume_nearest_mark(aim)
	var tx := clampf(mpos.x, -94.0, 94.0)
	var tz := clampf(mpos.z, -94.0, 94.0)
	var gy := Util.height(tx, tz)
	var from := player.global_position
	var dest := Vector3(tx, gy + 0.25, tz)
	var from_c := from + Vector3(0.0, 1.15, 0.0)
	var dest_c := Vector3(tx, gy + 1.35, tz)
	var pal: Dictionary = powers.kit.palette

	# afterimage no ponto de partida
	_cleanup_ghost()
	_ghost_parts = MageModel.build(pal, 0.78)
	_ghost = _ghost_parts.root
	powers.add_child(_ghost)
	_ghost.global_position = from
	_ghost.rotation.y = player.global_rotation.y

	# teletransporte
	player.blink_to(dest)
	player.add_fov_kick(9.0)
	player.add_shake(0.32)

	# rastro e explosão de chegada
	fx.lightning(from_c, dest_c, Color(1.0, 0.9, 0.45), 0.22, 0.3, 0.9)
	fx.lightning(from_c + Vector3(0, 0.2, 0), dest_c + Vector3(0, 0.2, 0), Color(1.0, 0.98, 0.85), 0.1, 0.26, 1.2)
	fx.lightning(Vector3(tx, gy + 9.5, tz), dest_c, Color(0.9, 0.95, 1.0), 0.2, 0.28, 0.7)
	fx.lightning(Vector3(from.x, from.y + 7.5, from.z), from_c, Color(0.85, 0.92, 1.0), 0.14, 0.24, 0.7)
	fx.shockwave(Vector3(tx, gy + 0.3, tz), 6.6, Color(1.0, 0.9, 0.45), 0.45, 0.055)
	fx.shockwave(Vector3(tx, gy + 0.4, tz), 4.4, Color(0.9, 0.95, 1.0), 0.32, 0.04)
	fx.shockwave(Vector3(from.x, from.y + 0.25, from.z), 3.6, Color(0.86, 0.92, 1.0), 0.3, 0.045)
	fx.burst(dest_c, Color(1.0, 0.92, 0.5), 30, 15.0, 0.24, 0.5, 5.0)
	fx.burst(from_c, Color(0.86, 0.92, 1.0), 16, 9.0, 0.2, 0.4, 3.0)
	fx.dust(Vector3(tx, gy + 0.6, tz), 2.2, 20, 1.4, Color(0.7, 0.68, 0.6), 1.2)
	fx.dust(Vector3(from.x, from.y + 0.4, from.z), 1.5, 10, 1.1, Color(0.7, 0.68, 0.6), 0.9)
	fx.light_flash(dest_c, Color(1.0, 0.92, 0.5), 5.5, 18.0, 0.3)

	main.add_crater(tx, tz, 2.7, 1.15)
	var nd: int = main.destroy_in_sphere(dest_c, BLAST_R, 22.0, 0.8, Vector3.ZERO, 1.3)
	main.blast_shards(dest_c, 7.0, 18.0, 0.6, Vector3.ZERO)
	print("[teletransporte] de %s para %s (mira %.1f, %.1f; marcas restantes=%d) destruiu %d" % [str(from.snappedf(0.1)), str(dest.snappedf(0.1)), aim.x, aim.z, k.mark_count(), nd])

	sfx.play("dash", -2.0, 1.3)
	sfx.play("zap", 0.0, 1.1)
	sfx.play("impact", -5.0, 1.2)
	main.post_flash(Color(1.0, 0.94, 0.62), 0.12)
	main.kick(0.4, 0.24)
	main.screen_shock(dest_c, 0.55, 0.06, 0.42)

	active = true
	t = 0.0


func _tick(_delta: float, dt_r: float) -> void:
	if uses_left <= 0 and cd_left <= 0.0:
		uses_left = MAX_USES
	if not active:
		return
	t += dt_r
	if is_instance_valid(_ghost):
		_ghost.rotation.y += dt_r * 0.6
	if t >= ACTIVE_T:
		active = false
		_cleanup_ghost()


func _cleanup_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_ghost_parts = {}


func cancel() -> void:
	active = false
	_cleanup_ghost()
	_cleanup_holds()
