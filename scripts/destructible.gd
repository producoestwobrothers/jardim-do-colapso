class_name Destructible
extends Node3D
## Objeto destrutível: guarda as peças (MeshInstance3D com meta "piece")
## e, quando quebra, cada peça vira um corpo rígido (shard) no mundo.

var alive := true
var kind := "prop"
var center_offset := Vector3.ZERO
var parts: Array[MeshInstance3D] = []
var extra_body: StaticBody3D = null
var custom_center := false


func _enter_tree() -> void:
	add_to_group("destructible")


func collect_parts() -> void:
	parts.clear()
	for c in find_children("*", "MeshInstance3D", true, false):
		if c.has_meta("piece"):
			parts.append(c)


func get_blast_point() -> Vector3:
	if custom_center:
		return global_position
	return global_transform * center_offset


func shatter(world: Node, blast_origin: Vector3, force: float, upward := 0.5, velocity := Vector3.ZERO, spin := 1.0) -> void:
	if not alive:
		return
	alive = false
	var n_parts := 0
	for p in parts:
		if not is_instance_valid(p):
			continue
		var mi := p as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var gt := mi.global_transform
		var mat: Material = mi.get_active_material(0)
		world.spawn_shard(mi.mesh, mat, gt, blast_origin, force, upward, velocity, spin)
		n_parts += 1
	if extra_body != null and is_instance_valid(extra_body):
		extra_body.queue_free()
		extra_body = null
	var fx = world.fx
	if fx != null:
		var bp := get_blast_point()
		fx.dust(bp, 1.4, 6 + n_parts, 1.3, Color(0.82, 0.78, 0.68), 0.9)
		fx.burst(bp, Color(1.0, 0.86, 0.6), 8 + n_parts, 5.0, 0.18, 0.5, 9.0)
	queue_free()
