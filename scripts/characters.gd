class_name Characters
extends RefCounted
## Catalogo de personagens jogaveis e seus kits de 5 tecnicas.
## O Vazio preserva exatamente os 5 poderes originais; Corvo e Relampago sao
## inspirados em illusionista de corvos e ninja relampago, com nomes proprios.

const ORDER := ["vazio", "corvo", "relampago"]

const CATALOG := {
	"vazio": {
		"id": "vazio",
		"name": "Mago do Vazio",
		"short": "VAZIO",
		"theme": "Domínio, colapso e meteoros",
		"palette": {
			"robe": Color(0.17, 0.13, 0.36),
			"robe_dark": Color(0.1, 0.08, 0.22),
			"robe_accent": Color(0.3, 0.12, 0.52),
			"accent_glow": Color(0.35, 0.15, 0.6),
			"trim": Color(0.6, 0.42, 1.0),
			"trim_energy": 2.2,
			"skin": Color(0.93, 0.74, 0.6),
			"dark": Color(0.05, 0.045, 0.09),
			"gold": Color(0.96, 0.78, 0.32),
			"gold_energy": 0.4,
			"wood": Color(0.24, 0.15, 0.1),
			"eye": Color(0.55, 0.92, 1.0),
			"eye_energy": 4.0,
			"orb_base": Color(0.45, 0.85, 1.0),
			"orb_charge": Color(0.95, 0.42, 1.0),
			"aura": Color(0.72, 0.5, 1.0),
			"charge_ui": Color(1.0, 0.52, 0.92),
		},
		"slots": [
			{"id": "void", "name": "VAZIO", "hint": "Domínio", "color": Color(0.68, 0.58, 1.0), "cd": 15.0, "mode": "press"},
			{"id": "purple", "name": "COLAPSO", "hint": "Segure p/ carregar", "color": Color(1.0, 0.5, 0.9), "cd": 2.6, "mode": "hold"},
			{"id": "attract", "name": "ATRAÇÃO", "hint": "Implosão", "color": Color(0.36, 0.72, 1.0), "cd": 7.0, "mode": "press"},
			{"id": "repel", "name": "REPULSÃO", "hint": "Onda de choque", "color": Color(0.8, 0.62, 1.0), "cd": 5.0, "mode": "press"},
			{"id": "meteor", "name": "METEORO", "hint": "Impacto colossal", "color": Color(1.0, 0.62, 0.3), "cd": 10.0, "mode": "press"},
		],
	},
	"corvo": {
		"id": "corvo",
		"name": "Corvo",
		"short": "CORVO",
		"theme": "Corvos, chama negra e avatar colossal",
		"palette": {
			"robe": Color(0.075, 0.07, 0.11),
			"robe_dark": Color(0.035, 0.032, 0.052),
			"robe_accent": Color(0.38, 0.05, 0.08),
			"accent_glow": Color(0.66, 0.07, 0.1),
			"trim": Color(0.9, 0.14, 0.18),
			"trim_energy": 2.0,
			"skin": Color(0.9, 0.79, 0.72),
			"dark": Color(0.025, 0.022, 0.035),
			"gold": Color(0.72, 0.64, 0.58),
			"gold_energy": 0.15,
			"wood": Color(0.11, 0.09, 0.09),
			"eye": Color(1.0, 0.24, 0.22),
			"eye_energy": 4.2,
			"orb_base": Color(0.92, 0.22, 0.2),
			"orb_charge": Color(1.0, 0.5, 0.2),
			"aura": Color(1.0, 0.26, 0.2),
			"charge_ui": Color(1.0, 0.56, 0.26),
		},
		"slots": [
			{"id": "avatar", "name": "AVATAR COLOSSAL", "hint": "Constructo gigante", "color": Color(1.0, 0.36, 0.3), "cd": 16.0, "mode": "press"},
			{"id": "fireball", "name": "BOLA DE FOGO", "hint": "Segure p/ carregar", "color": Color(1.0, 0.58, 0.24), "cd": 3.0, "mode": "hold"},
			{"id": "genjutsu", "name": "GENJUTSU DOS CORVOS", "hint": "Marca e revoada", "color": Color(0.88, 0.24, 0.38), "cd": 8.0, "mode": "press"},
			{"id": "black_flame", "name": "CHAMA NEGRA", "hint": "Fogo que não apaga", "color": Color(0.8, 0.14, 0.24), "cd": 7.0, "mode": "press"},
			{"id": "clones", "name": "CLONES DE CORVOS", "hint": "3 clones espectrais", "color": Color(0.76, 0.36, 0.74), "cd": 6.0, "mode": "press"},
		],
	},
	"relampago": {
		"id": "relampago",
		"name": "Relâmpago",
		"short": "RELÂMPAGO",
		"theme": "Cortes instantâneos, kunai marcado e teletransporte",
		"palette": {
			"robe": Color(0.11, 0.15, 0.34),
			"robe_dark": Color(0.06, 0.08, 0.2),
			"robe_accent": Color(0.58, 0.4, 0.09),
			"accent_glow": Color(0.92, 0.68, 0.14),
			"trim": Color(1.0, 0.84, 0.26),
			"trim_energy": 2.4,
			"skin": Color(0.93, 0.78, 0.64),
			"dark": Color(0.045, 0.045, 0.075),
			"gold": Color(1.0, 0.82, 0.28),
			"gold_energy": 0.55,
			"wood": Color(0.16, 0.12, 0.1),
			"eye": Color(1.0, 0.9, 0.36),
			"eye_energy": 4.4,
			"orb_base": Color(1.0, 0.85, 0.3),
			"orb_charge": Color(1.0, 0.97, 0.72),
			"aura": Color(1.0, 0.86, 0.3),
			"charge_ui": Color(1.0, 0.9, 0.42),
		},
		"slots": [
			{"id": "whirl", "name": "REDEMOINHO RELÂMPAGO", "hint": "4 golpes + trovão", "color": Color(1.0, 0.86, 0.3), "cd": 15.0, "mode": "press"},
			{"id": "kunai", "name": "KUNAI DA MARCA", "hint": "Segure · 1 a 5 kunais", "color": Color(0.74, 0.84, 1.0), "cd": 6.0, "mode": "hold"},
			{"id": "blink", "name": "TELETRANSPORTE", "hint": "5 usos · depois 10 s", "color": Color(0.58, 0.9, 1.0), "cd": 10.0, "mode": "press"},
			{"id": "blade", "name": "LÂMINA RELÂMPAGO", "hint": "Corte em linha", "color": Color(1.0, 0.95, 0.5), "cd": 4.5, "mode": "press"},
			{"id": "clones_l", "name": "CLONES RELÂMPAGO", "hint": "3 cortes em sequência", "color": Color(0.86, 0.9, 1.0), "cd": 8.0, "mode": "press"},
		],
	},
}


static func get_character(id: String) -> Dictionary:
	if CATALOG.has(id):
		return CATALOG[id]
	return CATALOG["vazio"]


static func next_id(id: String) -> String:
	var idx := ORDER.find(id)
	if idx < 0:
		return ORDER[0]
	return ORDER[(idx + 1) % ORDER.size()]
