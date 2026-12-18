class_name VazioRepel
extends Ability
## REPULSÃO: onda de choque instantânea à frente do mago.


func press() -> void:
	if not can_use():
		return
	start_cooldown()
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
