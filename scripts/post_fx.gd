class_name PostFX
extends CanvasLayer
## Camada de pós-processamento em tela cheia (shader post.gdshader):
## aberração cromática, blur radial, distorção, flash, grain, vinheta e onda de choque.

var cam: Camera3D
var rect: ColorRect
var mat: ShaderMaterial

var spike_aberration := 0.0
var spike_blur := 0.0
var spike_flash := 0.0
var flash_col := Color(1, 1, 1)
var holds: Dictionary = {}

var shock_active := false
var shock_center := Vector2(0.5, 0.5)
var shock_radius := 0.0
var shock_width := 0.07
var shock_strength := 0.0
var shock_t := 0.0
var shock_dur := 0.6
var shock_peak := 0.8

var base_vignette := 0.42
var base_grain := 0.028


func _ready() -> void:
	layer = 10
	rect = ColorRect.new()
	rect.name = "Tela"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/post.gdshader")
	rect.material = mat


func flash(color: Color, strength: float) -> void:
	if strength >= spike_flash:
		flash_col = color
	spike_flash = maxf(spike_flash, strength)


func kick(aberration: float, blur: float) -> void:
	spike_aberration = maxf(spike_aberration, aberration)
	spike_blur = maxf(spike_blur, blur)


func set_hold(owner: String, params: Dictionary) -> void:
	holds[owner] = params


func clear_hold(owner: String) -> void:
	holds.erase(owner)


func shock_at(world_pos: Vector3, strength: float, width := 0.07, dur := 0.6) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	if cam.is_position_behind(world_pos):
		return
	var p := cam.unproject_position(world_pos)
	var vs := get_viewport().get_visible_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	shock_center = Vector2(p.x / vs.x, p.y / vs.y)
	shock_active = true
	shock_t = 0.0
	shock_dur = maxf(dur, 0.05)
	shock_peak = strength
	shock_strength = strength
	shock_width = width
	shock_radius = 0.0


func _process(delta: float) -> void:
	if mat == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var dt := clampf(real, 0.0, 0.25)
	spike_flash = maxf(spike_flash - dt * 3.3, 0.0)
	spike_aberration *= exp(-dt * 4.2)
	spike_blur *= exp(-dt * 5.0)
	if shock_active:
		shock_t += dt
		var k := clampf(shock_t / maxf(shock_dur, 0.01), 0.0, 1.0)
		shock_radius = k * 1.15
		shock_strength = shock_peak * pow(1.0 - k, 1.6)
		if k >= 1.0:
			shock_active = false
	var abr := spike_aberration
	var blur := spike_blur
	var distort := 0.0
	var desat := 0.0
	var vadd := 0.0
	var tint := Color(1, 1, 1)
	for key in holds:
		var h: Dictionary = holds[key]
		abr = maxf(abr, float(h.get("aberration", 0.0)))
		blur = maxf(blur, float(h.get("radial_blur", 0.0)))
		distort = maxf(distort, float(h.get("distort", 0.0)))
		desat = maxf(desat, float(h.get("desat", 0.0)))
		vadd = maxf(vadd, float(h.get("vignette_add", 0.0)))
		if h.has("tint"):
			var th: Color = h["tint"]
			tint = Color(tint.r * th.r, tint.g * th.g, tint.b * th.b)
	mat.set_shader_parameter("aberration", abr)
	mat.set_shader_parameter("radial_blur", blur)
	mat.set_shader_parameter("flash", spike_flash)
	mat.set_shader_parameter("flash_col", flash_col)
	mat.set_shader_parameter("desat", desat)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("distort", distort)
	mat.set_shader_parameter("vignette", clampf(base_vignette + vadd, 0.0, 1.0))
	mat.set_shader_parameter("grain", base_grain)
	mat.set_shader_parameter("shock_center", shock_center)
	mat.set_shader_parameter("shock_radius", shock_radius)
	mat.set_shader_parameter("shock_strength", shock_strength if shock_active else 0.0)
	mat.set_shader_parameter("shock_width", shock_width)
