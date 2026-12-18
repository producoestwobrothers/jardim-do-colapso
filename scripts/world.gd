class_name World
extends Node3D
## Cenário procedural do Jardim do Colapso: terreno, rio, vila, moinho, torre,
## ruínas, jardim de flores gigantes, árvores, rochas e cobertura vegetal.

const MAX_CRATERS := 28
const GRASS_TARGET := 9000
const FLOWER_TARGET := 2600

const HOUSES := [
	[-19.5, -33.6, 0.06, 6.8, 5.2, 3.1, "roof_terracotta", "plaster_cream"],
	[-8.0, -36.0, -0.12, 6.2, 5.0, 3.0, "roof_violet", "plaster_yellow"],
	[6.5, -33.8, 0.1, 7.0, 5.4, 3.3, "roof_teal", "plaster_cream"],
	[18.0, -33.4, -0.08, 6.4, 5.2, 3.1, "roof_terracotta", "plaster_pink"],
	[-25.0, -44.5, 0.32, 6.0, 4.8, 2.9, "roof_blue", "plaster_cream"],
	[21.0, -45.5, 0.22, 6.8, 5.2, 3.2, "roof_terracotta", "plaster_yellow"],
	[1.5, -47.0, -0.04, 6.4, 5.0, 3.1, "roof_violet", "plaster_cream"],
]

var main: Node3D
var terrain_mat: ShaderMaterial
var craters: Array[Vector4] = []
var grass_mm: MultiMesh
var flower_mm: MultiMesh
var grass_xf: Array = []
var grass_pos: PackedVector3Array = PackedVector3Array()
var grass_alive: PackedByteArray = PackedByteArray()
var flower_xf: Array = []
var flower_pos: PackedVector3Array = PackedVector3Array()
var flower_alive: PackedByteArray = PackedByteArray()
var windmill_hub: Node3D
var clouds: Array[Node3D] = []
var blockers: Array[Vector3] = []
var flower_colors: Array[Color] = []
var mats: Dictionary = {}
var _mc: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 20261218
	_make_mats()
	_build_terrain()
	_build_water()
	_build_mountains()
	_build_clouds()
	_build_bridge()
	_build_village()
	_build_windmill()
	_build_tower()
	_build_ruins()
	_build_garden()
	_build_trees()
	_build_rocks()
	_build_ground_cover()
	_build_fireflies()


# ------------------------------------------------------------------ materiais

func _make_mats() -> void:
	mats.stone = Util.make_mat(Color(0.55, 0.53, 0.56), 0.95)
	mats.stone_dark = Util.make_mat(Color(0.32, 0.31, 0.37), 0.95)
	mats.stone_light = Util.make_mat(Color(0.72, 0.68, 0.64), 0.92)
	mats.plaster_cream = Util.make_mat(Color(0.94, 0.87, 0.72), 0.9)
	mats.plaster_pink = Util.make_mat(Color(0.9, 0.72, 0.7), 0.9)
	mats.plaster_yellow = Util.make_mat(Color(0.94, 0.84, 0.58), 0.9)
	mats.wood = Util.make_mat(Color(0.42, 0.27, 0.15), 0.85)
	mats.wood_dark = Util.make_mat(Color(0.24, 0.15, 0.1), 0.85)
	mats.wood_light = Util.make_mat(Color(0.6, 0.42, 0.25), 0.85)
	mats.roof_terracotta = Util.make_mat(Color(0.78, 0.32, 0.2), 0.8)
	mats.roof_violet = Util.make_mat(Color(0.4, 0.26, 0.6), 0.8)
	mats.roof_teal = Util.make_mat(Color(0.16, 0.44, 0.46), 0.8)
	mats.roof_blue = Util.make_mat(Color(0.22, 0.3, 0.56), 0.8)
	mats.roof_slate = Util.make_mat(Color(0.22, 0.22, 0.3), 0.8)
	mats.window = Util.make_emissive(Color(1.0, 0.8, 0.45), 2.2)
	mats.gold = Util.make_mat(Color(0.96, 0.78, 0.32), 0.35, 0.6, Color(0.9, 0.65, 0.2), 0.3)
	mats.cloth = Util.make_mat(Color(0.93, 0.88, 0.8), 0.9)
	mats.cloth_red = Util.make_mat(Color(0.74, 0.22, 0.25), 0.9)
	mats.cloth_violet = Util.make_mat(Color(0.42, 0.26, 0.62), 0.9)
	mats.cloth_teal = Util.make_mat(Color(0.18, 0.5, 0.52), 0.9)
	mats.leaf_green_dark = Util.make_mat(Color(0.12, 0.36, 0.16), 0.9)
	mats.leaf_green_mid = Util.make_mat(Color(0.2, 0.48, 0.2), 0.9)
	mats.leaf_green_light = Util.make_mat(Color(0.36, 0.62, 0.24), 0.9)
	mats.leaf_pink_a = Util.make_mat(Color(0.95, 0.55, 0.72), 0.85, 0.0, Color(0.95, 0.5, 0.7), 0.1)
	mats.leaf_pink_b = Util.make_mat(Color(1.0, 0.72, 0.82), 0.85, 0.0, Color(1.0, 0.65, 0.8), 0.1)
	mats.leaf_gold_a = Util.make_mat(Color(0.86, 0.5, 0.14), 0.9)
	mats.leaf_gold_b = Util.make_mat(Color(0.95, 0.68, 0.2), 0.9)
	mats.leaf_gold_c = Util.make_mat(Color(0.98, 0.84, 0.36), 0.9)
	mats.trunk = Util.make_mat(Color(0.33, 0.21, 0.13), 0.95)
	mats.rock = Util.make_mat(Color(0.44, 0.42, 0.46), 0.95)
	mats.rock_dark = Util.make_mat(Color(0.3, 0.29, 0.34), 0.95)
	mats.stem = Util.make_mat(Color(0.15, 0.45, 0.2), 0.85)
	mats.flower_center = Util.make_emissive(Color(1.0, 0.82, 0.35), 2.8)
	mats.petal_magenta = Util.make_mat(Color(0.96, 0.3, 0.74), 0.55, 0.0, Color(0.95, 0.3, 0.72), 0.55)
	mats.petal_cyan = Util.make_mat(Color(0.3, 0.82, 1.0), 0.55, 0.0, Color(0.3, 0.8, 1.0), 0.55)
	mats.petal_violet = Util.make_mat(Color(0.62, 0.4, 1.0), 0.55, 0.0, Color(0.6, 0.38, 1.0), 0.55)
	mats.petal_gold = Util.make_mat(Color(1.0, 0.78, 0.28), 0.55, 0.0, Color(1.0, 0.72, 0.25), 0.55)
	mats.petal_pink = Util.make_mat(Color(1.0, 0.62, 0.78), 0.55, 0.0, Color(1.0, 0.58, 0.75), 0.55)
	mats.cloud = Util.make_mat(Color(1.0, 0.93, 0.9), 1.0, 0.0, Color(1.0, 0.8, 0.75), 0.28)
	mats.mountain_a = Util.make_mat(Color(0.24, 0.27, 0.42), 1.0)
	mats.mountain_b = Util.make_mat(Color(0.32, 0.32, 0.5), 1.0)
	mats.mountain_snow = Util.make_mat(Color(0.86, 0.86, 0.96), 0.9, 0.0, Color(0.7, 0.72, 0.95), 0.2)


# ------------------------------------------------------------------ cache de malhas

func box_s(size: Vector3) -> BoxMesh:
	var k := "b|%s" % str(size)
	if not _mc.has(k):
		var m := BoxMesh.new()
		m.size = size
		_mc[k] = m
	return _mc[k]


func cyl_s(tr: float, br: float, h: float, seg := 12) -> CylinderMesh:
	var k := "c|%.3f|%.3f|%.3f|%d" % [tr, br, h, seg]
	if not _mc.has(k):
		var m := CylinderMesh.new()
		m.top_radius = tr
		m.bottom_radius = br
		m.height = h
		m.radial_segments = seg
		m.rings = 2
		_mc[k] = m
	return _mc[k]


func cone_s(r: float, h: float, seg := 10) -> CylinderMesh:
	return cyl_s(0.0, r, h, seg)


func sphere_s(r: float, seg := 14, rings := 8) -> SphereMesh:
	var k := "s|%.3f|%d|%d" % [r, seg, rings]
	if not _mc.has(k):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = seg
		m.rings = rings
		_mc[k] = m
	return _mc[k]


func prism_s(size: Vector3) -> PrismMesh:
	var k := "p|%s" % str(size)
	if not _mc.has(k):
		var m := PrismMesh.new()
		m.size = size
		_mc[k] = m
	return _mc[k]


func torus_s(inner_r: float, outer_r: float, rings := 24, rseg := 8) -> TorusMesh:
	var k := "t|%.3f|%.3f|%d|%d" % [inner_r, outer_r, rings, rseg]
	if not _mc.has(k):
		var m := TorusMesh.new()
		m.inner_radius = inner_r
		m.outer_radius = outer_r
		m.rings = rings
		m.ring_segments = rseg
		_mc[k] = m
	return _mc[k]


## Peça destrutível (meta "piece").
func pc(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, nname := "") -> MeshInstance3D:
	return Util.mi(parent, mesh, mat, pos, rot, scl, true, nname)


## Decoração que não vira estilhaço.
func deco(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, nname := "") -> MeshInstance3D:
	return Util.mi(parent, mesh, mat, pos, rot, scl, false, nname)


func _add_box_collider(parent: Node3D, size: Vector3, pos := Vector3.ZERO, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	_add_box_shape(body, size, pos, rot)
	return body


func _add_box_shape(body: StaticBody3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation = rot
	body.add_child(cs)
	return cs


# ------------------------------------------------------------------ terreno

func _terrain_color(x: float, z: float, h: float) -> Color:
	var r := sqrt(x * x + z * z)
	var n := 0.5 + 0.5 * sin(x * 0.19 + sin(z * 0.13) * 2.0) * cos(z * 0.17 - x * 0.05)
	var c := Color(0.29, 0.52, 0.2).lerp(Color(0.46, 0.63, 0.24), n)
	var t2 := 0.5 + 0.5 * sin(x * 0.07 - z * 0.09 + 1.3)
	c = c.lerp(Color(0.25, 0.5, 0.3), t2 * 0.4)
	var d_river := absf(z - Util.river_z(x))
	var sand := 1.0 - smoothstep(3.0, 6.6, d_river)
	c = c.lerp(Color(0.72, 0.63, 0.45), sand * 0.85)
	var hi := smoothstep(2.4, 6.5, h)
	c = c.lerp(Color(0.3, 0.35, 0.31), hi * 0.8)
	var far := smoothstep(70.0, 125.0, r)
	c = c.lerp(Color(0.22, 0.26, 0.4), far * 0.6)
	return c


func _build_terrain() -> void:
	var n := 200
	var half := 150.0
	var step := (half * 2.0) / float(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zi in n + 1:
		for xi in n + 1:
			var x := -half + xi * step
			var z := -half + zi * step
			var h := Util.height(x, z)
			var e := 0.9
			var nx := Util.height(x - e, z) - Util.height(x + e, z)
			var nz := Util.height(x, z - e) - Util.height(x, z + e)
			var nrm := Vector3(nx, 2.0 * e, nz).normalized()
			st.set_color(_terrain_color(x, z, h))
			st.set_normal(nrm)
			st.set_uv(Vector2(x, z) * 0.25)
			st.add_vertex(Vector3(x, h, z))
	for zi in n:
		for xi in n:
			var a := zi * (n + 1) + xi
			var b := a + 1
			var c := a + (n + 1)
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)
	var mesh := st.commit()
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = preload("res://shaders/terrain.gdshader")
	_push_craters()
	var mi := MeshInstance3D.new()
	mi.name = "Terreno"
	mi.mesh = mesh
	mi.material_override = terrain_mat
	add_child(mi)

	# Colisão por HeightMap (resolução 1 m, cobrindo [-120, 120]).
	var w := 241
	var data := PackedFloat32Array()
	data.resize(w * w)
	for zi in w:
		var z := float(zi - 120)
		for xi in w:
			data[zi * w + xi] = Util.height(float(xi - 120), z)
	var shape := HeightMapShape3D.new()
	shape.map_width = w
	shape.map_depth = w
	shape.map_data = data
	var body := StaticBody3D.new()
	body.name = "TerrenoColisao"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(360, 360)
	pm.subdivide_width = 48
	pm.subdivide_depth = 48
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Rio"
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0, Util.WATER_Y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_mountains() -> void:
	var count := 18
	for i in count:
		var ang := float(i) / float(count) * TAU + rng.randf_range(-0.12, 0.12)
		var r := rng.randf_range(198.0, 265.0)
		var R := rng.randf_range(42.0, 76.0)
		var H := rng.randf_range(58.0, 118.0)
		var mat: Material = mats.mountain_a if i % 2 == 0 else mats.mountain_b
		var base_y := -8.0
		var root := Node3D.new()
		root.position = Vector3(cos(ang) * r, 0, sin(ang) * r)
		add_child(root)
		var m := deco(root, cone_s(R, H, 8), mat, Vector3(0, base_y + H * 0.5, 0), Vector3(0, rng.randf_range(0, TAU), 0))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# pico secundário
		var m2 := deco(root, cone_s(R * 0.62, H * 0.68, 7), mat, Vector3(R * 0.55, base_y + H * 0.34, R * 0.2))
		m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if H > 80.0:
			var m3 := deco(root, cone_s(R * 0.34, H * 0.32, 8), mats.mountain_snow, Vector3(0, base_y + H - H * 0.16 + 0.6, 0))
			m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_clouds() -> void:
	for i in 10:
		var root := Node3D.new()
		root.position = Vector3(rng.randf_range(-220, 220), rng.randf_range(62, 92), rng.randf_range(-240, 160))
		add_child(root)
		clouds.append(root)
		var puffs := rng.randi_range(3, 5)
		for j in puffs:
			var s := rng.randf_range(7.0, 13.0)
			var off := Vector3(rng.randf_range(-12, 12), rng.randf_range(-1.5, 3.0), rng.randf_range(-6, 6))
			var m := deco(root, sphere_s(1.0, 12, 6), mats.cloud, off, Vector3.ZERO, Vector3(s * rng.randf_range(1.0, 1.5), s * 0.42, s))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------------ ponte

func _deck_y(t: float, h_s: float, h_n: float) -> float:
	return lerpf(h_s, h_n, t) + 0.2 + 0.62 * sin(PI * t)


func _build_bridge() -> void:
	var z_s := -8.0
	var z_n := -24.5
	var h_s := Util.height(0.0, z_s)
	var h_n := Util.height(0.0, z_n)
	var segs := 10
	var body := StaticBody3D.new()
	body.name = "PonteColisao"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var wood_a: Material = mats.wood_light
	var wood_b: Material = mats.wood
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var tm := (t0 + t1) * 0.5
		var z0 := lerpf(z_s, z_n, t0)
		var z1 := lerpf(z_s, z_n, t1)
		var y0 := _deck_y(t0, h_s, h_n)
		var y1 := _deck_y(t1, h_s, h_n)
		var zm := (z0 + z1) * 0.5
		var ym := (y0 + y1) * 0.5
		var seg_len := Vector2(z1 - z0, y1 - y0).length()
		var slope := atan2(y1 - y0, absf(z1 - z0))
		var mat: Material = wood_a if i % 2 == 0 else wood_b
		deco(self, box_s(Vector3(3.3, 0.18, seg_len + 0.06)), mat, Vector3(0, ym, zm), Vector3(slope, 0, 0))
		_add_box_shape(body, Vector3(3.3, 0.2, seg_len + 0.06), Vector3(0, ym - 0.02, zm), Vector3(slope, 0, 0))
	# vigas laterais
	for side: float in [-1.0, 1.0]:
		for i in segs:
			var t0b := float(i) / float(segs)
			var t1b := float(i + 1) / float(segs)
			var z0b := lerpf(z_s, z_n, t0b)
			var z1b := lerpf(z_s, z_n, t1b)
			var y0b := _deck_y(t0b, h_s, h_n)
			var y1b := _deck_y(t1b, h_s, h_n)
			var sl := atan2(y1b - y0b, absf(z1b - z0b))
			var x := side * 1.68
			deco(self, box_s(Vector3(0.16, 0.3, Vector2(z1b - z0b, y1b - y0b).length() + 0.08)), mats.wood_dark, Vector3(x, (y0b + y1b) * 0.5 - 0.16, (z0b + z1b) * 0.5), Vector3(sl, 0, 0))
			# corrimão
			deco(self, box_s(Vector3(0.1, 0.1, Vector2(z1b - z0b, y1b - y0b).length() + 0.1)), mats.wood, Vector3(x, (y0b + y1b) * 0.5 + 0.92, (z0b + z1b) * 0.5), Vector3(sl, 0, 0))
	# postes e lanternas
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var t := float(i) / 5.0
			var z := lerpf(z_s, z_n, t)
			var y := _deck_y(t, h_s, h_n)
			var x := side * 1.68
			deco(self, cyl_s(0.075, 0.1, 1.15, 6), mats.wood_dark, Vector3(x, y + 0.55, z))
			if i == 0 or i == 2 or i == 3 or i == 5:
				deco(self, sphere_s(0.16, 8, 5), mats.window, Vector3(x, y + 1.28, z))
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.72, 0.42)
				l.light_energy = 1.5
				l.omni_range = 7.5
				l.position = Vector3(x, y + 1.3, z)
				add_child(l)
	# pilares dentro do rio
	for zz: float in [-13.5, -18.5]:
		var tt := clampf((zz - z_s) / (z_n - z_s), 0.0, 1.0)
		var dy := _deck_y(tt, h_s, h_n)
		for side: float in [-1.0, 1.0]:
			var top := dy - 0.15
			var bottom := -2.0
			var hh := top - bottom
			deco(self, cyl_s(0.24, 0.3, hh, 8), mats.stone_dark, Vector3(side * 1.25, bottom + hh * 0.5, zz))
		deco(self, box_s(Vector3(3.3, 0.22, 0.28)), mats.wood_dark, Vector3(0, dy - 0.3, zz))


# ------------------------------------------------------------------ vila

func _build_village() -> void:
	for h in HOUSES:
		_make_house(h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7])
	_make_stall(-14.5, -30.9, 0.12, "cloth_red")
	_make_stall(11.8, -31.0, -0.1, "cloth_teal")
	_make_well(-3.6, -28.2)


func _make_stall(cx: float, cz: float, yaw: float, cloth_key: String) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "stall"
	d.position = Vector3(cx, gy - 0.05, cz)
	d.rotation.y = yaw
	d.center_offset = Vector3(0, 1.5, 0)
	add_child(d)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pc(d, box_s(Vector3(0.14, 2.5, 0.14)), mats.wood_dark, Vector3(sx * 1.45, 1.25, sz * 0.95))
	pc(d, box_s(Vector3(2.9, 0.16, 0.9)), mats.wood_light, Vector3(0, 0.98, 0.45))
	pc(d, box_s(Vector3(3.4, 0.16, 2.4)), mats[cloth_key], Vector3(0, 2.62, 0), Vector3(0.1, 0, 0))
	pc(d, box_s(Vector3(0.55, 0.42, 0.55)), mats.wood, Vector3(-0.9, 1.27, 0.4))
	pc(d, box_s(Vector3(0.55, 0.42, 0.55)), mats.wood, Vector3(-0.2, 1.27, 0.5))
	pc(d, box_s(Vector3(0.5, 0.36, 0.5)), mats.wood_dark, Vector3(0.75, 1.24, 0.38))
	d.extra_body = _add_box_collider(d, Vector3(3.2, 2.6, 2.1), Vector3(0, 1.3, 0))
	d.collect_parts()
	blockers.append(Vector3(cx, cz, 3.4))


func _make_well(cx: float, cz: float) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "well"
	d.position = Vector3(cx, gy - 0.05, cz)
	d.center_offset = Vector3(0, 1.0, 0)
	add_child(d)
	pc(d, cyl_s(1.05, 1.15, 1.0, 12), mats.stone, Vector3(0, 0.5, 0))
	pc(d, torus_s(0.86, 1.18, 18, 6), mats.stone_dark, Vector3(0, 1.02, 0))
	pc(d, box_s(Vector3(0.14, 2.3, 0.14)), mats.wood_dark, Vector3(-0.95, 1.9, 0))
	pc(d, box_s(Vector3(0.14, 2.3, 0.14)), mats.wood_dark, Vector3(0.95, 1.9, 0))
	pc(d, box_s(Vector3(2.3, 0.12, 0.12)), mats.wood_dark, Vector3(0, 3.0, 0))
	pc(d, prism_s(Vector3(2.7, 0.8, 1.9)), mats.roof_terracotta, Vector3(0, 3.5, 0))
	var body := _add_box_collider(d, Vector3(2.2, 1.1, 2.2), Vector3(0, 0.55, 0))
	d.extra_body = body
	d.collect_parts()
	blockers.append(Vector3(cx, cz, 2.6))


func _make_house(cx: float, cz: float, yaw: float, w: float, dep: float, wall_h: float, roof_key: String, wall_key: String) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "house"
	d.position = Vector3(cx, gy - 0.12, cz)
	d.rotation.y = yaw
	d.center_offset = Vector3(0, 0.7 + wall_h * 0.55, 0)
	add_child(d)
	var base_h := 0.7
	var wm: Material = mats[wall_key]
	# fundação
	pc(d, box_s(Vector3(w + 0.4, base_h + 0.7, dep + 0.4)), mats.stone_dark, Vector3(0, base_h * 0.5 - 0.35, 0))
	var wy := base_h + wall_h * 0.5
	# paredes
	pc(d, box_s(Vector3(w, wall_h, 0.28)), wm, Vector3(0, wy, dep * 0.5 - 0.14), Vector3.ZERO, Vector3.ONE, "parede_frente")
	pc(d, box_s(Vector3(w, wall_h, 0.28)), wm, Vector3(0, wy, -dep * 0.5 + 0.14), Vector3.ZERO, Vector3.ONE, "parede_fundo")
	pc(d, box_s(Vector3(0.28, wall_h, dep - 0.56)), wm, Vector3(w * 0.5 - 0.14, wy, 0), Vector3.ZERO, Vector3.ONE, "parede_direita")
	pc(d, box_s(Vector3(0.28, wall_h, dep - 0.56)), wm, Vector3(-w * 0.5 + 0.14, wy, 0), Vector3.ZERO, Vector3.ONE, "parede_esquerda")
	# telhado em duas águas
	var roof_h := 2.0 + w * 0.06
	var ry := base_h + wall_h
	var rm: Material = mats[roof_key]
	var rwidth := w + 1.0
	var half_d := (dep + 1.0) * 0.5
	pc(d, prism_s(Vector3(rwidth, roof_h, half_d * 0.54)), rm, Vector3(0, ry + roof_h * 0.5 - 0.06, half_d * 0.25), Vector3.ZERO, Vector3.ONE, "telhado_frente")
	pc(d, prism_s(Vector3(rwidth, roof_h, half_d * 0.54)), rm, Vector3(0, ry + roof_h * 0.5 - 0.06, -half_d * 0.25), Vector3.ZERO, Vector3.ONE, "telhado_fundo")
	# empenas
	pc(d, prism_s(Vector3(w, roof_h - 0.2, 0.22)), wm, Vector3(0, ry + roof_h * 0.5 - 0.12, dep * 0.5 - 0.11))
	pc(d, prism_s(Vector3(w, roof_h - 0.2, 0.22)), wm, Vector3(0, ry + roof_h * 0.5 - 0.12, -dep * 0.5 + 0.11))
	# chaminé
	pc(d, box_s(Vector3(0.62, 1.6, 0.62)), mats.stone_dark, Vector3(w * 0.26, ry + roof_h * 0.7, -dep * 0.2))
	pc(d, box_s(Vector3(0.82, 0.16, 0.82)), mats.stone, Vector3(w * 0.26, ry + roof_h * 0.7 + 0.88, -dep * 0.2))
	# porta
	var door_x := -w * 0.18
	pc(d, box_s(Vector3(1.0, 1.95, 0.14)), mats.wood_dark, Vector3(door_x, base_h + 0.975, dep * 0.5 + 0.03), Vector3.ZERO, Vector3.ONE, "porta")
	pc(d, box_s(Vector3(0.14, 2.1, 0.2)), mats.wood, Vector3(door_x - 0.57, base_h + 1.05, dep * 0.5 + 0.04))
	pc(d, box_s(Vector3(0.14, 2.1, 0.2)), mats.wood, Vector3(door_x + 0.57, base_h + 1.05, dep * 0.5 + 0.04))
	pc(d, box_s(Vector3(1.36, 0.16, 0.24)), mats.wood, Vector3(door_x, base_h + 2.12, dep * 0.5 + 0.05))
	# janela da frente
	var win_y := base_h + wall_h * 0.64
	var wx := w * 0.27
	pc(d, box_s(Vector3(0.78, 0.9, 0.1)), mats.window, Vector3(wx, win_y, dep * 0.5 + 0.045), Vector3.ZERO, Vector3.ONE, "janela_frente")
	pc(d, box_s(Vector3(0.07, 0.92, 0.14)), mats.wood, Vector3(wx, win_y, dep * 0.5 + 0.06))
	pc(d, box_s(Vector3(0.96, 0.14, 0.18)), mats.wood, Vector3(wx, win_y + 0.5, dep * 0.5 + 0.06))
	# janela lateral
	pc(d, box_s(Vector3(0.1, 0.9, 0.78)), mats.window, Vector3(w * 0.5 + 0.045, win_y, -dep * 0.1))
	pc(d, box_s(Vector3(0.14, 0.92, 0.07)), mats.wood, Vector3(w * 0.5 + 0.06, win_y, -dep * 0.1))
	pc(d, box_s(Vector3(0.18, 0.14, 0.96)), mats.wood, Vector3(w * 0.5 + 0.06, win_y + 0.5, -dep * 0.1))
	# pilares de canto (enxaimel)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pc(d, box_s(Vector3(0.24, wall_h + 0.06, 0.24)), mats.wood, Vector3(sx * (w * 0.5 - 0.04), wy, sz * (dep * 0.5 - 0.04)))
	var total_h := base_h + wall_h + roof_h * 0.56
	d.extra_body = _add_box_collider(d, Vector3(w + 0.35, total_h + 0.5, dep + 0.35), Vector3(0, total_h * 0.5 - 0.2, 0))
	d.collect_parts()
	blockers.append(Vector3(cx, cz, 6.9))


# ------------------------------------------------------------------ moinho

func _build_windmill() -> void:
	var cx := -11.5
	var cz := -48.8
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "windmill"
	d.position = Vector3(cx, gy - 0.15, cz)
	d.rotation.y = 0.38
	d.center_offset = Vector3(0, 6.6, 0)
	add_child(d)
	# base de pedra e corpo
	pc(d, cyl_s(2.5, 3.4, 4.8, 14), mats.stone, Vector3(0, 2.4, 0), Vector3.ZERO, Vector3.ONE, "moinho_base")
	pc(d, cyl_s(1.65, 2.4, 4.9, 14), mats.plaster_cream, Vector3(0, 7.2, 0), Vector3.ZERO, Vector3.ONE, "moinho_corpo")
	pc(d, torus_s(2.35, 2.86, 20, 6), mats.wood_dark, Vector3(0, 4.95, 0))
	pc(d, torus_s(1.72, 2.1, 20, 6), mats.wood_dark, Vector3(0, 9.55, 0))
	pc(d, cone_s(2.25, 2.7, 12), mats.roof_violet, Vector3(0, 10.95, 0), Vector3.ZERO, Vector3.ONE, "moinho_telhado")
	pc(d, box_s(Vector3(1.05, 1.95, 0.35)), mats.wood_dark, Vector3(0, 1.05, 3.0), Vector3(-0.13, 0, 0), Vector3.ONE, "moinho_porta")
	pc(d, box_s(Vector3(0.72, 0.86, 0.16)), mats.window, Vector3(0.0, 6.7, 2.02), Vector3(-0.14, 0, 0), Vector3.ONE, "moinho_janela")
	pc(d, box_s(Vector3(0.6, 0.75, 0.16)), mats.window, Vector3(1.25, 8.0, 1.6), Vector3(-0.1, 0.65, 0))

	# eixo (hub) com 4 pás
	var hub := Node3D.new()
	hub.name = "Eixo"
	hub.position = Vector3(0, 8.3, 2.3)
	d.add_child(hub)
	windmill_hub = hub
	deco(hub, sphere_s(0.72, 12, 6), mats.wood_dark, Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.62))
	pc(d, cyl_s(0.22, 0.22, 1.6, 8), mats.wood_dark, Vector3(0, 8.3, 1.55), Vector3(PI * 0.5, 0, 0))
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = float(i) * PI * 0.5 + 0.15
		hub.add_child(arm)
		pc(arm, box_s(Vector3(0.22, 5.6, 0.16)), mats.wood_dark, Vector3(0, 2.95, 0.08))
		pc(arm, box_s(Vector3(1.3, 3.9, 0.08)), mats.cloth, Vector3(0.78, 3.6, 0.1), Vector3.ZERO, Vector3.ONE, "pa")
		pc(arm, box_s(Vector3(1.38, 0.1, 0.12)), mats.wood, Vector3(0.78, 2.0, 0.11))
		pc(arm, box_s(Vector3(1.38, 0.1, 0.12)), mats.wood, Vector3(0.78, 3.5, 0.11))
		pc(arm, box_s(Vector3(1.38, 0.1, 0.12)), mats.wood, Vector3(0.78, 5.1, 0.11))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	d.add_child(body)
	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 3.0
	csh.height = 10.2
	cs.shape = csh
	cs.position = Vector3(0, 5.1, 0)
	body.add_child(cs)
	d.extra_body = body
	d.collect_parts()
	blockers.append(Vector3(cx, cz, 8.5))


# ------------------------------------------------------------------ torre

func _build_tower() -> void:
	var cx := 31.5
	var cz := -46.5
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "tower"
	d.position = Vector3(cx, gy - 0.2, cz)
	d.rotation.y = -0.15
	d.center_offset = Vector3(0, 8.0, 0)
	add_child(d)
	pc(d, cyl_s(3.2, 4.2, 3.2, 14), mats.stone_dark, Vector3(0, 1.6, 0), Vector3.ZERO, Vector3.ONE, "torre_base")
	pc(d, cyl_s(2.3, 3.1, 9.4, 14), mats.stone, Vector3(0, 7.9, 0), Vector3.ZERO, Vector3.ONE, "torre_corpo")
	pc(d, torus_s(2.6, 2.95, 18, 6), mats.wood_dark, Vector3(0, 5.2, 0))
	pc(d, cyl_s(3.35, 2.85, 1.1, 14), mats.wood_dark, Vector3(0, 13.0, 0), Vector3.ZERO, Vector3.ONE, "torre_sacada")
	pc(d, cone_s(3.7, 4.8, 14), mats.roof_violet, Vector3(0, 15.9, 0), Vector3.ZERO, Vector3.ONE, "torre_telhado")
	pc(d, sphere_s(0.42, 10, 6), mats.gold, Vector3(0, 18.45, 0))
	# janelas
	pc(d, box_s(Vector3(0.6, 1.1, 0.2)), mats.window, Vector3(0, 7.0, 2.72), Vector3(-0.07, 0, 0), Vector3.ONE, "torre_janela1")
	pc(d, box_s(Vector3(0.55, 1.0, 0.2)), mats.window, Vector3(0.0, 10.8, 2.38), Vector3(-0.07, 0, 0))
	pc(d, box_s(Vector3(0.55, 1.0, 0.2)), mats.window, Vector3(1.7, 10.8, 1.68), Vector3(-0.07, 0.8, 0))
	pc(d, box_s(Vector3(1.1, 2.0, 0.3)), mats.wood_dark, Vector3(0, 1.25, 3.7), Vector3(-0.16, 0, 0), Vector3.ONE, "torre_porta")
	# mastro + bandeira (decoração)
	deco(d, cyl_s(0.06, 0.08, 4.4, 6), mats.wood_dark, Vector3(0, 20.6, 0))
	var flag := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.7, 1.45)
	flag.mesh = qm
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/flag.gdshader")
	flag.material_override = fm
	flag.position = Vector3(1.36, 22.1, 0)
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(flag)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	d.add_child(body)
	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 3.4
	csh.height = 18.0
	cs.shape = csh
	cs.position = Vector3(0, 9.0, 0)
	body.add_child(cs)
	d.extra_body = body
	d.collect_parts()
	blockers.append(Vector3(cx, cz, 7.0))


# ------------------------------------------------------------------ ruínas

func _make_pillar(cx: float, cz: float, height: float, r: float) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "pillar"
	d.position = Vector3(cx, gy - 0.1, cz)
	d.rotation.y = rng.randf_range(-0.4, 0.4)
	d.center_offset = Vector3(0, height * 0.5, 0)
	add_child(d)
	pc(d, box_s(Vector3(r * 2.7, 0.6, r * 2.7)), mats.stone_dark, Vector3(0, 0.3, 0))
	var n_drums := maxi(int(round(height / 1.25)), 2)
	var dh := (height - 0.9) / float(n_drums)
	for i in n_drums:
		var rr := r * (1.08 - 0.05 * float(i) / float(n_drums))
		pc(d, cyl_s(rr, rr * 1.03, dh, 12), mats.stone_light, Vector3(0, 0.6 + dh * (float(i) + 0.5), 0), Vector3(0, rng.randf_range(0, TAU), 0))
	pc(d, box_s(Vector3(r * 2.9, 0.42, r * 2.9)), mats.stone, Vector3(0, height + 0.11, 0))
	d.extra_body = _add_box_collider(d, Vector3(r * 2.3, height + 0.6, r * 2.3), Vector3(0, (height + 0.6) * 0.5, 0))
	d.collect_parts()


func _make_lintel(cx: float, cy: float, cz: float, size: Vector3) -> void:
	var d := Destructible.new()
	d.kind = "lintel"
	d.position = Vector3(cx, cy, cz)
	add_child(d)
	pc(d, box_s(size), mats.stone, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "lintel")
	pc(d, box_s(Vector3(size.x * 0.55, 0.3, size.z * 1.15)), mats.stone_dark, Vector3(0, size.y * 0.5 + 0.12, 0))
	d.extra_body = _add_box_collider(d, size, Vector3.ZERO)
	d.collect_parts()


func _make_block(cx: float, cz: float, size: Vector3, yaw: float) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "block"
	d.position = Vector3(cx, gy - 0.05, cz)
	d.rotation = Vector3(rng.randf_range(-0.25, 0.25), yaw, rng.randf_range(-0.25, 0.25))
	add_child(d)
	pc(d, box_s(size), mats.stone, Vector3.ZERO)
	d.extra_body = _add_box_collider(d, size, Vector3.ZERO)
	d.collect_parts()


func _build_ruins() -> void:
	# Ruína A (oeste): arco duplo + colunas quebradas
	var ax := -37.5
	var az := -6.5
	for pz: float in [-1.5, -9.0]:
		var gy := Util.height(ax, pz)
		_make_pillar(ax - 4.0, pz, 7.2, 0.72)
		_make_pillar(ax + 4.0, pz, 7.2, 0.72)
		_make_lintel(ax, gy + 7.55, pz, Vector3(8.8, 0.85, 1.6))
	_make_pillar(ax - 4.0, -16.0, 4.6, 0.72)
	_make_pillar(ax + 4.0, -16.0, 2.6, 0.72)
	_make_block(ax - 0.8, -14.2, Vector3(1.3, 0.8, 0.9), 0.5)
	_make_block(ax + 6.2, -5.2, Vector3(1.1, 0.7, 1.1), 0.2)
	blockers.append(Vector3(ax, az - 5.0, 11.5))

	# Ruína B (leste): colunata
	var bx := 36.5
	var bz := -6.0
	for pz2: float in [-1.5, -8.2]:
		var gy2 := Util.height(bx, pz2)
		_make_pillar(bx, pz2, 6.0, 0.66)
		_make_pillar(bx + 4.6, pz2, 6.0, 0.66)
		_make_lintel(bx + 2.3, gy2 + 6.34, pz2, Vector3(5.6, 0.72, 1.45))
	_make_pillar(bx + 4.6, -14.2, 3.2, 0.66)
	_make_block(bx + 8.2, -7.0, Vector3(1.2, 0.75, 1.0), 0.8)
	_make_block(bx + 1.4, -13.4, Vector3(0.9, 0.6, 1.2), 0.3)
	blockers.append(Vector3(bx + 2.5, bz - 4.0, 10.5))

	# Ruína C (perto do rio, leste): 3 colunas
	for i in 3:
		var px := 15.0 + float(i) * 2.6
		var pz3 := -6.0 - float(i) * 1.6
		_make_pillar(px, pz3, 5.2 - float(i) * 1.2, 0.6)
	blockers.append(Vector3(17.5, -7.5, 6.0))


# ------------------------------------------------------------------ jardim

func _make_giant_flower(cx: float, cz: float, petal_key: String, height: float, s: float) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "flower"
	d.position = Vector3(cx, gy - 0.05, cz)
	d.rotation.y = rng.randf_range(0, TAU)
	d.center_offset = Vector3(0, height * 0.75, 0)
	add_child(d)
	pc(d, cyl_s(0.09 * s, 0.19 * s, height, 8), mats.stem, Vector3(0, height * 0.5, 0), Vector3.ZERO, Vector3.ONE, "caule")
	pc(d, sphere_s(0.42 * s, 10, 6), mats.stem, Vector3(0.3 * s, height * 0.38, 0.05), Vector3(0.2, 0.3, 0.55), Vector3(1.0, 0.16, 0.52))
	pc(d, sphere_s(0.42 * s, 10, 6), mats.stem, Vector3(-0.3 * s, height * 0.5, -0.05), Vector3(-0.2, 0.3, -0.55), Vector3(1.0, 0.16, 0.52))
	var pm: Material = mats[petal_key]
	var n := 6
	for i in n:
		var a := float(i) / float(n) * TAU
		var off := Vector3(cos(a) * 0.6 * s, height + 0.1 + 0.12 * s, sin(a) * 0.6 * s)
		pc(d, sphere_s(0.44 * s, 10, 6), pm, off, Vector3(0.0, -a, 0.36), Vector3(1.0, 0.2, 0.62), "petala")
	for i in 4:
		var a2 := float(i) / 4.0 * TAU + 0.6
		var off2 := Vector3(cos(a2) * 0.34 * s, height + 0.2 + 0.1 * s, sin(a2) * 0.34 * s)
		pc(d, sphere_s(0.3 * s, 9, 5), pm, off2, Vector3(0.0, -a2, 0.75), Vector3(1.0, 0.22, 0.6), "petala_interna")
	pc(d, sphere_s(0.34 * s, 10, 6), mats.flower_center, Vector3(0, height + 0.1 + 0.08 * s, 0), Vector3.ZERO, Vector3(1, 0.7, 1), "miolo")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	d.add_child(body)
	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.24 * s
	csh.height = height
	cs.shape = csh
	cs.position = Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	d.extra_body = body
	d.collect_parts()


func _build_garden() -> void:
	var flowers := [
		[-3.6, 8.2, "petal_magenta", 2.9, 1.0], [3.8, 7.4, "petal_cyan", 2.6, 1.0],
		[-4.6, 3.6, "petal_violet", 2.5, 0.95], [4.4, 2.6, "petal_gold", 2.8, 1.0],
		[-3.4, -1.8, "petal_pink", 2.5, 0.9], [3.6, -2.6, "petal_magenta", 2.9, 1.0],
		[-4.2, 15.8, "petal_cyan", 2.7, 1.0], [4.4, 16.6, "petal_violet", 2.5, 1.0],
		[-5.8, 21.0, "petal_gold", 3.1, 1.1], [5.4, 20.4, "petal_pink", 2.7, 1.0],
		[-8.2, 12.4, "petal_violet", 2.4, 0.95], [8.4, 13.0, "petal_magenta", 2.7, 1.0],
		[-7.4, 5.6, "petal_pink", 2.3, 0.9], [6.8, 22.8, "petal_cyan", 2.5, 0.95],
	]
	for f in flowers:
		_make_giant_flower(f[0], f[1], f[2], f[3], f[4])
	blockers.append(Vector3(0, 12.0, 5.0))
	blockers.append(Vector3(0, 3.0, 4.5))


# ------------------------------------------------------------------ árvores

func _make_tree(cx: float, cz: float, kind: String, s: float) -> void:
	var gy := Util.height(cx, cz)
	var d := Destructible.new()
	d.kind = "tree"
	d.position = Vector3(cx, gy - 0.15, cz)
	d.rotation.y = rng.randf_range(0, TAU)
	d.center_offset = Vector3(0, 4.2 * s, 0)
	add_child(d)
	pc(d, cyl_s(0.26 * s, 0.44 * s, 3.7 * s, 8), mats.trunk, Vector3(0, 1.85 * s, 0), Vector3.ZERO, Vector3.ONE, "tronco")
	if kind == "green":
		pc(d, cone_s(2.3 * s, 2.6 * s, 9), mats.leaf_green_dark, Vector3(0, 3.95 * s, 0), Vector3.ZERO, Vector3.ONE, "copa1")
		pc(d, cone_s(1.8 * s, 2.35 * s, 9), mats.leaf_green_mid, Vector3(0, 5.35 * s, 0), Vector3(0, 0.4, 0), Vector3.ONE, "copa2")
		pc(d, cone_s(1.25 * s, 2.0 * s, 9), mats.leaf_green_light, Vector3(0, 6.65 * s, 0), Vector3(0, 0.8, 0), Vector3.ONE, "copa3")
	elif kind == "pink":
		pc(d, sphere_s(2.3 * s, 12, 7), mats.leaf_pink_a, Vector3(0, 4.5 * s, 0), Vector3.ZERO, Vector3(1.0, 0.8, 1.0), "copa1")
		pc(d, sphere_s(1.75 * s, 11, 6), mats.leaf_pink_b, Vector3(0.55 * s, 5.7 * s, -0.3 * s), Vector3.ZERO, Vector3(1.0, 0.82, 1.0), "copa2")
		pc(d, sphere_s(1.35 * s, 10, 6), mats.leaf_pink_a, Vector3(-0.85 * s, 5.2 * s, 0.5 * s), Vector3.ZERO, Vector3(1.0, 0.82, 1.0), "copa3")
	else:
		pc(d, cone_s(2.2 * s, 2.6 * s, 9), mats.leaf_gold_a, Vector3(0, 3.95 * s, 0), Vector3.ZERO, Vector3.ONE, "copa1")
		pc(d, cone_s(1.75 * s, 2.3 * s, 9), mats.leaf_gold_b, Vector3(0, 5.3 * s, 0), Vector3(0, 0.5, 0), Vector3.ONE, "copa2")
		pc(d, cone_s(1.2 * s, 1.95 * s, 9), mats.leaf_gold_c, Vector3(0, 6.55 * s, 0), Vector3(0, 1.0, 0), Vector3.ONE, "copa3")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	d.add_child(body)
	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.5 * s
	csh.height = 3.6 * s
	cs.shape = csh
	cs.position = Vector3(0, 1.8 * s, 0)
	body.add_child(cs)
	d.extra_body = body
	d.collect_parts()


func _tree_spot_ok(x: float, z: float) -> bool:
	var r := sqrt(x * x + z * z)
	if r < 8.0 or r > 98.0:
		return false
	if absf(z - Util.river_z(x)) < 7.5:
		return false
	if absf(x) < 3.8 and z > -27.0 and z < 35.0:
		return false
	if absf(z + 30.5) < 3.8 and x > -48.0 and x < 36.0:
		return false
	for b in blockers:
		var dx := x - b.x
		var dz := z - b.y
		if dx * dx + dz * dz < b.z * b.z:
			return false
	return true


func _build_trees() -> void:
	var count := 0
	var tries := 0
	while count < 82 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-92.0, 92.0)
		var z := rng.randf_range(-92.0, 92.0)
		if not _tree_spot_ok(x, z):
			continue
		var r := rng.randf()
		var kind := "green"
		if r > 0.52 and r <= 0.76:
			kind = "pink"
		elif r > 0.76:
			kind = "gold"
		var s := snappedf(rng.randf_range(0.85, 1.35), 0.05)
		_make_tree(x, z, kind, s)
		count += 1
	# algumas árvores extras nas bordas mais distantes
	for i in 12:
		var ang := rng.randf_range(0, TAU)
		var rad := rng.randf_range(98.0, 118.0)
		var x2 := cos(ang) * rad
		var z2 := sin(ang) * rad
		if absf(z2 - Util.river_z(x2)) < 8.0:
			continue
		_make_tree(x2, z2, "green" if i % 3 != 0 else "gold", snappedf(rng.randf_range(0.95, 1.4), 0.05))


# ------------------------------------------------------------------ rochas

func _build_rocks() -> void:
	# Rochas grandes destrutíveis
	var placed := 0
	var tries := 0
	while placed < 12 and tries < 600:
		tries += 1
		var x := rng.randf_range(-60.0, 60.0)
		var z := rng.randf_range(-62.0, 40.0)
		if absf(x) < 3.6 and z > -27.0:
			continue
		if absf(z + 30.5) < 3.8 and x > -46.0 and x < 34.0:
			continue
		if absf(z - Util.river_z(x)) < 5.5:
			continue
		var gy := Util.height(x, z)
		if gy < -0.2 or gy > 2.5:
			continue
		var ok := true
		for b in blockers:
			if Vector2(x - b.x, z - b.y).length() < b.z + 1.0:
				ok = false
				break
		if not ok:
			continue
		var s := snappedf(rng.randf_range(0.9, 1.8), 0.1)
		var sx := s * rng.randf_range(0.85, 1.25)
		var sy := s * rng.randf_range(0.6, 0.9)
		var sz := s * rng.randf_range(0.85, 1.25)
		var d := Destructible.new()
		d.kind = "rock"
		d.position = Vector3(x, gy - 0.15 * sy, z)
		d.rotation.y = rng.randf_range(0, TAU)
		d.center_offset = Vector3(0, 0.3 * sy, 0)
		add_child(d)
		var mat: Material = mats.rock if placed % 2 == 0 else mats.rock_dark
		pc(d, sphere_s(1.0, 10, 6), mat, Vector3(0, 0.3 * sy, 0), Vector3(0, 0, 0), Vector3(sx, sy, sz), "rocha")
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		d.add_child(body)
		var cs := CollisionShape3D.new()
		var csh := CylinderShape3D.new()
		csh.radius = 0.8 * maxf(sx, sz)
		csh.height = 1.5 * sy
		cs.shape = csh
		cs.position = Vector3(0, 0.65 * sy, 0)
		body.add_child(cs)
		d.extra_body = body
		d.collect_parts()
		placed += 1
	# Pedrinhas decorativas
	for i in 26:
		var x2 := rng.randf_range(-70, 70)
		var z2 := rng.randf_range(-70, 50)
		if absf(x2) < 2.8 and z2 > -27.0:
			continue
		if absf(z2 + 30.5) < 2.6:
			continue
		if absf(z2 - Util.river_z(x2)) < 4.2:
			continue
		var gy2 := Util.height(x2, z2)
		if gy2 < -0.3:
			continue
		var sc := rng.randf_range(0.25, 0.6)
		deco(self, sphere_s(1.0, 8, 5), mats.rock if i % 2 == 0 else mats.rock_dark, Vector3(x2, gy2 + sc * 0.25, z2), Vector3(0, rng.randf_range(0, TAU), 0), Vector3(sc * 1.3, sc * 0.7, sc))


# ------------------------------------------------------------------ cobertura vegetal

func _build_ground_cover() -> void:
	# Grama
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.roughness = 1.0
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mm = MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.use_colors = true
	grass_mm.mesh = cyl_s(0.0, 0.17, 0.95, 3)
	var gx: Array = []
	var gp := PackedVector3Array()
	var tries := 0
	while gx.size() < GRASS_TARGET and tries < 90000:
		tries += 1
		var x := rng.randf_range(-56.0, 56.0)
		var z := rng.randf_range(-56.0, 56.0)
		if x * x + z * z > 56.0 * 56.0:
			continue
		if absf(z - Util.river_z(x)) < 5.4:
			continue
		if absf(x) < 2.3 and z > -27.0 and z < 35.0:
			continue
		if absf(z + 30.5) < 2.3 and x > -47.0 and x < 36.0:
			continue
		var h := Util.height(x, z)
		if h < -0.3 or h > 3.2:
			continue
		var s := rng.randf_range(0.65, 1.5)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(0.0, TAU), rng.randf_range(-0.16, 0.16))).scaled(Vector3(s, s * rng.randf_range(0.8, 1.35), s))
		gx.append(Transform3D(b, Vector3(x, h - 0.06, z)))
		gp.append(Vector3(x, h, z))
	grass_xf = gx
	grass_pos = gp
	grass_alive = PackedByteArray()
	grass_alive.resize(gx.size())
	grass_alive.fill(1)
	grass_mm.instance_count = gx.size()
	for i in gx.size():
		grass_mm.set_instance_transform(i, gx[i])
		var c := Color(0.2, 0.43, 0.14).lerp(Color(0.5, 0.68, 0.25), rng.randf())
		c = c.lerp(Color(0.64, 0.68, 0.28), clampf(grass_pos[i].y * 0.16, 0.0, 0.32))
		grass_mm.set_instance_color(i, c)
	var gmi := MultiMeshInstance3D.new()
	gmi.name = "Grama"
	gmi.multimesh = grass_mm
	gmi.material_override = gmat
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gmi.custom_aabb = AABB(Vector3(-62, -8, -62), Vector3(124, 30, 124))
	add_child(gmi)

	# Flores campestres
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.65
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flower_mm = MultiMesh.new()
	flower_mm.transform_format = MultiMesh.TRANSFORM_3D
	flower_mm.use_colors = true
	flower_mm.mesh = sphere_s(0.17, 6, 3)
	var palette := [
		Color(0.98, 0.32, 0.72), Color(0.62, 0.4, 1.0), Color(0.32, 0.82, 1.0),
		Color(1.0, 0.8, 0.3), Color(1.0, 0.6, 0.76), Color(1.0, 0.95, 0.9),
	]
	var fx_arr: Array = []
	var fp := PackedVector3Array()
	tries = 0
	while fx_arr.size() < FLOWER_TARGET and tries < 50000:
		tries += 1
		var x2 := rng.randf_range(-56.0, 56.0)
		var z2 := rng.randf_range(-56.0, 56.0)
		if x2 * x2 + z2 * z2 > 56.0 * 56.0:
			continue
		if absf(z2 - Util.river_z(x2)) < 5.4:
			continue
		if absf(x2) < 2.2 and z2 > -27.0 and z2 < 35.0:
			continue
		if absf(z2 + 30.5) < 2.2 and x2 > -47.0 and x2 < 36.0:
			continue
		var h2 := Util.height(x2, z2)
		if h2 < -0.3 or h2 > 3.2:
			continue
		var s2 := rng.randf_range(0.8, 1.9)
		# flores em "manchas"
		var patch := sin(x2 * 0.21 + 1.1) * cos(z2 * 0.18 - 0.4)
		var col: Color = palette[rng.randi_range(0, 3) if patch > 0.15 else rng.randi_range(0, palette.size() - 1)]
		var b2 := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * s2)
		fx_arr.append(Transform3D(b2, Vector3(x2, h2 + 0.58 + rng.randf_range(0.0, 0.35), z2)))
		fp.append(Vector3(x2, h2, z2))
		flower_colors.append(col)
	flower_xf = fx_arr
	flower_pos = fp
	flower_alive = PackedByteArray()
	flower_alive.resize(fx_arr.size())
	flower_alive.fill(1)
	flower_mm.instance_count = fx_arr.size()
	for i in fx_arr.size():
		flower_mm.set_instance_transform(i, fx_arr[i])
		flower_mm.set_instance_color(i, flower_colors[i])
	flower_colors.clear()
	var fmi := MultiMeshInstance3D.new()
	fmi.name = "Flores"
	fmi.multimesh = flower_mm
	fmi.material_override = fmat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fmi.custom_aabb = AABB(Vector3(-62, -8, -62), Vector3(124, 30, 124))
	add_child(fmi)


func _build_fireflies() -> void:
	var p := CPUParticles3D.new()
	p.name = "Vaga-lumes"
	p.amount = 90
	p.lifetime = 8.0
	p.preprocess = 4.0
	p.randomness = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(26, 3.5, 34)
	p.position = Vector3(0, 5.0, -8)
	p.direction = Vector3(1, 0.25, 0.3)
	p.spread = 180.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0, 0.05, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.85, 0.45, 0.0), Color(1.0, 0.82, 0.42, 0.95), Color(1.0, 0.75, 0.4, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_ramp = grad
	var m := SphereMesh.new()
	m.radius = 0.075
	m.height = 0.15
	m.radial_segments = 6
	m.rings = 3
	var mat := Util.make_billboard(Color(1.0, 0.85, 0.5), 3.0)
	m.material = mat
	p.mesh = m
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


# ------------------------------------------------------------------ crateras

func _push_craters() -> void:
	if terrain_mat == null:
		return
	var arr: Array = []
	for i in MAX_CRATERS:
		if i < craters.size():
			arr.append(craters[i])
		else:
			arr.append(Vector4.ZERO)
	terrain_mat.set_shader_parameter("craters", arr)
	terrain_mat.set_shader_parameter("crater_count", mini(craters.size(), MAX_CRATERS))


func add_crater(x: float, z: float, radius: float, depth: float) -> void:
	craters.append(Vector4(x, z, radius, depth))
	if craters.size() > MAX_CRATERS:
		craters.remove_at(0)
	_push_craters()
	_clear_cover_in(x, z, radius * 0.98)


func _clear_cover_in(x: float, z: float, radius: float) -> void:
	var r2 := radius * radius
	var zero_b := Basis().scaled(Vector3(0.001, 0.001, 0.001))
	if grass_mm != null:
		for i in grass_pos.size():
			if grass_alive[i] == 0:
				continue
			var p := grass_pos[i]
			var dx := p.x - x
			var dz := p.z - z
			if dx * dx + dz * dz <= r2:
				grass_alive[i] = 0
				grass_mm.set_instance_transform(i, Transform3D(zero_b, Vector3(p.x, -80.0, p.z)))
	if flower_mm != null:
		for i in flower_pos.size():
			if flower_alive[i] == 0:
				continue
			var p2 := flower_pos[i]
			var dx2 := p2.x - x
			var dz2 := p2.z - z
			if dx2 * dx2 + dz2 * dz2 <= r2:
				flower_alive[i] = 0
				flower_mm.set_instance_transform(i, Transform3D(zero_b, Vector3(p2.x, -80.0, p2.z)))


func _process(delta: float) -> void:
	if is_instance_valid(windmill_hub):
		windmill_hub.rotate_z(delta * 0.85)
	for c in clouds:
		if is_instance_valid(c):
			c.position.x += delta * 1.4
			if c.position.x > 290.0:
				c.position.x -= 580.0
