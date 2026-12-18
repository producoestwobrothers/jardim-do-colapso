class_name Demo
extends Node
## Modo demonstração (--demo): percorre os 5 poderes, tira prints em momentos-chave
## e encerra. Usado para validação visual automatizada do slice.
## Os prints são disparados por estado do jogo (tempo do domínio, fase da atração,
## tempo do meteoro, distância do orbe), não por relógio de parede — assim a captura
## de PNG (que custa ~0,25 s) não atrasa os momentos-chave.

var main: Node3D
var player: Player
var powers: Powers
var shot_dir := ""


func _ready() -> void:
	shot_dir = OS.get_environment("JARDIM_SHOTS")
	if shot_dir == "":
		shot_dir = ProjectSettings.globalize_path("res://capturas")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_start")


func _start() -> void:
	await _run()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _wait_until(cond: Callable, timeout := 14.0) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > int(timeout * 1000.0):
			break
		await get_tree().process_frame


func _shot(nname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := shot_dir.path_join(nname + ".png")
	img.save_png(path)
	var extra := ""
	if powers != null and powers.domain != null:
		extra = " domain_t=%.2f" % float(powers.domain.t)
	print("[demo] shot %s (%dx%d) t=%.1f fps=%d timescale=%.2f%s" % [nname, img.get_width(), img.get_height(), Time.get_ticks_msec() * 0.001, int(Engine.get_frames_per_second()), Engine.time_scale, extra])


# ------------------------------------------------------------------ condições de estado

func _purple_orb_far(min_dist: float) -> bool:
	if powers.purple_orbs.is_empty():
		return true
	var node = powers.purple_orbs[0]["node"]
	if not is_instance_valid(node):
		return true
	return player.global_position.distance_to((node as Node3D).global_position) >= min_dist


func _domain_t_ge(target_t: float) -> bool:
	return powers.domain == null or float(powers.domain["t"]) >= target_t


func _domain_gone() -> bool:
	return powers.domain == null


func _meteor_t_ge(target_t: float) -> bool:
	return powers.meteors.is_empty() or float(powers.meteors[0]["t"]) >= target_t


func _meteors_gone() -> bool:
	return powers.meteors.is_empty()


func _attract_travel_ge(target_t: float) -> bool:
	if powers.attract_orbs.is_empty():
		return true
	if String(powers.attract_orbs[0]["phase"]) != "travel":
		return true
	return float(powers.attract_orbs[0]["t"]) >= target_t


func _attract_pull_ge(target_t: float) -> bool:
	if powers.attract_orbs.is_empty():
		return true
	if String(powers.attract_orbs[0]["phase"]) != "pull":
		return true
	return float(powers.attract_orbs[0]["t"]) >= target_t


func _attract_gone() -> bool:
	return powers.attract_orbs.is_empty()


# ------------------------------------------------------------------ roteiro

func _run() -> void:
	player = main.player
	powers = main.powers
	print("[demo] inicio: jogador y=%.2f terreno=%.2f no_chao=%s" % [player.global_position.y, Util.height(player.global_position.x, player.global_position.z), str(player.is_on_floor())])
	await _wait(2.8)
	print("[demo] apos 2.8s: jogador y=%.2f terreno=%.2f no_chao=%s fps=%d" % [player.global_position.y, Util.height(player.global_position.x, player.global_position.z), str(player.is_on_floor()), int(Engine.get_frames_per_second())])
	await _shot("01_chegada")

	# ---------------------------------------------------------------- Colapso Púrpura (Ruínas Oeste)
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.515, -0.06)
	await _wait(1.0)
	powers.start_charge()
	await _wait(0.85)
	await _shot("02_colapso_carregando")
	await _wait(0.75)
	powers.end_charge()
	await _wait_until(func() -> bool: return _purple_orb_far(6.5), 2.0)
	await _shot("03_colapso_voo")
	await _wait(0.06)
	await _shot("04_colapso_voo2")
	await _wait(0.14)
	await _shot("05_colapso_voo3")
	await _wait(0.20)
	await _shot("06_colapso_impacto")
	await _wait(0.35)
	await _shot("07_colapso_impacto2")
	await _wait(1.0)
	await _shot("08_colapso_restos")
	await _wait(2.2)

	# ---------------------------------------------------------------- Vazio (ultimate) — vila
	player.teleport(Vector3(-0.5, Util.height(-0.5, -27.5) + 0.2, -27.5), 0.0, -0.05)
	await _wait(0.8)
	powers.try_void()
	await _wait(0.85)
	await _shot("09_vazio_abertura")
	await _wait_until(func() -> bool: return _domain_t_ge(1.45), 6.0)
	await _shot("10_vazio_dominio")
	await _wait_until(func() -> bool: return _domain_t_ge(2.35), 6.0)
	await _shot("11_vazio_succao")
	await _wait_until(func() -> bool: return _domain_t_ge(3.60), 6.0)
	await _shot("12_vazio_orbita")
	await _wait_until(func() -> bool: return _domain_t_ge(4.72), 6.0)
	await _shot("13_vazio_antes")
	await _wait_until(func() -> bool: return _domain_t_ge(5.20), 6.0)
	await _shot("14_vazio_colapso")
	await _wait_until(func() -> bool: return _domain_t_ge(5.50), 6.0)
	await _shot("15_vazio_explosao")
	await _wait_until(func() -> bool: return _domain_gone(), 5.0)
	await _wait(1.15)
	await _shot("16_vazio_depois")
	await _wait(2.2)

	# ---------------------------------------------------------------- Meteoro — torre + casas a leste
	player.teleport(Vector3(26.0, Util.height(26.0, -24.0) + 0.2, -24.0), -0.087, -0.115)
	await _wait(0.9)
	powers.try_meteor()
	await _wait_until(func() -> bool: return _meteor_t_ge(1.15), 5.0)
	await _shot("17_meteoro_caindo")
	await _wait_until(func() -> bool: return _meteor_t_ge(1.24), 5.0)
	await _shot("18_meteoro_quase")
	await _wait_until(func() -> bool: return _meteors_gone(), 5.0)
	await _wait(0.04)
	await _shot("19_meteoro_impacto")
	await _wait(0.22)
	await _shot("20_meteoro_explosao")
	await _wait(1.3)
	await _shot("21_meteoro_cratera")
	await _wait(2.6)

	# ---------------------------------------------------------------- Atração — jardim de flores gigantes
	player.teleport(Vector3(0.6, Util.height(0.6, 24.0) + 0.2, 24.0), 0.0, -0.07)
	await _wait(0.9)
	powers.try_attract()
	await _wait_until(func() -> bool: return _attract_travel_ge(0.30), 4.0)
	await _shot("22_atracao_orbe")
	await _wait_until(func() -> bool: return _attract_pull_ge(0.50), 4.0)
	await _shot("23_atracao_succao")
	await _wait_until(func() -> bool: return _attract_pull_ge(1.08), 4.0)
	await _shot("24_atracao_redemoinho")
	await _wait_until(func() -> bool: return _attract_gone(), 5.0)
	await _wait(0.10)
	await _shot("25_atracao_implosao")
	await _wait(0.25)
	await _shot("26_atracao_colapso")
	await _wait(0.45)
	await _shot("27_atracao_colapso2")
	await _wait(1.5)
	await _shot("28_atracao_depois")
	await _wait(1.8)

	# ---------------------------------------------------------------- Repulsão — Ruínas Leste
	player.teleport(Vector3(35.8, Util.height(35.8, 2.0) + 0.2, 2.0), -0.124, -0.12)
	await _wait(0.9)
	powers.try_repel()
	await _wait(0.10)
	await _shot("29_repulsao_onda")
	await _wait(0.24)
	await _shot("30_repulsao_estilhacos")
	await _wait(0.60)
	await _shot("31_repulsao_depois")
	await _wait(1.6)

	# ---------------------------------------------------------------- Vista final (ponte → vila)
	var h_s := Util.height(0.0, -8.0)
	var h_n := Util.height(0.0, -24.5)
	var tb := (-10.5 + 8.0) / (-16.5)
	var deck_y := lerpf(h_s, h_n, tb) + 0.2 + 0.62 * sin(PI * tb)
	player.teleport(Vector3(0.8, deck_y + 0.25, -10.5), 0.0, -0.055)
	await _wait(2.0)
	await _shot("32_depois_do_colapso")
	var alive := 0
	for d in get_tree().get_nodes_in_group("destructible"):
		if is_instance_valid(d) and d.alive:
			alive += 1
	print("[demo] fim: estruturas vivas=%d de %d, fps=%d, timescale=%.2f, cinematic=%s, locked=%s, shards=%d" % [alive, main.total_destructibles, int(Engine.get_frames_per_second()), Engine.time_scale, str(player.cinematic_active), str(powers.locked), main.shards.size()])
	await _wait(0.3)
	get_tree().quit()
