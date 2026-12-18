class_name MageModel
extends RefCounted
## Construtor procedural do mago. Aceita paleta por personagem e alpha fantasma
## (usado por clones espectrais e pelo avatar colossal).


static func _ghost(m: StandardMaterial3D, alpha: float) -> void:
	if alpha >= 0.999:
		return
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b, alpha)
	if m.emission_enabled:
		m.emission_energy_multiplier = m.emission_energy_multiplier * 1.35
	else:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.9


static func build(pal: Dictionary, ghost_alpha := 1.0) -> Dictionary:
	var robe := Util.make_mat(pal.get("robe", Color(0.17, 0.13, 0.36)), 0.8)
	var robe_dark := Util.make_mat(pal.get("robe_dark", Color(0.1, 0.08, 0.22)), 0.85)
	var robe_accent := Util.make_mat(
		pal.get("robe_accent", Color(0.3, 0.12, 0.52)), 0.8, 0.0,
		pal.get("accent_glow", Color(0.35, 0.15, 0.6)), 0.25
	)
	var trim := Util.make_emissive(pal.get("trim", Color(0.6, 0.42, 1.0)), float(pal.get("trim_energy", 2.2)))
	var skin := Util.make_mat(pal.get("skin", Color(0.93, 0.74, 0.6)), 0.7)
	var dark := Util.make_mat(pal.get("dark", Color(0.05, 0.045, 0.09)), 0.85)
	var gold := Util.make_mat(
		pal.get("gold", Color(0.96, 0.78, 0.32)), 0.35, 0.6,
		pal.get("gold", Color(0.96, 0.78, 0.32)), float(pal.get("gold_energy", 0.4))
	)
	var wood := Util.make_mat(pal.get("wood", Color(0.24, 0.15, 0.1)), 0.8)
	var eye_mat := Util.make_emissive(pal.get("eye", Color(0.55, 0.92, 1.0)), float(pal.get("eye_energy", 4.0)))
	for m in [robe, robe_dark, robe_accent, trim, skin, dark, gold, wood, eye_mat]:
		_ghost(m, ghost_alpha)

	var model := Node3D.new()
	# manto
	Util.mi(model, Util.cyl(0.27, 0.62, 1.25, 14), robe, Vector3(0, 0.68, 0))
	Util.mi(model, Util.torus(0.56, 0.68, 20, 6), trim, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.55, 1))
	# torso e ombros
	Util.mi(model, Util.cyl(0.3, 0.28, 0.52, 12), robe, Vector3(0, 1.42, 0))
	Util.mi(model, Util.sphere(0.35, 14, 8), robe_dark, Vector3(0, 1.62, 0), Vector3.ZERO, Vector3(1.18, 0.62, 0.86))
	Util.mi(model, Util.torus(0.27, 0.32, 18, 6), gold, Vector3(0, 1.27, 0), Vector3.ZERO, Vector3(1, 0.55, 0.82))
	Util.mi(model, Util.torus(0.2, 0.3, 16, 6), robe_accent, Vector3(0, 1.72, 0), Vector3.ZERO, Vector3(1, 0.6, 0.9))
	for sx: float in [-1.0, 1.0]:
		Util.mi(model, Util.sphere(0.17, 10, 6), robe_dark, Vector3(sx * 0.36, 1.64, 0), Vector3.ZERO, Vector3(1.15, 0.8, 1.0))
	# cabeça encapuzada
	Util.mi(model, Util.sphere(0.24, 16, 10), skin, Vector3(0, 1.88, -0.05))
	Util.mi(model, Util.sphere(0.31, 16, 10), robe_dark, Vector3(0, 1.95, 0.1), Vector3.ZERO, Vector3(1.08, 1.08, 1.02))
	Util.mi(model, Util.cone(0.14, 0.42, 8), robe_accent, Vector3(0, 2.25, 0.2), Vector3(0.45, 0, 0))
	Util.mi(model, Util.sphere(0.036, 8, 4), eye_mat, Vector3(0.085, 1.89, -0.275))
	Util.mi(model, Util.sphere(0.036, 8, 4), eye_mat, Vector3(-0.085, 1.89, -0.275))
	# pés
	Util.mi(model, Util.box(Vector3(0.19, 0.17, 0.32)), dark, Vector3(0.17, 0.085, -0.04))
	Util.mi(model, Util.box(Vector3(0.19, 0.17, 0.32)), dark, Vector3(-0.17, 0.085, -0.04))
	# braço direito (segura o cajado)
	Util.mi(model, Util.cyl(0.08, 0.1, 0.6, 8), robe, Vector3(0.44, 1.34, -0.05), Vector3(0.35, 0, 0.28))
	Util.mi(model, Util.sphere(0.085, 8, 5), skin, Vector3(0.52, 1.08, -0.14))
	# braço esquerdo articulado
	var left_arm := Node3D.new()
	left_arm.position = Vector3(-0.38, 1.62, 0.0)
	left_arm.rotation = Vector3(0.15, 0, -0.2)
	model.add_child(left_arm)
	Util.mi(left_arm, Util.cyl(0.08, 0.1, 0.6, 8), robe, Vector3(0, -0.3, 0))
	Util.mi(left_arm, Util.sphere(0.09, 8, 5), skin, Vector3(0, -0.64, 0))
	# capa
	var cape := Node3D.new()
	cape.position = Vector3(0, 1.66, 0.2)
	model.add_child(cape)
	Util.mi(cape, Util.prism(Vector3(0.98, 1.4, 0.08)), robe_accent, Vector3(0, -0.7, 0.03))
	Util.mi(cape, Util.box(Vector3(0.9, 0.06, 0.1)), trim, Vector3(0, -1.37, 0.03))
	# cajado
	var staff_pivot := Node3D.new()
	staff_pivot.position = Vector3(0.52, 1.5, -0.08)
	staff_pivot.rotation = Vector3(0.15, 0, -0.1)
	model.add_child(staff_pivot)
	Util.mi(staff_pivot, Util.cyl(0.032, 0.045, 2.15, 8), wood, Vector3(0, 0.25, 0))
	Util.mi(staff_pivot, Util.torus(0.13, 0.19, 16, 6), gold, Vector3(0, 1.32, 0))
	var orb_base: Color = pal.get("orb_base", Color(0.45, 0.85, 1.0))
	var staff_orb_mat := Util.make_emissive(orb_base, 3.0)
	_ghost(staff_orb_mat, ghost_alpha)
	var staff_orb := Util.mi(staff_pivot, Util.sphere(0.13, 14, 8), staff_orb_mat, Vector3(0, 1.4, 0))
	var staff_light := OmniLight3D.new()
	staff_light.light_color = orb_base
	staff_light.light_energy = 1.1 if ghost_alpha >= 0.999 else 0.0
	staff_light.omni_range = 6.0
	staff_light.position = Vector3(0, 1.4, 0)
	staff_pivot.add_child(staff_light)
	return {
		"root": model,
		"left_arm": left_arm,
		"cape": cape,
		"staff_pivot": staff_pivot,
		"staff_orb": staff_orb,
		"staff_orb_mat": staff_orb_mat,
		"staff_light": staff_light,
	}
