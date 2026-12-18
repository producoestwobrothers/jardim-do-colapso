class_name Ability
extends RefCounted
## Base de uma tecnica de personagem. O maestro (powers.gd) repassa input,
## ticks e cooldowns. Cada skill concreta vive em um arquivo proprio.

const ENERGY_SHADER := preload("res://shaders/energy.gdshader")

var powers: Powers = null
var main: Node3D
var fx: FX
var sfx: Sfx
var player: Player
var tree: SceneTree
var rng := RandomNumberGenerator.new()
var def: Dictionary = {}
var id := ""
var cd_left := 0.0
var ball_mesh: SphereMesh
var _hold_fx_owner := ""


func setup(p: Powers, slot_def: Dictionary) -> void:
	powers = p
	main = p.main
	fx = p.fx
	sfx = p.sfx
	player = p.player
	tree = p.get_tree()
	def = slot_def
	id = String(slot_def.get("id", "skill"))
	rng.seed = hash(id) + 17
	ball_mesh = Util.sphere(1.0, 24, 12)
	_on_setup()


func _on_setup() -> void:
	pass


func mode() -> String:
	return String(def.get("mode", "press"))


func cooldown_total() -> float:
	return float(def.get("cd", 1.0))


func can_use() -> bool:
	return cd_left <= 0.05 and not powers.locked


func start_cooldown() -> void:
	cd_left = cooldown_total()


func tick(dt: float, dt_r: float) -> void:
	if cd_left > 0.0:
		cd_left = maxf(cd_left - dt_r, 0.0)
	_tick(dt, dt_r)


func _tick(_dt: float, _dt_r: float) -> void:
	pass


func physics_tick(dt: float) -> void:
	_physics_tick(dt)


func _physics_tick(_dt: float) -> void:
	pass


## Input: tecla/clique pressionado. Para skills "press".
func press() -> void:
	pass


## Input: inicio do carregamento. Para skills "hold".
func hold_start() -> void:
	pass


## Input: soltar a tecla. Para skills "hold".
func hold_end() -> void:
	pass


## Limpeza geral: troca de personagem, reset ou interrupcao.
func cancel() -> void:
	_cleanup_holds()


## Ativa no sentido de "em andamento" (usado por demos e HUD).
func is_busy() -> bool:
	return false


## Bloqueia controles e camera (cinematicas/ultimates).
func locks_controls() -> bool:
	return false


func is_charging() -> bool:
	return false


func charge_ratio() -> float:
	return 0.0


func charge_text() -> String:
	return "%d%%" % int(round(charge_ratio() * 100.0))


## Texto curto no canto do slot (ex.: usos restantes). Vazio = nada.
func status_text() -> String:
	return ""


func debug_state() -> Dictionary:
	return {"active": is_busy(), "t": 0.0}


func _cleanup_holds() -> void:
	if _hold_fx_owner != "" and main != null and main.post != null:
		main.post.clear_hold(_hold_fx_owner)
	_hold_fx_owner = ""


func hold_fx(owner: String, params: Dictionary) -> void:
	if main == null or main.post == null:
		return
	_hold_fx_owner = owner
	main.post.set_hold(owner, params)


# ------------------------------------------------------------------ helpers

func seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func aim_point(max_dist: float) -> Vector3:
	return player.aim_point(max_dist)


## Ponto no chao a uma distancia horizontal maxima na direcao da mira.
func flat_aim_ground(min_d: float, max_d: float, max_world_r := 100.0) -> Dictionary:
	var aim := player.aim_point(95.0)
	var pl := player.global_position
	var flat := Vector2(aim.x - pl.x, aim.z - pl.z)
	var dirh := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else player.forward()
	var dist := clampf(flat.length(), min_d, max_d)
	var tx := pl.x + dirh.x * dist
	var tz := pl.z + dirh.z * dist
	var rfl := Vector2(tx, tz)
	if rfl.length() > max_world_r:
		rfl = rfl.normalized() * max_world_r
		tx = rfl.x
		tz = rfl.y
		dirh = Vector3(tx - pl.x, 0.0, tz - pl.z).normalized()
	return {"dir": dirh, "dist": dist, "x": tx, "z": tz, "y": Util.height(tx, tz)}


## Esfera de energia (energia shader) com nucleo e luz; retorna nos e materiais.
func make_energy_ball(radius: float, col_a: Color, col_b: Color, core_a: Color, core_b: Color, light_col: Color, energy := 6.0, light_range := 14.0) -> Dictionary:
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = ball_mesh
	var mat := ShaderMaterial.new()
	mat.shader = ENERGY_SHADER
	mat.set_shader_parameter("col_a", col_a)
	mat.set_shader_parameter("col_b", col_b)
	mat.set_shader_parameter("intensity", 2.6)
	mat.set_shader_parameter("spin", 3.0)
	mat.set_shader_parameter("turbulence", 3.0)
	mat.set_shader_parameter("alpha", 1.0)
	mi.material_override = mat
	mi.scale = Vector3.ONE * radius
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	var core := MeshInstance3D.new()
	core.mesh = ball_mesh
	var cmat := ShaderMaterial.new()
	cmat.shader = ENERGY_SHADER
	cmat.set_shader_parameter("col_a", core_a)
	cmat.set_shader_parameter("col_b", core_b)
	cmat.set_shader_parameter("intensity", 3.4)
	cmat.set_shader_parameter("turbulence", 3.4)
	cmat.set_shader_parameter("alpha", 1.0)
	core.material_override = cmat
	core.scale = Vector3.ONE * radius * 0.45
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(core)
	var light := OmniLight3D.new()
	light.light_color = light_col
	light.light_energy = energy
	light.omni_range = light_range
	node.add_child(light)
	return {"node": node, "mat": mat, "core": core, "light": light}
