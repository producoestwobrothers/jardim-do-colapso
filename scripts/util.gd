class_name Util
extends RefCounted
## Funções e constantes compartilhadas do Jardim do Colapso.

const WATER_Y := -0.5


static func river_z(x: float) -> float:
	return -16.0 + 3.0 * sin(x * 0.045)


## Altura analítica do terreno (mesma lógica do shader, sem crateras).
static func height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var hills := smoothstep(38.0, 92.0, r)
	var h := 1.15 * sin(x * 0.045) * cos(z * 0.041) \
		+ 0.65 * sin((x * 0.7 + z * 0.6) * 0.06) \
		+ 0.4 * cos(x * 0.11 - z * 0.09)
	h = 0.55 + h * 0.16 + h * hills * 1.7 + smoothstep(75.0, 170.0, r) * 12.0
	var d := absf(z - river_z(x))
	var carve := 1.0 - smoothstep(0.6, 4.8, d)
	return h - 2.0 * carve


static func ground(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + lift, z)


static func make_mat(color: Color, rough := 0.85, metal := 0.0, emission := Color(0, 0, 0), emission_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


static func make_emissive(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


static func make_unshaded(color: Color, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	return m


static func make_billboard(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := make_unshaded(Color(1, 1, 1), energy)
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func mi(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, piece := false, nname := "") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.scale = scl
	if nname != "":
		m.name = nname
	if piece:
		m.set_meta("piece", true)
	parent.add_child(m)
	return m


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func sphere(r: float, seg := 14, rings := 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func cyl(top_r: float, bottom_r: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = h
	c.radial_segments = seg
	c.rings = 2
	return c


static func cone(r: float, h: float, seg := 10) -> CylinderMesh:
	return cyl(0.0, r, h, seg)


static func torus(inner_r: float, outer_r: float, rings := 32, rseg := 10) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = rseg
	return t


static func prism(size: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = size
	return p


static func quad(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q
