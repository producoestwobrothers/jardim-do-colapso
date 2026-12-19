class_name Powers
extends Node3D
## Maestro dos kits: guarda o personagem atual, cria as 5 habilidades do kit,
## repassa input/ticks e expoe o estado para HUD, demo e compatibilidade.

const BASIC_ATTACK_SCRIPT := preload("res://scripts/basic_attack.gd")

const KIT_SCRIPTS := {
	"vazio": [
		"res://scripts/abilities/vazio_void.gd",
		"res://scripts/abilities/vazio_purple.gd",
		"res://scripts/abilities/vazio_attract.gd",
		"res://scripts/abilities/vazio_repel.gd",
		"res://scripts/abilities/vazio_meteor.gd",
	],
	"corvo": [
		"res://scripts/abilities/corvo_avatar.gd",
		"res://scripts/abilities/corvo_fireball.gd",
		"res://scripts/abilities/corvo_genjutsu.gd",
		"res://scripts/abilities/corvo_black_flame.gd",
		"res://scripts/abilities/corvo_clones.gd",
	],
	"relampago": [
		"res://scripts/abilities/relampago_whirl.gd",
		"res://scripts/abilities/relampago_kunai.gd",
		"res://scripts/abilities/relampago_blink.gd",
		"res://scripts/abilities/relampago_blade.gd",
		"res://scripts/abilities/relampago_clones.gd",
	],
}

var main: Node3D
var fx: FX
var sfx: Sfx
var player: Player
var rng := RandomNumberGenerator.new()
var current_id := "vazio"
var kit: Dictionary = {}
var _abilities: Array = []
var basic = null

# ------------------------------------------------------------------ getters de estado
var locked: bool:
	get:
		for a in _abilities:
			if a.locks_controls():
				return true
		return false

var charging: bool:
	get:
		return charging_slot() >= 0

var charge: float:
	get:
		var i := charging_slot()
		if i >= 0:
			return _abilities[i].charge_ratio()
		return 0.0

var domain: Variant:
	get:
		if current_id == "vazio" and _abilities.size() > 0:
			return _abilities[0].domain
		return null

var purple_orbs: Array:
	get:
		if current_id == "vazio" and _abilities.size() > 1:
			return _abilities[1].orbs
		return []

var attract_orbs: Array:
	get:
		if current_id == "vazio" and _abilities.size() > 2:
			return _abilities[2].orbs
		return []

var meteors: Array:
	get:
		if current_id == "vazio" and _abilities.size() > 4:
			return _abilities[4].meteors
		return []


func setup(m: Node3D) -> void:
	main = m
	fx = m.fx
	sfx = m.sfx
	player = m.player
	rng.seed = 1337
	basic = BASIC_ATTACK_SCRIPT.new()
	basic.name = "AtaqueBasico"
	add_child(basic)
	basic.setup(self, m)
	set_character("vazio")


func set_character(id: String, silent := false) -> void:
	if not Characters.CATALOG.has(id) or not KIT_SCRIPTS.has(id):
		id = "vazio"
	for a in _abilities:
		a.cancel()
	_abilities.clear()
	current_id = id
	kit = Characters.get_character(id)
	var scripts: Array = KIT_SCRIPTS[id]
	for i in scripts.size():
		var ab = load(scripts[i]).new()
		ab.setup(self, kit.slots[i])
		_abilities.append(ab)
	if player != null:
		player.apply_palette(kit.palette)
	if basic != null:
		basic.set_character(id)
	if main != null and main.post != null:
		for h in ["charge", "attract", "domain", "genjutsu", "avatar", "black_flame", "whirl"]:
			main.post.clear_hold(h)
	if main != null and main.hud != null and main.hud.has_method("set_kit"):
		main.hud.set_kit(kit)
	if not silent and main != null and main.hud != null:
		main.hud.banner(String(kit.short), String(kit.theme), kit.palette.trim)


func switch_character() -> void:
	if locked:
		return
	set_character(Characters.next_id(current_id))


func ability(i: int):
	if i < 0 or i >= _abilities.size():
		return null
	return _abilities[i]


func ability_debug(i: int) -> Dictionary:
	var a = ability(i)
	if a == null:
		return {}
	return a.debug_state()


func ability_busy(i: int) -> bool:
	var a = ability(i)
	return a != null and a.is_busy()


func cooldown_of(id: String) -> float:
	for a in _abilities:
		if a.id == id:
			return a.cd_left
	return 0.0


func charging_slot() -> int:
	for i in _abilities.size():
		if _abilities[i].is_charging():
			return i
	return -1


func charging_ratio() -> float:
	var i := charging_slot()
	if i >= 0:
		return _abilities[i].charge_ratio()
	return 0.0


func charging_text() -> String:
	var i := charging_slot()
	if i >= 0:
		return _abilities[i].charge_text()
	return ""


func status_text_of(id: String) -> String:
	for a in _abilities:
		if a.id == id:
			return a.status_text()
	return ""


# ------------------------------------------------------------------ input

func press_slot(i: int) -> void:
	var a = ability(i)
	if a == null:
		return
	if a.mode() == "hold":
		a.hold_start()
	else:
		a.press()


func release_slot(i: int) -> void:
	var a = ability(i)
	if a == null:
		return
	if a.mode() == "hold":
		a.hold_end()


## Cancela uma carga (mode "hold") sem disparar: usado quando o gesto se perde
## (mão some), a pose quebra, ou o jogo pausa/trava.
func abort_slot(i: int) -> void:
	var a = ability(i)
	if a == null:
		return
	if a.mode() != "hold":
		return
	if a.has_method("cancel_charge"):
		a.cancel_charge()
	elif a.is_charging():
		a.cancel()


# ------------------------------------------------------------------ ataque básico (botão esquerdo)

func attack_press() -> void:
	if basic != null:
		basic.press()


func attack_release() -> void:
	if basic != null:
		basic.release()


func basic_debug() -> Dictionary:
	if basic == null:
		return {}
	return basic.debug_state()


# Wrappers de compatibilidade (demo do Vazio e chamadas antigas)
func try_void() -> void:
	press_slot(0)


func start_charge() -> void:
	press_slot(1)


func end_charge() -> void:
	release_slot(1)


func try_attract() -> void:
	press_slot(2)


func try_repel() -> void:
	press_slot(3)


func try_meteor() -> void:
	press_slot(4)


# ------------------------------------------------------------------ ticks

func _process(delta: float) -> void:
	if main == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var dt_r := clampf(real, 0.0, 0.5)
	for a in _abilities:
		a.tick(delta, dt_r)


func _physics_process(delta: float) -> void:
	if main == null:
		return
	for a in _abilities:
		a.physics_tick(delta)
