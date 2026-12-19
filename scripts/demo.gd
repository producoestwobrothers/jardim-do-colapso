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


func _run() -> void:
	player = main.player
	powers = main.powers
	if main.camera_mode and main.camera_controls != null and main.camera_controls.demo_source:
		await _run_maos()
		return
	match powers.current_id:
		"corvo":
			await _run_corvo()
		"relampago":
			await _run_relampago()
		_:
			await _run_vazio()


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


# ------------------------------------------------------------------ roteiro Vazio

func _run_vazio() -> void:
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


# ------------------------------------------------------------------ helpers de estado por slot

func _ab_t_ge(idx: int, target_t: float) -> bool:
	var st: Dictionary = powers.ability_debug(idx)
	if st.is_empty() or not bool(st.get("active", false)):
		return true
	return float(st.get("t", 0.0)) >= target_t


func _wait_ab_t(idx: int, target_t: float, timeout := 6.0) -> void:
	await _wait_until(func() -> bool: return _ab_t_ge(idx, target_t), timeout)


func _orb_far(idx: int, min_dist: float) -> bool:
	var a = powers.ability(idx)
	if a == null:
		return true
	var arr: Array = a.orbs
	if arr.is_empty():
		return true
	var node = arr[0].get("node")
	if not is_instance_valid(node):
		return true
	return player.global_position.distance_to((node as Node3D).global_position) >= min_dist


func _orbs_empty(idx: int) -> bool:
	var a = powers.ability(idx)
	if a == null:
		return true
	return (a.orbs as Array).is_empty()


func _ab_gone(idx: int) -> bool:
	return not powers.ability_busy(idx)


func _final_line() -> void:
	var alive := 0
	for d in get_tree().get_nodes_in_group("destructible"):
		if is_instance_valid(d) and d.alive:
			alive += 1
	print("[demo] fim: estruturas vivas=%d de %d, fps=%d, timescale=%.2f, cinematic=%s, locked=%s, shards=%d, heroi=%s" % [alive, main.total_destructibles, int(Engine.get_frames_per_second()), Engine.time_scale, str(player.cinematic_active), str(powers.locked), main.shards.size(), powers.current_id])
	await _wait(0.3)
	get_tree().quit()


# ------------------------------------------------------------------ roteiro Corvo (20 capturas)

func _run_corvo() -> void:
	print("[demo] inicio (corvo): jogador y=%.2f terreno=%.2f no_chao=%s" % [player.global_position.y, Util.height(player.global_position.x, player.global_position.z), str(player.is_on_floor())])
	await _wait(2.8)
	await _shot("01_corvo_chegada")

	# ---------------------------------------------------------------- Genjutsu dos Corvos — vila (casa do centro)
	player.teleport(Vector3(-0.5, Util.height(-0.5, -27.5) + 0.2, -27.5), 0.0, -0.05)
	await _wait(0.85)
	powers.press_slot(2)
	await _wait_ab_t(2, 0.62, 4.0)
	await _shot("02_genjutsu_marca")
	await _wait_ab_t(2, 1.24, 4.0)
	await _shot("03_genjutsu_rasgo")
	await _wait_until(func() -> bool: return _ab_gone(2), 6.0)
	await _wait(0.5)
	await _shot("04_genjutsu_depois")
	await _wait(0.9)

	# ---------------------------------------------------------------- Chama Negra — vila leste (casa + barraca)
	player.teleport(Vector3(7.0, Util.height(7.0, -27.0) + 0.2, -27.0), 0.0, -0.06)
	await _wait(0.85)
	powers.press_slot(3)
	await _wait_ab_t(3, 0.62, 4.0)
	await _shot("05_chama_zona")
	await _wait_ab_t(3, 1.55, 4.0)
	await _shot("06_chama_pulso")
	await _wait_until(func() -> bool: return _ab_gone(3), 6.0)
	await _wait(0.06)
	await _shot("07_chama_cratera")
	await _wait(1.2)

	# ---------------------------------------------------------------- Clones de Corvos — jardim de flores gigantes
	player.teleport(Vector3(0.6, Util.height(0.6, 24.0) + 0.2, 24.0), 0.0, -0.07)
	await _wait(0.95)
	powers.press_slot(4)
	await _wait_ab_t(4, 0.24, 4.0)
	await _shot("08_clones_avanco")
	await _wait_until(func() -> bool: return int(powers.ability_debug(4).get("vivos", 0)) <= 2, 4.0)
	await _wait(0.03)
	await _shot("09_clones_impacto")
	await _wait_until(func() -> bool: return _ab_gone(4), 4.0)
	await _wait(0.05)
	await _shot("10_clones_fim")
	await _wait(1.2)

	# ---------------------------------------------------------------- Bola de Fogo — Ruínas Oeste
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.515, -0.06)
	await _wait(0.95)
	powers.press_slot(1)
	await _wait(0.72)
	await _shot("11_fogo_carregando")
	await _wait(0.55)
	powers.release_slot(1)
	await _wait_until(func() -> bool: return _orb_far(1, 6.5), 2.5)
	await _shot("12_fogo_voo")
	await _wait_until(func() -> bool: return _orbs_empty(1), 3.0)
	await _wait(0.03)
	await _shot("13_fogo_impacto")
	await _wait(0.45)
	await _shot("14_fogo_restos")
	await _wait(1.5)

	# ---------------------------------------------------------------- Avatar Colossal — Ruínas Leste
	player.teleport(Vector3(36.0, Util.height(36.0, 14.0) + 0.2, 14.0), 0.0, -0.05)
	await _wait(1.0)
	powers.press_slot(0)
	await _wait_ab_t(0, 0.72, 5.0)
	await _shot("15_avatar_erguendo")
	await _wait_ab_t(0, 1.50, 5.0)
	await _shot("16_avatar_lamina")
	await _wait_ab_t(0, 1.74, 5.0)
	await _shot("17_avatar_impacto")
	await _wait_ab_t(0, 2.04, 5.0)
	await _shot("18_avatar_explosao")
	await _wait_until(func() -> bool: return _ab_gone(0), 6.0)
	await _wait(0.2)
	await _shot("19_avatar_cratera")
	await _wait(1.3)

	# ---------------------------------------------------------------- Vista final (ponte -> vila)
	var h_s := Util.height(0.0, -8.0)
	var h_n := Util.height(0.0, -24.5)
	var tb := (-10.5 + 8.0) / (-16.5)
	var deck_y := lerpf(h_s, h_n, tb) + 0.2 + 0.62 * sin(PI * tb)
	player.teleport(Vector3(0.8, deck_y + 0.25, -10.5), 0.0, -0.055)
	await _wait(2.0)
	await _shot("20_vista_final")
	await _final_line()


# ------------------------------------------------------------------ roteiro Relampago (18 capturas)

func _kunai_marks() -> int:
	return int(powers.ability_debug(1).get("marks", 0))


func _run_relampago() -> void:
	print("[demo] inicio (relampago): jogador y=%.2f terreno=%.2f no_chao=%s" % [player.global_position.y, Util.height(player.global_position.x, player.global_position.z), str(player.is_on_floor())])
	await _wait(2.8)
	await _shot("01_relampago_chegada")

	# ---------------------------------------------------------------- Kunai da Marca (1 disparo com ate 5 kunais) - vila
	var base := Vector3(-0.5, Util.height(-0.5, -27.5) + 0.2, -27.5)
	player.teleport(base, 0.0, -0.05)
	await _wait(0.85)
	# segura ate carregar 5/5 e solta: 5 kunais em leque num unico disparo
	powers.press_slot(1)
	await _wait(0.72)
	await _shot("02_kunai_carregando")
	await _wait_until(func() -> bool: return int(powers.ability_debug(1).get("count", 0)) >= 5, 2.5)
	await _wait(0.06)
	powers.release_slot(1)
	await _wait_until(func() -> bool: return _orb_far(1, 7.0), 2.5)
	await _shot("03_kunai_voo")
	await _wait_until(func() -> bool: return _kunai_marks() >= 5, 3.0)
	await _wait(0.12)
	print("[demo] kunai: 1 disparo, marcas=%d/5" % _kunai_marks())
	player.teleport(base, 0.0, -0.07)
	await _wait(0.4)
	await _shot("04_kunai_marca")
	await _wait(0.2)

	# ---------------------------------------------------------------- Teletransporte ate a marca mais proxima da mira
	# Mira na marca 2 (a de -0.5 rad, nao a ultima lancada): o blink deve escolher a mais proxima do ponto mirado.
	var mps: Array = powers.ability(1).mark_positions()
	var alvo: Vector3 = mps[1] if mps.size() > 1 else player.global_position
	var pivo := player.global_position + Vector3(0.0, 1.72, 0.0)
	var d_alvo := alvo - pivo
	player.teleport(base, atan2(-d_alvo.x, -d_alvo.z), atan2(d_alvo.y, Vector2(d_alvo.x, d_alvo.z).length()))
	await _wait(0.45)
	print("[demo] kunai mira na marca[1] em (%.1f, %.1f, %.1f)" % [alvo.x, alvo.y, alvo.z])
	powers.press_slot(2)
	await _wait(0.07)
	await _shot("05_blink_chegada")
	await _wait(0.42)
	await _shot("06_blink_cratera")
	await _wait(1.25)

	# ---------------------------------------------------------------- Lamina Relampago - Ruinas Oeste
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.515, -0.06)
	await _wait(0.95)
	powers.press_slot(3)
	await _wait(0.06)
	await _shot("07_lamina_corte")
	await _wait_until(func() -> bool: return _ab_gone(3), 2.0)
	await _wait(0.1)
	await _shot("08_lamina_depois")
	await _wait(1.2)

	# ---------------------------------------------------------------- Clones Relampago - jardim de flores gigantes
	player.teleport(Vector3(0.6, Util.height(0.6, 24.0) + 0.2, 24.0), 0.0, -0.07)
	await _wait(0.95)
	powers.press_slot(4)
	await _wait_ab_t(4, 0.3, 3.0)
	await _shot("09_clones_avanco")
	await _wait_until(func() -> bool: return int(powers.ability_debug(4).get("vivos", 0)) <= 1, 4.0)
	await _wait(0.02)
	await _shot("10_clones_cortes")
	await _wait_until(func() -> bool: return _ab_gone(4), 4.0)
	await _wait(0.06)
	await _shot("11_clones_fim")
	await _wait(1.2)

	# ---------------------------------------------------------------- Redemoinho Relampago - Ruinas Leste
	player.teleport(Vector3(36.0, Util.height(36.0, 14.0) + 0.2, 14.0), 0.0, -0.05)
	await _wait(1.0)
	powers.press_slot(0)
	await _wait_ab_t(0, 0.5, 4.0)
	await _shot("12_redemoinho_marca")
	await _wait_ab_t(0, 0.72, 4.0)
	await _shot("13_redemoinho_golpe")
	await _wait_ab_t(0, 1.78, 4.0)
	await _shot("14_redemoinho_golpes")
	await _wait_ab_t(0, 2.52, 4.0)
	await _shot("15_redemoinho_trovao")
	await _wait_until(func() -> bool: return _ab_gone(0), 6.0)
	await _wait(0.22)
	await _shot("16_redemoinho_cratera")
	await _wait(1.3)

	# ---------------------------------------------------------------- Vista final (ponte -> vila)
	var h_s := Util.height(0.0, -8.0)
	var h_n := Util.height(0.0, -24.5)
	var tb := (-10.5 + 8.0) / (-16.5)
	var deck_y := lerpf(h_s, h_n, tb) + 0.2 + 0.62 * sin(PI * tb)
	player.teleport(Vector3(0.8, deck_y + 0.25, -10.5), 0.0, -0.055)
	await _wait(2.0)
	await _shot("17_vista_ponte")

	# ---------------------------------------------------------------- Vista secundaria (posto da torre)
	player.teleport(Vector3(26.0, Util.height(26.0, -24.0) + 0.2, -24.0), -0.087, -0.115)
	await _wait(1.2)
	await _shot("18_vista_torre")
	await _final_line()


# ------------------------------------------------------------------ roteiro modo câmera (--demo=maos)

## Mãos/rosto sintéticos com a mesma geometria do tracker (HandPoseBuilder),
## passando pelo mesmo caminho do modo câmera (CameraControls.demo_step →
## HandFeatures → GestureEngine → Powers.press/release/abort_slot → habilidades).
## Assim a demo prova o mapeamento gesto → slot sem depender de webcam.

const MR_DT := 1.0 / 30.0

var _mr_sim := 0.0
var _mr_yaw := 0.0
var _mr_pitch := 0.53


func _mr_hand(pose: String, center: Vector2, scale: float, angle := 0.0, mirror := false) -> Dictionary:
	return HandPoseBuilder.to_tracker(HandPoseBuilder.build(pose, center, scale, angle, mirror))


func _mr_face() -> Dictionary:
	var fw := 0.24
	var fh := 0.34
	var mx := 0.6667
	var fy := 0.18
	var cy := fy + fh
	var chy := (fy + cy) * 0.5
	return {
		"ok": 1,
		"k": [
			[mx, fy],
			[mx, cy],
			[mx - fw * 0.5, chy],
			[mx + fw * 0.5, chy],
			[mx + _mr_yaw * fw, fy + _mr_pitch * fh],
		],
	}


## Alimenta `dur` segundos simulados a 30 Hz no CameraControls, no ritmo do
## relógio de parede. `hands_fn(t)` devolve as mãos cruas no tempo local `t`.
func _mr_play(hands_fn: Callable, dur: float, yaw := 0.0, pitch := 0.53) -> void:
	_mr_yaw = yaw
	_mr_pitch = pitch
	var cc: CameraControls = main.camera_controls
	var steps := int(round(dur / MR_DT))
	var wall0 := Time.get_ticks_msec()
	for i in steps:
		var due := int(round(float(i) * MR_DT * 1000.0))
		while Time.get_ticks_msec() - wall0 < due:
			await get_tree().process_frame
		_mr_sim += MR_DT
		var t := float(i) * MR_DT
		var hands: Array = hands_fn.call(t)
		cc.demo_step(hands, _mr_face(), MR_DT)


func _mr_idle(_t: float) -> Array:
	return []


## Solta latches/trilhas (mãos somem por um instante) quando o jogo não está travado.
func _mr_settle(dur := 0.5) -> void:
	if powers.locked or player.cinematic_active:
		return
	await _mr_play(_mr_idle, dur)


func _attract_in_pull_ge(target_t: float) -> bool:
	if powers.attract_orbs.is_empty():
		return true
	var o: Dictionary = powers.attract_orbs[0]
	return String(o.get("phase", "")) == "pull" and float(o.get("t", 0.0)) >= target_t


func _run_maos() -> void:
	player = main.player
	powers = main.powers
	var cc: CameraControls = main.camera_controls
	_mr_sim = 0.0
	_mr_yaw = 0.0
	_mr_pitch = 0.53
	print("[demo] inicio (maos): camera_mode=%s estado=%d demo_source=%s" % [str(main.camera_mode), cc.state, str(cc.demo_source)])
	await _wait(0.5)

	# ---------------------------------------------------------------- abertura: overlay + calibração da cabeça
	await _mr_play(_mr_idle, 1.9, 0.0, 0.53)
	await _shot("01_maos_inicio")
	print("[demo] maos: inicio calibrada=%s guia=%s maos=%d" % [str(cc.head.calibrated), str(main.overlay.guide_on), cc.latest_hands.size()])

	# ---------------------------------------------------------------- cabeça = mira (gira a câmera)
	var yaw0 := player.yaw
	await _mr_play(_mr_idle, 0.9, 0.11, 0.53)
	var dyaw := player.yaw - yaw0
	print("[demo] maos: cabeca p/ direita dyaw=%.3f (yaw %.2f -> %.2f)" % [dyaw, yaw0, player.yaw])
	await _shot("02_cabeca_mira")
	await _mr_play(_mr_idle, 0.5, 0.0, 0.53)

	# ================================================================ VAZIO — 5 gestos = 5 técnicas
	# 1) DUAS MÃOS ABERTAS (segurar) -> slot 1 (índice 0) = VAZIO (domínio) — vila
	player.teleport(Vector3(-0.5, Util.height(-0.5, -27.5) + 0.2, -27.5), 0.0, -0.05)
	await _wait(0.85)
	var both := func(_t: float) -> Array:
		return [_mr_hand("open", Vector2(0.50, 0.60), 0.23, 0.12), _mr_hand("open", Vector2(0.81, 0.60), 0.23, -0.12)]
	await _mr_play(both, 0.30)
	await _shot("03_duas_maos_segurando")
	await _mr_play(both, 0.30)
	print("[demo] maos: duas maos -> gatilhos=%s domain=%s" % [str(cc.engine.trigger_count), str(powers.domain != null)])
	await _wait(0.72)
	await _shot("04_vazio_dominio")
	await _wait_until(func() -> bool: return _domain_t_ge(5.50), 6.5)
	await _shot("05_vazio_explosao")
	await _wait_until(func() -> bool: return _domain_gone(), 5.0)
	await _wait(1.2)
	await _mr_settle(0.45)

	# 2) PINÇA -> slot 3 (índice 2) = ATRAÇÃO — jardim de flores gigantes
	player.teleport(Vector3(0.6, Util.height(0.6, 24.0) + 0.2, 24.0), 0.0, -0.07)
	await _wait(0.9)
	var pinch := func(_t: float) -> Array:
		return [_mr_hand("pinch", Vector2(0.66, 0.60), 0.22)]
	await _mr_play(pinch, 0.75)
	print("[demo] maos: pinca -> gatilhos=%s attract=%s" % [str(cc.engine.trigger_count), str(not powers.attract_orbs.is_empty())])
	await _wait_until(func() -> bool: return _attract_in_pull_ge(0.50), 4.0)
	await _shot("06_pinca_atracao")
	await _wait_until(func() -> bool: return _attract_gone(), 5.0)
	await _wait(0.10)
	await _shot("07_pinca_atracao_colapso")
	await _wait(1.3)
	await _mr_settle(0.45)

	# 3) EMPURRÃO (palma no peito crescendo) -> slot 4 (índice 3) = REPULSÃO — ruínas leste
	player.teleport(Vector3(35.8, Util.height(35.8, 2.0) + 0.2, 2.0), -0.124, -0.12)
	await _wait(0.9)
	var push := func(t: float) -> Array:
		return [_mr_hand("open", Vector2(0.6667, 0.62), 0.20 * exp(1.45 * t))]
	await _mr_play(push, 0.50)
	print("[demo] maos: empurrao -> gatilhos=%s busy_slot4=%s" % [str(cc.engine.trigger_count), str(powers.ability_busy(3))])
	await _wait(0.02)
	await _shot("08_empurrao_repulsao")
	await _wait(0.24)
	await _shot("09_empurrao_estilhacos")
	await _wait(1.25)
	await _mr_settle(0.45)

	# 4) ARREMESSO (palma ao lado da cabeça descendo) -> slot 5 (índice 4) = METEORO — torre
	player.teleport(Vector3(26.0, Util.height(26.0, -24.0) + 0.2, -24.0), -0.087, -0.115)
	await _wait(0.9)
	var throw := func(t: float) -> Array:
		return [_mr_hand("open", Vector2(0.30, 0.14 + 1.30 * t), 0.22)]
	await _mr_play(throw, 0.40)
	print("[demo] maos: arremesso -> gatilhos=%s meteoro=%s" % [str(cc.engine.trigger_count), str(not powers.meteors.is_empty())])
	await _wait_until(func() -> bool: return _meteor_t_ge(1.15), 5.0)
	await _shot("10_arremesso_meteoro")
	await _wait_until(func() -> bool: return _meteors_gone(), 5.0)
	await _wait(0.04)
	await _shot("11_arremesso_meteoro_impacto")
	await _wait(1.5)
	await _mr_settle(0.45)

	# 5) PUNHO FECHADO (segurar) -> abrir a mão = slot 2 (índice 1) = COLAPSO — ruínas oeste
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.515, -0.06)
	await _wait(0.9)
	var fist := func(_t: float) -> Array:
		return [_mr_hand("fist", Vector2(0.66, 0.62), 0.22)]
	var open_hand := func(_t: float) -> Array:
		return [_mr_hand("open", Vector2(0.66, 0.62), 0.22)]
	await _mr_play(fist, 0.55)
	print("[demo] maos: punho -> gatilhos=%s charging_slot=%d" % [str(cc.engine.trigger_count), powers.charging_slot()])
	await _shot("12_punho_carregando")
	await _mr_play(open_hand, 0.32)
	print("[demo] maos: punho -> abrir -> orbs=%d" % powers.purple_orbs.size())
	await _wait_until(func() -> bool: return _purple_orb_far(6.5), 2.0)
	await _shot("13_punho_colapso_voo")
	await _wait(0.34)
	await _shot("14_punho_colapso_impacto")
	await _wait(1.8)
	await _mr_settle(0.40)

	# 6) PUNHO + MÃO SOME -> cancela a carga sem disparar (abort_slot)
	await _wait_until(func() -> bool: return powers.charging_slot() < 0 and powers.cooldown_of("purple") <= 0.0, 4.0)
	await _mr_play(fist, 0.50)
	print("[demo] maos: punho de novo -> charging_slot=%d" % powers.charging_slot())
	await _mr_play(_mr_idle, 0.70)
	print("[demo] maos: mao sumiu -> charging_slot=%d orbs=%d cancelamentos=%s" % [powers.charging_slot(), powers.purple_orbs.size(), str(cc.engine.abort_count)])
	await _shot("15_punho_mao_some_cancelou")
	await _wait(0.6)

	# ================================================================ CORVO — punho -> abrir = BOLA DE FOGO
	powers.set_character("corvo")
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.515, -0.06)
	await _wait(1.1)
	await _mr_play(fist, 0.55)
	print("[demo] maos: corvo punho -> kit=%s charging_slot=%d" % [powers.current_id, powers.charging_slot()])
	await _shot("16_corvo_fogo_carregando")
	await _mr_play(open_hand, 0.32)
	await _wait_until(func() -> bool: return _orb_far(1, 6.5), 2.5)
	await _shot("17_corvo_fogo_disparo")
	await _wait_until(func() -> bool: return _orbs_empty(1), 3.0)
	await _wait(0.03)
	await _shot("18_corvo_fogo_impacto")
	await _wait(1.2)
	await _mr_settle(0.45)

	# ================================================================ RELÂMPAGO — punho = KUNAI, pinça = TELEPORTE
	powers.set_character("relampago")
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.45, -0.07)
	await _wait(1.1)
	await _mr_play(fist, 0.50)
	await _shot("19_relampago_kunai_carregando")
	await _mr_play(open_hand, 0.32)
	print("[demo] maos: relampago punho -> kunai orbs=%d" % int(powers.ability_debug(1).get("orbs", 0)))
	await _wait_until(func() -> bool: return _kunai_marks() >= 1, 3.0)
	await _wait(0.15)
	await _shot("20_relampago_kunai_marca")
	# pinça -> slot 3 (índice 2) = TELETRANSPORTE até a marca
	player.teleport(Vector3(-20.0, Util.height(-20.0, -8.0) + 0.2, -8.0), 1.45, -0.07)
	var blink_from := player.global_position
	await _wait(0.35)
	await _mr_play(pinch, 0.26)
	print("[demo] maos: relampago pinca -> blink_active=%s moveu=%.1fm" % [str(bool(powers.ability_debug(2).get("active", false))), player.global_position.distance_to(blink_from)])
	await _wait(0.06)
	await _shot("21_relampago_pinca_blink")
	await _wait_until(func() -> bool: return _ab_gone(2), 3.0)
	await _wait(0.5)

	# ---------------------------------------------------------------- vista final (ponte -> vila) com o Vazio
	powers.set_character("vazio")
	var h_s := Util.height(0.0, -8.0)
	var h_n := Util.height(0.0, -24.5)
	var tb := (-10.5 + 8.0) / (-16.5)
	var deck_y := lerpf(h_s, h_n, tb) + 0.2 + 0.62 * sin(PI * tb)
	player.teleport(Vector3(0.8, deck_y + 0.25, -10.5), 0.0, -0.055)
	await _wait(1.4)
	await _mr_play(_mr_idle, 0.5, 0.0, 0.53)
	await _shot("22_vista_final")
	print("[demo] maos: resumo gatilhos=%s cancelamentos=%s calibrada=%s maos_frames=%d rosto_frames=%d" % [
		str(cc.engine.trigger_count), str(cc.engine.abort_count), str(cc.head.calibrated), cc.frames_with_hands, cc.frames_with_face])
	await _final_line()
